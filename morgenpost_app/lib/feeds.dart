import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import 'modelle.dart';

const _userAgent = 'Mozilla/5.0 (Android; Morgenpost RSS-Leser)';
const maxProFeed = 15;

class Meldung {
  Meldung({
    required this.rubrik,
    required this.quelle,
    required this.titel,
    required this.text,
    required this.link,
    this.zeit,
    this.sprache,
    this.bild,
  });

  final String rubrik;
  final String quelle;
  final String titel;
  final String text;
  final String link;
  final DateTime? zeit;
  final String? sprache;

  /// Adresse eines Bildes zum Artikel (aus media:content, enclosure oder <img>)
  final String? bild;
}

class FeedErgebnis {
  FeedErgebnis(this.titel, this.eintraege);
  final String titel;
  final List<Meldung> eintraege;
}

// ------------------------------------------------------------------ Text

const _entities = {
  'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': ' ',
  'auml': 'ä', 'ouml': 'ö', 'uuml': 'ü', 'Auml': 'Ä', 'Ouml': 'Ö', 'Uuml': 'Ü',
  'szlig': 'ß', 'ndash': '–', 'mdash': '—', 'hellip': '…', 'bdquo': '„',
  'ldquo': '“', 'rdquo': '”', 'lsquo': '‘', 'rsquo': '’', 'sbquo': '‚', 'euro': '€',
  'eacute': 'é', 'egrave': 'è', 'aacute': 'á', 'agrave': 'à', 'ccedil': 'ç',
};

String bereinige(String? roh) {
  if (roh == null) return '';
  var t = roh.replaceAll(RegExp(r'<[^>]*>'), ' ');
  t = t.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'), (m) {
    final c = m[1]!;
    if (c.startsWith('#x')) return String.fromCharCode(int.tryParse(c.substring(2), radix: 16) ?? 32);
    if (c.startsWith('#')) return String.fromCharCode(int.tryParse(c.substring(1)) ?? 32);
    return _entities[c] ?? m[0]!;
  });
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

// ------------------------------------------------------------------ Datum

const _monate = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};
const _zonen = {
  'GMT': 0, 'UT': 0, 'UTC': 0, 'Z': 0, 'CET': 60, 'CEST': 120, 'MEZ': 60, 'MESZ': 120,
  'EST': -300, 'EDT': -240, 'CST': -360, 'CDT': -300, 'PST': -480, 'PDT': -420, 'BST': 60,
};

/// Liest RSS-Datumsangaben (RFC 822, z. B. "Sat, 28 Nov 2026 13:05:00 +0100")
/// und ISO 8601 (Atom).
DateTime? leseDatum(String? roh) {
  if (roh == null) return null;
  final s = roh.trim();
  if (s.isEmpty) return null;
  final iso = DateTime.tryParse(s);
  if (iso != null) return iso.toUtc();
  final m = RegExp(r'(\d{1,2})\s+([A-Za-z]{3})[a-z]*\.?\s+(\d{2,4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{4}|[A-Za-z]{1,4})?')
      .firstMatch(s);
  if (m == null) return null;
  final monat = _monate[m[2]!.toLowerCase()];
  if (monat == null) return null;
  var jahr = int.parse(m[3]!);
  if (jahr < 100) jahr += 2000;
  var t = DateTime.utc(jahr, monat, int.parse(m[1]!), int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6] ?? '0'));
  final zone = m[7];
  var versatz = 0;
  if (zone != null) {
    if (zone.startsWith('+') || zone.startsWith('-')) {
      final v = int.parse(zone.substring(1, 3)) * 60 + int.parse(zone.substring(3, 5));
      versatz = zone.startsWith('-') ? -v : v;
    } else {
      versatz = _zonen[zone.toUpperCase()] ?? 0;
    }
  }
  t = t.subtract(Duration(minutes: versatz));
  return t;
}

// ------------------------------------------------------------------ Parser

String _text(XmlElement e, String name) {
  final k = e.findElements(name);
  return k.isEmpty ? '' : k.first.innerText;
}

