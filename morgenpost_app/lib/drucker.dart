import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'absturz.dart';
import 'modelle.dart';
import 'pdf_export.dart';
import 'protokoll.dart';

/// Zustellung am Morgen: als PDF-Datei ablegen und/oder ohne Rückfrage an
/// einen Netzwerkdrucker schicken.
///
/// Der Drucker wird direkt über IPP angesprochen (das Protokoll, das jeder
/// WLAN-Drucker seit etwa 2010 spricht, auch AirPrint/Mopria nutzen es):
/// eine HTTP-POST-Anfrage an http://<drucker>:631/ipp/print. Kann der
/// Drucker kein PDF, wird die Zeitung als PWG-Raster (Pflichtformat von
/// „IPP Everywhere“) geschickt. Der Android-Druckdialog wird dabei nicht
/// gebraucht – deshalb klappt das auch morgens im Hintergrund.

// ------------------------------------------------------------------ Adresse

/// Aus „192.168.1.50“, „drucker.local“, „ipp://…“ oder „http://…“ die beiden
/// Adressen machen: wohin gepostet wird (http) und die printer-uri (ipp).
({Uri http, String ipp}) druckerAdresse(String eingabe) {
  var t = eingabe.trim();
  if (t.isEmpty) throw const DruckFehler('Keine Drucker-Adresse eingetragen.');
  if (!t.contains('://')) t = 'ipp://$t';
  final u = Uri.parse(t);
  final sicher = u.scheme == 'ipps' || u.scheme == 'https';
  final port = u.hasPort
      ? u.port
      : (u.scheme == 'http'
          ? 80
          : u.scheme == 'https'
              ? 443
              : 631);
  final pfad = (u.path.isEmpty || u.path == '/') ? '/ipp/print' : u.path;
  final http = Uri(scheme: sicher ? 'https' : 'http', host: u.host, port: port, path: pfad);
  final ipp = Uri(scheme: sicher ? 'ipps' : 'ipp', host: u.host, port: port, path: pfad).toString();
  return (http: http, ipp: ipp);
}

class DruckFehler implements Exception {
  const DruckFehler(this.meldung, {this.spaeter = false});
  final String meldung;

  /// true = Drucker nicht erreichbar oder beschäftigt – später noch mal versuchen kann helfen
  final bool spaeter;
  @override
  String toString() => meldung;
}

// ------------------------------------------------------------- IPP-Kodierung

/// Wertetypen (RFC 8010)
abstract final class IppTag {
  static const operation = 0x01, job = 0x02, ende = 0x03, printer = 0x04;
  static const integer = 0x21, boolean = 0x22, enumWert = 0x23;
  static const text = 0x41, name = 0x42, keyword = 0x44, uri = 0x45, charset = 0x47, sprache = 0x48, mime = 0x49;
}

class IppAnfrage {
  IppAnfrage(this.operation, {this.id = 1});
  final int operation;
  final int id;
  final _b = BytesBuilder();
  int? _gruppe;

  void _gruppeSetzen(int g) {
    if (_gruppe != g) _b.addByte(g);
    _gruppe = g;
  }

  void _kurz(int v) => _b.add([(v >> 8) & 0xFF, v & 0xFF]);

  void wert(int gruppe, int tag, String name, List<Object> werte) {
    _gruppeSetzen(gruppe);
    for (var i = 0; i < werte.length; i++) {
      final w = werte[i];
      final n = i == 0 ? utf8.encode(name) : const <int>[];
      final daten = switch (w) {
        int z when tag == IppTag.integer || tag == IppTag.enumWert => [
            (z >> 24) & 0xFF,
            (z >> 16) & 0xFF,
            (z >> 8) & 0xFF,
            z & 0xFF
          ],
        bool j => [j ? 1 : 0],
        _ => utf8.encode(w.toString()),
      };
      _b.addByte(tag);
      _kurz(n.length);
      _b.add(n);
      _kurz(daten.length);
      _b.add(daten);
    }
  }

  /// Kopf + Pflichtangaben (Zeichensatz, Sprache, Drucker, Benutzer)
  static IppAnfrage neu(int operation, String druckerUri) => IppAnfrage(operation)
    ..wert(IppTag.operation, IppTag.charset, 'attributes-charset', ['utf-8'])
    ..wert(IppTag.operation, IppTag.sprache, 'attributes-natural-language', ['de'])
    ..wert(IppTag.operation, IppTag.uri, 'printer-uri', [druckerUri])
    ..wert(IppTag.operation, IppTag.name, 'requesting-user-name', ['Morgenpost']);

  Uint8List bytes([List<int> dokument = const []]) {
    final k = BytesBuilder()
      ..add([0x01, 0x01]) // IPP/1.1 – verstehen alle Drucker
      ..add([(operation >> 8) & 0xFF, operation & 0xFF])
      ..add([(id >> 24) & 0xFF, (id >> 16) & 0xFF, (id >> 8) & 0xFF, id & 0xFF])
      ..add(_b.toBytes())
      ..addByte(IppTag.ende)
      ..add(dokument);
    return k.toBytes();
  }
}

