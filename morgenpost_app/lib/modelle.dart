import 'dart:convert';

import 'package:flutter/material.dart';

/// Schichtarten. "frei" = kein Eintrag im Kalender.
const schichtCodes = ['F', 'S', 'N', 'frei'];
const schichtNamen = {
  'F': 'Frühschicht',
  'S': 'Spätschicht',
  'N': 'Nachtschicht',
  'frei': 'Frei',
};
const schichtFarben = {
  'F': Color(0xFFE8A317),
  'S': Color(0xFF3B7DD8),
  'N': Color(0xFF6B4FA8),
  'frei': Color(0x00000000),
};

String googleNewsUrl(String thema) =>
    'https://news.google.com/rss/search?q=${Uri.encodeQueryComponent(thema)}&hl=de&gl=DE&ceid=DE:de';

/// Eine Nachrichtenquelle: RSS-/Atom-Adresse oder Suchbegriff (Google News).
class Feed {
  Feed({required this.name, this.url, this.thema, this.sprache});

  String name;
  final String? url;
  final String? thema;
  final String? sprache;

  String get adresse => url ?? googleNewsUrl(thema ?? '');
  String get schluessel => url ?? 'thema:${thema ?? ''}';
  bool get istThema => url == null;
  String get beschreibung =>
      url ?? 'Google-News-Suche: „${thema ?? ''}“';

  Map<String, dynamic> toJson() => {
        'name': name,
        if (url != null) 'url': url,
        if (thema != null) 'thema': thema,
        if (sprache != null) 'sprache': sprache,
      };

  static Feed? fromJson(Object? j) {
    if (j is! Map) return null;
    final url = (j['url'] as String?)?.trim();
    final thema = (j['thema'] as String?)?.trim();
    if ((url == null || url.isEmpty) && (thema == null || thema.isEmpty)) {
      return null;
    }
    return Feed(
      name: (j['name'] as String?) ?? (url ?? thema!),
      url: (url == null || url.isEmpty) ? null : url,
      thema: (url == null || url.isEmpty) ? thema : null,
      sprache: j['sprache'] as String?,
    );
  }

  Feed kopie() => Feed(name: name, url: url, thema: thema, sprache: sprache);
}

class Rubrik {
  Rubrik({required this.name, List<Feed>? feeds}) : feeds = feeds ?? [];

  String name;
  final List<Feed> feeds;

  Map<String, dynamic> toJson() =>
      {'name': name, 'feeds': feeds.map((f) => f.toJson()).toList()};

  static Rubrik fromJson(Map j) => Rubrik(
        name: (j['name'] as String?) ?? 'Rubrik',
        feeds: ((j['feeds'] as List?) ?? [])
            .map(Feed.fromJson)
            .whereType<Feed>()
            .toList(),
      );
}

/// Jede Ausgabe hat mindestens so viele DIN-A4-Seiten Nachrichten –
/// dazu kommt immer die Rätselseite (Schach, Comic, Krimi).
const mindestSeiten = 3;
const hoechstSeiten = 5;

/// Druckregel: die erste passende Regel bestimmt Uhrzeit und Umfang.
class Regel {
  Regel({this.vorher, this.heute, required this.stunde, required this.minute, required this.seiten});

  /// Schicht am Vortag (null = egal)
  String? vorher;

  /// Schicht an diesem Tag (null = egal)
  String? heute;
  int stunde;
  int minute;

  /// Umfang in DIN-A4-Seiten Nachrichten (3–5), ohne die Rätselseite
  int seiten;

  bool passt(String vorherSchicht, String heuteSchicht) =>
      (vorher == null || vorher == vorherSchicht) &&
      (heute == null || heute == heuteSchicht);

  String get uhrzeit =>
      '${stunde.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'vorher': vorher,
        'heute': heute,
        'stunde': stunde,
        'minute': minute,
        'seiten': seiten,
      };

  static Regel fromJson(Map j) => Regel(
        vorher: j['vorher'] as String?,
        heute: j['heute'] as String?,
        stunde: (j['stunde'] as num?)?.toInt() ?? 8,
        minute: (j['minute'] as num?)?.toInt() ?? 0,
        seiten: ((j['seiten'] as num?)?.toInt() ?? mindestSeiten).clamp(mindestSeiten, hoechstSeiten),
      );
}

List<Regel> standardRegeln() => [
      Regel(heute: 'F', stunde: 4, minute: 20, seiten: 3),
      Regel(vorher: 'N', stunde: 13, minute: 0, seiten: 3),
      Regel(vorher: 'S', stunde: 9, minute: 15, seiten: 3),
      Regel(heute: 'S', stunde: 8, minute: 30, seiten: 3),
      Regel(heute: 'N', stunde: 9, minute: 30, seiten: 3),
      Regel(stunde: 8, minute: 0, seiten: 4),
    ];