String? _kind(XmlElement e, List<String> namen) {
  for (final n in namen) {
    final k = e.childElements.where((c) => c.name.qualified == n || c.name.local == n);
    if (k.isNotEmpty && k.first.innerText.trim().isNotEmpty) return k.first.innerText;
  }
  return null;
}

final _bildEndung = RegExp(r'\.(jpe?g|png|webp|gif)(\?|$)', caseSensitive: false);
final _imgTag = RegExp(r'''<img[^>]+src\s*=\s*["']([^"']+)["']''', caseSensitive: false);

/// Bild zum Eintrag: media:content/thumbnail, enclosure, Atom-Link oder erstes <img> im Text.
String? bildAdresse(XmlElement e) {
  bool istBild(XmlElement k, String url) {
    final typ = (k.getAttribute('type') ?? '').toLowerCase();
    final medium = (k.getAttribute('medium') ?? '').toLowerCase();
    return typ.startsWith('image/') || medium == 'image' || (typ.isEmpty && medium.isEmpty && _bildEndung.hasMatch(url));
  }

  String? gross;
  var breite = -1;
  for (final k in e.descendantElements) {
    final n = k.name.local;
    final url = (k.getAttribute('url') ?? (n == 'link' && k.getAttribute('rel') == 'enclosure' ? k.getAttribute('href') : null) ?? '').trim();
    if (!url.startsWith('http')) continue;
    if (n == 'content' || n == 'thumbnail' || n == 'enclosure' || n == 'link') {
      if (!istBild(k, url) && n != 'thumbnail') continue;
      final w = int.tryParse(k.getAttribute('width') ?? '') ?? (n == 'thumbnail' ? 0 : 1);
      if (w > breite) {
        breite = w;
        gross = url;
      }
    }
  }
  if (gross != null) return gross.replaceAll('&amp;', '&');
  for (final n in ['content:encoded', 'description', 'content', 'summary']) {
    final t = _kind(e, [n]);
    final m = t == null ? null : _imgTag.firstMatch(t);
    if (m != null && m.group(1)!.startsWith('http')) return m.group(1)!.replaceAll('&amp;', '&');
  }
  return null;
}

/// Längster Inhalt aus mehreren Feldern (Volltext statt Anriss, wenn vorhanden).
String _laengster(XmlElement e, List<String> namen) {
  var best = '';
  for (final n in namen) {
    final t = _kind(e, [n]) ?? '';
    if (t.length > best.length) best = t;
  }
  return best;
}

/// Zerlegt einen RSS-2.0-, RSS-1.0- oder Atom-Feed.
FeedErgebnis parseFeed(String xml, {required Feed feed, required String rubrik}) {
  final doc = XmlDocument.parse(xml);
  final wurzel = doc.rootElement;
  final atom = wurzel.name.local == 'feed';
  final eintraege = <Meldung>[];
  var feedTitel = '';

  if (atom) {
    feedTitel = bereinige(_text(wurzel, 'title'));
    for (final e in wurzel.findElements('entry')) {
      final links = e.findElements('link').toList();
      final link = links.firstWhere(
        (l) => (l.getAttribute('rel') ?? 'alternate') == 'alternate',
        orElse: () => links.isEmpty ? XmlElement(XmlName('link')) : links.first,
      );
      eintraege.add(_meldung(
        feed: feed,
        rubrik: rubrik,
        titel: _text(e, 'title'),
        text: _laengster(e, ['content', 'summary']),
        link: link.getAttribute('href') ?? '',
        zeit: leseDatum(_kind(e, ['published', 'updated'])),
        medium: null,
        bild: bildAdresse(e),
      ));
    }
  } else {
    final kanal = wurzel.findElements('channel');
    if (kanal.isNotEmpty) feedTitel = bereinige(_text(kanal.first, 'title'));
    for (final e in doc.findAllElements('item')) {
      eintraege.add(_meldung(
        feed: feed,
        rubrik: rubrik,
        titel: _text(e, 'title'),
        text: _laengster(e, ['content:encoded', 'description', 'summary']),
        link: _kind(e, ['link', 'guid']) ?? '',
        zeit: leseDatum(_kind(e, ['pubDate', 'dc:date', 'date'])),
        medium: _kind(e, ['source']),
        bild: bildAdresse(e),
      ));
    }
  }
  return FeedErgebnis(feedTitel, eintraege.where((m) => m.titel.isNotEmpty).toList());
}

