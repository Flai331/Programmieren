import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:beebrain/services/tapo_klap.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/export.dart' as pc;

/// Der KLAP-Client gegen einen **vorgetäuschten Stecker**.
///
/// Der Gegenspieler ist ein echter `HttpServer` auf 127.0.0.1, der die
/// Geräteseite des Protokolls spricht: Handschlag, Keks, Folgenummern,
/// AES-128-CBC. Damit läuft der Client über echte Sockets und echte Krypto –
/// eine Attrappe, die bloß `true` zurückgibt, hätte keinen der Fehler
/// gefunden, um die es hier geht.
///
/// Was dieser Test **nicht** beweisen kann: dass ein wirklicher Tapo-Stecker
/// dieselbe Sprache spricht. Das Protokoll ist nachgebaut, nicht
/// dokumentiert, und neuere Firmware spricht TPAP. Dafür gibt es die
/// Diagnose – und am Gerät den Knopf „Verbindung prüfen".
void main() {
  const mail = 'imker@example.org';
  const passwort = 'geheim123';
  final zugang = TapoCredentials.derive(mail: mail, password: passwort);

  group('Ein ganzer Durchgang', () {
    test('Handschlag, lesen, schalten', () async {
      final geraet = await FakeStecker.starte(zugang: zugang);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      final info = await klap.getDeviceInfo();
      expect(info.ok, isTrue, reason: info.message);
      expect(info.value!['device_on'], isFalse);
      expect(info.value!['model'], 'P100');
      expect(klap.protokoll, 'KLAP v2');

      final geschaltet = await klap.setDeviceOn(true);
      expect(geschaltet.ok, isTrue, reason: geschaltet.message);
      expect(geraet.an, isTrue, reason: 'der Stecker hat wirklich geschaltet');

      expect(geraet.aufrufe.map((e) => e['method']),
          ['get_device_info', 'set_device_info']);
    });

    test('der Keks des Geräts wird mitgeschickt', () async {
      // Ohne `TP_SESSIONID` wirft der Stecker den zweiten Teil des
      // Handschlags weg. Unser Fake besteht darauf.
      final geraet = await FakeStecker.starte(zugang: zugang, kekspflicht: true);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      final info = await klap.getDeviceInfo();
      expect(info.ok, isTrue, reason: info.message);
    });

    test('jeder Aufruf zählt die Folgenummer hoch', () async {
      final geraet = await FakeStecker.starte(zugang: zugang);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      await klap.getDeviceInfo();
      await klap.getDeviceInfo();
      await klap.getDeviceInfo();

      expect(geraet.folgen, hasLength(3));
      expect(geraet.folgen[1], geraet.folgen[0] + 1);
      expect(geraet.folgen[2], geraet.folgen[1] + 1);
    });

    test('derselbe Aufruf ergibt zweimal verschiedenen Geheimtext',
        () async {
      // Die Folgenummer steckt im IV. Käme zweimal dasselbe heraus, ließe
      // sich ein mitgeschnittener Auftrag noch einmal einspielen.
      final geraet = await FakeStecker.starte(zugang: zugang);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      await klap.getDeviceInfo();
      await klap.getDeviceInfo();

      expect(geraet.geheimtexte[0], isNot(geraet.geheimtexte[1]));
    });

    test('die Unterschrift des Clients stimmt', () async {
      // Der Fake prüft sie selbst und antwortet sonst mit 403. Dass der
      // Durchgang gelingt, ist der Beweis.
      final geraet = await FakeStecker.starte(zugang: zugang);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      expect((await klap.getDeviceInfo()).ok, isTrue);
      expect(geraet.unterschriftFalsch, isFalse);
    });
  });

  group('Die Countdown-Regel', () {
    test('schreiben und zurücklesen', () async {
      final geraet = await FakeStecker.starte(zugang: zugang);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      expect((await klap.getCountdownRules()).value, isEmpty);

      final gesetzt = await klap.addCountdownRule(
          delay: const Duration(hours: 48), turnOn: false);
      expect(gesetzt.ok, isTrue, reason: gesetzt.message);

      final regeln = await klap.getCountdownRules();
      expect(regeln.value, hasLength(1));
      expect(regeln.value!.single['delay'], 48 * 3600);
      expect(regeln.value!.single['desired_states'], {'on': false});

      expect((await klap.removeCountdownRules()).ok, isTrue);
      expect((await klap.getCountdownRules()).value, isEmpty);
    });

    test('eine Firmware ohne Countdown wird als Ablehnung gemeldet',
        () async {
      // Nicht jedes Gerät kennt den Aufruf. Das ist kein Netzfehler, und es
      // darf auch nicht als Erfolg durchgehen.
      final geraet =
          await FakeStecker.starte(zugang: zugang, fehlerCode: -1002);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      final ergebnis = await klap.addCountdownRule(
          delay: const Duration(hours: 1), turnOn: false);
      expect(ergebnis.ok, isFalse);
      expect(ergebnis.failure, TapoFailure.abgelehnt);
      expect(ergebnis.message, contains('-1002'));
    });
  });

  group('Wenn es schiefgeht, steht da warum', () {
    test('die ältere Ableitung wird auch versucht', () async {
      // Manche Geräte rechnen mit MD5 statt SHA. Wer nur die neuere
      // Ableitung versucht, hält das für falsche Zugangsdaten.
      final geraet = await FakeStecker.starte(zugang: zugang, v1: true);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      final info = await klap.getDeviceInfo();
      expect(info.ok, isTrue, reason: info.message);
      expect(klap.protokoll, 'KLAP v1');
    });

    test('falsche Zugangsdaten heißen falsche Zugangsdaten', () async {
      final geraet = await FakeStecker.starte(zugang: zugang);
      addTearDown(geraet.stoppe);
      final klap = geraet.client(
          zugang: TapoCredentials.derive(mail: mail, password: 'daneben'));
      addTearDown(klap.close);

      final info = await klap.getDeviceInfo();
      expect(info.failure, TapoFailure.zugangFalsch);
      expect(info.message, contains('Tapo-App'));
      expect(geraet.aufrufe, isEmpty,
          reason: 'ohne Handschlag wird kein Auftrag geschickt');
    });

    test('nichts da heißt nicht erreichbar – mit der Adresse im Satz',
        () async {
      final zu = await _geschlossenerPort();
      final klap = TapoKlap(
          host: '127.0.0.1', port: zu, credentials: zugang)
        ..tpapPort = await _geschlossenerPort();
      addTearDown(klap.close);

      final info = await klap.getDeviceInfo();
      expect(info.failure, TapoFailure.nichtErreichbar);
      expect(info.message, contains('127.0.0.1'));
      expect(info.message, contains('WLAN'));
    });

    test('antwortet nur der TPAP-Port, sagt die App genau das', () async {
      // Der Fall, der sonst als „kaputt" durchgeht: das Gerät ist da, es
      // spricht bloß das neuere Protokoll.
      final tpap = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => tpap.close(force: true));
      final klap = TapoKlap(
          host: '127.0.0.1',
          port: await _geschlossenerPort(),
          credentials: zugang)
        ..tpapPort = tpap.port;
      addTearDown(klap.close);

      final info = await klap.getDeviceInfo();
      expect(info.failure, TapoFailure.fremdesProtokoll);
      expect(info.message, contains('TPAP'));
      expect(info.message, contains('Third-Party Compatibility'));
    });

    test('ein Gerät, das schweigt, läuft in die Zeitgrenze', () async {
      // Keine Hängepartie: der Stecker ist eine Zugabe und darf die
      // Oberfläche nicht aufhalten.
      final stumm = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      stumm.listen((draht) {/* annehmen und schweigen */});
      addTearDown(() => stumm.close());
      final klap = TapoKlap(
          host: '127.0.0.1', port: stumm.port, credentials: zugang)
        ..tpapPort = await _geschlossenerPort();
      addTearDown(klap.close);

      final uhr = Stopwatch()..start();
      final info = await klap.getDeviceInfo();
      uhr.stop();

      expect(info.ok, isFalse);
      expect(uhr.elapsed, lessThan(const Duration(seconds: 10)),
          reason: 'die Zeitgrenze hat gegriffen');
    });

    test('Unsinn statt Handschlag ist unverständlich, nicht „kein Netz"',
        () async {
      final geraet = await FakeStecker.starte(zugang: zugang, unsinn: true);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      expect((await klap.getDeviceInfo()).failure,
          TapoFailure.unverstaendlich);
    });

    test('eine abgelaufene Sitzung wird einmal neu angemeldet', () async {
      // Der Stecker wirft Sitzungen weg. Das sieht wie ein Zugangsfehler
      // aus, ist aber keiner – ein zweiter Versuch genügt.
      final geraet =
          await FakeStecker.starte(zugang: zugang, einmal403: true);
      addTearDown(geraet.stoppe);
      final klap = geraet.client();
      addTearDown(klap.close);

      final info = await klap.getDeviceInfo();
      expect(info.ok, isTrue, reason: info.message);
      expect(geraet.handschlaege, 2,
          reason: 'genau einmal neu angemeldet, nicht im Kreis');
    });
  });

  group('Die Zugangsdaten', () {
    test('das Passwort kommt in den Hashes nicht vor', () {
      // Der Grund, warum nur die Hashes gespeichert werden: aus ihnen ist
      // das Passwort nicht zurückzuholen.
      final h = TapoCredentials.derive(mail: mail, password: passwort);
      expect(h.hexV2, hasLength(64));
      expect(h.hexV1, hasLength(32));
      expect(h.hexV2, isNot(contains('geheim')));
      expect(utf8.encode(passwort), isNot(h.authV2));
    });

    test('dieselben Angaben ergeben dieselben Hashes', () {
      final a = TapoCredentials.derive(mail: mail, password: passwort);
      final b = TapoCredentials.derive(mail: ' $mail ', password: passwort);
      expect(a.hexV2, b.hexV2, reason: 'Leerzeichen um die Mail zählen nicht');
      final c = TapoCredentials.derive(mail: mail, password: 'anders');
      expect(a.hexV2, isNot(c.hexV2));
    });

    test('hin und zurück über die Einstellungen', () {
      final a = TapoCredentials.derive(mail: mail, password: passwort);
      final b = TapoCredentials.fromHex(a.hexV2, a.hexV1)!;
      expect(b.authV2, a.authV2);
      expect(b.authV1, a.authV1);
    });

    test('Unbrauchbares ergibt keinen Zugang', () {
      expect(TapoCredentials.fromHex(null, null), isNull);
      expect(TapoCredentials.fromHex('', ''), isNull);
      expect(TapoCredentials.fromHex('zz', 'zz'), isNull);
      expect(TapoCredentials.fromHex('a' * 64, 'x' * 32), isNull,
          reason: 'x ist keine Hex-Ziffer');
      expect(TapoCredentials.fromHex('a' * 63, 'a' * 32), isNull,
          reason: 'zu kurz');
    });
  });
}

