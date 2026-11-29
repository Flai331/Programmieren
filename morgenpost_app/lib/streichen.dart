import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'claude.dart' show KiFehler;
import 'gemini.dart' show geminiErsatzModelle, geminiStandardModell, ohneAdditionalProperties;
import 'modelle.dart';
import 'protokoll.dart';

/// Gestrichene Artikel erkennen: Der Leser streicht auf dem Ausdruck Artikel
/// durch und fotografiert die Seiten. Die KI (Gemini oder Claude, beide können
/// Bilder lesen) sagt, welche Artikel gestrichen sind und welche Art von
/// Thema das ist. Die Themen landen bei „Bitte weniger davon“.
class Gestrichen {
  Gestrichen(this.titel, this.thema);
  final String titel;
  final String thema;
}

const streichSchema = {
  'type': 'object',
  'properties': {
    'gestrichen': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'titel': {'type': 'string'},
          'thema': {'type': 'string'},
        },
        'required': ['titel', 'thema'],
        'additionalProperties': false,
      },
    },
  },
  'required': ['gestrichen'],
  'additionalProperties': false,
};

/// Alle Überschriften der Ausgabe – damit die KI die Titel genau zuordnen kann.
List<String> artikelTitel(Ausgabe a) {
  final i = a.inhalt;
  return [
    if ((i['aufmacher'] as Map?)?['titel'] != null) (i['aufmacher'] as Map)['titel'].toString(),
    for (final r in ((i['rubriken'] as List?) ?? []).cast<Map>())
      for (final art in ((r['artikel'] as List?) ?? []).cast<Map>()) (art['titel'] ?? '').toString(),
    for (final k in ((i['kurz_notiert'] as List?) ?? [])) k.toString(),
    if ((i['gute_nachricht'] as Map?)?['titel'] != null) (i['gute_nachricht'] as Map)['titel'].toString(),
    for (final m in a.meldungen) (m['titel'] ?? '').toString(),
  ].where((t) => t.trim().isNotEmpty).toSet().toList();
}

String streichAuftrag(Ausgabe a) => '''
Die Fotos zeigen Seiten einer ausgedruckten Zeitung. Der Leser hat mit Stift Artikel durchgestrichen \
(Kreuz, Querstriche, Schraffur oder ein dickes X über dem Artikel). Diese Artikel will er nicht lesen.

Aufgabe: Liste NUR die durchgestrichenen Artikel auf. Nicht durchgestrichene Artikel, Unterstreichungen, \
Häkchen oder Randnotizen zählen nicht. Die Rätselseite ignorierst du.
- "titel": die Überschrift genau so, wie sie in der Liste unten steht (die am besten passende). \
Steht der Artikel nicht in der Liste, schreib die Überschrift vom Foto ab.
- "thema": in 2–5 Wörtern, welche ART von Artikel das ist, möglichst allgemein, damit die Zeitung \
künftig ähnliche Artikel weglässt (z. B. "Fußball-Transfergerüchte", "Promi-Klatsch", "Börsenkurse", \
"Unfälle im Ausland"). Kein konkretes Ereignis.
Ist nichts durchgestrichen, gib eine leere Liste zurück.

Überschriften dieser Ausgabe:
${artikelTitel(a).map((t) => '- $t').join('\n')}''';

List<Gestrichen> _lies(String text) {
  final j = jsonDecode(text);
  final liste = (j is Map ? j['gestrichen'] : null) as List? ?? [];
  return [
    for (final g in liste.whereType<Map>())
      if ((g['titel'] ?? '').toString().trim().isNotEmpty)
        Gestrichen(g['titel'].toString().trim(), (g['thema'] ?? '').toString().trim()),
  ];
}

Future<List<Gestrichen>> erkenneGestrichene({
  required Einstellungen e,
  required Ausgabe ausgabe,
  required List<Uint8List> fotos,
  http.Client? client,
}) async {
  if (!e.mitKi) throw KiFehler('Dafür braucht es eine KI – trag in den Einstellungen einen Gemini- oder Claude-Schlüssel ein.');
  if (fotos.isEmpty) throw KiFehler('Bitte zuerst die Zeitung fotografieren.');
  final c = client ?? http.Client();
  try {
    final ergebnis = e.istGemini ? await _gemini(e, ausgabe, fotos, c) : await _claude(e, ausgabe, fotos, c);
    await Protokoll.info('Streichen', '${fotos.length} Foto(s) ausgewertet: ${ergebnis.length} Artikel gestrichen');
    return ergebnis;
  } on KiFehler catch (f) {
    await Protokoll.fehler('Streichen', '${f.status ?? ''} ${f.meldung}');
    rethrow;
  } finally {
    if (client == null) c.close();
  }
}

