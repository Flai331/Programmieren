import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'feeds.dart';
import 'boerse.dart';
import 'raetsel.dart';

/// Für Dart gibt es kein offizielles Anthropic-SDK – daher direkter HTTP-Aufruf
/// der Messages API.
const _apiUrl = 'https://api.anthropic.com/v1/messages';
const _apiVersion = '2026-10-21';
/// Drei enge Spalten fassen viel Text – etwa so viele Wörter pro A4-Seite.
const woerterProSeite = 1000;

class KiFehler implements Exception {
  KiFehler(this.meldung, {this.status, this.roh, this.verbindung = false});
  final String meldung;

  /// true = Netzwerk/Zeitüberschreitung (neuer Versuch kann helfen)
  final bool verbindung;

  /// HTTP-Status (falls vorhanden) und Originalmeldung des Anbieters
  final int? status;
  final String? roh;
  @override
  String toString() => meldung;
}

const _text = {'type': 'string'};
const _quellen = {'type': 'array', 'items': {'type': 'string'}};
const _ids = {'type': 'array', 'items': {'type': 'integer'}};

const schema = {
  'type': 'object',
  'properties': {
    'aufmacher': {
      'type': 'object',
      'properties': {'titel': _text, 'unterzeile': _text, 'text': _text, 'quellen': _quellen, 'ids': _ids},
      'required': ['titel', 'unterzeile', 'text', 'quellen', 'ids'],
      'additionalProperties': false,
    },
    'rubriken': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'name': _text,
          'artikel': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {'titel': _text, 'text': _text, 'quellen': _quellen, 'ids': _ids},
              'required': ['titel', 'text', 'quellen', 'ids'],
              'additionalProperties': false,
            },
          },
        },
        'required': ['name', 'artikel'],
        'additionalProperties': false,
      },
    },
    'kurz_notiert': {'type': 'array', 'items': _text},
    'gute_nachricht': {
      'type': 'object',
      'properties': {'titel': _text, 'text': _text, 'ids': _ids},
      'required': ['titel', 'text', 'ids'],
      'additionalProperties': false,
    },
    'gruss': _text,
    ...raetselSchema,
    ...boerseSchema,
  },
  'required': ['aufmacher', 'rubriken', 'kurz_notiert', 'gute_nachricht', 'gruss', 'krimi', 'comic', 'boerse'],
  'additionalProperties': false,
};

const system = '''Du bist Chefredakteur einer kleinen, privaten Tageszeitung für genau eine Person. \
Sie liest die Zeitung morgens nach dem Aufstehen auf dem Handy oder als DIN-A4-Ausdruck. \
Du bekommst die Rohmeldungen aus mehreren Nachrichtenquellen und machst daraus eine gut lesbare Ausgabe auf Deutsch.

Arbeitsweise:
- Fasse Meldungen zum selben Ereignis aus verschiedenen Quellen zu EINEM Artikel zusammen.
- Schreibe sachlich, klar und neutral wie eine gute Qualitätszeitung. Spekuliere nicht und erfinde nichts, \
was nicht in den Meldungen steht. Gibt eine Meldung nur eine Schlagzeile her, bleibt der Artikel kurz \
oder wandert in "kurz_notiert".
- Meldungen in anderen Sprachen übersetzt du ins Deutsche.
- Überschriften sind sachlich und genau: Sie geben wieder, was im Artikel steht, mit den offiziellen Bezeichnungen, ohne Zuspitzung (z. B. „Schweiz nimmt Feuerwerks-Initiative an“ statt „Böllerverbot“). Keine wertenden Wörter wie „historisch“, „dramatisch“ oder „Schock“, wenn das nicht so in den Meldungen steht.
- Das wichtigste Ereignis wird der Aufmacher. Danach kommen die Rubriken in der vorgegebenen Reihenfolge. \
Leere Rubriken lässt du weg. Absätze trennst du mit einem Zeilenumbruch.
- "quellen" sind die Namen der Medien (z. B. "tagesschau"), keine Links. "ids" sind die Nummern \
der Rohmeldungen in eckigen Klammern, auf denen der Text beruht.
- "kurz_notiert": 4–8 Einzeiler zu weiteren Meldungen.
- "gute_nachricht": eine erfreuliche Meldung aus dem Material, falls vorhanden, sonst eine kurze, \
wahre Kuriosität aus den Meldungen.
- "gruss": ein freundlicher Satz an den Leser, passend zur Schichtsituation (z. B. nach der \
Nachtschicht: "Ausgeschlafen? Das ist passiert, während du gearbeitet hast.").
- Schreibe ausführlich wie eine Tageszeitung, keine Kurzmeldungen: Der Aufmacher hat 250–400 Wörter, \
wichtige Artikel 150–250 Wörter, kleinere Artikel mindestens 80 Wörter. Nutze dafür alle Einzelheiten \
aus den Meldungen (wer, was, wann, wo, Hintergrund, Zitate, Hinweise wie Zeugentelefone) und führe \
mehrere Meldungen zum selben Thema zusammen. Erfinde nichts dazu – reicht das Material nicht, bleibt \
der Artikel kürzer.
- Halte dich an den Umfang: Alle Nachrichtentexte zusammen sollen ungefähr die angegebene Wortzahl haben.
- Hat der Leser Artikel durchgestrichen (siehe Auftrag), lässt du diese Ereignisse und ähnliche Themen weg und nimmst stattdessen andere Meldungen aus dem Material.
$raetselAuftrag''';

