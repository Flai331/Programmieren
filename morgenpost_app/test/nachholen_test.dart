import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morgenpost/drucker.dart';
import 'package:morgenpost/gemini.dart';
import 'package:morgenpost/modelle.dart';
import 'package:morgenpost/protokoll.dart';
import 'package:morgenpost/redaktion.dart';
import 'package:morgenpost/stand.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'drucker_test.dart' show antwort;

/// Gemini überlastet → Ausgabe erst ohne KI, Druck wartet; der Nachholversuch
/// setzt sie mit KI neu und druckt dann.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('KI-Störung: später mit KI nachliefern, erst dann drucken', () async {
    SharedPreferences.setMockInitialValues({});
    Protokoll.testSpeicher = [];
    wiederholPausen = const [Duration.zero, Duration.zero];
    final geplant = <Duration>[];
    nachholenPlanen = (nach, {nurWlan = false}) async => geplant.add(nach);
    addTearDown(() {
      Protokoll.testSpeicher = null;
      nachholenPlanen = null;
      wiederholPausen = const [Duration(seconds: 5), Duration(seconds: 20)];
    });

    final jetzt = DateTime.now();
    final rss = '<?xml version="1.0"?><rss version="2.0"><channel><title>T</title>'
        '${[for (var i = 0; i < 4; i++) '<item><title>Meldung $i aus der Stadt</title><description>Text $i</description>'
            '<link>https://t.example/$i</link><pubDate>${HttpDate.format(jetzt.toUtc())}</pubDate></item>'].join()}'
        '</channel></rss>';
    var geminiOk = false, auftraege = 0, gemini = 0;
    final c = MockClient((r) async {
      if (r.url.host == 't.example') return http.Response(rss, 200, headers: {'content-type': 'application/rss+xml'});
      if (r.url.host.contains('googleapis')) {
        gemini++;
        if (!geminiOk) return http.Response(jsonEncode({'error': {'code': 503, 'message': 'high demand'}}), 503);
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'candidates': [
                {
                  'finishReason': 'STOP',
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'aufmacher': {'titel': 'Mit KI', 'unterzeile': '', 'text': 'Absatz', 'quellen': [], 'ids': [0]},
                          'rubriken': [],
                          'kurz_notiert': [],
                          'gruss': 'Moin',
                        }),
                      },
                    ],
                  },
                },
              ],
            })),
            200);
      }
      if (r.url.port == 631) {
        final op = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
        if (op == 2) auftraege++;
        return http.Response.bytes(
            antwort(0, (a) => a.wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])), 200);
      }
      return http.Response('nein', 404);
    });

    final s = AppStand.imSpeicher()
      ..einstellungen.modell = 'gemini'
      ..einstellungen.geminiKey = 'AIza-test'
      ..einstellungen.zustellung = 'drucker'
      ..einstellungen.drucker = '10.0.0.5'
      ..rubriken = [
        Rubrik(name: 'Lokales', feeds: [Feed(name: 'Test', url: 'https://t.example/rss')]),
      ];

    final erst = await erstelleAusgabe(s, client: c);
    expect(erst.ohneKi, isTrue);
    expect(gemini, greaterThanOrEqualTo(3)); // alle Modelle probiert
    expect(geplant, [kiNachholenNach]);
    expect(erst.hinweis, contains('Neuer Versuch mit KI'));
    expect(auftraege, 0, reason: 'Druck wartet auf den Nachholversuch');
    expect(await kiVersuche(erst.datum), 1);

    geminiOk = true;
    final neu = await erstelleAusgabe(s, client: c, nachbessern: true);
    expect(neu.ohneKi, isFalse);
    expect(neu.nummer, erst.nummer);
    expect(neu.inhalt['aufmacher']['titel'], 'Mit KI');
    expect(auftraege, 1);
    expect(await kiVersuche(erst.datum), 0);
    expect((await Protokoll.lesen()).any((x) => x.text.contains('mit KI nachgeliefert')), isTrue);
  });

  test('KI-Störung bleibt: nach dem letzten Versuch wird ohne KI gedruckt', () async {
    SharedPreferences.setMockInitialValues({'nachbessern': '${isoDatum(DateTime.now())}:$kiNachholen'});
    wiederholPausen = const [Duration.zero, Duration.zero];
    final geplant = <Duration>[];
    nachholenPlanen = (nach, {nurWlan = false}) async => geplant.add(nach);
    addTearDown(() {
      nachholenPlanen = null;
      wiederholPausen = const [Duration(seconds: 5), Duration(seconds: 20)];
    });
    var auftraege = 0;
    final c = MockClient((r) async {
      if (r.url.host == 't.example') {
        return http.Response(
            '<rss version="2.0"><channel><item><title>Eine Meldung</title><description>x</description></item></channel></rss>', 200);
      }
      if (r.url.host.contains('googleapis')) return http.Response('{}', 503);
      if (r.url.port == 631) {
        if (((r.bodyBytes[2] << 8) | r.bodyBytes[3]) == 2) auftraege++;
        return http.Response.bytes(
            antwort(0, (a) => a.wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])), 200);
      }
      return http.Response('nein', 404);
    });
    final s = AppStand.imSpeicher()
      ..einstellungen.modell = 'gemini'
      ..einstellungen.geminiKey = 'AIza-test'
      ..einstellungen.zustellung = 'drucker'
      ..einstellungen.drucker = '10.0.0.5'
      ..rubriken = [
        Rubrik(name: 'Lokales', feeds: [Feed(name: 'Test', url: 'https://t.example/rss')]),
      ];
    final a = await erstelleAusgabe(s, client: c, nachbessern: true);
    expect(a.ohneKi, isTrue);
    expect(geplant, isEmpty);
    expect(auftraege, 1);
  });

  test('Gemini: Zeitbudget begrenzt, wie viele Modelle probiert werden', () async {
    wiederholPausen = const [Duration.zero, Duration.zero];
    geminiGesamt = Duration.zero;
    addTearDown(() {
      wiederholPausen = const [Duration(seconds: 5), Duration(seconds: 20)];
      geminiGesamt = const Duration(minutes: 5);
    });
    final modelle = <String>{};
    final c = MockClient((r) async {
      modelle.add(r.url.pathSegments.last.split(':').first);
      return http.Response('{}', 503);
    });
    await expectLater(
        zusammenfassenGemini(
            apiKey: 'k', modell: 'gemini-3.8-flash', meldungen: [], seiten: 3, situation: '',
            rubriken: [], interessen: [], wenigerDavon: [], client: c),
        throwsA(isA<Exception>()));
    expect(modelle, {'gemini-3.8-flash'});
  });
}