List<Rubrik> standardRubriken() => [
      Rubrik(name: 'Deutschland & Welt', feeds: [
        Feed(name: 'tagesschau', url: 'https://www.tagesschau.de/index~rss2.xml'),
        Feed(name: 'Deutschlandfunk', url: 'https://www.deutschlandfunk.de/nachrichten-100.rss'),
      ]),
      Rubrik(name: 'Wirtschaft', feeds: [
        Feed(name: 'tagesschau Wirtschaft', url: 'https://www.tagesschau.de/wirtschaft/index~rss2.xml'),
      ]),
      Rubrik(name: 'Technik & Wissen', feeds: [
        Feed(name: 'heise online', url: 'https://www.heise.de/rss/heise-top-atom.xml'),
        Feed(name: 'tagesschau Wissen', url: 'https://www.tagesschau.de/wissen/index~rss2.xml'),
      ]),
      Rubrik(name: 'Polizeiberichte', feeds: [
        Feed(name: 'Polizeiinspektion Osnabrück', url: 'https://www.presseportal.de/rss/dienststelle_104236.rss2'),
        Feed(name: 'Polizei Braunschweig', url: 'https://www.presseportal.de/rss/dienststelle_11554.rss2'),
        Feed(name: 'Polizei Bremen', url: 'https://www.presseportal.de/rss/dienststelle_35235.rss2'),
      ]),
      Rubrik(name: 'Sport', feeds: [
        Feed(name: 'sportschau', url: 'https://www.sportschau.de/index~rss2.xml'),
      ]),
    ];

const kiModelle = {
  'claude-opus-5-5': 'Claude Opus 5.5 – beste Texte (ca. 20–35 Cent pro Ausgabe)',
  'claude-haiku-5-5': 'Claude Haiku 5.5 – günstig (unter 1 Cent pro Ausgabe)',
  'gemini': 'Google Gemini – kostenlos (eigener Schlüssel von Google)',
  'aus': 'Ohne KI – nur Schlagzeilen und Anrisstexte',
};

class Einstellungen {
  Einstellungen({
    this.titel = 'Die Morgenpost',
    this.leser = '',
    this.apiKey = '',
    this.modell = 'claude-opus-5-5',
    this.wetterOrt = '',
    this.breite,
    this.laenge,
    this.benachrichtigung = true,
    this.stil = 'alt',
    this.geminiKey = '',
    this.geminiModell = 'gemini-3.8-flash',
    this.zustellung = 'app',
    this.drucker = '',
    this.druckerName = '',
    this.duplex = true,
  });

  String titel;
  String leser;
  String apiKey;
  String modell;
  String wetterOrt;
  double? breite;
  double? laenge;
  bool benachrichtigung;

  /// 'alt' = Zeitungsblatt um 1890 (Fraktur, drei Spalten), 'modern' = schlicht
  String stil;

  /// Schlüssel aus Google AI Studio (für modell == 'gemini')
  String geminiKey;
  String geminiModell;

  /// Was jeden Morgen mit der fertigen Ausgabe passiert:
  /// 'app' = nur in der App, 'datei' = zusätzlich als PDF in Download/Morgenpost,
  /// 'drucker' = an den Netzwerkdrucker schicken (und als Datei ablegen).
  String zustellung;

  /// Adresse des Netzwerkdruckers (IP, Name oder ipp://…/ipp/print)
  String drucker;

  /// Name des Druckers (Hersteller/Modell), um ihn nach einem IP-Wechsel wiederzufinden
  String druckerName;
  bool duplex;

