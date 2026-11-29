import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'claude.dart' show KiFehler, auftragText, schema, system;
import 'feeds.dart';

/// Google Gemini als kostenlose Alternative (Schlüssel aus Google AI Studio).
/// REST-Aufruf wie im offiziellen Google-SDK (python-genai): Schlüssel im Kopf
/// `x-goog-api-key`, `systemInstruction` oben, das JSON-Schema als
/// `generationConfig.responseJsonSchema`.
const geminiStandardModell = 'gemini-3.8-flash';
const geminiSchluesselSeite = 'https://aistudio.google.com/app/apikey';

/// Gemini kennt nur einen Teil von JSON Schema – `additionalProperties` wird
/// vorsichtshalber entfernt (der Inhalt wird ohnehin tolerant gelesen).
Object? ohneAdditionalProperties(Object? s) {
  if (s is Map) {
    return {
      for (final e in s.entries)
        if (e.key != 'additionalProperties') e.key: ohneAdditionalProperties(e.value),
    };
  }
  if (s is List) return s.map(ohneAdditionalProperties).toList();
  return s;
}

Future<Map<String, dynamic>> zusammenfassenGemini({
  required String apiKey,
  required String modell,
  required List<Meldung> meldungen,
  required int seiten,
  required String situation,
  required List<String> rubriken,
  required List<String> interessen,
  required List<String> wenigerDavon,
  http.Client? client,
}) async {
  final name = modell.trim().isEmpty ? geminiStandardModell : modell.trim();
  final body = {
    'systemInstruction': {
      'parts': [
        {'text': system},
      ],
    },
    'contents': [
      {
        'role': 'user',
        'parts': [
          {
            'text': auftragText(
                meldungen: meldungen,
                seiten: seiten,
                situation: situation,
                rubriken: rubriken,
                interessen: interessen,
                wenigerDavon: wenigerDavon),
          },
        ],
      },
    ],
    'generationConfig': {
      'responseMimeType': 'application/json',
      'responseJsonSchema': ohneAdditionalProperties(schema),
      'maxOutputTokens': 16384,
    },
  };

  final c = client ?? http.Client();
  http.Response r;
  try {
    r = await c
        .post(
          Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/${Uri.encodeComponent(name)}:generateContent'),
          headers: {'content-type': 'application/json', 'x-goog-api-key': apiKey.trim()},
          body: jsonEncode(body),
        )
        .timeout(const Duration(minutes: 6));
  } on TimeoutException {
    throw KiFehler('Gemini hat nicht rechtzeitig geantwortet.');
  } catch (e) {
    throw KiFehler('Gemini ist nicht erreichbar ($e).');
  } finally {
    if (client == null) c.close();
  }

  Map<String, dynamic> antwort;
  try {
    antwort = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {
    throw KiFehler('Gemini-Fehler ${r.statusCode}.');
  }
  if (r.statusCode != 200) {
    final fehler = (antwort['error'] as Map?) ?? {};
    final msg = (fehler['message'] ?? 'unbekannter Fehler').toString();
    throw KiFehler(switch (r.statusCode) {
      400 when msg.toLowerCase().contains('api key') =>
        'Der Gemini-Schlüssel ist ungültig. Bitte in den Einstellungen prüfen.',
      401 || 403 => 'Kein Zugriff auf Gemini ($msg).',
      404 => 'Das Gemini-Modell „$name“ gibt es nicht (mehr). Bitte in den Einstellungen ein anderes eintragen.',
      429 => 'Das kostenlose Gemini-Kontingent ist erschöpft – später noch einmal oder anderes Modell wählen.',
      >= 500 => 'Gemini hat gerade Probleme (${r.statusCode}).',
      _ => 'Gemini-Fehler ${r.statusCode}: $msg',
    });
  }

  final block = (antwort['promptFeedback'] as Map?)?['blockReason'];
  if (block != null) throw KiFehler('Gemini hat die Anfrage abgelehnt ($block).');
  final kandidaten = (antwort['candidates'] as List?) ?? [];
  if (kandidaten.isEmpty) throw KiFehler('Gemini hat keine Antwort geliefert.');
  final k = kandidaten.first as Map;
  final grund = k['finishReason'];
  if (grund == 'MAX_TOKENS') throw KiFehler('Die Antwort war zu lang und wurde abgeschnitten.');
  if (grund != null && grund != 'STOP') throw KiFehler('Gemini hat die Zusammenfassung abgebrochen ($grund).');

  final text = (((k['content'] as Map?)?['parts'] as List?) ?? [])
      .whereType<Map>()
      .where((p) => p['thought'] != true && p['text'] is String)
      .map((p) => p['text'] as String)
      .join();
  try {
    return Map<String, dynamic>.from(jsonDecode(text) as Map);
  } catch (_) {
    throw KiFehler('Geminis Antwort war kein gültiges Format.');
  }
}
