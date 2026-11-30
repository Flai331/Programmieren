import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pointycastle/export.dart' as pc;

/// Redet mit einem Tapo-Stecker im eigenen WLAN – ohne Cloud.
///
/// TP-Link hat keine offene Schnittstelle. Die Stecker sprechen lokal ein
/// nachgebautes Protokoll namens **KLAP** auf Port 80: ein Handschlag mit
/// zwei Zufallszahlen, daraus Sitzungsschlüssel, danach jeder Aufruf als
/// AES-128-CBC über JSON. Die Byte-Schritte folgen `python-kasa`
/// (`kasa/transports/klaptransport.py`), der gepflegtesten Umsetzung.
///
/// Zwei Dinge, die dieser Client bewusst anders macht als ein fertiges Paket:
///
/// * Er behält **das Passwort nicht**, sondern nur die Hashes daraus (siehe
///   [TapoCredentials]). KLAP braucht nie mehr.
/// * Ein Fehlschlag ist ein **benennbarer Fall** ([TapoFailure]), nicht
///   `false`. Die halbe Fehlerliste hier hat eine Lösung, und die steht nur
///   im Satz dazu.
///
/// Was er **nicht** kann: **TPAP**, das neuere Protokoll (SPAKE2+ über TLS
/// auf Port 4433). Neuere Firmware zieht darauf um, und wo KLAP abgeschaltet
/// ist, erkennt [TapoKlap] das und sagt es ([TapoFailure.fremdesProtokoll])
/// statt stumm zu scheitern.
class TapoKlap {
  /// Kurz. Der Stecker darf die Oberfläche nie aufhalten: er ist eine
  /// Zugabe, und wenn er schweigt, läuft die Uhr trotzdem.
  static const Duration zeitgrenze = Duration(seconds: 3);

  /// So lange gilt eine Sitzung als brauchbar. Der Stecker wirft sie nach
  /// etwa 24 Minuten weg; wir erneuern vorher, statt auf den Fehler zu
  /// warten.
  static const Duration sitzungsdauer = Duration(minutes: 20);

  final String host;
  final int port;
  final TapoCredentials credentials;

  /// Auf diesem Port wird nach TPAP gesucht, wenn Port 80 schweigt.
  @visibleForTesting
  int tpapPort = 4433;

  TapoKlap({
    required this.host,
    required this.credentials,
    this.port = 80,
  });

  HttpClient? _client;
  HttpClient get _netz => _client ??= HttpClient()
    ..connectionTimeout = zeitgrenze
    ..userAgent = null;

  String? _cookie;
  Uint8List? _key;
  Uint8List? _ivKopf;
  Uint8List? _sigKopf;
  int _seq = 0;
  DateTime? _angemeldetUm;

  /// Welche Ableitung der Stecker wollte: `KLAP v2` oder `KLAP v1`. Null,
  /// solange kein Handschlag gelang. Steht nur in der Diagnose.
  String? protokoll;

  void close() {
    _client?.close(force: true);
    _client = null;
  }

  /// Die Sitzung vergessen – erzwingt beim nächsten Aufruf einen Handschlag.
  @visibleForTesting
  void forgetSession() {
    _key = null;
    _cookie = null;
    _angemeldetUm = null;
  }

  // ── Die Aufrufe, die die App braucht ───────────────────────────

  /// Zustand, Modell, Firmware. Die Antwort kommt so, wie der Stecker sie
  /// schickt – wer `device_on` liest, soll nicht erst durch eine Hülle.
  Future<TapoResult<Map<String, dynamic>>> getDeviceInfo() =>
      _call('get_device_info');

  Future<TapoResult<void>> setDeviceOn(bool on) async {
    final ergebnis = await _call('set_device_info', {'device_on': on});
    return ergebnis.ok ? TapoResult.ok(null) : ergebnis.cast<void>();
  }

  /// Die Countdown-Regeln, die im Stecker stehen.
  ///
  /// Auch die, die die Tapo-App selbst angelegt hat – daran lässt sich das
  /// Format ablesen, das dieses Gerät erwartet.
  Future<TapoResult<List<Map<String, dynamic>>>> getCountdownRules() async {
    final ergebnis = await _call('get_countdown_rules');
    if (!ergebnis.ok) return ergebnis.cast<List<Map<String, dynamic>>>();
    final liste = ergebnis.value?['rule_list'];
    if (liste is! List) return TapoResult.ok(const []);
    return TapoResult.ok([
      for (final e in liste)
        if (e is Map) e.cast<String, dynamic>(),
    ]);
  }

