import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morgenpost/drucker.dart';
import 'package:morgenpost/modelle.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Antwort eines Druckers bauen (gleiches Format wie eine Anfrage)
Uint8List antwort(int status, void Function(IppAnfrage a) attribute) {
  final a = IppAnfrage(status);
  attribute(a);
  return a.bytes();
}

/// PWG-Kompression zurückrechnen
List<Uint8List> entpacken(Uint8List d, int w, int h, int ab) {
  final zeilen = <Uint8List>[];
  var i = ab;
  while (zeilen.length < h) {
    final wdh = d[i++] + 1;
    final z = Uint8List(w);
    var x = 0;
    while (x < w) {
      final c = d[i++];
      if (c < 128) {
        z.fillRange(x, x + c + 1, d[i++]);
        x += c + 1;
      } else {
        final n = 257 - c;
        z.setRange(x, x + n, d.sublist(i, i + n));
        i += n;
        x += n;
      }
    }
    for (var k = 0; k < wdh; k++) {
      zeilen.add(z);
    }
  }
  return zeilen;
}

void main() {
  test('Drucker-Adresse', () {
    var a = druckerAdresse('192.168.178.40');
    expect(a.http.toString(), 'http://192.168.178.40:631/ipp/print');
    expect(a.ipp, 'ipp://192.168.178.40:631/ipp/print');
    a = druckerAdresse('ipp://drucker.local/ipp/printer');
    expect(a.http.toString(), 'http://drucker.local:631/ipp/printer');
    expect(() => druckerAdresse('  '), throwsA(isA<DruckFehler>()));
  });

  test('IPP: prüfen und PDF drucken', () async {
    SharedPreferences.setMockInitialValues({});
    final ops = <int>[];
    Uint8List? gedruckt;
    final c = MockClient((r) async {
      expect(r.headers['content-type'], 'application/ipp');
      expect(r.url.toString(), 'http://10.0.0.5:631/ipp/print');
      final b = r.bodyBytes;
      final op = (b[2] << 8) | b[3];
      ops.add(op);
      final body = String.fromCharCodes(b);
      expect(body, contains('ipp://10.0.0.5:631/ipp/print'));
      if (op == 0x000B) {
        return http.Response.bytes(
            antwort(0, (a) => a
              ..wert(IppTag.operation, IppTag.charset, 'attributes-charset', ['utf-8'])
              ..wert(IppTag.printer, IppTag.text, 'printer-make-and-model', ['Brother HL-L2350DW'])
              ..wert(IppTag.printer, IppTag.enumWert, 'printer-state', [3])
              ..wert(IppTag.printer, IppTag.boolean, 'printer-is-accepting-jobs', [true])
              ..wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/octet-stream', 'application/pdf'])
              ..wert(IppTag.printer, IppTag.keyword, 'sides-supported', ['one-sided', 'two-sided-long-edge'])),
            200);
      }
      if (op == 0x0009) {
        expect(body, contains('job-id'));
        return http.Response.bytes(
            antwort(0, (a) => a
              ..wert(IppTag.job, IppTag.enumWert, 'job-state', [9])
              ..wert(IppTag.job, IppTag.keyword, 'job-state-reasons', ['job-completed-successfully'])),
            200);
      }
      expect(op, 0x0002);
      expect(body, contains('application/pdf'));
      expect(body, contains('two-sided-long-edge'));
      gedruckt = b;
      return http.Response.bytes(antwort(0, (a) => a.wert(IppTag.job, IppTag.integer, 'job-id', [42])), 200);
    });
    final e = Einstellungen(drucker: '10.0.0.5', zustellung: 'drucker');
    final info = await druckerPruefen(e.drucker, client: c);
    expect(info.name, 'Brother HL-L2350DW');
    expect(info.kannPdf, isTrue);
    expect(info.kannDuplex, isTrue);
    final pdf = Uint8List.fromList('%PDF-1.4 test'.codeUnits);
    final m = await drucken(pdf, e, client: c);
    expect(m, contains('Auftrag 42'));
    expect(m, contains('fertig gedruckt'));
    expect(ops, [0x000B, 0x000B, 0x0002, 0x0009]);
    // Das PDF steht am Ende der Anfrage
    expect(String.fromCharCodes(gedruckt!.sublist(gedruckt!.length - pdf.length)), '%PDF-1.4 test');
  });

  test('IPP: Drucker nicht erreichbar gibt verständlichen Fehler', () async {
    final c = MockClient((_) async => throw const SocketException('No route to host'));
    expect(
      () => druckerPruefen('10.0.0.9', client: c),
      throwsA(isA<DruckFehler>().having((f) => f.meldung, 'meldung', contains('WLAN'))),
    );
  });

  test('PWG-Raster: Kopf und Kompression', () {
    const w = 300, h = 7;
    final px = Uint8List(w * h)..fillRange(0, w * h, 255);
    for (var x = 0; x < w; x += 3) {
      px[2 * w + x] = 0; // Zeile 2: Muster
    }
    px[5 * w + 17] = 128; // einzelner grauer Punkt
    final d = pwgRaster([(breite: w, hoehe: h, grau: px)], dpi: 300);
    expect(String.fromCharCodes(d.sublist(0, 4)), 'RaS2');
    final k = ByteData.sublistView(d, 4, 4 + 1796);
    expect(String.fromCharCodes(d.sublist(4, 13)), 'PwgRaster');
    expect(k.getUint32(372), w);
    expect(k.getUint32(376), h);
    expect(k.getUint32(400), 18);
    expect(k.getUint32(276), 300);
    final zeilen = entpacken(d, w, h, 4 + 1796);
    for (var y = 0; y < h; y++) {
      expect(zeilen[y], px.sublist(y * w, (y + 1) * w), reason: 'Zeile $y');
    }
    expect(d.length - 4 - 1796, lessThan(w * h ~/ 4)); // deutlich kleiner als roh
  });

  test('Zustellung als Datei, alte Dateien werden aufgeräumt', () async {
    SharedPreferences.setMockInitialValues({});
    final ordner = await Directory.systemTemp.createTemp('morgenpost');
    for (var t = 1; t <= 31; t++) {
      File('${ordner.path}/Morgenpost-2026-10-${t.toString().padLeft(2, '0')}.pdf').writeAsStringSync('alt');
    }
    final a = Ausgabe(erstellt: DateTime(2026, 11, 29, 6), datum: '2026-11-29', info: 'x', inhalt: {}, meldungen: []);
    final e = Einstellungen(zustellung: 'datei');
    final m = await zustellen(a, e, pdf: Uint8List.fromList([1, 2, 3]), ordner: ordner);
    expect(m, contains('Morgenpost-2026-11-29.pdf'));
    final dateien = ordner.listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toList()..sort();
    expect(dateien.length, 30);
    expect(dateien.last, 'Morgenpost-2026-11-29.pdf');
    expect(dateien.first, 'Morgenpost-2026-10-03.pdf');
    expect(await zustellen(a, Einstellungen(), pdf: Uint8List(1), ordner: ordner), isNull);
    await ordner.delete(recursive: true);
  });

  test('Automatisch gedruckt wird nur einmal am Tag', () async {
    SharedPreferences.setMockInitialValues({});
    final ordner = await Directory.systemTemp.createTemp('morgenpost');
    var auftraege = 0;
    final c = MockClient((r) async {
      final op = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
      if (op == 2) auftraege++;
      return http.Response.bytes(
          antwort(0, (a) => a.wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])), 200);
    });
    final a = Ausgabe(erstellt: DateTime(2026, 11, 29, 6), datum: '2026-11-29', info: 'x', inhalt: {}, meldungen: []);
    final e = Einstellungen(zustellung: 'drucker', drucker: '10.0.0.5');
    await zustellen(a, e, pdf: Uint8List(4), ordner: ordner, client: c);
    await zustellen(a, e, pdf: Uint8List(4), ordner: ordner, client: c);
    expect(auftraege, 1);
    await ordner.delete(recursive: true);
  });

  test('Drucker im WLAN suchen', () async {
    final angeklopft = <String>[];
    final c = MockClient((r) async {
      if (r.url.host == '192.168.178.40') {
        return http.Response.bytes(
            antwort(0, (a) => a
              ..wert(IppTag.printer, IppTag.text, 'printer-make-and-model', ['HP OfficeJet 8010'])
              ..wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])),
            200);
      }
      return http.Response('nicht hier', 404);
    });
    final treffer = await druckerSuchen(
      eigene: ['192.168.178.23'],
      client: c,
      verbinden: (h, p, _) async {
        angeklopft.add(h);
        expect(p, 631);
        return h == '192.168.178.40' || h == '192.168.178.1';
      },
    ).toList();
    expect(angeklopft.length, 253); // ganzes Netz außer dem Handy selbst
    expect(angeklopft, isNot(contains('192.168.178.23')));
    expect(treffer.map((t) => t.name), ['Gerät mit Druckdienst', 'HP OfficeJet 8010']);
    expect(treffer.last.adresse, '192.168.178.40');
    expect(() => druckerSuchen(eigene: []).toList(), throwsA(isA<DruckFehler>()));
  });

  test('Drucker beschäftigt: es wird wiederholt', () async {
    SharedPreferences.setMockInitialValues({});
    var auftraege = 0;
    final c = MockClient((r) async {
      final op = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
      if (op == 0x000B) {
        return http.Response.bytes(
            antwort(0, (a) => a.wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])), 200);
      }
      if (op == 0x0009) return http.Response.bytes(antwort(0, (_) {}), 200);
      auftraege++;
      if (auftraege == 1) return http.Response('busy', 503);
      if (auftraege == 2) return http.Response.bytes(antwort(0x0507, (_) {}), 200);
      return http.Response.bytes(antwort(0, (a) => a.wert(IppTag.job, IppTag.integer, 'job-id', [7])), 200);
    });
    final e = Einstellungen(drucker: '10.0.0.5');
    final m = await drucken(Uint8List(4), e, client: c, warten: const [Duration.zero, Duration.zero, Duration.zero]);
    expect(auftraege, 3);
    expect(m, contains('Auftrag 7'));

    auftraege = -100; // bleibt beschäftigt
    final c2 = MockClient((r) async {
      final op = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
      if (op == 0x000B) {
        return http.Response.bytes(
            antwort(0, (a) => a.wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])), 200);
      }
      return http.Response.bytes(antwort(0x0507, (_) {}), 200);
    });
    expect(() => drucken(Uint8List(4), e, client: c2, warten: const [Duration.zero]),
        throwsA(isA<DruckFehler>().having((f) => f.meldung, 'meldung', contains('beschäftigt'))));
  });

  test('HTTP 426: Drucker will Verschlüsselung → automatisch ipps', () async {
    final urls = <String>[];
    final c = MockClient((r) async {
      urls.add(r.url.toString());
      if (r.url.scheme == 'http') return http.Response('Upgrade Required', 426);
      final body = String.fromCharCodes(r.bodyBytes);
      expect(body, contains('ipps://192.168.178.22:631/ipp/print'));
      final op = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
      if (op == 0x000B) {
        return http.Response.bytes(
            antwort(0, (a) => a
              ..wert(IppTag.printer, IppTag.text, 'printer-make-and-model', ['Canon TS5300'])
              ..wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])),
            200);
      }
      return http.Response.bytes(antwort(0, (a) => a.wert(IppTag.job, IppTag.integer, 'job-id', [3])), 200);
    });
    final info = await druckerPruefen('192.168.178.22', client: c);
    expect(info.adresse, 'ipps://192.168.178.22:631/ipp/print');
    expect(urls, ['http://192.168.178.22:631/ipp/print', 'https://192.168.178.22:631/ipp/print']);
    final e = Einstellungen(drucker: '192.168.178.22');
    expect(await drucken(Uint8List(4), e, client: c), contains('Auftrag 3'));
    expect(e.druckerName, 'Canon TS5300');
    // gemerkte ipps-Adresse geht gleich verschlüsselt
    urls.clear();
    await druckerPruefen(info.adresse, client: c);
    expect(urls, ['https://192.168.178.22:631/ipp/print']);
  });

  test('Selbst ausgestellte Zertifikate nur im Heimnetz', () {
    expect(imHeimnetz('192.168.178.22'), isTrue);
    expect(imHeimnetz('10.0.0.5'), isTrue);
    expect(imHeimnetz('172.20.1.2'), isTrue);
    expect(imHeimnetz('drucker.local'), isTrue);
    expect(imHeimnetz('BRN3C2AF4'), isTrue);
    expect(imHeimnetz('172.40.1.2'), isFalse);
    expect(imHeimnetz('8.8.8.8'), isFalse);
    expect(imHeimnetz('example.com'), isFalse);
    expect(imHeimnetz('192.168.1.5.evil.com'), isFalse);
  });

  test('Neue IP-Adresse: Drucker wird über den Namen wiedergefunden', () async {
    final c = MockClient((r) async {
      if (r.url.host == '192.168.178.22') throw const SocketException('No route to host');
      final op = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
      if (op == 0x000B) {
        return http.Response.bytes(
            antwort(0, (a) => a
              ..wert(IppTag.printer, IppTag.text, 'printer-make-and-model', ['Canon TS5300'])
              ..wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])),
            200);
      }
      return http.Response.bytes(antwort(0, (_) {}), 200);
    });
    final e = Einstellungen(drucker: '192.168.178.22', druckerName: 'Canon TS5300');
    final m = await drucken(Uint8List(4), e,
        client: c,
        wiederfinden: (name, c) => druckerWiederfinden(name,
            eigene: ['192.168.178.23'], client: c, verbinden: (h, _, __) async => h == '192.168.178.31'));
    expect(m, contains('Canon TS5300'));
    expect(e.drucker, '192.168.178.31');

    // anderer Name gefunden → kein falscher Drucker, ursprünglicher Fehler bleibt
    final e2 = Einstellungen(drucker: '192.168.178.22', druckerName: 'Epson ET-2850');
    expect(
        () => drucken(Uint8List(4), e2,
            client: c,
            wiederfinden: (name, c) => druckerWiederfinden(name,
                eigene: ['192.168.178.23'], client: c, verbinden: (h, _, __) async => h == '192.168.178.31')),
        throwsA(isA<DruckFehler>().having((f) => f.spaeter, 'spaeter', isTrue)));
  });

  test('Drucker nicht erreichbar: Druck wird nachgeholt, höchstens 4-mal', () async {
    SharedPreferences.setMockInitialValues({});
    final geplant = <(Duration, bool)>[];
    nachholenPlanen = (nach, {nurWlan = false}) async => geplant.add((nach, nurWlan));
    addTearDown(() => nachholenPlanen = null);
    final ordner = await Directory.systemTemp.createTemp('morgenpost');
    final c = MockClient((_) async => throw const SocketException('No route to host'));
    final a = Ausgabe(erstellt: DateTime(2026, 12, 2, 7), datum: '2026-12-02', info: 'x', inhalt: {}, meldungen: []);
    final e = Einstellungen(zustellung: 'drucker', drucker: '192.168.178.22');
    final m = await zustellen(a, e, pdf: Uint8List(4), ordner: ordner, client: c);
    expect(m, contains('Neuer Versuch'));
    expect(geplant.single, (const Duration(minutes: 20), true));
    for (var i = 0; i < 5; i++) {
      await zustellen(a, e, pdf: Uint8List(4), ordner: ordner, client: c, mitDatei: false);
    }
    expect(geplant.length, druckNachholen);
    // Ein abgelehnter Auftrag (kein Netzproblem) wird nicht wiederholt
    geplant.clear();
    SharedPreferences.setMockInitialValues({});
    final c2 = MockClient((_) async => http.Response('kaputt', 500));
    await zustellen(a, e, pdf: Uint8List(4), ordner: ordner, client: c2);
    expect(geplant, isEmpty);
    await ordner.delete(recursive: true);
  });

  test('Auftrag wird verfolgt: Abbruch am Drucker landet als Fehler im Protokoll', () async {
    SharedPreferences.setMockInitialValues({});
    var abfragen = 0;
    final c = MockClient((r) async {
      final op = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
      if (op == 0x000B) {
        return http.Response.bytes(
            antwort(0, (a) => a
              ..wert(IppTag.printer, IppTag.text, 'printer-make-and-model', ['Canon TS5300'])
              ..wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])),
            200);
      }
      if (op == 0x0002) return http.Response.bytes(antwort(0, (a) => a.wert(IppTag.job, IppTag.integer, 'job-id', [5])), 200);
      abfragen++;
      return http.Response.bytes(
          antwort(0, (a) => a
            ..wert(IppTag.job, IppTag.enumWert, 'job-state', [abfragen < 3 ? 5 : 8])
            ..wert(IppTag.job, IppTag.keyword, 'job-state-reasons', [abfragen < 3 ? 'job-printing' : 'document-format-error'])),
          200);
    });
    final e = Einstellungen(zustellung: 'drucker', drucker: '10.0.0.5');
    await expectLater(
        drucken(Uint8List(4), e, client: c, verfolgen: Duration.zero),
        throwsA(isA<DruckFehler>().having((f) => f.meldung, 'meldung', allOf(contains('Auftrag 5'), contains('Datei nicht lesbar')))));
    expect(abfragen, 3);
  });

  test('600-dpi-Drucker: gerendert wird höchstens mit 300 dpi, gepackt wird hochgerechnet', () {
    expect(rasterPlan(600), (dpi: 300, faktor: 2));
    expect(rasterPlan(300), (dpi: 300, faktor: 1));
    expect(rasterPlan(1200), (dpi: 300, faktor: 4));
    expect(rasterPlan(600, grenze: 200), (dpi: 200, faktor: 3));
    expect(rasterPlan(600, grenze: 150), (dpi: 150, faktor: 4));
    expect(rasterPlan(360), (dpi: 180, faktor: 2));

    const w = 50, h = 4;
    final px = Uint8List(w * h)..fillRange(0, w * h, 255);
    for (var x = 0; x < w; x += 2) {
      px[w + x] = 0; // Zeile 1: Streifen
    }
    px[3 * w + 7] = 99;
    final d = pwgRaster([(breite: w, hoehe: h, grau: px)], dpi: 600, faktor: 2);
    final k = ByteData.sublistView(d, 4, 4 + 1796);
    expect(k.getUint32(276), 600);
    expect(k.getUint32(372), 2 * w);
    expect(k.getUint32(376), 2 * h);
    expect(k.getUint32(392), 2 * w);
    final zeilen = entpacken(d, 2 * w, 2 * h, 4 + 1796);
    for (var y = 0; y < 2 * h; y++) {
      for (var x = 0; x < 2 * w; x++) {
        expect(zeilen[y][x], px[(y ~/ 2) * w + x ~/ 2], reason: 'Pixel $x,$y');
      }
    }
  });
}