class IppAntwort {
  IppAntwort(this.status, this.attribute);
  final int status;
  final Map<String, List<Object>> attribute;
  bool get ok => status < 0x0100;

  List<String> texte(String name) => [for (final w in attribute[name] ?? const []) w.toString()];

  static IppAntwort lesen(Uint8List d) {
    if (d.length < 8) throw const DruckFehler('Der Drucker hat keine gültige IPP-Antwort geschickt.');
    final bd = ByteData.sublistView(d);
    final status = bd.getUint16(2);
    final attr = <String, List<Object>>{};
    var i = 8;
    String? letzter;
    while (i < d.length) {
      final tag = d[i++];
      if (tag == IppTag.ende) break;
      if (tag < 0x10) continue; // Beginn einer neuen Gruppe
      if (i + 2 > d.length) break;
      final nl = bd.getUint16(i);
      i += 2;
      final name = utf8.decode(d.sublist(i, i + nl), allowMalformed: true);
      i += nl;
      final wl = bd.getUint16(i);
      i += 2;
      if (i + wl > d.length) break;
      final roh = d.sublist(i, i + wl);
      i += wl;
      final Object wert = switch (tag) {
        IppTag.integer || IppTag.enumWert when wl == 4 => ByteData.sublistView(roh).getInt32(0),
        IppTag.boolean => roh.isNotEmpty && roh[0] != 0,
        0x32 when wl == 9 => // resolution: x, y, Einheit
          '${ByteData.sublistView(roh).getInt32(0)}x${ByteData.sublistView(roh).getInt32(4)}',
        >= 0x40 => utf8.decode(roh, allowMalformed: true),
        _ => roh,
      };
      final schluessel = nl == 0 ? letzter : name;
      if (schluessel == null) continue;
      (attr[schluessel] ??= []).add(wert);
      letzter = schluessel;
    }
    return IppAntwort(status, attr);
  }
}

/// Liegt [host] im Heimnetz (private IPv4, *.local, Name ohne Punkt)? Nur dort
/// werden selbst ausgestellte Zertifikate akzeptiert – Drucker haben keine anderen.
bool imHeimnetz(String host) {
  if (RegExp(r'^(127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|169\.254\.)\d+\.\d+(\.\d+)?$').hasMatch(host))
    return true;
  return host.endsWith('.local') || !host.contains('.');
}

/// HTTP-Client für Drucker: akzeptiert bei ipps das selbst ausgestellte
/// Zertifikat des Druckers, aber nur für Adressen im Heimnetz.
http.Client druckerClient() => IOClient(HttpClient()
  ..connectionTimeout = const Duration(seconds: 10)
  ..badCertificateCallback = (_, host, __) => imHeimnetz(host));

/// HTTP 426: Der Drucker will nur verschlüsselt (ipps) angesprochen werden.
class _TlsNoetig implements Exception {}

/// Ein Drucker unter einer Adresse. Verlangt er Verschlüsselung (HTTP 426),
/// wird auf demselben Port auf https/ipps gewechselt und das gemerkt.
class _Ziel {
  _Ziel(String adresse) : a = druckerAdresse(adresse);
  ({Uri http, String ipp}) a;

  /// Die tatsächlich benutzte Adresse (nach dem Wechsel mit ipps://)
  String get adresse => a.ipp;

  Future<IppAntwort> senden(http.Client c, Uint8List Function(String ipp) body,
      {Duration zeit = const Duration(seconds: 20)}) async {
    try {
      return await _senden(c, a.http, body(a.ipp), zeit: zeit);
    } on _TlsNoetig {
      if (a.http.scheme == 'https')
        throw const DruckFehler('Der Drucker verlangt eine Verschlüsselung, die nicht klappt (HTTP 426).');
      a = (http: a.http.replace(scheme: 'https'), ipp: Uri.parse(a.ipp).replace(scheme: 'ipps').toString());
      await Protokoll.info('Zustellung', '${a.http.host} will verschlüsselt angesprochen werden – nehme ipps');
      try {
        return await _senden(c, a.http, body(a.ipp), zeit: zeit);
      } on _TlsNoetig {
        throw const DruckFehler('Der Drucker verlangt eine Verschlüsselung, die nicht klappt (HTTP 426).');
      }
    }
  }
}