String material(List<Meldung> meldungen) {
  final b = StringBuffer();
  String? rubrik;
  for (var i = 0; i < meldungen.length; i++) {
    final m = meldungen[i];
    if (m.rubrik != rubrik) {
      rubrik = m.rubrik;
      b.writeln('## Rubrik: $rubrik');
    }
    final z = m.zeit?.toLocal();
    final zeit = z == null ? '?' : '${z.day}.${z.month}. ${z.hour}:${z.minute.toString().padLeft(2, '0')}';
    b.writeln('[$i] (${m.quelle} | $zeit${m.sprache != null && m.sprache != 'de' ? ' | ${m.sprache}' : ''}) ${m.titel}');
    if (m.text.isNotEmpty) b.writeln('    ${m.text}');
  }
  return b.toString();
}

/// Der Arbeitsauftrag an die KI (gleich für Claude und Gemini).
String auftragText({
  required List<Meldung> meldungen,
  required int seiten,
  required String situation,
  required List<String> rubriken,
  required List<String> interessen,
  required List<String> wenigerDavon,
  List<String> gestrichen = const [],
  int? lektion,
}) =>
    'Situation des Lesers: $situation\n'
    'Umfang: ca. $seiten DIN-A4-Seiten Nachrichten, also etwa ${seiten * woerterProSeite} Wörter '
    '(Krimi und Comic kommen extra auf die Rätselseite).\n'
    'Reihenfolge der Rubriken: ${rubriken.join(', ')}\n'
    'Besonders interessiert an: ${interessen.isEmpty ? '–' : interessen.join(', ')}\n'
    'Bitte nur kurz oder gar nicht: ${wenigerDavon.isEmpty ? '–' : wenigerDavon.join(', ')}\n'
    '${gestrichen.isEmpty ? '' : 'Vom Leser durchgestrichen (nicht wieder bringen, durch andere Meldungen ersetzen): ${gestrichen.join(' | ')}\n'}\n'
    '${lektion == null ? '' : '${boerseAuftrag(lektion)}\n\n'}'
    'Rohmeldungen:\n${material(meldungen)}';

Future<Map<String, dynamic>> zusammenfassen({
  required String apiKey,
  required String modell,
  required List<Meldung> meldungen,
  required int seiten,
  required String situation,
  required List<String> rubriken,
  required List<String> interessen,
  required List<String> wenigerDavon,
  List<String> gestrichen = const [],
  int? lektion,
  http.Client? client,
}) async {
  final auftrag = auftragText(
      meldungen: meldungen,
      seiten: seiten,
      situation: situation,
      rubriken: rubriken,
      interessen: interessen,
      wenigerDavon: wenigerDavon,
      gestrichen: gestrichen,
      lektion: lektion);

  final opus = modell.startsWith('claude-opus');
  final body = <String, dynamic>{
    'model': modell,
    'max_tokens': 24000,
    'system': system,
    'messages': [
      {'role': 'user', 'content': auftrag},
    ],
    'output_config': {
      'effort': 'medium',
      'format': {'type': 'json_schema', 'schema': schema},
    },
    // Lehnt das Modell ab, springt serverseitig ein Ersatzmodell ein.
    if (opus) 'fallbacks': 'default',
  };
  final headers = {
    'content-type': 'application/json',
    'x-api-key': apiKey.trim(),
    'anthropic-version': _apiVersion,
    if (opus) 'anthropic-beta': 'server-side-fallback-2026-07-01',
  };

  final c = client ?? http.Client();
  http.Response r;
  try {
    r = await c
        .post(Uri.parse(_apiUrl), headers: headers, body: jsonEncode(body))
        .timeout(const Duration(minutes: 8));
  } on TimeoutException {
    throw KiFehler('Claude hat nicht rechtzeitig geantwortet.');
  } catch (e) {
    throw KiFehler('Claude ist nicht erreichbar ($e).');
  } finally {
    if (client == null) c.close();
  }

  final antwort = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  if (r.statusCode != 200) {
    final msg = (antwort['error'] as Map?)?['message'] ?? 'unbekannter Fehler';
    throw KiFehler(switch (r.statusCode) {
      401 => 'Der API-Schlüssel ist ungültig. Bitte in den Einstellungen prüfen.',
      402 || 403 => 'Kein Zugriff auf die API ($msg). Ist Guthaben auf dem Konto?',
      429 => 'Zu viele Anfragen – bitte später noch einmal versuchen.',
      >= 500 => 'Die Claude-API hat gerade Probleme (${r.statusCode}).',
      _ => 'Claude-API-Fehler ${r.statusCode}: $msg',
    });
  }
  final stop = antwort['stop_reason'];
  if (stop == 'refusal') throw KiFehler('Claude hat die Zusammenfassung abgelehnt.');
  if (stop == 'max_tokens') throw KiFehler('Die Antwort war zu lang und wurde abgeschnitten.');

  final text = ((antwort['content'] as List?) ?? [])
      .whereType<Map>()
      .where((b) => b['type'] == 'text')
      .map((b) => b['text'] as String)
      .join();
  try {
    return Map<String, dynamic>.from(jsonDecode(text) as Map);
  } catch (_) {
    throw KiFehler('Claudes Antwort war kein gültiges Format.');
  }
}