Meldung _meldung({
  required Feed feed,
  required String rubrik,
  required String titel,
  required String text,
  required String link,
  required DateTime? zeit,
  required String? medium,
  String? bild,
}) {
  var t = bereinige(titel);
  var quelle = feed.name;
  if (feed.istThema) {
    // Google News: "Schlagzeile - Medium" und <source>Medium</source>
    final m = bereinige(medium);
    quelle = m.isNotEmpty ? m : 'Google News';
    if (m.isNotEmpty && t.endsWith(' - $m')) t = t.substring(0, t.length - m.length - 3);
  }
  var x = bereinige(text);
  if (x == t) x = '';
  if (x.length > 1500) x = '${x.substring(0, 1500)}…';
  return Meldung(
    rubrik: rubrik,
    quelle: quelle,
    titel: t,
    text: x,
    link: link.trim(),
    zeit: zeit,
    sprache: feed.sprache,
    bild: bild,
  );
}

// ------------------------------------------------------------------ Laden

String _dekodiere(http.Response r) {
  final kopf = (r.headers['content-type'] ?? '').toLowerCase();
  final anfang = latin1.decode(r.bodyBytes.take(200).toList(), allowInvalid: true).toLowerCase();
  final latin = kopf.contains('iso-8859-1') || anfang.contains('encoding="iso-8859-1"') ||
      anfang.contains("encoding='iso-8859-1'") || anfang.contains('windows-1252');
  return latin ? latin1.decode(r.bodyBytes, allowInvalid: true) : utf8.decode(r.bodyBytes, allowMalformed: true);
}

Future<FeedErgebnis> ladeFeed(Feed feed, {String rubrik = '', http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final r = await c
        .get(Uri.parse(feed.adresse), headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('Server antwortet mit Fehler ${r.statusCode}');
    try {
      return parseFeed(_dekodiere(r), feed: feed, rubrik: rubrik);
    } on XmlException {
      throw Exception('Unter dieser Adresse liegt kein RSS-/Atom-Feed');
    }
  } on TimeoutException {
    throw Exception('Keine Antwort (Zeitüberschreitung)');
  } finally {
    if (client == null) c.close();
  }
}

/// Holt alle Meldungen seit [seit], doppelte Schlagzeilen werden entfernt.
Future<List<Meldung>> holeMeldungen(
  List<Rubrik> rubriken,
  DateTime seit, {
  void Function(int fertig, int gesamt)? fortschritt,
  void Function(Feed feed, Object fehler)? beiFehler,
  http.Client? client,
}) async {
  final aufgaben = <(Rubrik, Feed)>[for (final r in rubriken) for (final f in r.feeds) (r, f)];
  var fertig = 0;
  final eigener = client == null;
  client ??= http.Client();
  try {
    final ergebnisse = await Future.wait(aufgaben.map((a) async {
      try {
        return (await ladeFeed(a.$2, rubrik: a.$1.name, client: client)).eintraege;
      } catch (e) {
        beiFehler?.call(a.$2, e);
        return <Meldung>[];
      } finally {
        fortschritt?.call(++fertig, aufgaben.length);
      }
    }));
    final gesehen = <String>{};
    final alle = <Meldung>[];
    for (final liste in ergebnisse) {
      var n = 0;
      for (final m in liste) {
        final key = m.titel.toLowerCase();
        final schluessel = key.length > 80 ? key.substring(0, 80) : key;
        if (m.zeit != null && m.zeit!.isBefore(seit)) continue;
        if (!gesehen.add(schluessel)) continue;
        alle.add(m);
        if (++n >= maxProFeed) break;
      }
    }
    return alle;
  } finally {
    if (eigener) client.close();
  }
}