Future<IppAntwort> _senden(http.Client c, Uri url, Uint8List body,
    {Duration zeit = const Duration(seconds: 20)}) async {
  http.Response r;
  try {
    r = await c
        .post(url, headers: {'content-type': 'application/ipp', 'accept': 'application/ipp'}, body: body)
        .timeout(zeit);
  } on TimeoutException {
    throw DruckFehler('Der Drucker ${url.host} antwortet nicht. Ist er eingeschaltet und im selben WLAN?',
        spaeter: true);
  } on SocketException catch (e) {
    throw DruckFehler(
        'Drucker ${url.host} nicht erreichbar (${e.osError?.message ?? e.message}). '
        'Ist das Handy im WLAN, nicht nur in mobilen Daten?',
        spaeter: true);
  } on HandshakeException catch (e) {
    throw DruckFehler('Verschlüsselte Verbindung zum Drucker klappt nicht (${e.message}).');
  } on DruckFehler {
    rethrow;
  } catch (e) {
    final t = '$e';
    if (t.contains('Connection') || t.contains('connection') || t.contains('No route')) {
      throw DruckFehler('Drucker ${url.host} nicht erreichbar ($t).', spaeter: true);
    }
    throw DruckFehler('Drucker nicht erreichbar: $e');
  }
  if (r.statusCode == 426) throw _TlsNoetig();
  if (r.statusCode == 404)
    throw DruckFehler('Unter ${url.path} gibt es keinen Drucker. Pfad prüfen (meist /ipp/print).');
  // Manche Drucker melden „beschäftigt“ schon per HTTP 503 – wie IPP-Status 0x0507 behandeln
  if (r.statusCode == 503) return IppAntwort(0x0507, const {});
  if (r.statusCode != 200) throw DruckFehler('Der Drucker antwortet mit HTTP ${r.statusCode}.');
  return IppAntwort.lesen(r.bodyBytes);
}

// --------------------------------------------------------------- Drucker

class DruckerInfo {
  DruckerInfo(this.antwort, {this.adresse = ''});
  final IppAntwort antwort;

  /// Adresse, unter der der Drucker geantwortet hat (ggf. mit ipps://)
  final String adresse;
  String get name {
    final n = [
      ...antwort.texte('printer-make-and-model'),
      ...antwort.texte('printer-info'),
      ...antwort.texte('printer-name')
    ];
    return n.firstWhere((t) => t.trim().isNotEmpty, orElse: () => 'Drucker');
  }

  List<String> get formate => antwort.texte('document-format-supported');
  bool get kannPdf => formate.contains('application/pdf');
  bool get kannRaster => formate.contains('image/pwg-raster');
  bool get kannDuplex => antwort.texte('sides-supported').any((s) => s.startsWith('two-sided'));
  bool get bereit => antwort.attribute['printer-is-accepting-jobs']?.firstOrNull != false;

  /// 3 = bereit, 4 = druckt, 5 = angehalten
  int? get zustand => antwort.attribute['printer-state']?.firstOrNull as int?;

  int get rasterDpi {
    final dpi = [
      for (final r in antwort.texte('pwg-raster-document-resolution-supported')) int.tryParse(r.split('x').first) ?? 0,
    ].where((d) => d > 0).toList()
      ..sort();
    if (dpi.isEmpty) return 300;
    return dpi.firstWhere((d) => d >= 300, orElse: () => dpi.last);
  }

  String get beschreibung => '$name · '
      '${kannPdf ? 'PDF' : kannRaster ? 'PWG-Raster' : 'kein bekanntes Format'}'
      '${kannDuplex ? ' · beidseitig möglich' : ''}'
      '${zustand == 5 ? ' · ANGEHALTEN' : ''}';
}

Future<DruckerInfo> druckerPruefen(String adresse, {http.Client? client}) async {
  final ziel = _Ziel(adresse);
  final c = client ?? druckerClient();
  try {
    return await _pruefen(ziel, c);
  } finally {
    if (client == null) c.close();
  }
}

Future<DruckerInfo> _pruefen(_Ziel ziel, http.Client c) async {
  Uint8List anfrage(String ipp) => (IppAnfrage.neu(0x000B, ipp) // Get-Printer-Attributes
        ..wert(IppTag.operation, IppTag.keyword, 'requested-attributes', [
          'printer-make-and-model',
          'printer-info',
          'printer-name',
          'printer-state',
          'printer-is-accepting-jobs',
          'document-format-supported',
          'sides-supported',
          'pwg-raster-document-resolution-supported',
          'pwg-raster-document-type-supported',
        ]))
      .bytes();
  final r = await ziel.senden(c, anfrage);
  if (_beschaeftigt(r.status) && r.attribute.isEmpty) {
    throw const DruckFehler('Der Drucker ist gerade beschäftigt.', spaeter: true);
  }
  if (!r.ok) throw DruckFehler('Der Drucker lehnt die Abfrage ab (IPP-Status 0x${r.status.toRadixString(16)}).');
  return DruckerInfo(r, adresse: ziel.adresse);
}

/// Schickt das PDF an den Drucker. Gibt eine kurze Meldung zurück.
/// Wartezeiten, wenn der Drucker „beschäftigt“ meldet (druckt gerade etwas
/// anderes, wärmt auf): insgesamt gut drei Minuten.
const druckerWarten = [
  Duration(seconds: 10),
  Duration(seconds: 20),
  Duration(seconds: 30),
  Duration(seconds: 60),
  Duration(seconds: 90)
];

/// IPP-Status „server-error-busy“ und „service-unavailable“: später noch mal versuchen
bool _beschaeftigt(int status) => status == 0x0507 || status == 0x0502;

