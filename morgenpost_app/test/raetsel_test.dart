import 'dart:convert';
import 'dart:io';

import 'dart:typed_data';

import 'package:chess/chess.dart' as ch;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morgenpost/claude.dart';
import 'package:morgenpost/feeds.dart';
import 'package:morgenpost/streichen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morgenpost/modelle.dart';
import 'package:morgenpost/pdf_export.dart';
import 'package:morgenpost/raetsel.dart';
import 'package:morgenpost/schach.dart';

/// true, wenn die Seite am Zug in höchstens [n] Zügen matt setzen kann.
bool mattIn(ch.Chess c, int n) {
  for (final z in c.moves()) {
    c.move(z);
    final ok = c.in_checkmate || (n > 1 && !c.in_draw && _alleAntwortenVerlieren(c, n - 1));
    c.undo_move();
    if (ok) return true;
  }
  return false;
}

bool _alleAntwortenVerlieren(ch.Chess c, int n) {
  final antworten = c.moves();
  if (antworten.isEmpty) return false; // Patt
  for (final z in antworten) {
    c.move(z);
    final ok = mattIn(c, n);
    c.undo_move();
    if (!ok) return false;
  }
  return true;
}

void main() {
  test('Schachsammlung: jede Aufgabe stimmt (Matt in angegebener Zügezahl, nicht schneller)', () {
    for (final a in schachSammlung) {
      final n = a.aufgabe.contains('einem') ? 1 : 2;
      final c = ch.Chess.fromFEN(a.fen);
      expect(mattIn(c, n), isTrue, reason: '${a.fen} – kein Matt in $n');
      if (n == 2) expect(mattIn(c, 1), isFalse, reason: '${a.fen} – schon Matt in 1');
      // Die gedruckte Lösung muss spielbar sein und matt setzen
      final zuege = a.loesung.split('(').first.replaceAll(RegExp(r'\d+\.'), ' ').split(' ').where((z) => z.isNotEmpty);
      final d = ch.Chess.fromFEN(a.fen);
      for (final z in zuege) {
        final san = z.replaceAllMapped(RegExp('[DTLS]'), (m) => const {'D': 'Q', 'T': 'R', 'L': 'B', 'S': 'N'}[m[0]]!);
        expect(d.move(san), isTrue, reason: '${a.fen}: Zug $z nicht möglich');
      }
      expect(d.in_checkmate, isTrue, reason: '${a.fen}: Lösung endet nicht matt');
    }
  });

  test('Schach: Brett aus FEN, UCI in deutsche Notation', () {
    final a = schachSammlung.first;
    expect(a.reihen.length, 8);
    expect(a.reihen.first, '     r k');
    expect(uciAlsNotation('5r1k/6pp/7N/8/2Q5/8/6PP/6K1 w - - 0 1', ['c4g8', 'f8g8', 'h6f7']), '1. Dg8+ Txg8 2. Sf7#');
    expect(uciAlsNotation('5r1k/6pp/7N/8/2Q5/8/6PP/6K1 w - - 0 1', ['a1a2']), isNull);
  });

  test('Schach: lichess-Puzzle des Tages wird gelesen', () {
    // Spiel: 1.e4 e5 2.Lc4 Sc6 3.Dh5 Sf6 – Weiß setzt mit Dxf7 matt
    final j = {
      'game': {'pgn': 'e4 e5 Bc4 Nc6 Qh5 Nf6'},
      'puzzle': {'solution': ['h5f7'], 'themes': ['mateIn1', 'short'], 'initialPly': 5, 'rating': 900},
    };
    final a = ausLichess(j)!;
    expect(a.weissAmZug, isTrue);
    expect(a.loesung, '4. Dxf7#');
    expect(a.aufgabe, 'Weiß zieht und setzt in einem Zug matt.');
    expect(a.quelle, contains('lichess'));
    // PGN eine Halbzug länger als initialPly+1 (ältere Form) -> trotzdem richtig
    final b = ausLichess({
      'game': {'pgn': 'e4 e5 Bc4 Nc6 Qh5 Nf6'},
      'puzzle': {'solution': ['h5f7'], 'themes': [], 'initialPly': 4},
    })!;
    expect(b.loesung, '4. Dxf7#');
    expect(ausLichess({'game': {'pgn': 'e4'}, 'puzzle': {'solution': ['a1a8']}}), isNull);
  });

  test('Rätsel: Krimi und Comic aus der KI, sonst aus der Sammlung', () {
    final tag = DateTime(2026, 12, 1);
    final leer = raetselInhalt({}, tag);
    expect(leer.krimi.loesung, isNotEmpty);
    expect(leer.comic.bilder.length, 4);
    final ki = raetselInhalt({
      'krimi': {'titel': 'T', 'text': 'Text', 'frage': 'Wer?', 'loesung': 'Der Gärtner.'},
      'comic': {
        'titel': 'C',
        'bilder': [
          for (var i = 0; i < 4; i++) {'szene': 's$i', 'inspektor': 'i$i', 'wachtmeister': '', 'stimmung': 'froh'},
        ],
      },
    }, tag);
    expect(ki.krimi.loesung, 'Der Gärtner.');
    expect(ki.comic.bilder[2].inspektor, 'i2');
    // unvollständiger Comic -> Sammlung
    final halb = raetselInhalt({'comic': {'titel': 'C', 'bilder': [{'szene': 'x'}]}}, tag);
    expect(halb.comic.bilder.length, 4);
    expect(krimiSammlung.every((k) => k.loesung.isNotEmpty && k.frage.isNotEmpty), isTrue);
    expect(comicSammlung.every((c) => c.bilder.length == 4), isTrue);
  });

  int seitenZahl(List<int> pdf) => RegExp(r'/Type\s*/Page[^s]').allMatches(String.fromCharCodes(pdf)).length;
  void ablegen(String name, List<int> pdf) {
    final ordner = Platform.environment['MORGENPOST_PDF'];
    if (ordner != null) File('$ordner/$name').writeAsBytesSync(pdf);
  }

  test('PDF: kurze Ausgabe wird auf 3 Seiten aufgefüllt, dazu die Rätselseite', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final a = Ausgabe(
      erstellt: DateTime(2026, 12, 1, 7),
      datum: '2026-12-01',
      info: 'nach Frei · heute Frühschicht',
      inhalt: {
        'aufmacher': {'titel': 'Kurzer Aufmacher', 'unterzeile': 'Nur wenig los', 'text': 'Ein Absatz. ' * 40, 'quellen': ['NDR'], 'ids': [0]},
        'rubriken': [],
        'kurz_notiert': ['Eins', 'Zwei'],
        'gute_nachricht': null,
        'gruss': 'Guten Morgen!',
        'comic': {
          'titel': 'Der verlegte Hut',
          'bilder': [
            {'szene': 'Auf der Wache', 'zuerst': 'inspektor', 'inspektor': 'Plump, haben Sie meinen Hut gesehen?', 'wachtmeister': 'Nein, Herr Inspektor!', 'stimmung': 'aergerlich'},
            {'szene': 'Suche', 'zuerst': 'wachtmeister', 'inspektor': '', 'wachtmeister': 'Ich suche überall – sogar im Kaffee!', 'stimmung': 'staunend'},
            {'szene': 'Ein Verdacht', 'zuerst': 'inspektor', 'inspektor': 'Was ist das auf Ihrem Kopf?', 'wachtmeister': 'Mein Helm, wie immer.', 'stimmung': 'ruhig'},
            {'szene': 'Die Lösung', 'zuerst': 'wachtmeister', 'inspektor': 'Darunter, Plump. Darunter.', 'wachtmeister': 'Ach! Deshalb war mir so warm.', 'stimmung': 'froh'},
          ],
        },
      },
      meldungen: [for (var i = 0; i < 120; i++) {'id': i, 'titel': 'Weitere Meldung Nummer $i aus der Region', 'quelle': 'NDR', 'link': ''}],
      seiten: 3,
    );
    final pdf = await ausgabeAlsPdf(Ausgabe.fromJson(jsonDecode(a.alsText()) as Map), Einstellungen(leser: 'Klaas'));
    ablegen('kurz.pdf', pdf);
    // Nachrichten + Börsenschule ergeben zusammen mindestens 3 Seiten, dazu die Rätselseite
    expect(seitenZahl(pdf), greaterThanOrEqualTo(mindestSeiten + 1));
    final modern = await ausgabeAlsPdf(a, Einstellungen(stil: 'modern'));
    ablegen('modern.pdf', modern);
    expect(seitenZahl(modern), greaterThanOrEqualTo(2));
  });

  test('PDF: lange Ausgabe bleibt lang, Rätselseite hängt hinten an', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final text = List.filled(50, 'Der Rat der Stadt hat am Abend lange über den Haushalt beraten.').join(' ');
    final a = Ausgabe(
      erstellt: DateTime(2026, 12, 2, 7),
      datum: '2026-12-02',
      info: 'x',
      inhalt: {
        'aufmacher': {'titel': 'A', 'unterzeile': '', 'text': text, 'quellen': [], 'ids': []},
        'rubriken': [
          for (var r = 0; r < 5; r++)
            {'name': 'Rubrik $r', 'artikel': [for (var n = 0; n < 4; n++) {'titel': 'T $n', 'text': '$text\n$text', 'quellen': [], 'ids': []}]},
        ],
        'kurz_notiert': [],
        'gruss': '',
      },
      meldungen: [for (var i = 0; i < 50; i++) {'id': i, 'titel': 'M $i', 'quelle': 'q', 'link': ''}],
    );
    final pdf = await ausgabeAlsPdf(a, Einstellungen());
    ablegen('lang.pdf', pdf);
    expect(seitenZahl(pdf), greaterThan(5));
  });

  test('Wegstreichen: Fotos gehen an Gemini, Ergebnis wird gelesen', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Map anfrage;
    final client = MockClient((r) async {
      anfrage = jsonDecode(r.body) as Map;
      expect(r.url.path, contains(':generateContent'));
      final antwort = {
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': jsonEncode({'gestrichen': [{'titel': 'Transfer-Poker um Stürmer', 'thema': 'Fußball-Transfergerüchte'}]})},
              ],
            },
          },
        ],
      };
      return http.Response.bytes(utf8.encode(jsonEncode(antwort)), 200);
    });
    final a = Ausgabe(
      erstellt: DateTime(2026, 12, 1),
      datum: '2026-12-01',
      info: '',
      inhalt: {
        'aufmacher': {'titel': 'Haushalt beschlossen'},
        'rubriken': [
          {'name': 'Sport', 'artikel': [{'titel': 'Transfer-Poker um Stürmer'}]},
        ],
      },
      meldungen: [],
    );
    final g = await erkenneGestrichene(
        e: Einstellungen(modell: 'gemini', geminiKey: 'AIza-test'),
        ausgabe: a,
        fotos: [Uint8List.fromList([1, 2, 3])],
        client: client);
    expect(g.single.thema, 'Fußball-Transfergerüchte');
    final teile = (anfrage['contents'] as List).first['parts'] as List;
    expect(teile.first['inlineData']['mimeType'], 'image/jpeg');
    expect(teile.last['text'], contains('- Transfer-Poker um Stürmer'));
    expect(() => erkenneGestrichene(e: Einstellungen(modell: 'aus'), ausgabe: a, fotos: [Uint8List(1)]), throwsA(isA<KiFehler>()));
  });

  test('KI-Auftrag: Rätsel im Schema, gestrichene Artikel im Auftrag', () {
    expect((schema['required'] as List), containsAll(['krimi', 'comic']));
    expect(system, contains('Wachtmeister Plump'));
    final t = auftragText(
        meldungen: [Meldung(rubrik: 'r', quelle: 'q', titel: 't', text: '', link: '')],
        seiten: 3,
        situation: 's',
        rubriken: ['r'],
        interessen: [],
        wenigerDavon: [],
        gestrichen: ['Transfer-Poker']);
    expect(t, contains('durchgestrichen'));
    expect(t, contains('3000 Wörter'));
  });
}