/// Ein freier Port, auf dem niemand horcht.
Future<int> _geschlossenerPort() async {
  final kurz = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = kurz.port;
  await kurz.close();
  return port;
}

// ── Der vorgetäuschte Stecker ────────────────────────────────────

/// Die Geräteseite von KLAP, so weit der Client sie sieht.
class FakeStecker {
  final TapoCredentials zugang;

  /// Welche Ableitung dieses Gerät will.
  final bool v1;

  /// Was es auf Aufträge antwortet. 0 heißt: in Ordnung.
  final int fehlerCode;

  /// Antwortet auf den Handschlag Müll.
  final bool unsinn;

  /// Besteht auf dem Keks beim zweiten Teil des Handschlags.
  final bool kekspflicht;

  /// Wirft die erste Sitzung weg – wie ein echter Stecker nach einer Weile.
  final bool einmal403;

  FakeStecker._(this.zugang, this.v1, this.fehlerCode, this.unsinn,
      this.kekspflicht, this.einmal403);

  static Future<FakeStecker> starte({
    required TapoCredentials zugang,
    bool v1 = false,
    int fehlerCode = 0,
    bool unsinn = false,
    bool kekspflicht = false,
    bool einmal403 = false,
  }) async {
    final geraet = FakeStecker._(
        zugang, v1, fehlerCode, unsinn, kekspflicht, einmal403);
    await geraet._binde();
    return geraet;
  }