Future<String> drucken(
  Uint8List pdf,
  Einstellungen e, {
  String jobName = 'Morgenpost',
  http.Client? client,
  List<Duration> warten = druckerWarten,
  Future<GefundenerDrucker?> Function(String name, http.Client c)? wiederfinden,
  Duration verfolgen = const Duration(seconds: 5),
}) =>
    mitSchritt(
        'Senden an den Netzwerkdrucker',
        () => _drucken(pdf, e,
            jobName: jobName, client: client, warten: warten, verfolgen: verfolgen, wiederfinden: wiederfinden));

/// Gründe aus job-state-reasons verständlich machen
const _auftragsGruende = {
  'document-format-error': 'Datei nicht lesbar',
  'document-unprintable-error': 'Dokument nicht druckbar',
  'unsupported-document-format': 'Format nicht unterstützt',
  'job-canceled-by-user': 'am Drucker oder per App abgebrochen',
  'job-canceled-at-device': 'am Drucker abgebrochen',
  'aborted-by-system': 'vom Drucker abgebrochen',
  'media-empty': 'Papier leer',
  'media-empty-error': 'Papier leer',
  'media-jam': 'Papierstau',
  'media-jam-error': 'Papierstau',
  'toner-empty': 'Toner leer',
  'marker-supply-empty': 'Tinte/Toner leer',
  'door-open': 'Klappe offen',
  'printer-stopped': 'Drucker angehalten',
  'document-access-error': 'Dokument nicht abrufbar',
  'compression-error': 'Daten beschädigt',
  'resources-are-not-ready': 'Drucker noch nicht bereit',
  'job-incoming': 'Daten kommen an',
  'job-printing': 'druckt',
  'job-queued': 'in der Warteschlange',
};

/// Fragt den Auftrag ab (Get-Job-Attributes), bis er fertig oder abgebrochen
/// ist, höchstens etwa eine Minute. Liefert job-state (3–9) und die Gründe;
/// (null, []) wenn der Drucker das nicht beantwortet.
Future<(int?, List<String>)> _auftragVerfolgen(_Ziel ziel, http.Client c, int job, {required Duration pause}) async {
  int? zustand;
  var gruende = <String>[];
  for (var i = 0; i < 12; i++) {
    if (i > 0) await Future<void>.delayed(pause);
    IppAntwort r;
    try {
      r = await ziel.senden(
          c,
          (ipp) => (IppAnfrage.neu(0x0009, ipp) // Get-Job-Attributes
                ..wert(IppTag.operation, IppTag.integer, 'job-id', [job])
                ..wert(IppTag.operation, IppTag.keyword, 'requested-attributes',
                    ['job-state', 'job-state-reasons', 'job-state-message']))
              .bytes());
    } on DruckFehler {
      return (zustand, gruende);
    }
    final z = r.attribute['job-state']?.firstOrNull;
    if (!r.ok || z is! int) return (zustand, gruende);
    zustand = z;
    gruende = [
      for (final g in r.texte('job-state-reasons'))
        if (g != 'none' && g != 'job-completed-successfully') _auftragsGruende[g] ?? g,
      for (final m in r.texte('job-state-message'))
        if (m.trim().isNotEmpty) m.trim(),
    ];
    if (z >= 6) return (zustand, gruende); // angehalten, abgebrochen, fertig
  }
  return (zustand, gruende);
}