  /// „Schalte in [delay] Sekunden um." Die Regel lebt im Stecker weiter,
  /// auch wenn das Handy aus ist – das ist der ganze Sinn.
  ///
  /// Das Format ist nirgends dokumentiert; dieses hier ist das, das die
  /// offenen Umsetzungen benutzen. Darum verlässt sich niemand darauf:
  /// [TapoService.setShutdownIn] liest die Regel hinterher zurück.
  Future<TapoResult<void>> addCountdownRule({
    required Duration delay,
    required bool turnOn,
  }) async {
    final sekunden = delay.inSeconds;
    final ergebnis = await _call('add_countdown_rule', {
      'delay': sekunden,
      'desired_states': {'on': turnOn},
      'enable': true,
      'remain': sekunden,
    });
    return ergebnis.ok ? TapoResult.ok(null) : ergebnis.cast<void>();
  }

  Future<TapoResult<void>> removeCountdownRules() async {
    final ergebnis = await _call('remove_countdown_rules');
    return ergebnis.ok ? TapoResult.ok(null) : ergebnis.cast<void>();
  }

  // ── Ein Aufruf ─────────────────────────────────────────────────

  Future<TapoResult<Map<String, dynamic>>> _call(String methode,
      [Map<String, dynamic>? params]) async {
    final rumpf = <String, dynamic>{
      'method': methode,
      'params': ?params,
      // Der Stecker schickt den Zeitstempel zurück; manche Firmware
      // verlangt ihn.
      'requestTimeMils': DateTime.now().millisecondsSinceEpoch,
    };

    var ergebnis = await _send(rumpf);
    // Eine abgelaufene Sitzung sieht wie ein Rechteproblem aus. Einmal neu
    // anmelden und wiederholen – aber nur einmal, sonst dreht sich das im
    // Kreis.
    if (ergebnis.failure == TapoFailure.zugangFalsch && ergebnis.retryable) {
      forgetSession();
      ergebnis = await _send(rumpf);
    }
    return ergebnis;
  }

  Future<TapoResult<Map<String, dynamic>>> _send(
      Map<String, dynamic> rumpf) async {
    final fehler = await _ensureSession();
    if (fehler != null) return TapoResult.fail(fehler, host: host);

    _seq = _naechsteFolge(_seq);
    final geheim = _verschluesseln(utf8.encode(jsonEncode(rumpf)), _seq);
    final unterschrift =
        sha256.convert([..._sigKopf!, ..._folgeBytes(_seq), ...geheim]).bytes;

    final _Roh antwort;
    try {
      antwort = await _post('/app/request',
          [...unterschrift, ...geheim], seq: _seq);
    } on Object catch (e) {
      return TapoResult.fail(await _warumKeinNetz(e), host: host);
    }

    if (antwort.status == 403) {
      return TapoResult.fail(TapoFailure.zugangFalsch,
          host: host, retryable: true);
    }
    if (antwort.status != 200 || antwort.koerper.length <= 32) {
      return TapoResult.fail(TapoFailure.unverstaendlich,
          host: host, detail: 'HTTP ${antwort.status}');
    }

    final Map<String, dynamic> gelesen;
    try {
      final klar = _entschluesseln(
          Uint8List.sublistView(antwort.koerper, 32), _seq);
      final roh = jsonDecode(utf8.decode(klar));
      if (roh is! Map) {
        return TapoResult.fail(TapoFailure.unverstaendlich, host: host);
      }
      gelesen = roh.cast<String, dynamic>();
    } catch (e) {
      return TapoResult.fail(TapoFailure.unverstaendlich,
          host: host, detail: e.toString());
    }

    final code = gelesen['error_code'];
    if (code is int && code != 0) {
      // -1501 ist beim Stecker der Anmeldefehler; alles andere ist eine
      // echte Ablehnung des Auftrags.
      return TapoResult.fail(
        code == -1501 ? TapoFailure.zugangFalsch : TapoFailure.abgelehnt,
        host: host,
        detail: '$code',
        retryable: code == -1501,
      );
    }

    final ergebnis = gelesen['result'];
    return TapoResult.ok(
        ergebnis is Map ? ergebnis.cast<String, dynamic>() : const {});
  }

  // ── Der Handschlag ─────────────────────────────────────────────

  /// Null heißt: die Sitzung steht.
  Future<TapoFailure?> _ensureSession() async {
    final seit = _angemeldetUm;
    if (_key != null &&
        seit != null &&
        DateTime.now().difference(seit) < sitzungsdauer) {
      return null;
    }
    return _handshake();
  }

