@Tags(['echt'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morgenpost/drucker.dart';
import 'package:morgenpost/modelle.dart';
import 'package:morgenpost/pdf_export.dart' show ausgabeAlsPdf;
import 'package:shared_preferences/shared_preferences.dart';

import 'vorschau_pdf_test.dart' show vorschau;

/// Gegen einen echten IPP-Drucker (z. B. CUPS ippeveprinter):
///   MORGENPOST_DRUCKER=127.0.0.1:8631  [MORGENPOST_SPOOL=<spool-ordner>]  flutter test test/drucker_echt_test.dart
/// Ohne die Variable werden die Tests übersprungen.
void main() {
  final adresse = Platform.environment['MORGENPOST_DRUCKER'];
  final spool = Platform.environment['MORGENPOST_SPOOL'];
  final ohne = adresse == null ? 'MORGENPOST_DRUCKER nicht gesetzt' : null;
  setUpAll(() {
    // Flutter-Testbindung (für die Schriften) sperrt sonst echtes HTTP mit Status 400
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
  });

  test('echter Drucker: prüfen', () async {
    final info = await druckerPruefen(adresse!);
    // ignore: avoid_print
    print('Gefunden: ${info.beschreibung}');
    expect(info.name, isNotEmpty);
    expect(info.kannPdf || info.kannRaster, isTrue);
    expect(info.zustand, isNot(5));
  }, skip: ohne);

  test('echter Drucker: Morgenpost als PDF drucken', () async {
    final vorher = spool == null ? 0 : Directory(spool).listSync().length;
    final pdf = await ausgabeAlsPdf(await vorschau(), Einstellungen(leser: 'Klaas'));
    final m = await drucken(pdf, Einstellungen(drucker: adresse!, duplex: true), jobName: 'Morgenpost Test');
    // ignore: avoid_print
    print(m);
    expect(m, contains('Auftrag'));
    if (spool != null) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final neu = Directory(spool).listSync().whereType<File>().toList()..sort((a, b) => a.statSync().modified.compareTo(b.statSync().modified));
      expect(neu.length, greaterThan(vorher));
      expect(neu.last.readAsBytesSync(), pdf, reason: 'Der Drucker hat genau unser PDF bekommen');
    }
  }, skip: ohne);

  test('echter Drucker: automatische Zustellung druckt einmal', () async {
    SharedPreferences.setMockInitialValues({});
    final ordner = await Directory.systemTemp.createTemp('zustellung');
    final a = await vorschau();
    final e = Einstellungen(zustellung: 'drucker', drucker: adresse!);
    final m1 = await zustellen(a, e, ordner: ordner);
    final m2 = await zustellen(a, e, ordner: ordner);
    // ignore: avoid_print
    print('$m1\n--\n$m2');
    expect(m1, contains('An '));
    expect(m2, isNot(contains('An ')));
    expect(File('${ordner.path}/${dateiName(a)}').existsSync(), isTrue);
    await ordner.delete(recursive: true);
  }, skip: ohne, timeout: const Timeout(Duration(minutes: 5)));

  test('echter Drucker: PWG-Raster wird angenommen', () async {
    const w = 2480, h = 3508; // A4 bei 300 dpi
    final px = Uint8List(w * h)..fillRange(0, w * h, 255);
    for (var y = 300; y < 340; y++) {
      px.fillRange(y * w + 300, y * w + 2180, 0); // schwarzer Balken
    }
    final daten = pwgRaster([(breite: w, hoehe: h, grau: px)]);
    final a = druckerAdresse(adresse!);
    final anfrage = IppAnfrage.neu(0x0002, a.ipp)
      ..wert(IppTag.operation, IppTag.name, 'job-name', ['Raster-Test'])
      ..wert(IppTag.operation, IppTag.mime, 'document-format', ['image/pwg-raster']);
    late IppAntwort antwort;
    for (var versuch = 0; versuch < 30; versuch++) {
      final r = await HttpClient().postUrl(a.http).then((q) {
        q.headers.contentType = ContentType('application', 'ipp');
        q.add(anfrage.bytes(daten));
        return q.close();
      });
      final body = await r.fold<List<int>>([], (l, b) => l..addAll(b));
      antwort = IppAntwort.lesen(Uint8List.fromList(body));
      if (antwort.status != 0x0507) break; // beschäftigt: kurz warten
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    expect(antwort.ok, isTrue, reason: 'IPP-Status 0x${antwort.status.toRadixString(16)}');
    if (spool != null) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final datei = Directory(spool).listSync().whereType<File>().where((f) => f.path.endsWith('.pwg')).toList();
      expect(datei, isNotEmpty);
    }
  }, skip: ohne, timeout: const Timeout(Duration(minutes: 2)));

  test('echter Drucker: Suche im Netz findet ihn (Port 631)', () async {
    // 127.0.0.x ist ganz lokal – ein Drucker auf Port 631 antwortet dort unter jeder Adresse
    final treffer = await druckerSuchen(eigene: ['127.0.0.200']).take(3).toList();
    // ignore: avoid_print
    print(treffer.map((t) => '${t.adresse}: ${t.info?.beschreibung}').join('\n'));
    expect(treffer, isNotEmpty);
    expect(treffer.first.info, isNotNull);
  }, skip: Platform.environment['MORGENPOST_SUCHE'] == null ? 'MORGENPOST_SUCHE nicht gesetzt' : null);
}