Future<String> _drucken(
  Uint8List pdf,
  Einstellungen e, {
  required String jobName,
  http.Client? client,
  required List<Duration> warten,
  required Duration verfolgen,
  Future<GefundenerDrucker?> Function(String name, http.Client c)? wiederfinden,
}) async {
  final c = client ?? druckerClient();
  try {
    var ziel = _Ziel(e.drucker);
    DruckerInfo info;
    try {
      info = await _pruefen(ziel, c);
    } on DruckFehler catch (f) {
      // Neue IP-Adresse (Router hat umverteilt)? Den gemerkten Drucker im WLAN suchen.
      if (!f.spaeter || e.druckerName.isEmpty || f.meldung.contains('beschäftigt')) rethrow;
      final neu = await (wiederfinden ?? (n, c) => druckerWiederfinden(n, client: c))(e.druckerName, c);
      if (neu == null) rethrow;
      await Protokoll.info('Zustellung', '${e.druckerName} hat jetzt die Adresse ${neu.adresse} (vorher ${e.drucker})');
      e.drucker = neu.adresse;
      ziel = _Ziel(neu.adresse);
      info = neu.info!;
    }
    if (e.druckerName != info.name) e.druckerName = info.name; // für ein späteres Wiederfinden
    if (info.zustand == 5 || !info.bereit)
      throw DruckFehler('${info.name} ist angehalten oder nimmt gerade keine Aufträge an.');
    final String format;
    final Uint8List daten;
    if (info.kannPdf || (!info.kannRaster && info.formate.isEmpty)) {
      format = 'application/pdf';
      daten = pdf;
    } else if (info.kannRaster) {
      format = 'image/pwg-raster';
      daten = await pdfAlsPwgRaster(pdf, dpi: info.rasterDpi, duplex: e.duplex && info.kannDuplex);
    } else {
      throw DruckFehler('${info.name} versteht weder PDF noch PWG-Raster (kann: ${info.formate.join(', ')}).');
    }
    Uint8List body(String ipp) {
      final anfrage = IppAnfrage.neu(0x0002, ipp) // Print-Job
        ..wert(IppTag.operation, IppTag.name, 'job-name', [jobName])
        ..wert(IppTag.operation, IppTag.mime, 'document-format', [format]);
      if (info.kannDuplex) {
        anfrage.wert(IppTag.job, IppTag.keyword, 'sides', [e.duplex ? 'two-sided-long-edge' : 'one-sided']);
      }
      anfrage.wert(IppTag.job, IppTag.keyword, 'media', ['iso_a4_210x297mm']);
      return anfrage.bytes(daten);
    }

    var r = await ziel.senden(c, body, zeit: const Duration(minutes: 2));
    for (var versuch = 0; _beschaeftigt(r.status) && versuch < warten.length; versuch++) {
      await Protokoll.info(
          'Zustellung', '${info.name} ist beschäftigt, neuer Versuch in ${warten[versuch].inSeconds} s');
      await Future<void>.delayed(warten[versuch]);
      r = await ziel.senden(c, body, zeit: const Duration(minutes: 2));
    }
    if (_beschaeftigt(r.status)) {
      throw DruckFehler(
          '${info.name} war die ganze Zeit beschäftigt (druckt er gerade etwas anderes?). '
          'Später über 🖨 → „An Netzwerkdrucker“ noch mal schicken.',
          spaeter: true);
    }
    if (!r.ok) {
      throw DruckFehler('${info.name} hat den Auftrag abgelehnt (IPP-Status 0x${r.status.toRadixString(16)}'
          '${r.texte('status-message').isEmpty ? '' : ': ${r.texte('status-message').first}'}).');
    }
    final job = r.attribute['job-id']?.firstOrNull;
    final als = format == 'application/pdf' ? 'PDF' : 'Raster';
    final geschickt = 'An ${info.name} geschickt${job == null ? '' : ' (Auftrag $job)'}, als $als';
    if (job is! int) return '$geschickt.';
    // Angenommen heißt noch nicht gedruckt: nachsehen, was aus dem Auftrag wird
    final (zustand, gruende) = await _auftragVerfolgen(ziel, c, job, pause: verfolgen);
    final warum = gruende.isEmpty ? '' : ' (${gruende.join(', ')})';
    switch (zustand) {
      case 9:
        return '$geschickt – fertig gedruckt.';
      case 7 || 8:
        throw DruckFehler(
            '${info.name} hat Auftrag $job ${zustand == 7 ? 'abgebrochen' : 'nicht drucken können'}$warum. '
            'Gesendet wurde $als${als == 'PDF' ? ' – kann er kein PDF, „Drucker prüfen“ antippen' : ''}.');
      case 6:
        throw DruckFehler('${info.name} hat Auftrag $job angehalten$warum.', spaeter: true);
      case null:
        return '$geschickt.';
      default:
        return '$geschickt – druckt noch$warum.';
    }
  } finally {
    if (client == null) c.close();
  }
}

// ------------------------------------------------------------ PWG-Raster

/// Höchste Auflösung, mit der die Seiten wirklich gerendert werden. Mehr
/// verlangt der Drucker (oft nur 600 dpi), wird beim Packen hochgerechnet:
/// eine A4-Seite bei 600 dpi wären im Android-Teil 139 MB (RGBA) – zu viel
/// für die 256 MB, die Android der App gibt (Absturz OutOfMemoryError).
const rasterGrenzen = [300, 200, 150];

/// Gerenderte Auflösung und Faktor für [ziel] dpi: ziel = dpi × faktor
({int dpi, int faktor}) rasterPlan(int ziel, {int grenze = 300}) {
  var k = (ziel / grenze).ceil();
  if (k < 1) k = 1;
  while (ziel % k != 0) {
    k++;
  }
  return (dpi: ziel ~/ k, faktor: k);
}

