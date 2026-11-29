/// Rätselseite (letzte Seite jeder Ausgabe): Schachaufgabe, Comic und
/// Kriminalrätsel. Comic und Krimi schreibt die KI jeden Tag neu; ohne KI
/// (oder wenn etwas fehlt) kommen sie aus der eingebauten Sammlung.
library;

import 'schach.dart';

class Krimi {
  Krimi({required this.titel, required this.text, required this.frage, required this.loesung});
  final String titel, text, frage, loesung;

  static Krimi? fromJson(Object? j) {
    if (j is! Map) return null;
    String f(String k) => (j[k] ?? '').toString().trim();
    if (f('text').isEmpty || f('frage').isEmpty || f('loesung').isEmpty) return null;
    return Krimi(titel: f('titel'), text: f('text'), frage: f('frage'), loesung: f('loesung'));
  }
}

/// Stimmung der beiden Figuren in einem Bild – bestimmt Gesicht und Haltung.
const stimmungen = ['ruhig', 'froh', 'staunend', 'aergerlich'];

class ComicBild {
  ComicBild({required this.szene, this.inspektor = '', this.wachtmeister = '', this.stimmung = 'ruhig', this.zuerst = 'inspektor'});

  /// kurze Bildunterschrift / Ort ("Am Tatort")
  final String szene;

  /// Sprechblasen; leer = die Figur schweigt
  final String inspektor, wachtmeister;
  final String stimmung;

  /// Wer zuerst spricht ('inspektor' oder 'wachtmeister') – dessen Blase steht oben.
  final String zuerst;

  static ComicBild? fromJson(Object? j) {
    if (j is! Map) return null;
    String f(String k) => (j[k] ?? '').toString().trim();
    if (f('inspektor').isEmpty && f('wachtmeister').isEmpty) return null;
    return ComicBild(
      szene: f('szene'),
      inspektor: f('inspektor'),
      wachtmeister: f('wachtmeister'),
      stimmung: stimmungen.contains(f('stimmung')) ? f('stimmung') : 'ruhig',
      zuerst: f('zuerst') == 'wachtmeister' ? 'wachtmeister' : 'inspektor',
    );
  }
}

class Comic {
  Comic({required this.titel, required this.bilder});
  final String titel;
  final List<ComicBild> bilder;

  static Comic? fromJson(Object? j) {
    if (j is! Map) return null;
    final bilder = ((j['bilder'] as List?) ?? []).map(ComicBild.fromJson).whereType<ComicBild>().toList();
    if (bilder.length < 4) return null;
    return Comic(titel: (j['titel'] ?? '').toString().trim(), bilder: bilder.take(4).toList());
  }
}

class RaetselInhalt {
  RaetselInhalt({required this.krimi, required this.comic, required this.schach});
  final Krimi krimi;
  final Comic comic;
  final Schachaufgabe schach;
}

int _tagNr(DateTime tag) => DateTime.utc(tag.year, tag.month, tag.day).difference(DateTime.utc(2026)).inDays;

/// Rätsel einer Ausgabe aus dem gespeicherten Inhalt – fehlende Teile aus der Sammlung.
RaetselInhalt raetselInhalt(Map inhalt, DateTime tag) => RaetselInhalt(
      krimi: Krimi.fromJson(inhalt['krimi']) ?? krimiSammlung[_tagNr(tag) % krimiSammlung.length],
      comic: Comic.fromJson(inhalt['comic']) ?? comicSammlung[_tagNr(tag) % comicSammlung.length],
      schach: Schachaufgabe.fromJson(inhalt['schach']) ?? sammlungFuer(tag),
    );

// --------------------------------------------------------------------------- KI-Auftrag