Future<http.Response> _senden(http.Client c, Uri url, Map<String, String> kopf, Object body, String wer) async {
  try {
    return await c.post(url, headers: kopf, body: jsonEncode(body)).timeout(const Duration(minutes: 3));
  } on TimeoutException {
    throw KiFehler('$wer hat nicht rechtzeitig geantwortet.', verbindung: true);
  } catch (err) {
    throw KiFehler('$wer ist nicht erreichbar – Internet prüfen (mobile Daten?).', roh: '$err', verbindung: true);
  }
}

Future<List<Gestrichen>> _gemini(Einstellungen e, Ausgabe a, List<Uint8List> fotos, http.Client c) async {
  final eingestellt = e.geminiModell.trim().isEmpty ? geminiStandardModell : e.geminiModell.trim();
  KiFehler? letzter;
  for (final name in [eingestellt, ...geminiErsatzModelle.where((m) => m != eingestellt)]) {
    final r = await _senden(
      c,
      Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$name:generateContent'),
      {'content-type': 'application/json', 'x-goog-api-key': e.geminiKey.trim()},
      {
        'contents': [
          {
            'role': 'user',
            'parts': [
              for (final f in fotos) {'inlineData': {'mimeType': 'image/jpeg', 'data': base64Encode(f)}},
              {'text': streichAuftrag(a)},
            ],
          },
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'responseJsonSchema': ohneAdditionalProperties(streichSchema),
          'maxOutputTokens': 4096,
        },
      },
      'Gemini',
    );
    final roh = utf8.decode(r.bodyBytes);
    if (r.statusCode == 200) {
      final j = jsonDecode(roh) as Map;
      final teile = ((((j['candidates'] as List?) ?? []).firstOrNull as Map?)?['content'] as Map?)?['parts'] as List? ?? [];
      final text = teile.whereType<Map>().where((p) => p['thought'] != true).map((p) => p['text'] ?? '').join();
      try {
        return _lies(text);
      } catch (_) {
        throw KiFehler('Geminis Antwort war kein gültiges Format.');
      }
    }
    letzter = KiFehler(
        switch (r.statusCode) {
          400 when roh.contains('API_KEY') => 'Der Gemini-Schlüssel ist ungültig.',
          403 => 'Der Gemini-Schlüssel ist ungültig oder gesperrt.',
          429 => 'Das kostenlose Gemini-Kontingent ist gerade erschöpft.',
          >= 500 => 'Gemini ist gerade überlastet (${r.statusCode}).',
          _ => 'Gemini-Fehler ${r.statusCode}.',
        },
        status: r.statusCode,
        roh: roh.length > 300 ? roh.substring(0, 300) : roh);
    if (!(r.statusCode == 404 || r.statusCode == 429 || r.statusCode >= 500)) break;
  }
  throw letzter!;
}

Future<List<Gestrichen>> _claude(Einstellungen e, Ausgabe a, List<Uint8List> fotos, http.Client c) async {
  final r = await _senden(
    c,
    Uri.parse('https://api.anthropic.com/v1/messages'),
    {'content-type': 'application/json', 'x-api-key': e.apiKey.trim(), 'anthropic-version': '2026-10-21'},
    {
      'model': e.modell,
      'max_tokens': 4000,
      'messages': [
        {
          'role': 'user',
          'content': [
            for (final f in fotos)
              {
                'type': 'image',
                'source': {'type': 'base64', 'media_type': 'image/jpeg', 'data': base64Encode(f)},
              },
            {'type': 'text', 'text': streichAuftrag(a)},
          ],
        },
      ],
      'output_config': {
        'effort': 'low',
        'format': {'type': 'json_schema', 'schema': streichSchema},
      },
    },
    'Claude',
  );
  final roh = utf8.decode(r.bodyBytes);
  if (r.statusCode != 200) {
    throw KiFehler(
        switch (r.statusCode) {
          401 => 'Der API-Schlüssel ist ungültig.',
          402 || 403 => 'Kein Zugriff auf die Claude-API. Ist Guthaben auf dem Konto?',
          429 => 'Zu viele Anfragen – bitte gleich noch einmal.',
          >= 500 => 'Die Claude-API hat gerade Probleme (${r.statusCode}).',
          _ => 'Claude-API-Fehler ${r.statusCode}.',
        },
        status: r.statusCode,
        roh: roh.length > 300 ? roh.substring(0, 300) : roh);
  }
  final j = jsonDecode(roh) as Map;
  final text = ((j['content'] as List?) ?? []).whereType<Map>().where((b) => b['type'] == 'text').map((b) => b['text']).join();
  try {
    return _lies(text);
  } catch (_) {
    throw KiFehler('Claudes Antwort war kein gültiges Format.');
  }
}