/// PDF in PWG-Raster umwandeln (8-Bit-Graustufen), für Drucker ohne PDF.
/// Jede Seite wird sofort gepackt und verworfen.
Future<Uint8List> pdfAlsPwgRaster(Uint8List pdf, {int dpi = 300, bool duplex = false}) async {
  // Ist das Umwandeln schon einmal abgestürzt, setzt absturz.dart die Grenze herab
  var grenze = rasterGrenzen.first;
  try {
    grenze = (await SharedPreferences.getInstance()).getInt('raster_grenze') ?? grenze;
  } catch (_) {}
  final plan = rasterPlan(dpi, grenze: grenze);
  return mitSchritt('Umwandeln für den Drucker (Raster, ${plan.dpi} dpi${plan.faktor > 1 ? ' → $dpi dpi' : ''})',
      () async {
    final b = BytesBuilder(copy: false)..add(ascii.encode('RaS2'));
    final teile = <Uint8List>[];
    var anzahl = 0;
    await for (final r in Printing.raster(pdf, dpi: plan.dpi.toDouble())) {
      final px = r.pixels;
      final grau = Uint8List(r.width * r.height);
      for (var i = 0, j = 0; i < grau.length; i++, j += 4) {
        // RGBA → Helligkeit, auf weißem Grund
        final a = px[j + 3];
        final l = (px[j] * 77 + px[j + 1] * 150 + px[j + 2] * 29) >> 8;
        grau[i] = 255 - (((255 - l) * a) ~/ 255);
      }
      teile.add(_pwgSeite(r.width, r.height, grau, dpi: dpi, duplex: duplex, faktor: plan.faktor));
      anzahl++;
    }
    // TotalPageCount steht im Kopf jeder Seite, erst jetzt bekannt
    for (final t in teile) {
      ByteData.sublistView(t).setUint32(452, anzahl);
      b.add(t);
    }
    return b.toBytes();
  });
}

Uint8List pwgRaster(List<({int breite, int hoehe, Uint8List grau})> seiten,
    {int dpi = 300, bool duplex = false, int faktor = 1}) {
  final b = BytesBuilder()..add(ascii.encode('RaS2'));
  for (final s in seiten) {
    final t = _pwgSeite(s.breite, s.hoehe, s.grau, dpi: dpi, duplex: duplex, faktor: faktor);
    ByteData.sublistView(t).setUint32(452, seiten.length);
    b.add(t);
  }
  return b.toBytes();
}

/// Eine Seite: 1796 Byte Kopf + gepackte Zeilen
/// [faktor]: jedes Pixel wird faktor × faktor groß (Rendern mit dpi/faktor)
Uint8List _pwgSeite(int breite, int hoehe, Uint8List grau, {required int dpi, required bool duplex, int faktor = 1}) {
  final b = BytesBuilder(copy: false);
  final s = (breite: breite, hoehe: hoehe, grau: grau);
  {
    final k = ByteData(1796);
    void text(int ab, String t) {
      final z = ascii.encode(t);
      for (var i = 0; i < z.length && i < 63; i++) {
        k.setUint8(ab + i, z[i]);
      }
    }

    void zahl(int ab, int v) => k.setUint32(ab, v);
    text(0, 'PwgRaster');
    zahl(272, duplex ? 1 : 0); // Duplex
    zahl(276, dpi);
    zahl(280, dpi);
    zahl(340, 1); // NumCopies
    zahl(352, 595); // PageSize in Punkt (A4)
    zahl(356, 842);
    zahl(372, s.breite * faktor);
    zahl(376, s.hoehe * faktor);
    zahl(384, 8); // BitsPerColor
    zahl(388, 8); // BitsPerPixel
    zahl(392, s.breite * faktor); // BytesPerLine
    zahl(400, 18); // ColorSpace sgray
    zahl(420, 1); // NumColors
    zahl(452, 1); // TotalPageCount (wird vom Aufrufer gesetzt)
    zahl(456, 1); // CrossFeedTransform
    zahl(460, 1); // FeedTransform
    zahl(480, 0xFFFFFF); // AlternatePrimary
    text(1732, 'iso_a4_210x297mm');
    b.add(k.buffer.asUint8List());
    b.add(_packen(s.grau, s.breite, s.hoehe, k: faktor));
  }
  return b.toBytes();
}

/// PWG-Kompression: Zeilenwiederholung + Lauflängen je Pixel.
Uint8List _packen(Uint8List px, int w, int h, {int k = 1}) {
  final out = BytesBuilder(copy: false);
  bool gleich(int a, int b) {
    for (var x = 0; x < w; x++) {
      if (px[a * w + x] != px[b * w + x]) return false;
    }
    return true;
  }

  final breit = Uint8List(w * k);
  var y = 0;
  while (y < h) {
    var n = 1;
    while (y + n < h && n * k < 256 && gleich(y, y + n)) {
      n++;
    }
    // Zeile auf Zielbreite strecken (jedes Pixel k-mal)
    final o = y * w;
    for (var x = 0; x < w; x++) {
      breit.fillRange(x * k, x * k + k, px[o + x]);
    }
    final daten = _zeilePacken(breit);
    // n Quellzeilen × k Wiederholungen, je Block höchstens 256
    var rest = n * k;
    while (rest > 0) {
      final m = rest > 256 ? 256 : rest;
      out
        ..addByte(m - 1)
        ..add(daten);
      rest -= m;
    }
    y += n;
  }
  return out.toBytes();
}