/// Zusatz zum JSON-Schema (claude.dart) – Krimi und Comic.
const raetselSchema = {
  'krimi': {
    'type': 'object',
    'properties': {
      'titel': {'type': 'string'},
      'text': {'type': 'string'},
      'frage': {'type': 'string'},
      'loesung': {'type': 'string'},
    },
    'required': ['titel', 'text', 'frage', 'loesung'],
    'additionalProperties': false,
  },
  'comic': {
    'type': 'object',
    'properties': {
      'titel': {'type': 'string'},
      'bilder': {
        'type': 'array',
        'items': {
          'type': 'object',
          'properties': {
            'szene': {'type': 'string'},
            'inspektor': {'type': 'string'},
            'wachtmeister': {'type': 'string'},
            'stimmung': {'type': 'string', 'enum': stimmungen},
            'zuerst': {'type': 'string', 'enum': ['inspektor', 'wachtmeister']},
          },
          'required': ['szene', 'zuerst', 'inspektor', 'wachtmeister', 'stimmung'],
          'additionalProperties': false,
        },
      },
    },
    'required': ['titel', 'bilder'],
    'additionalProperties': false,
  },
};

const raetselAuftrag = '''
Zusätzlich für die Rätselseite (frei erfunden, NICHT aus den Meldungen, keine echten Personen):
- "krimi": ein kurzes, faires Kriminalrätsel zum Mitraten im Stil um 1890 (Gaslicht, Kutschen, \
Telegramme). 180–260 Wörter "text", danach "frage" (z. B. "Wer lügt – und woran erkennst du es?"). \
Alle nötigen Hinweise stehen im Text, die Lösung folgt logisch aus EINEM Detail. "loesung": 2–3 Sätze. \
Jeden Tag ein neuer Fall mit neuen Namen.
- "comic": ein lustiger Comicstreifen aus genau 4 Bildern mit den zwei festen Figuren \
"Inspektor Grübel" (lang, klug, etwas eitel) und "Wachtmeister Plump" (rund, gutmütig, tollpatschig). \
Pro Bild: "szene" (2–5 Wörter, z. B. "Auf der Wache"), "inspektor" und "wachtmeister" = was sie sagen \
(höchstens 14 Wörter je Sprechblase, eine Figur darf auch schweigen = leerer Text), "stimmung" \
(ruhig, froh, staunend, aergerlich), "zuerst" = wer in diesem Bild zuerst spricht. Bild 4 ist die Pointe. Harmloser, freundlicher Witz – gern \
ein Wortspiel oder eine kleine Anspielung auf den Alltag.''';

// --------------------------------------------------------------------------- Sammlung