  bool get istGemini => modell == 'gemini';
  bool get mitKi => modell != 'aus' && (istGemini ? geminiKey : apiKey).trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'titel': titel,
        'leser': leser,
        'apiKey': apiKey,
        'modell': modell,
        'wetterOrt': wetterOrt,
        'breite': breite,
        'laenge': laenge,
        'benachrichtigung': benachrichtigung,
        'stil': stil,
        'geminiKey': geminiKey,
        'geminiModell': geminiModell,
        'zustellung': zustellung,
        'drucker': drucker,
        'druckerName': druckerName,
        'duplex': duplex,
      };

  static Einstellungen fromJson(Map j) => Einstellungen(
        titel: (j['titel'] as String?) ?? 'Die Morgenpost',
        leser: (j['leser'] as String?) ?? '',
        apiKey: (j['apiKey'] as String?) ?? '',
        modell: kiModelle.containsKey(j['modell']) ? j['modell'] as String : 'claude-opus-5-5',
        wetterOrt: (j['wetterOrt'] as String?) ?? '',
        breite: (j['breite'] as num?)?.toDouble(),
        laenge: (j['laenge'] as num?)?.toDouble(),
        benachrichtigung: (j['benachrichtigung'] as bool?) ?? true,
        stil: j['stil'] == 'modern' ? 'modern' : 'alt',
        geminiKey: (j['geminiKey'] as String?) ?? '',
        geminiModell: ((j['geminiModell'] as String?) ?? '').trim().isEmpty
            ? 'gemini-3.8-flash'
            : (j['geminiModell'] as String).trim(),
        zustellung: const ['app', 'datei', 'drucker'].contains(j['zustellung']) ? j['zustellung'] as String : 'app',
        drucker: (j['drucker'] as String?) ?? '',
        druckerName: (j['druckerName'] as String?) ?? '',
        duplex: (j['duplex'] as bool?) ?? true,
      );
}

/// Eine fertige Ausgabe (wird als JSON-Datei gespeichert).
class Ausgabe {
  Ausgabe({
    required this.erstellt,
    required this.datum,
    required this.info,
    required this.inhalt,
    required this.meldungen,
    this.wetter,
    this.ohneKi = false,
    this.hinweis,
    this.nummer = 1,
    this.vorschau = false,
    this.seiten = mindestSeiten,
  });

  /// Geplanter Umfang in Seiten Nachrichten (ohne Rätselseite)
  final int seiten;

  /// Von Claude im Chat zusammengestellte Probe-Ausgabe: zählt nicht als
  /// echte Ausgabe (blockiert also nicht die automatische Zeitung).
  final bool vorschau;

  final DateTime erstellt;

  /// Laufende Nummer der Ausgabe ("Nr. 37")
  final int nummer;

  /// Tag, für den die Ausgabe gilt (yyyy-mm-dd)
  final String datum;
  final String info;

  /// Zeitungsinhalt im Format des KI-Schemas (aufmacher, rubriken, …)
  final Map<String, dynamic> inhalt;

  /// Rohmeldungen mit Nummer -> für Links zum Originalartikel
  final List<Map<String, dynamic>> meldungen;
  final Map<String, dynamic>? wetter;
  final bool ohneKi;
  final String? hinweis;

  String get dateiname {
    String z(int v) => v.toString().padLeft(2, '0');
    return 'ausgabe_${datum}_${z(erstellt.hour)}${z(erstellt.minute)}${z(erstellt.second)}.json';
  }

  List<Map<String, dynamic>> quellenZu(List<dynamic>? ids) {
    if (ids == null) return [];
    final out = <Map<String, dynamic>>[];
    for (final id in ids) {
      final m = meldungen.where((m) => m['id'] == id);
      if (m.isNotEmpty) out.add(m.first);
    }
    return out;
  }

  Map<String, dynamic> toJson() => {
        'erstellt': erstellt.toIso8601String(),
        'datum': datum,
        'info': info,
        'inhalt': inhalt,
        'meldungen': meldungen,
        'wetter': wetter,
        'ohneKi': ohneKi,
        'hinweis': hinweis,
        'nummer': nummer,
        'vorschau': vorschau,
        'seiten': seiten,
      };

  static Ausgabe fromJson(Map j) => Ausgabe(
        erstellt: DateTime.parse(j['erstellt'] as String),
        datum: j['datum'] as String,
        info: (j['info'] as String?) ?? '',
        inhalt: Map<String, dynamic>.from(j['inhalt'] as Map),
        meldungen: ((j['meldungen'] as List?) ?? [])
            .map((m) => Map<String, dynamic>.from(m as Map))
            .toList(),
        wetter: j['wetter'] == null ? null : Map<String, dynamic>.from(j['wetter'] as Map),
        ohneKi: (j['ohneKi'] as bool?) ?? false,
        hinweis: j['hinweis'] as String?,
        nummer: (j['nummer'] as num?)?.toInt() ?? 1,
        vorschau: (j['vorschau'] as bool?) ?? false,
        seiten: ((j['seiten'] as num?)?.toInt() ?? mindestSeiten).clamp(mindestSeiten, hoechstSeiten),
      );

  String alsText() => jsonEncode(toJson());
}

String isoDatum(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const wochentage = ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'];
const monate = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];

String langesDatum(DateTime d) => '${wochentage[d.weekday - 1]}, ${d.day}. ${monate[d.month - 1]} ${d.year}';
String kurzesDatum(DateTime d) =>
    '${wochentage[d.weekday - 1].substring(0, 2)} ${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.';
String uhrzeit(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