/// Eine Zeile Lauflängen-kodieren (ohne Wiederholungsbyte)
Uint8List _zeilePacken(Uint8List z) {
  final w = z.length;
  final zeile = <int>[];
  var x = 0;
  while (x < w) {
    var lauf = 1;
    while (x + lauf < w && lauf < 128 && z[x + lauf] == z[x]) {
      lauf++;
    }
    if (lauf >= 2) {
      zeile
        ..add(lauf - 1)
        ..add(z[x]);
      x += lauf;
      continue;
    }
    // Einzelne, verschiedene Pixel am Stück
    var n = 1;
    while (x + n < w && n < 128 && (x + n + 1 >= w || z[x + n] != z[x + n + 1])) {
      n++;
    }
    if (n == 1) {
      zeile
        ..add(0)
        ..add(z[x]);
    } else {
      zeile.add(257 - n);
      for (var i = 0; i < n; i++) {
        zeile.add(z[x + i]);
      }
    }
    x += n;
  }
  return Uint8List.fromList(zeile);
}

// --------------------------------------------------------------- Datei

/// Ordner für die tägliche PDF-Datei: Download/Morgenpost (für Dateimanager
/// und andere Apps sichtbar), sonst der App-Ordner.
Future<Directory> zeitungsOrdner() async {
  if (Platform.isAndroid) {
    final d = Directory('/storage/emulated/0/Download/Morgenpost');
    try {
      await d.create(recursive: true);
      final probe = File('${d.path}/.probe');
      await probe.writeAsString('x');
      await probe.delete();
      return d;
    } catch (_) {}
  }
  final basis =
      (Platform.isAndroid ? await getExternalStorageDirectory() : null) ?? await getApplicationDocumentsDirectory();
  final d = Directory('${basis.path}/Morgenpost');
  await d.create(recursive: true);
  return d;
}

String dateiName(Ausgabe a) => 'Morgenpost-${a.datum}.pdf';

Future<File> alsDateiSpeichern(Ausgabe a, Uint8List pdf, {Directory? ordner, int behalten = 30}) async {
  final d = ordner ?? await zeitungsOrdner();
  final f = File('${d.path}/${dateiName(a)}');
  await f.writeAsBytes(pdf, flush: true);
  // Nur die letzten [behalten] Ausgaben aufheben
  try {
    final alte = d
        .listSync()
        .whereType<File>()
        .where((x) => RegExp(r'Morgenpost-\d{4}-\d\d-\d\d\.pdf$').hasMatch(x.path))
        .toList()
      ..sort((x, y) => y.path.compareTo(x.path));
    for (final x in alte.skip(behalten)) {
      await x.delete();
    }
  } catch (_) {}
  return f;
}

// ------------------------------------------------------------- Zustellung

/// Plant einen neuen Versuch im Hintergrund (setzt `hintergrund.dart`; in
/// Tests null). [nurWlan]: erst starten, wenn das Handy im WLAN ist.
Future<void> Function(Duration nach, {bool nurWlan})? nachholenPlanen;

/// Wie oft ein fehlgeschlagener automatischer Druck nachgeholt wird (alle 20 min)
const druckNachholen = 4;

/// Nach dem Erstellen der Morgenausgabe: Datei ablegen und ggf. drucken.
/// Gedruckt wird höchstens einmal pro Tag automatisch (nicht nach dem Neusetzen).
/// Fehler landen im Protokoll, die Ausgabe selbst ist davon nie betroffen.
/// Ist der Drucker nicht erreichbar, wird es später noch einmal versucht,
/// sobald das Handy im WLAN ist. [speichern] sichert eine geänderte Adresse.
Future<String?> zustellen(
  Ausgabe a,
  Einstellungen e, {
  bool mitDruck = true,
  bool mitDatei = true,
  Uint8List? pdf,
  Directory? ordner,
  http.Client? client,
  Future<void> Function()? speichern,
}) async {
  if (e.zustellung == 'app' || a.vorschau) return null;
  final meldungen = <String>[];
  Uint8List? daten = pdf;
  try {
    daten ??= await ausgabeAlsPdf(a, e);
    if (mitDatei) {
      final f = await alsDateiSpeichern(a, daten, ordner: ordner);
      meldungen.add('Gespeichert: ${f.path}');
      await Protokoll.info('Zustellung', 'PDF gespeichert: ${f.path}');
    }
  } catch (err) {
    meldungen.add('Datei nicht gespeichert: $err');
    await Protokoll.fehler('Zustellung', 'PDF-Datei: $err');
  }
  if (e.zustellung == 'drucker' && mitDruck && daten != null) {
    final p = await SharedPreferences.getInstance();
    if (p.getString('gedruckt_datum') == a.datum) return meldungen.join('\n');
    final vorher = (e.drucker, e.druckerName);
    try {
      final m = await drucken(daten, e, jobName: 'Morgenpost ${a.datum}', client: client);
      await p.setString('gedruckt_datum', a.datum);
      await p.remove('nachdruck');
      meldungen.add(m);
      await Protokoll.info('Zustellung', m);
    } on DruckFehler catch (f) {
      meldungen.add('Nicht gedruckt: ${f.meldung}');
      await Protokoll.fehler('Zustellung', 'Drucker: ${f.meldung}');
      final plan = nachholenPlanen;
      if (f.spaeter && plan != null) {
        // Zähler pro Ausgabe: 'datum:anzahl'
        final t = (p.getString('nachdruck') ?? '').split(':');
        final n = t.length == 2 && t[0] == a.datum ? int.tryParse(t[1]) ?? 0 : 0;
        if (n < druckNachholen) {
          await p.setString('nachdruck', '${a.datum}:${n + 1}');
          try {
            await plan(const Duration(minutes: 20), nurWlan: true);
            meldungen.add('Neuer Versuch in etwa 20 Minuten, sobald das Handy im WLAN ist.');
            await Protokoll.info(
                'Zustellung', 'Druck wird nachgeholt (Versuch ${n + 2}), sobald das Handy im WLAN ist');
          } catch (err) {
            await Protokoll.fehler('Zustellung', 'Nachholen nicht planbar: $err');
          }
        }
      }
    } catch (err) {
      meldungen.add('Nicht gedruckt: $err');
      await Protokoll.fehler('Zustellung', 'Drucker: $err');
    }
    if ((e.drucker, e.druckerName) != vorher && speichern != null) {
      try {
        await speichern();
      } catch (_) {}
    }
  }
  return meldungen.join('\n');
}