final krimiSammlung = <Krimi>[
  Krimi(
    titel: 'Der Herr mit den klaren Gläsern',
    text: 'Es war der kälteste Abend des Winters. Im Kontor des Tuchhändlers Brakel war die Kasse '
        'aufgebrochen worden, irgendwann zwischen sieben und acht Uhr. Inspektor Grübel ließ die drei '
        'Verdächtigen in das gut geheizte Büro bringen, in dem der Kanonenofen glühte.\n'
        'Der Buchhalter Lenz gab an, er habe den ganzen Abend oben in seiner Kammer gesessen und Briefe '
        'geschrieben. Die Köchin Martha schwor, sie sei in der Küche gewesen, was der Bäckerjunge bestätigte. '
        'Der dritte, ein Herr Severin mit goldener Brille, erklärte mit fester Stimme: „Ich habe eine geschlagene '
        'Stunde draußen an der Laterne gewartet, weil mich Herr Brakel um acht Uhr sprechen wollte. Eben erst bin '
        'ich hereingekommen, als Ihr Wachtmeister mich rief.“\n'
        'Grübel betrachtete den Mann lange. Severin rieb sich die Hände, als friere er noch, und putzte '
        'umständlich seine Brille, obwohl sie vollkommen klar war. Dann nickte der Inspektor Wachtmeister Plump zu.',
    frage: 'Wen ließ Grübel festnehmen – und warum?',
    loesung: 'Herrn Severin. Wer nach einer Stunde in der Winterkälte in ein warmes Zimmer tritt, dessen '
        'Brillengläser beschlagen sofort. Severins Gläser waren klar – er war also längst im warmen Haus gewesen.',
  ),
  Krimi(
    titel: 'Der Brief vom Sonntag',
    text: 'Im Haus des Kommerzienrats von Hagen war ein wertvoller Siegelring verschwunden. Der Diener '
        'Friedrich legte dem Inspektor einen zerknitterten Zettel vor. „Den fand ich am Sonntag, dem '
        'einunddreißigsten November, im Kamin“, sagte er. „Darauf steht, dass der Gärtner den Ring verkaufen will. '
        'Ich habe ihn aufgehoben, falls er wichtig wird.“\n'
        'Auf dem Zettel stand in ungelenker Schrift: „Morgen beim Pfandleiher, wie besprochen.“ Der Gärtner '
        'Wilhelm beteuerte, er könne kaum schreiben und habe den Ring nie gesehen. Die Zofe erzählte, Friedrich '
        'habe in letzter Zeit auffällig viel Geld für Zigarren ausgegeben.\n'
        'Wachtmeister Plump wollte den Gärtner schon abführen. Doch Grübel lächelte nur, zog seinen '
        'Taschenkalender hervor und blätterte darin.',
    frage: 'Warum glaubte Grübel dem Diener kein Wort?',
    loesung: 'Einen 31. November gibt es nicht – der November hat nur 30 Tage. Friedrich hat die Geschichte '
        'mit dem Zettel erfunden, um den Verdacht auf den Gärtner zu lenken.',
  ),
  Krimi(
    titel: 'Die neue Kerze',
    text: 'In der Nacht zum Dienstag wurde aus dem Museum am Domplatz eine kleine Bronzefigur gestohlen. '
        'Der Nachtwächter sah gegen elf Uhr einen Mann im grauen Mantel davoneilen. Ein solcher Mantel hängt '
        'im Flur des Studenten Albrecht, der gegenüber wohnt.\n'
        '„Ich war den ganzen Abend hier“, sagte Albrecht, als Grübel und Plump am Morgen an seine Tür klopften. '
        '„Bis nach Mitternacht habe ich bei Kerzenlicht über meinem Latein gesessen. Sehen Sie, dort steht noch '
        'der Leuchter.“ Auf dem Schreibtisch lagen aufgeschlagene Bücher, daneben ein Messingleuchter mit einer '
        'langen, schneeweißen Kerze, deren Docht noch nie gebrannt hatte. Im Zimmer gab es keine Gaslampe.\n'
        'Plump nickte beeindruckt: „So ein fleißiger junger Mann.“ Grübel strich sich nur über den Schnurrbart.',
    frage: 'Was verriet den Studenten?',
    loesung: 'Die Kerze war unbenutzt – der Docht war weiß und nie angezündet. Hätte Albrecht wirklich bis '
        'Mitternacht bei Kerzenlicht gelesen, wäre sie heruntergebrannt. Er war also nicht zu Hause.',
  ),
  Krimi(
    titel: 'Spuren im Neuschnee',
    text: 'Am Morgen fand man in der Villa Lindenhof die Vitrine mit den Silbermünzen leer. Laut der '
        'Wetterwarte hatte es am Vorabend von sechs bis genau zehn Uhr kräftig geschneit, danach war es klar '
        'und frostig.\n'
        'Der Neffe des Hausherrn, Konrad, war über Nacht zu Besuch. „Ich bin um neun Uhr angekommen und gleich '
        'zu Bett gegangen“, erklärte er. „Ich habe niemanden gesehen.“ Wachtmeister Plump untersuchte den Garten. '
        'Vom Tor zur Haustür führte eine einzige Spur aus Stiefelabdrücken, scharf und frisch, ohne eine Flocke '
        'darin. Die Abdrücke passten genau zu Konrads Stiefeln. Sonst gab es keine Spuren im Schnee.\n'
        '„Na also“, sagte Plump, „der junge Herr ist um neun gekommen, wie er sagt.“ – „Nicht so schnell“, '
        'antwortete Grübel.',
    frage: 'Was stimmt an Konrads Aussage nicht?',
    loesung: 'Wäre Konrad um neun Uhr gekommen, hätte es noch eine Stunde auf seine Spuren geschneit. Die '
        'Abdrücke waren aber scharf und ohne Schnee darin – er kam erst nach zehn Uhr, also gelogen.',
  ),
];