  Future<TapoFailure?> _handshake() async {
    final lokal = _zufall(16);

    final _Roh erste;
    try {
      _cookie = null;
      erste = await _post('/app/handshake1', lokal);
    } on Object catch (e) {
      return _warumKeinNetz(e);
    }

    _cookie = _keks(erste.kekse) ?? _cookie;

    if (erste.status == 403) return TapoFailure.zugangFalsch;
    if (erste.status != 200 || erste.koerper.length != 48) {
      return TapoFailure.unverstaendlich;
    }

    final fern = Uint8List.sublistView(erste.koerper, 0, 16);
    final gesehen = Uint8List.sublistView(erste.koerper, 16);

    // Welche Ableitung will dieses Gerät? Das sagt es, indem genau eine der
    // beiden passt. Erst die neuere.
    Uint8List? auth;
    for (final kandidat in [
      ('KLAP v2', credentials.authV2),
      ('KLAP v1', credentials.authV1),
    ]) {
      final erwartet =
          sha256.convert([...lokal, ...fern, ...kandidat.$2]).bytes;
      if (_gleich(erwartet, gesehen)) {
        auth = kandidat.$2;
        protokoll = kandidat.$1;
        break;
      }
    }
    // Keine passt: die Zugangsdaten sind nicht die des Steckers. Verglichen
    // wird Byte für Byte, nicht über die Antwort des Geräts – es sagt den
    // Unterschied nicht.
    if (auth == null) return TapoFailure.zugangFalsch;

    try {
      final zweite = await _post('/app/handshake2',
          sha256.convert([...fern, ...lokal, ...auth]).bytes);
      if (zweite.status != 200) return TapoFailure.zugangFalsch;
      _cookie = _keks(zweite.kekse) ?? _cookie;
    } on Object catch (e) {
      return _warumKeinNetz(e);
    }

    _key = Uint8List.fromList(
        sha256.convert([...utf8.encode('lsk'), ...lokal, ...fern, ...auth])
            .bytes
            .sublist(0, 16));
    final ivRoh = sha256
        .convert([...utf8.encode('iv'), ...lokal, ...fern, ...auth])
        .bytes;
    _ivKopf = Uint8List.fromList(ivRoh.sublist(0, 12));
    _seq = ByteData.sublistView(Uint8List.fromList(ivRoh), 28, 32)
        .getInt32(0, Endian.big);
    _sigKopf = Uint8List.fromList(
        sha256.convert([...utf8.encode('ldk'), ...lokal, ...fern, ...auth])
            .bytes
            .sublist(0, 28));
    _angemeldetUm = DateTime.now();
    return null;
  }

  // ── Krypto ─────────────────────────────────────────────────────

  /// Der Zählerstand wandert in den letzten vier Bytes des IV. Derselbe
  /// Klartext wird dadurch zweimal zu verschiedenem Geheimtext – und eine
  /// mitgeschnittene Nachricht lässt sich nicht noch einmal einspielen.
  Uint8List _iv(int seq) {
    final iv = Uint8List(16);
    iv.setRange(0, 12, _ivKopf!);
    ByteData.sublistView(iv, 12, 16).setInt32(0, seq, Endian.big);
    return iv;
  }

  List<int> _folgeBytes(int seq) {
    final b = Uint8List(4);
    ByteData.sublistView(b).setInt32(0, seq, Endian.big);
    return b;
  }

  /// Ein `int32` läuft irgendwann über. Dann fängt der Zähler wieder unten
  /// an, statt in negative Zahlen zu kippen, die der Stecker nicht erwartet.
  int _naechsteFolge(int seq) => seq >= 0x7FFFFFFE ? 1 : seq + 1;

  pc.PaddedBlockCipher _cipher(bool verschluesseln, int seq) {
    final c = pc.PaddedBlockCipherImpl(
        pc.PKCS7Padding(), pc.CBCBlockCipher(pc.AESEngine()));
    c.init(
      verschluesseln,
      pc.PaddedBlockCipherParameters(
          pc.ParametersWithIV(pc.KeyParameter(_key!), _iv(seq)), null),
    );
    return c;
  }

  Uint8List _verschluesseln(List<int> klartext, int seq) =>
      _cipher(true, seq).process(Uint8List.fromList(klartext));

  Uint8List _entschluesseln(Uint8List geheim, int seq) =>
      _cipher(false, seq).process(geheim);

  static final Random _wuerfel = Random.secure();

  Uint8List _zufall(int anzahl) => Uint8List.fromList(
      List<int>.generate(anzahl, (_) => _wuerfel.nextInt(256)));