// ------------------------------------------------------------- Drucker suchen

class GefundenerDrucker {
  GefundenerDrucker(this.adresse, this.info);
  final String adresse;
  final DruckerInfo? info;
  String get name => info?.name ?? 'Gerät mit Druckdienst';
}

typedef Verbinder = Future<bool> Function(String host, int port, Duration zeit);

Future<bool> _portOffen(String host, int port, Duration zeit) async {
  try {
    final s = await Socket.connect(host, port, timeout: zeit);
    s.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

/// Eigene IPv4-Adressen im Heimnetz (WLAN), z. B. 192.168.178.23
Future<List<String>> eigeneAdressen() async {
  final privat = RegExp(r'^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)');
  try {
    final liste = await NetworkInterface.list(type: InternetAddressType.IPv4);
    // WLAN zuerst (Android: wlan0), Mobilfunk (rmnet…) fällt mangels privater Adresse meist raus
    liste.sort((a, b) => (b.name.startsWith('wlan') ? 1 : 0) - (a.name.startsWith('wlan') ? 1 : 0));
    // Mobilfunk-Schnittstellen haben oft auch 10.x-Adressen (Netz des Anbieters) – nicht absuchen
    final mobil = RegExp(r'^(rmnet|ccmni|pdp|v4-|clat|tun|dummy|ppp|seth|radio)');
    return [
      for (final n in liste)
        if (!mobil.hasMatch(n.name))
          for (final a in n.addresses)
            if (privat.hasMatch(a.address)) a.address,
    ];
  } catch (_) {
    return [];
  }
}

/// Sucht im eigenen Netz (/24) nach Geräten, die IPP auf Port 631 anbieten,
/// und fragt jedes nach Name und Fähigkeiten. Liefert Treffer, sobald sie da sind.
Stream<GefundenerDrucker> druckerSuchen({
  List<String>? eigene,
  Verbinder verbinden = _portOffen,
  http.Client? client,
  Duration zeit = const Duration(milliseconds: 800),
}) async* {
  final adressen = eigene ?? await eigeneAdressen();
  if (adressen.isEmpty) {
    throw const DruckFehler('Kein WLAN gefunden. Ist das Handy mit dem WLAN verbunden, in dem der Drucker steht?');
  }
  final c = client ?? http.Client();
  final gesehen = <String>{};
  try {
    for (final ich in adressen) {
      final netz = ich.substring(0, ich.lastIndexOf('.'));
      if (!gesehen.add(netz)) continue;
      final ziele = [for (var i = 1; i < 255; i++) '$netz.$i']..remove(ich);
      // in Gruppen parallel anklopfen, damit das Handy nicht überlastet wird
      for (var ab = 0; ab < ziele.length; ab += 64) {
        final gruppe = ziele.skip(ab).take(64).toList();
        final offen = await Future.wait(gruppe.map((h) => verbinden(h, 631, zeit)));
        for (var k = 0; k < gruppe.length; k++) {
          if (!offen[k]) continue;
          final host = gruppe[k];
          DruckerInfo? info;
          var adresse = host;
          for (final versuch in [host, 'ipp://$host/ipp']) {
            try {
              info = await druckerPruefen(versuch, client: c);
              // nach HTTP 426 steht hier ipps://…, sonst reicht die kurze Form
              adresse = info.adresse.startsWith('ipps:') ? info.adresse : versuch;
              break;
            } catch (_) {}
          }
          yield GefundenerDrucker(adresse, info);
        }
      }
    }
  } finally {
    if (client == null) c.close();
  }
}

/// Sucht den Drucker mit dem gemerkten Namen im WLAN (nach einem IP-Wechsel).
Future<GefundenerDrucker?> druckerWiederfinden(
  String name, {
  List<String>? eigene,
  Verbinder verbinden = _portOffen,
  http.Client? client,
}) async {
  try {
    await for (final d in druckerSuchen(eigene: eigene, verbinden: verbinden, client: client)) {
      if (d.info != null && d.info!.name == name) return d;
    }
  } catch (_) {}
  return null;
}