final comicSammlung = <Comic>[
  Comic(titel: 'Die heiße Spur', bilder: [
    ComicBild(szene: 'Im Garten', zuerst: 'wachtmeister', wachtmeister: 'Herr Inspektor, ich habe eine heiße Spur!', inspektor: 'Ausgezeichnet, Plump!', stimmung: 'froh'),
    ComicBild(szene: 'Ums Haus herum', wachtmeister: 'Fußabdrücke! Sie führen einmal ganz ums Haus.', inspektor: 'Und dann?'),
    ComicBild(szene: 'Noch einmal ums Haus', wachtmeister: 'Dann wieder ums Haus. Und noch mal. Und noch mal.', stimmung: 'staunend'),
    ComicBild(szene: 'Die Erkenntnis', inspektor: 'Plump … das sind IHRE Stiefel.', wachtmeister: 'Donnerwetter. Ich bin mir dicht auf den Fersen!', stimmung: 'aergerlich'),
  ]),
  Comic(titel: 'Der Kaffeediebstahl', bilder: [
    ComicBild(szene: 'Auf der Wache', inspektor: 'Plump, wer hat meinen Kaffee getrunken?', wachtmeister: 'Keine Ahnung, Herr Inspektor!', stimmung: 'aergerlich'),
    ComicBild(szene: 'Die Tasse', inspektor: 'Am Rand ist ein Schnurrbartabdruck.', wachtmeister: 'Das beweist gar nichts!'),
    ComicBild(szene: 'Ein Blick genügt', inspektor: 'Und Ihr Schnurrbart ist voller Milchschaum.', stimmung: 'staunend'),
    ComicBild(szene: 'Das Geständnis', zuerst: 'wachtmeister', wachtmeister: 'Ich … ermittle verdeckt. Im Milchschaum.', inspektor: 'Dann holen Sie verdeckt zwei neue Tassen.', stimmung: 'froh'),
  ]),
  Comic(titel: 'Der Spürhund', bilder: [
    ComicBild(szene: 'Vor der Wache', inspektor: 'Haben Sie den Spürhund dabei?', wachtmeister: 'Jawohl! Er hat sofort Witterung aufgenommen.', stimmung: 'froh'),
    ComicBild(szene: 'Quer durch die Stadt', zuerst: 'wachtmeister', wachtmeister: 'Er zieht wie verrückt zum Markt!', inspektor: 'Dort versteckt sich der Dieb!', stimmung: 'staunend'),
    ComicBild(szene: 'An der Wurstbude', inspektor: 'Plump. Das ist eine Wurstbude.', wachtmeister: 'Und da steht der Dieb – mit Senf!', stimmung: 'staunend'),
    ComicBild(szene: 'Auf der Wache', inspektor: 'Der Hund bekommt einen Orden.', wachtmeister: 'Er hätte lieber eine Bockwurst.', stimmung: 'froh'),
  ]),
  Comic(titel: 'Eine Frage der Zeit', bilder: [
    ComicBild(szene: 'Beim Frühstück', inspektor: 'Hier steht: Ein Dieb hat 500 Taschenuhren gestohlen.', wachtmeister: 'Sapperlot!'),
    ComicBild(szene: 'Nachdenklich', zuerst: 'wachtmeister', wachtmeister: 'Werden wir ihn fassen, Herr Inspektor?', inspektor: 'Gewiss, Plump.', stimmung: 'ruhig'),
    ComicBild(szene: 'Mit erhobenem Finger', inspektor: 'Das ist nur eine Frage der Zeit.', stimmung: 'froh'),
    ComicBild(szene: 'Stille', zuerst: 'wachtmeister', wachtmeister: 'Dann fragen wir ihn doch einfach. Er hat ja genug Uhren!', inspektor: '…', stimmung: 'aergerlich'),
  ]),
];
