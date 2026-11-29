import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'claude.dart' show KiFehler, auftragText, schema, system;
import 'feeds.dart';
import 'protokoll.dart';

/// Google Gemini als kostenlose Alternative (Schlüssel aus Google AI Studio).
/// REST-Aufruf wie im offiziellen Google-SDK (python-genai): Schlüssel im Kopf
/// `x-goog-api-key`, `systemInstruction` oben, das JSON-Schema als
/// `generationConfig.responseJsonSchema`.
const geminiStandardModell = 'gemini-3.8-flash';
const geminiSchluesselSeite = 'https://aistudio.google.com/app/apikey';

/// Werden der Reihe nach probiert, wenn das eingestellte Modell fehlt (404)
/// oder sein kostenloses Kontingent erschöpft ist (429).
const geminiErsatzModelle = ['gemini-3.8-flash', 'gemini-3.6-flash', 'gemini-3.5-flash-lite'];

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

/// Fasst zusammen. Fehlt das Modell oder ist das Kontingent erschöpft, werden
/// Ersatzmodelle probiert; lehnt Google das feste JSON-Schema ab (400), wird
/// noch einmal ohne festes Schema gefragt (Struktur steht dann im Auftrag).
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
  final eingestellt = modell.trim().isEmpty ? geminiStandardModell : modell.trim();
  final kandidaten = [eingestellt, ...geminiErsatzModelle.where((m) => m != eingestellt)];
  final auftrag = auftragText(
      meldungen: meldungen,
      seiten: seiten,
      situation: situation,
      rubriken: rubriken,
      interessen: interessen,
      wenigerDavon: wenigerDavon);
  KiFehler? letzter;
  for (final name in kandidaten) {
    for (final mitSchema in [true, false]) {
      try {
        final ergebnis = await _mitWiederholung(
            () => _geminiVersuch(apiKey: apiKey, name: name, auftrag: auftrag, mitSchema: mitSchema, client: client),
            name);
        if (name != eingestellt) {
          await Protokoll.info('KI', 'Ausweichmodell $name hat funktioniert – am besten unter „Gemini-Modell“ eintragen');
        }
        if (!mitSchema) await Protokoll.info('KI', '$name: ohne festes JSON-Schema geklappt');
        return ergebnis;
      } on KiFehler catch (f) {
        letzter = f;
        await Protokoll.fehler('KI', '$name${mitSchema ? '' : ' (ohne Schema)'}: ${f.status ?? ''} ${f.roh ?? f.meldung}');
        final schluessel = f.meldung.contains('Schlüssel ist ungültig');
        if (schluessel) rethrow; // anderer Versuch hilft nicht
        if (mitSchema && (f.status == 400 || f.meldung.contains('Format'))) continue; // ohne Schema probieren
        break; // nächstes Modell
      }
    }
    if (letzter != null && letzter.status != 404 && letzter.status != 429 && letzter.status != 400) break;
  }
  throw letzter ?? KiFehler('Gemini hat nicht geantwortet.');
}

/// Bricht die Verbindung ab (Funkloch, Handy kappt die Verbindung), wird
/// derselbe Versuch nach kurzer Pause noch einmal gestartet.
Future<Map<String, dynamic>> _mitWiederholung(Future<Map<String, dynamic>> Function() versuch, String name) async {
  try {
    return await versuch();
  } on KiFehler catch (f) {
    if (!f.verbindung) rethrow;
    await Protokoll.fehler('KI', '$name: ${f.meldung} – neuer Versuch');
    await Future<void>.delayed(wiederholPause);
    return versuch();
  }
}

/// Pause vor dem zweiten Versuch (in Tests 0)
Duration wiederholPause = const Duration(seconds: 4);

Future<Map<String, dynamic>> _geminiVersuch({
  required String apiKey,
  required String name,
  required String auftrag,
  required bool mitSchema,
  http.Client? client,
}) async {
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
            'text': mitSchema
                ? auftrag
                : '$auftrag\n\nAntworte ausschließlich mit einem JSON-Objekt nach diesem JSON-Schema:\n${jsonEncode(schema)}',
          },
        ],
      },
    ],
    'generationConfig': {
      'responseMimeType': 'application/json',
      if (mitSchema) 'responseJsonSchema': ohneAdditionalProperties(schema),
      // Eine Zusammenfassung braucht kaum "Nachdenken" – viel schneller.
      // Lehnt ein Modell das ab (400), läuft der zweite Versuch ohne diese Angaben.
      if (mitSchema) 'thinkingConfig': {'thinkingLevel': 'LOW'},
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
        .timeout(const Duration(minutes: 4));
  } on TimeoutException {
    throw KiFehler('Gemini hat nicht rechtzeitig geantwortet.', verbindung: true);
  } catch (e) {
    throw KiFehler('Gemini ist nicht erreichbar ($e).', verbindung: true);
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
    throw KiFehler(status: r.statusCode, roh: msg, switch (r.statusCode) {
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
  Map<String, dynamic> daten;
  try {
    daten = Map<String, dynamic>.from(jsonDecode(text) as Map);
  } catch (_) {
    throw KiFehler('Geminis Antwort war kein gültiges Format.', roh: text.length > 200 ? text.substring(0, 200) : text);
  }
  if (daten['aufmacher'] is! Map) throw KiFehler('Geminis Antwort war kein gültiges Format (kein Aufmacher).');
  return daten;
}