  static bool _gleich(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // ── Netz ───────────────────────────────────────────────────────

  Future<_Roh> _post(String pfad, List<int> koerper, {int? seq}) async {
    final uri = Uri(
      scheme: 'http',
      host: host,
      port: port,
      path: pfad,
      queryParameters: seq == null ? null : {'seq': '$seq'},
    );
    final anfrage = await _netz.postUrl(uri).timeout(zeitgrenze);
    anfrage.headers.contentType = ContentType.binary;
    anfrage.headers.contentLength = koerper.length;
    final keks = _cookie;
    if (keks != null) anfrage.headers.set(HttpHeaders.cookieHeader, keks);
    anfrage.add(koerper);

    final antwort = await anfrage.close().timeout(zeitgrenze);
    final sammler = BytesBuilder(copy: false);
    await antwort
        .forEach(sammler.add)
        .timeout(zeitgrenze);
    return _Roh(
      antwort.statusCode,
      sammler.takeBytes(),
      antwort.headers[HttpHeaders.setCookieHeader],
    );
  }

  /// Der Stecker gibt seine Sitzung über `TP_SESSIONID` aus. Ohne den Keks
  /// hält der zweite Teil des Handschlags nicht.
  static String? _keks(List<String>? kekse) {
    for (final zeile in kekse ?? const <String>[]) {
      for (final teil in zeile.split(';')) {
        final sauber = teil.trim();
        if (sauber.startsWith('TP_SESSIONID=')) return sauber;
      }
    }
    return null;
  }

  /// Warum kam keine Antwort? Die Unterscheidung lohnt den Umweg: „nichts da"
  /// und „spricht etwas anderes" haben verschiedene Lösungen, und ohne sie
  /// sucht der Imker an der falschen Stelle.
  Future<TapoFailure> _warumKeinNetz(Object fehler) async {
    if (fehler is! SocketException &&
        fehler is! TimeoutException &&
        fehler is! HttpException) {
      return TapoFailure.unverstaendlich;
    }
    return await _sprichtTpap() ? TapoFailure.fremdesProtokoll
        : TapoFailure.nichtErreichbar;
  }

  /// Horcht jemand auf dem TPAP-Port? Dann ist das Gerät da und erreichbar –
  /// es spricht bloß ein Protokoll, das diese App nicht kann.
  Future<bool> _sprichtTpap() async {
    try {
      final draht =
          await Socket.connect(host, tpapPort, timeout: zeitgrenze);
      draht.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Eine rohe HTTP-Antwort. KLAP schickt Bytes, nicht JSON.
class _Roh {
  final int status;
  final Uint8List koerper;
  final List<String>? kekse;
  const _Roh(this.status, this.koerper, this.kekse);
}

// ── Zugangsdaten ─────────────────────────────────────────────────

/// Die abgeleiteten Zugangs-Hashes des TP-Link-Kontos.
///
/// Das Passwort selbst wird **nicht** gespeichert: KLAP rechnet ohnehin nur
/// mit diesen Hashes, und was nicht auf dem Handy liegt, kann von dort auch
/// niemand ablesen. Mit ihnen kommt man an den Stecker im eigenen WLAN – ins
/// TP-Link-Konto kommt man damit nicht.
///
/// Zwei, weil die Stecker zwei Ableitungen benutzen und erst der Handschlag
/// verrät, welche dieses Gerät will.
class TapoCredentials {
  /// `SHA256(SHA1(mail) + SHA1(passwort))`
  final Uint8List authV2;

  /// `MD5(MD5(mail) + MD5(passwort))` – die ältere Ableitung.
  final Uint8List authV1;

  const TapoCredentials({required this.authV2, required this.authV1});

  /// Die einzige Stelle, an der das Passwort überhaupt vorkommt.
  factory TapoCredentials.derive({
    required String mail,
    required String password,
  }) {
    final m = utf8.encode(mail.trim());
    final p = utf8.encode(password);
    return TapoCredentials(
      authV2: Uint8List.fromList(sha256
          .convert([...sha1.convert(m).bytes, ...sha1.convert(p).bytes])
          .bytes),
      authV1: Uint8List.fromList(
          md5.convert([...md5.convert(m).bytes, ...md5.convert(p).bytes]).bytes),
    );
  }

  String get hexV2 => _hex(authV2);
  String get hexV1 => _hex(authV1);

  /// Zurück aus dem, was in den Einstellungen steht. Null, wenn dort
  /// Unbrauchbares liegt – dann gilt der Stecker als nicht eingerichtet.
  static TapoCredentials? fromHex(String? v2, String? v1) {
    final a = _vonHex(v2, 32);
    final b = _vonHex(v1, 16);
    if (a == null || b == null) return null;
    return TapoCredentials(authV2: a, authV1: b);
  }

  static String _hex(Uint8List b) =>
      b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List? _vonHex(String? text, int laenge) {
    if (text == null || text.length != laenge * 2) return null;
    final bytes = Uint8List(laenge);
    for (var i = 0; i < laenge; i++) {
      final wert = int.tryParse(text.substring(i * 2, i * 2 + 2), radix: 16);
      if (wert == null) return null;
      bytes[i] = wert;
    }
    return bytes;
  }
}

// ── Ergebnis und Fehler ──────────────────────────────────────────

/// Was beim Reden mit dem Stecker schiefgehen kann – benennbar, nicht `false`.
enum TapoFailure {
  /// Es ist kein Stecker eingerichtet. Dann findet kein Netzaufruf statt.
  nichtEingerichtet,

  /// Unter der Adresse antwortet nichts: andere Adresse, anderes Netz, oder
  /// der Stecker hat keinen Strom.
  nichtErreichbar,

  /// Port 80 schweigt, der TPAP-Port antwortet. Das Gerät ist da, spricht
  /// aber ein Protokoll, das diese App nicht kann.
  fremdesProtokoll,

  /// Der Stecker weist die Zugangsdaten ab.
  zugangFalsch,

  /// Angemeldet, aber der Auftrag wurde abgelehnt.
  abgelehnt,

  /// Er antwortet, nur nicht in einer Form, die wir lesen können.
  unverstaendlich,
}

/// Der Satz, den der Imker liest. Jeder nennt, was zu tun ist – ein
/// „geht nicht" ohne nächsten Schritt wäre die Hälfte der Arbeit.
String tapoSatz(TapoFailure fall, {String? host, String? detail}) {
  final wo = (host == null || host.isEmpty) ? 'dem Stecker' : host;
  switch (fall) {
    case TapoFailure.nichtEingerichtet:
      return 'Es ist kein Stecker eingerichtet. Adresse und Zugangsdaten '
          'stehen in den Einstellungen unter „Wärmeschrank-Stecker".';
    case TapoFailure.nichtErreichbar:
      return 'Unter $wo antwortet nichts. Hängt das Handy im selben WLAN, '
          'und steht die Adresse noch? Im Router eine feste Adresse für den '
          'Stecker vergeben, dann wandert sie nicht.';
    case TapoFailure.fremdesProtokoll:
      return 'Der Stecker ist da, spricht aber das neuere Protokoll (TPAP), '
          'das BeeBrain nicht kann. In der Tapo-App unter den '
          'Geräteeinstellungen „Third-Party Compatibility" einschalten – '
          'bleibt es dabei, geht die Kopplung mit diesem Gerät nicht.';
    case TapoFailure.zugangFalsch:
      return 'Der Stecker weist die Zugangsdaten ab. Es müssen dieselbe '
          'Mail und dasselbe Passwort sein wie in der Tapo-App.';
    case TapoFailure.abgelehnt:
      return 'Der Stecker hat den Auftrag abgelehnt'
          '${detail == null ? '' : ' (Code $detail)'}.';
    case TapoFailure.unverstaendlich:
      return 'Der Stecker antwortet, aber nicht verständlich'
          '${detail == null ? '' : ' ($detail)'}.';
  }
}

/// Entweder ein Wert oder ein benennbarer Fehler.
class TapoResult<T> {
  final T? value;
  final TapoFailure? failure;
  final String? detail;
  final String? host;

  /// Lohnt ein zweiter Versuch nach neuem Handschlag? Nur bei einer
  /// abgelaufenen Sitzung – sie sieht wie ein Zugangsfehler aus.
  final bool retryable;

  const TapoResult.ok(this.value)
      : failure = null,
        detail = null,
        host = null,
        retryable = false;

  const TapoResult.fail(this.failure,
      {this.detail, this.host, this.retryable = false})
      : value = null;

  bool get ok => failure == null;

  /// Denselben Fehler in einem anderen Werttyp weitertragen.
  TapoResult<U> cast<U>() => TapoResult<U>.fail(failure,
      detail: detail, host: host, retryable: retryable);

  /// Der Satz für die Oberfläche. Leer, wenn alles gut ging.
  String get message => failure == null
      ? ''
      : tapoSatz(failure!, host: host, detail: detail);
}
