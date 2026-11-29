import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morgenpost/claude.dart';
import 'package:morgenpost/feeds.dart';
import 'package:morgenpost/gemini.dart';
import 'package:morgenpost/katalog.dart';
import 'package:morgenpost/modelle.dart';
import 'package:morgenpost/pdf_export.dart';
import 'package:morgenpost/protokoll.dart';
import 'package:morgenpost/redaktion.dart';
import 'package:morgenpost/seiten/alte_zeitung.dart';
import 'package:morgenpost/stand.dart';
import 'package:morgenpost/update.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Druckregeln', () {
    final s = AppStand.imSpeicher();
    s.schichten = {'2026-12-01': 'F', '2026-12-03': 'N', '2026-12-05': 'S'};

    test('heute Frühschicht -> 04:20, 3 Seiten', () {
      final p = s.planFuer(DateTime(2026, 12, 1));
      expect(p.heute, 'F');
      expect(p.regel.uhrzeit, '04:20');
      expect(p.regel.seiten, 3);
    });
    test('nach Nachtschicht -> 13:00', () {
      final p = s.planFuer(DateTime(2026, 12, 4));
      expect(p.vorher, 'N');
      expect(p.druckzeit, DateTime(2026, 12, 4, 13, 0));
    });
    test('frei -> Standardregel 08:00, 4 Seiten', () {
      final p = s.planFuer(DateTime(2026, 12, 10));
      expect(p.regel.uhrzeit, '08:00');
      expect(p.regel.seiten, 4);
    });
    test('Rhythmus wird wiederholt, frei löscht Einträge', () {
      final t = AppStand.imSpeicher();
      t.setzeMuster(DateTime(2026, 12, 1), ['F', 'S', 'frei'], 6);
      expect([for (var d = 1; d <= 6; d++) t.schichtAm(DateTime(2026, 12, d))], ['F', 'S', 'frei', 'F', 'S', 'frei']);
    });
  });

  group('Termine', () {
    test('fällig im Zeitfenster, nicht davor und nicht doppelt', () {
      final s = AppStand.imSpeicher(); // frei -> 08:00
      expect(s.istFaellig(DateTime(2026, 12, 10, 7, 0)), isFalse);
      expect(s.istFaellig(DateTime(2026, 12, 10, 7, 30)), isTrue);
      expect(s.istFaellig(DateTime(2026, 12, 10, 10, 0)), isTrue);
      expect(s.istFaellig(DateTime(2026, 12, 10, 23, 30)), isTrue, reason: 'verpasst -> noch am selben Tag nachholen');
      s.ausgaben.add(_ausgabe('2026-12-10'));
      expect(s.istFaellig(DateTime(2026, 12, 10, 8, 0)), isFalse);
    });
    test('nächster Start 25 min vor der Druckzeit, nach der Ausgabe am Folgetag', () {
      final s = AppStand.imSpeicher();
      expect(s.naechsterStart(DateTime(2026, 12, 10, 6, 0)), DateTime(2026, 12, 10, 7, 35));
      s.ausgaben.add(_ausgabe('2026-12-10'));
      expect(s.naechsterStart(DateTime(2026, 12, 10, 8, 5)), DateTime(2026, 12, 11, 7, 35));
    });
    test('Vorschau-Ausgabe blockiert die echte Ausgabe nicht', () {
      final s = AppStand.imSpeicher();
      s.ausgaben.add(Ausgabe(
          erstellt: DateTime(2026, 12, 10, 6), datum: '2026-12-10', info: 'Vorschau', inhalt: {}, meldungen: [],
          vorschau: true));
      expect(s.hatAusgabeFuer(DateTime(2026, 12, 10)), isFalse);
      expect(s.istFaellig(DateTime(2026, 12, 10, 8, 0)), isTrue);
      expect(s.neueste!.vorschau, isTrue);
      expect(s.neuesteEchte, isNull);
    });

    test('verpasster Start -> in einer Minute', () {
      final s = AppStand.imSpeicher();
      final jetzt = DateTime(2026, 12, 10, 8, 30);
      expect(s.naechsterStart(jetzt), jetzt.add(const Duration(minutes: 1)));
    });
  });

  group('Feeds', () {
    final feed = Feed(name: 'tagesschau', url: 'https://example.org/rss');
    test('RSS 2.0', () {
      const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>tagesschau.de</title>
<item><title>Haushalt &amp; Schulden</title><link>https://example.org/a</link>
<description><![CDATA[<p>Der Bundestag hat &bdquo;heute&ldquo; abgestimmt.</p>]]></description>
<pubDate>Sat, 28 Nov 2026 13:05:00 +0100</pubDate></item>
<item><title></title></item>
</channel></rss>''';
      final e = parseFeed(xml, feed: feed, rubrik: 'Welt');
      expect(e.titel, 'tagesschau.de');
      expect(e.eintraege, hasLength(1));
      final m = e.eintraege.single;
      expect(m.titel, 'Haushalt & Schulden');
      expect(m.text, 'Der Bundestag hat „heute“ abgestimmt.');
      expect(m.link, 'https://example.org/a');
      expect(m.zeit, DateTime.utc(2026, 11, 28, 12, 5));
      expect(m.quelle, 'tagesschau');
    });
    test('Atom', () {
      const xml = '''<feed xmlns="http://www.w3.org/2005/Atom"><title>heise</title>
<entry><title>Neuer Pi</title><link rel="alternate" href="https://heise.de/x"/>
<summary>Kurz</summary><updated>2026-11-28T10:00:00+01:00</updated></entry></feed>''';
      final m = parseFeed(xml, feed: feed, rubrik: 'Technik').eintraege.single;
      expect(m.link, 'https://heise.de/x');
      expect(m.zeit, DateTime.utc(2026, 11, 28, 9));
    });
    test('Google News: Medium aus <source>, Titel ohne Anhang', () {
      const xml = '''<rss><channel><title>Google News</title><item>
<title>Staffel findet Wanderer - NDR</title><link>https://news.google.com/x</link>
<source url="https://ndr.de">NDR</source><pubDate>Sat, 28 Nov 2026 08:00:00 GMT</pubDate></item></channel></rss>''';
      final m = parseFeed(xml, feed: Feed(name: 'Thema: Rettungshunde', thema: 'Rettungshunde'), rubrik: 'Einsatz')
          .eintraege
          .single;
      expect(m.titel, 'Staffel findet Wanderer');
      expect(m.quelle, 'NDR');
    });
    test('Datumsformate', () {
      expect(leseDatum('Mon, 30 Nov 2026 06:00:00 GMT'), DateTime.utc(2026, 11, 30, 6));
      expect(leseDatum('30 Nov 2026 07:00 CET'), DateTime.utc(2026, 11, 30, 6));
      expect(leseDatum('Unsinn'), isNull);
    });
    test('Google-News-Adresse', () {
      expect(Feed(name: 'x', thema: 'Imkerei OR Bienen').adresse,
          'https://news.google.com/rss/search?q=Imkerei+OR+Bienen&hl=de&gl=DE&ceid=DE:de');
    });
    test('Katalog: alle Feeds gültig, keine doppelten Namen', () {
      expect(katalog.length, greaterThanOrEqualTo(15));
      final namen = <String>{};
      for (final p in katalog) {
        expect(namen.add(p.name), isTrue, reason: p.name);
        for (final f in p.feedListe) {
          expect(f.adresse, startsWith('https://'));
        }
      }
    });
  });

  group('Claude', () {
    final meldungen = [
      Meldung(rubrik: 'Welt', quelle: 'tagesschau', titel: 'A', text: 'Text A', link: 'https://a'),
      Meldung(rubrik: 'Welt', quelle: 'BBC', titel: 'B', text: '', link: 'https://b', sprache: 'en'),
    ];
    test('Anfrage und Antwort', () async {
      late http.Request anfrage;
      final client = MockClient((r) async {
        anfrage = r;
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'stop_reason': 'end_turn',
            'content': [
              {'type': 'thinking', 'thinking': ''},
              {'type': 'text', 'text': jsonEncode(_inhalt)},
            ],
          })),
          200,
        );
      });
      final ergebnis = await zusammenfassen(
        apiKey: ' sk-ant-test ',
        modell: 'claude-opus-5-5',
        meldungen: meldungen,
        seiten: 2,
        situation: 'nach Nachtschicht',
        rubriken: ['Welt'],
        interessen: ['Imkerei'],
        wenigerDavon: [],
        client: client,
      );
      expect(ergebnis['aufmacher']['titel'], 'Große Nachricht');
      expect(anfrage.headers['x-api-key'], 'sk-ant-test');
      expect(anfrage.headers['anthropic-version'], '2026-10-21');
      final body = jsonDecode(anfrage.body) as Map;
      expect(body['model'], 'claude-opus-5-5');
      expect(body['fallbacks'], 'default');
      expect(body.containsKey('temperature'), isFalse);
      expect(body['output_config']['format']['type'], 'json_schema');
      final text = (body['messages'] as List).first['content'] as String;
      expect(text, contains('[0] (tagesschau'));
      expect(text, contains('| en) B'));
      expect(text, contains('2000 Wörter'));
    });
    test('Haiku ohne Fallback-Parameter', () async {
      late http.Request anfrage;
      final client = MockClient((r) async {
        anfrage = r;
        return http.Response(jsonEncode({'stop_reason': 'end_turn', 'content': [{'type': 'text', 'text': '{}'}]}), 200);
      });
      await zusammenfassen(apiKey: 'k', modell: 'claude-haiku-5-5', meldungen: meldungen, seiten: 1,
          situation: '', rubriken: [], interessen: [], wenigerDavon: [], client: client);
      expect((jsonDecode(anfrage.body) as Map).containsKey('fallbacks'), isFalse);
      expect(anfrage.headers.containsKey('anthropic-beta'), isFalse);
    });
    test('falscher Schlüssel -> verständlicher Fehler', () async {
      final client = MockClient((_) async => http.Response(
          jsonEncode({'type': 'error', 'error': {'type': 'authentication_error', 'message': 'invalid x-api-key'}}), 401));
      expect(
        () => zusammenfassen(apiKey: 'x', modell: 'claude-opus-5-5', meldungen: meldungen, seiten: 1,
            situation: '', rubriken: [], interessen: [], wenigerDavon: [], client: client),
        throwsA(isA<KiFehler>().having((e) => e.meldung, 'meldung', contains('API-Schlüssel'))),
      );
    });
  });

  group('Gemini', () {
    final meldungen = [Meldung(rubrik: 'Welt', quelle: 'tagesschau', titel: 'A', text: 'Text A', link: 'https://a')];
    Future<Map<String, dynamic>> rufe(MockClient c, {String modell = 'gemini-3.8-flash'}) => zusammenfassenGemini(
        apiKey: ' AIza-test ', modell: modell, meldungen: meldungen, seiten: 1, situation: 's',
        rubriken: ['Welt'], interessen: [], wenigerDavon: [], client: c);

    test('Anfrage wie im Google-SDK, Gedanken-Teile werden übersprungen', () async {
      late http.Request anfrage;
      final c = MockClient((r) async {
        anfrage = r;
        return http.Response.bytes(utf8.encode(jsonEncode({
          'candidates': [
            {
              'finishReason': 'STOP',
              'content': {
                'role': 'model',
                'parts': [
                  {'text': 'Ich überlege …', 'thought': true},
                  {'text': jsonEncode(_inhalt)},
                ],
              },
            },
          ],
        })), 200);
      });
      final e = await rufe(c);
      expect(e['aufmacher']['titel'], 'Große Nachricht');
      expect(anfrage.url.toString(),
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:streamGenerateContent?alt=sse');
      expect(anfrage.headers['x-goog-api-key'], 'AIza-test');
      final b = jsonDecode(anfrage.body) as Map;
      expect(b['systemInstruction']['parts'][0]['text'], contains('Chefredakteur'));
      expect(b['contents'][0]['parts'][0]['text'], contains('[0] (tagesschau'));
      expect(b['generationConfig']['responseMimeType'], 'application/json');
      expect(jsonEncode(b['generationConfig']['responseJsonSchema']), isNot(contains('additionalProperties')));
      expect(b['generationConfig']['responseJsonSchema']['required'], contains('aufmacher'));
    });

    test('leeres Modell -> Standardmodell', () async {
      late Uri url;
      await rufe(MockClient((r) async {
        url = r.url;
        return http.Response.bytes(
            utf8.encode(jsonEncode({'candidates': [{'finishReason': 'STOP', 'content': {'parts': [{'text': jsonEncode(_inhalt)}]}}]})), 200);
      }), modell: ' ');
      expect(url.path, endsWith('/$geminiStandardModell:streamGenerateContent'));
    });

    test('Modell fehlt (404) -> Ersatzmodell; Schema abgelehnt (400) -> ohne Schema', () async {
      Protokoll.testSpeicher = [];
      addTearDown(() => Protokoll.testSpeicher = null);
      final versuche = <String>[];
      final ok = http.Response.bytes(utf8.encode(jsonEncode({
        'candidates': [{'finishReason': 'STOP', 'content': {'parts': [{'text': jsonEncode(_inhalt)}]}}],
      })), 200);
      final c = MockClient((r) async {
        final b = jsonDecode(r.body) as Map;
        final mitSchema = (b['generationConfig'] as Map).containsKey('responseJsonSchema');
        versuche.add('${r.url.pathSegments.last.split(':').first}${mitSchema ? '' : '-ohne'}');
        if (r.url.path.contains('gemini-x')) return http.Response(jsonEncode({'error': {'message': 'not found'}}), 404);
        if (mitSchema) return http.Response(jsonEncode({'error': {'message': 'Invalid JSON payload: responseJsonSchema'}}), 400);
        expect((b['contents'][0]['parts'][0]['text'] as String), contains('JSON-Schema'));
        return ok;
      });
      final e = await rufe(c, modell: 'gemini-x');
      expect(e['aufmacher']['titel'], 'Große Nachricht');
      expect(versuche, ['gemini-x', 'gemini-3.8-flash', 'gemini-3.8-flash-ohne']);
      final log = await Protokoll.lesen();
      expect(log.any((x) => x.text.contains('Ausweichmodell gemini-3.8-flash')), isTrue);
    });

    test('Verbindungsabbruch -> ein neuer Versuch, Denktiefe LOW', () async {
      Protokoll.testSpeicher = [];
      wiederholPausen = const [Duration.zero, Duration.zero];
      addTearDown(() {
        Protokoll.testSpeicher = null;
        wiederholPausen = const [Duration(seconds: 5), Duration(seconds: 20)];
      });
      var n = 0;
      final c = MockClient((r) async {
        n++;
        expect((jsonDecode(r.body) as Map)['generationConfig']['thinkingConfig'], {'thinkingLevel': 'LOW'});
        if (n == 1) throw http.ClientException('Software caused connection abort');
        return http.Response.bytes(
            utf8.encode(jsonEncode({'candidates': [{'finishReason': 'STOP', 'content': {'parts': [{'text': jsonEncode(_inhalt)}]}}]})), 200);
      });
      final e = await rufe(c);
      expect(n, 2);
      expect(e['gruss'], 'Guten Morgen!');
      expect((await Protokoll.lesen()).first.text, contains('neuer Versuch'));
    });

    test('Streaming (SSE): Stücke werden zusammengesetzt, Fortschritt gemeldet', () async {
      final json = jsonEncode(_inhalt);
      final teile = [json.substring(0, 40), json.substring(40, 120), json.substring(120)];
      String ereignis(String t, {String? ende}) => 'data: ${jsonEncode({
            'candidates': [
              {'content': {'role': 'model', 'parts': [{'text': t}]}, if (ende != null) 'finishReason': ende},
            ],
          })}\n\n';
      final sse = 'data: ${jsonEncode({'candidates': [{'content': {'parts': [{'text': 'denke…', 'thought': true}]}}]})}\n\n'
          '${ereignis(teile[0])}${ereignis(teile[1])}${ereignis(teile[2], ende: 'STOP')}';
      final stand = <int>[];
      final e = await zusammenfassenGemini(
          apiKey: 'k', modell: 'gemini-3.8-flash', meldungen: meldungen, seiten: 1, situation: '',
          rubriken: [], interessen: [], wenigerDavon: [],
          client: MockClient((_) async => http.Response.bytes(utf8.encode(sse), 200,
              headers: {'content-type': 'text/event-stream'})),
          fortschritt: stand.add);
      expect(e['rubriken'][0]['artikel'][0]['titel'], 'Artikel „eins“');
      expect(stand.last, json.length);
      expect(stand.length, greaterThanOrEqualTo(3));
    });

    test('503 „high demand“ -> zwei neue Versuche, dann Ersatzmodell', () async {
      Protokoll.testSpeicher = [];
      wiederholPausen = const [Duration.zero, Duration.zero];
      addTearDown(() {
        Protokoll.testSpeicher = null;
        wiederholPausen = const [Duration(seconds: 5), Duration(seconds: 20)];
      });
      final versuche = <String>[];
      final c = MockClient((r) async {
        final m = r.url.pathSegments.last.split(':').first;
        versuche.add(m);
        if (m == 'gemini-3.8-flash') {
          return http.Response(jsonEncode({'error': {'code': 503, 'message': 'This model is currently experiencing high demand.'}}), 503);
        }
        return http.Response.bytes(
            utf8.encode(jsonEncode({'candidates': [{'finishReason': 'STOP', 'content': {'parts': [{'text': jsonEncode(_inhalt)}]}}]})), 200);
      });
      final e = await rufe(c);
      expect(e['aufmacher']['titel'], 'Große Nachricht');
      expect(versuche, ['gemini-3.8-flash', 'gemini-3.8-flash', 'gemini-3.8-flash', 'gemini-3.6-flash']);
      expect((await Protokoll.lesen()).any((x) => x.text.contains('Ausweichmodell gemini-3.6-flash')), isTrue);
    });

    test('verständliche Fehler', () async {
      Future<void> pruefe(http.Response antwort, String erwartet) => expectLater(
          rufe(MockClient((_) async => antwort)),
          throwsA(isA<KiFehler>().having((f) => f.meldung, 'meldung', contains(erwartet))));
      await pruefe(http.Response(jsonEncode({'error': {'code': 400, 'message': 'API key not valid. Please pass a valid API key.'}}), 400), 'Gemini-Schlüssel ist ungültig');
      await pruefe(http.Response(jsonEncode({'error': {'code': 429, 'message': 'Quota exceeded'}}), 429), 'Kontingent');
      await pruefe(http.Response(jsonEncode({'error': {'code': 404, 'message': 'models/x is not found'}}), 404), 'gibt es nicht');
      await pruefe(http.Response(jsonEncode({'promptFeedback': {'blockReason': 'SAFETY'}}), 200), 'abgelehnt');
      await pruefe(http.Response(jsonEncode({'candidates': [{'finishReason': 'MAX_TOKENS', 'content': {'parts': []}}]}), 200), 'zu lang');
    });

    test('Schlüssel-Logik in den Einstellungen', () {
      expect(Einstellungen(modell: 'gemini', apiKey: 'sk-ant-x').mitKi, isFalse);
      expect(Einstellungen(modell: 'gemini', geminiKey: 'AIza').mitKi, isTrue);
      expect(Einstellungen(modell: 'claude-opus-5-5', geminiKey: 'AIza').mitKi, isFalse);
      final e = Einstellungen.fromJson(Einstellungen(modell: 'gemini', geminiKey: 'k').toJson());
      expect([e.modell, e.geminiKey, e.geminiModell], ['gemini', 'k', 'gemini-3.8-flash']);
    });
  });

  test('Langer Volltext wird genommen, Material bleibt unter der Obergrenze', () {
    final lang = List.filled(300, 'Wort').join(' ');
    const xml = '''<rss><channel><title>t</title><item><title>T</title>
<description>Kurz</description><content:encoded>LANG</content:encoded></item></channel></rss>''';
    final m = parseFeed(xml.replaceFirst('LANG', lang), feed: Feed(name: 'x', url: 'https://x'), rubrik: 'r')
        .eintraege
        .single;
    expect(m.text.length, greaterThan(1000));
    final viele = List.generate(160, (i) => Meldung(rubrik: 'r', quelle: 'q', titel: 'T$i', text: lang, link: ''));
    final k = kuerzeMaterial(viele);
    expect(k.fold<int>(0, (n, x) => n + x.titel.length + x.text.length), lessThanOrEqualTo(maxMaterial + 160 * 2));
  });

  test('Ausgabe ohne KI und JSON hin und zurück', () {
    final m = [
      Meldung(rubrik: 'Welt', quelle: 'tagesschau', titel: 'Eins', text: 'x', link: 'l1'),
      Meldung(rubrik: 'Welt', quelle: 'tagesschau', titel: 'Zwei', text: 'y', link: 'l2'),
      Meldung(rubrik: 'Sport', quelle: 'sportschau', titel: 'Drei', text: 'z', link: 'l3'),
    ];
    final inhalt = ohneKi(m, 1, 'Hallo');
    expect(inhalt['aufmacher']['titel'], 'Eins');
    expect((inhalt['rubriken'] as List).map((r) => r['name']), ['Welt', 'Sport']);
    final a = _ausgabe('2026-12-10', inhalt: inhalt);
    final b = Ausgabe.fromJson(jsonDecode(a.alsText()) as Map);
    expect(b.inhalt['gruss'], 'Hallo');
    expect(b.quellenZu([1]).single['link'], 'https://b');
  });

  test('PDF im alten Stil: Spaltensatz über mehrere Seiten', () async {
    final lang = List.filled(60, 'Der Bundestag hat heute nach langer Debatte abgestimmt.').join(' ');
    final inhalt = Map<String, dynamic>.from(_inhalt);
    inhalt['rubriken'] = [
      for (var r = 0; r < 4; r++)
        {'name': 'Rubrik $r', 'artikel': [for (var n = 0; n < 3; n++) {'titel': 'Artikel $n', 'text': '$lang\n$lang', 'quellen': ['NDR'], 'ids': []}]},
    ];
    final bytes = await ausgabeAlsPdf(_ausgabe('2026-12-10', inhalt: inhalt), Einstellungen(leser: 'Klaas'));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final seiten = RegExp(r'/Type\s*/Page[^s]').allMatches(String.fromCharCodes(bytes)).length;
    expect(seiten, greaterThan(2));
  });

  test('PDF im modernen Stil (ohne Internet mit Standardschrift)', () async {
    final bytes = await ausgabeAlsPdf(_ausgabe('2026-12-10'), Einstellungen(stil: 'modern'));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  group('Update', () {
    test('version.json wird gelesen und verglichen', () async {
      late Uri abgefragt;
      final client = MockClient((r) async {
        abgefragt = r.url;
        return http.Response('{"code": 12, "name": "1.0.12", "at": "2026-11-29T01:00:00Z"}', 200);
      });
      final neu = await neuesteVersion(client: client);
      expect(abgefragt.toString(), startsWith('https://github.com/Flai331/Programmieren/releases/download/morgenpost/version.json'));
      expect(neu!.code, 12);
      expect(istNeuer(Version(11, '1.0.11'), neu), isTrue);
      expect(istNeuer(Version(12, '1.0.12'), neu), isFalse);
      expect(istNeuer(Version(13, '1.0.13'), neu), isFalse);
    });
    test('kein Release / kaputte Antwort -> null, kein Update', () async {
      expect(await neuesteVersion(client: MockClient((_) async => http.Response('Not Found', 404))), isNull);
      expect(await neuesteVersion(client: MockClient((_) async => http.Response('<html>', 200))), isNull);
      expect(istNeuer(Version(1, '1.0.1'), null), isFalse);
    });
  });

  group('Fehlerprotokoll', () {
    setUp(() => Protokoll.testSpeicher = []);
    tearDown(() => Protokoll.testSpeicher = null);

    test('Schlüssel werden geschwärzt', () {
      expect(schwaerzen('401 bei sk-ant-api03-abcDEF_123-xyz'), '401 bei sk-ant-•••');
      expect(schwaerzen('AIzaSyA1234567890abcdefg ungültig'), 'AIza••• ungültig');
      expect(schwaerzen('https://x?key=geheim&a=1'), 'https://x?key=•••&a=1');
    });

    test('Einträge und Bericht', () async {
      await Protokoll.info('Quellen', '3 von 4 Quellen geliefert');
      await Protokoll.fehler('KI', Exception('Schlüssel sk-ant-geheim123 ungültig'));
      final e = await Protokoll.lesen();
      expect(e.first.fehler, isTrue);
      expect(e.first.text, 'Schlüssel sk-ant-••• ungültig');
      final b = berichtText(appVersion: '1.0.7 (Build 7)', ueberblick: ['KI: gemini'], eintraege: e);
      expect(b, contains('App-Version: 1.0.7'));
      expect(b, contains('2 (davon 1 Fehler)'));
      expect(b, contains('FEHLER  [KI]'));
      expect(b, isNot(contains('geheim123')));
    });

    test('Ausgabe protokolliert nicht erreichbare Quellen und zeigt sie als Hinweis', () async {
      final s = AppStand.imSpeicher()
        ..einstellungen.modell = 'aus'
        ..rubriken = [
          Rubrik(name: 'Polizeiberichte', feeds: [Feed(name: 'Polizei Bremen', url: 'https://example.invalid/rss')]),
        ];
      final a = await erstelleAusgabe(s, jetzt: DateTime(2026, 12, 10, 8));
      expect(a.hinweis, contains('Nicht erreichbar: Polizei Bremen'));
      final e = await Protokoll.lesen();
      expect(e.any((x) => x.fehler && x.bereich == 'Quelle' && x.text.startsWith('Polizei Bremen:')), isTrue);
      expect(e.any((x) => x.bereich == 'Quellen' && x.text.startsWith('0 von 1 Quellen')), isTrue);
      expect(a.nummer, 1);
    });
  });

  test('Römische Ausgabennummer', () {
    expect([roemisch(1), roemisch(4), roemisch(37), roemisch(1994)], ['I', 'IV', 'XXXVII', 'MCMXCIV']);
  });
}

final _inhalt = {
  'aufmacher': {'titel': 'Große Nachricht', 'unterzeile': 'Unterzeile', 'text': 'Absatz 1\nAbsatz 2', 'quellen': ['tagesschau'], 'ids': [0]},
  'rubriken': [
    {
      'name': 'Welt',
      'artikel': [
        {'titel': 'Artikel „eins“', 'text': 'Text – mit Sonderzeichen…', 'quellen': ['BBC'], 'ids': [1]},
      ],
    },
  ],
  'kurz_notiert': ['Kurz eins', 'Kurz zwei'],
  'gute_nachricht': {'titel': 'Gut', 'text': 'Schön.', 'ids': []},
  'gruss': 'Guten Morgen!',
};

Ausgabe _ausgabe(String datum, {Map<String, dynamic>? inhalt}) => Ausgabe(
      erstellt: DateTime.parse('${datum}T07:40:00'),
      datum: datum,
      info: 'nach Frei · heute Frei',
      inhalt: inhalt ?? Map<String, dynamic>.from(_inhalt),
      meldungen: [
        {'id': 0, 'titel': 'A', 'quelle': 'tagesschau', 'link': 'https://a'},
        {'id': 1, 'titel': 'B', 'quelle': 'BBC', 'link': 'https://b'},
      ],
      wetter: {
        'ort': 'Hannover',
        'tage': [
          {'name': 'Heute', 'text': 'Regen', 'max': 6, 'min': 1, 'regen': 80, 'wind': 20, 'aufgang': '08:02', 'untergang': '16:05'},
          {'name': 'Morgen', 'text': 'klar', 'max': 4, 'min': -1, 'regen': 0, 'wind': 10, 'aufgang': '08:03', 'untergang': '16:04'},
        ],
      },
    );