  HttpServer? _server;
  int get port => _server!.port;

  /// Was der Stecker an Aufträgen bekam, entschlüsselt.
  final List<Map<String, dynamic>> aufrufe = [];
  final List<int> folgen = [];
  final List<String> geheimtexte = [];
  final List<Map<String, dynamic>> regeln = [];
  int handschlaege = 0;
  bool an = false;
  bool unterschriftFalsch = false;

  static const String _keks = 'TP_SESSIONID=ABCDEF0123456789';

  Uint8List get _auth => v1 ? zugang.authV1 : zugang.authV2;

  Uint8List? _lokal;
  Uint8List? _fern;
  Uint8List? _key;
  Uint8List? _ivKopf;
  Uint8List? _sigKopf;
  bool _schonAbgelehnt = false;

  TapoKlap client({TapoCredentials? zugang}) => TapoKlap(
        host: '127.0.0.1',
        port: port,
        credentials: zugang ?? this.zugang,
      );

  Future<void> stoppe() async => _server?.close(force: true);

  Future<void> _binde() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen(_bediene);
  }

  Future<void> _bediene(HttpRequest anfrage) async {
    final koerper = await _sammle(anfrage);
    switch (anfrage.uri.path) {
      case '/app/handshake1':
        _handschlag1(anfrage, koerper);
      case '/app/handshake2':
        _handschlag2(anfrage, koerper);
      case '/app/request':
        _auftrag(anfrage, koerper);
      default:
        anfrage.response.statusCode = 404;
    }
    await anfrage.response.close();
  }

  void _handschlag1(HttpRequest anfrage, Uint8List koerper) {
    handschlaege++;
    if (unsinn) {
      anfrage.response.add(utf8.encode('kein KLAP'));
      return;
    }
    _lokal = Uint8List.fromList(koerper);
    _fern = Uint8List.fromList(
        List<int>.generate(16, (_) => Random().nextInt(256)));
    anfrage.response.headers.add('set-cookie', '$_keks;TIMEOUT=1440');
    anfrage.response.add([
      ..._fern!,
      ...sha256.convert([..._lokal!, ..._fern!, ..._auth]).bytes,
    ]);
  }

  void _handschlag2(HttpRequest anfrage, Uint8List koerper) {
    if (kekspflicht &&
        !(anfrage.headers.value(HttpHeaders.cookieHeader) ?? '')
            .contains('TP_SESSIONID=')) {
      anfrage.response.statusCode = 403;
      return;
    }
    final erwartet =
        sha256.convert([..._fern!, ..._lokal!, ..._auth]).bytes;
    if (!_gleich(erwartet, koerper)) {
      anfrage.response.statusCode = 403;
      return;
    }
    _key = Uint8List.fromList(sha256
        .convert([...utf8.encode('lsk'), ..._lokal!, ..._fern!, ..._auth])
        .bytes
        .sublist(0, 16));
    final iv = sha256
        .convert([...utf8.encode('iv'), ..._lokal!, ..._fern!, ..._auth])
        .bytes;
    _ivKopf = Uint8List.fromList(iv.sublist(0, 12));
    _sigKopf = Uint8List.fromList(sha256
        .convert([...utf8.encode('ldk'), ..._lokal!, ..._fern!, ..._auth])
        .bytes
        .sublist(0, 28));
  }

  void _auftrag(HttpRequest anfrage, Uint8List koerper) {
    if (einmal403 && !_schonAbgelehnt) {
      _schonAbgelehnt = true;
      anfrage.response.statusCode = 403;
      return;
    }
    if (_key == null) {
      anfrage.response.statusCode = 403;
      return;
    }
    final seq = int.parse(anfrage.uri.queryParameters['seq']!);
    folgen.add(seq);

    final unterschrift = Uint8List.sublistView(koerper, 0, 32);
    final geheim = Uint8List.sublistView(koerper, 32);
    geheimtexte.add(base64Encode(geheim));

    final erwartet =
        sha256.convert([..._sigKopf!, ..._folge(seq), ...geheim]).bytes;
    if (!_gleich(erwartet, unterschrift)) {
      unterschriftFalsch = true;
      anfrage.response.statusCode = 403;
      return;
    }

    final klar = jsonDecode(utf8.decode(_krypt(false, geheim, seq)))
        as Map<String, dynamic>;
    aufrufe.add(klar);

    anfrage.response.add([
      ...List<int>.filled(32, 0),
      ..._krypt(true, Uint8List.fromList(utf8.encode(jsonEncode(_antwort(klar)))),
          seq),
    ]);
  }

  Map<String, dynamic> _antwort(Map<String, dynamic> auftrag) {
    final methode = auftrag['method'];
    if (fehlerCode != 0 && methode != 'get_device_info') {
      return {'error_code': fehlerCode};
    }
    switch (methode) {
      case 'get_device_info':
        return {
          'error_code': 0,
          'result': {
            'device_on': an,
            'model': 'P100',
            'fw_ver': '1.2.3 Build 240101 Rel.154700',
            'nickname': base64Encode(utf8.encode('Wärmeschrank')),
          },
        };
      case 'set_device_info':
        an = (auftrag['params'] as Map)['device_on'] as bool;
        return {'error_code': 0};
      case 'get_countdown_rules':
        return {
          'error_code': 0,
          'result': {'enable': regeln.isNotEmpty, 'rule_list': regeln},
        };
      case 'add_countdown_rule':
        regeln.add((auftrag['params'] as Map).cast<String, dynamic>());
        return {'error_code': 0};
      case 'remove_countdown_rules':
        regeln.clear();
        return {'error_code': 0};
      default:
        return {'error_code': -1002};
    }
  }

  // ── Krypto der Geräteseite ─────────────────────────────────────

  List<int> _folge(int seq) {
    final b = Uint8List(4);
    ByteData.sublistView(b).setInt32(0, seq, Endian.big);
    return b;
  }

  Uint8List _krypt(bool hin, Uint8List daten, int seq) {
    final iv = Uint8List(16);
    iv.setRange(0, 12, _ivKopf!);
    ByteData.sublistView(iv, 12, 16).setInt32(0, seq, Endian.big);
    final c = pc.PaddedBlockCipherImpl(
        pc.PKCS7Padding(), pc.CBCBlockCipher(pc.AESEngine()));
    c.init(
        hin,
        pc.PaddedBlockCipherParameters(
            pc.ParametersWithIV(pc.KeyParameter(_key!), iv), null));
    return c.process(daten);
  }

  static Future<Uint8List> _sammle(HttpRequest anfrage) async {
    final sammler = BytesBuilder(copy: false);
    await anfrage.forEach(sammler.add);
    return sammler.takeBytes();
  }

  static bool _gleich(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
