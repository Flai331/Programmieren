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
  List<String> gestrichen = const [],
  int? lektion,
  http.Client? client,
  void Function(int zeichen)? fortschritt,
}) async {
  final eingestellt = modell.trim().isEmpty ? geminiStandardModell : modell.trim();
  final kandidaten = [eingestellt, ...geminiErsatzModelle.where((m) => m != eingestellt)];
  final auftrag = auftragText(
      meldungen: meldungen,
      seiten: seiten,
      situation: situation,
      rubriken: rubriken,
      interessen: interessen,
      wenigerDavon: wenigerDavon,
      gestrichen: gestrichen,
      lektion: lektion);
  KiFehler? letzter;
  final uhr = Stopwatch()..start();
  for (final name in kandidaten) {
    // Android beendet Hintergrundaufgaben nach etwa 10 Minuten – lieber
    // aufhören und später neu ansetzen (siehe erstelleAusgabe) als abgewürgt werden.
    if (letzter != null && uhr.elapsed > geminiGesamt) {
      await Protokoll.fehler('KI', 'Gemini nach ${uhr.elapsed.inMinutes} min ohne Erfolg – keine weiteren Modelle');
      break;
    }
    for (final mitSchema in [true, false]) {
      try {
        final ergebnis = await _mitWiederholung(
            () => _geminiVersuch(
                apiKey: apiKey, name: name, auftrag: auftrag, mitSchema: mitSchema, client: client, fortschritt: fortschritt),
            name);
        if (name != eingestellt) {
          await Protokoll.info('KI', 'Ausweichmodell $name hat funktioniert – am besten unter „Gemini-Modell“ eintragen');
        }
        if (!mitSchema) await Protokoll.info('KI', '$name: ohne festes JSON-Schema geklappt');
        return ergebnis;
      } on KiFehler catch (f) {
        letzter = f;
        await Protokoll.fehler('KI', '$name${mitSchema ? '' : ' (ohne Schema)'}: ${f.status ?? ''} ${f.meldung}${f.roh != null && f.roh != f.meldung ? ' [${f.roh}]' : ''}');
        final schluessel = f.meldung.contains('Schlüssel ist ungültig');
        if (schluessel) rethrow; // anderer Versuch hilft nicht
        if (mitSchema && (f.status == 400 || f.meldung.contains('Format'))) continue; // ohne Schema probieren
        break; // nächstes Modell
      }
    }
    // Bei fehlendem Modell, erschöpftem Kontingent, abgelehntem Format oder Überlastung
    // das nächste Modell probieren – sonst (z. B. kein Internet) hilft das nicht.
    final s = letzter?.status;
    if (s == null || !(s == 404 || s == 429 || s == 400 || s >= 500)) break;
  }
  throw letzter ?? KiFehler('Gemini hat nicht geantwortet.');
}

/// Bricht die Verbindung ab (Funkloch, Handy kappt die Verbindung), wird
/// derselbe Versuch nach kurzer Pause noch einmal gestartet.
Future<Map<String, dynamic>> _mitWiederholung(Future<Map<String, dynamic>> Function() versuch, String name) async {
  for (var i = 0;; i++) {
    try {
      return await versuch();
    } on KiFehler catch (f) {
      if (!f.verbindung || i >= wiederholPausen.length) rethrow;
      await Protokoll.fehler('KI', '$name: ${f.meldung} – neuer Versuch in ${wiederholPausen[i].inSeconds} s');
      await Future<void>.delayed(wiederholPausen[i]);
    }
  }
}

/// Pausen vor den neuen Versuchen bei Verbindungsproblemen (in Tests 0)
List<Duration> wiederholPausen = const [Duration(seconds: 5), Duration(seconds: 20)];

/// Höchstens so lange werden nacheinander Modelle probiert
Duration geminiGesamt = const Duration(minutes: 5);

/// Längste Funkstille im Datenstrom, bevor abgebrochen wird
const geminiStille = Duration(seconds: 90);

Future<Map<String, dynamic>> _geminiVersuch({
  required String apiKey,
  required String name,
  required String auftrag,
  required bool mitSchema,
  http.Client? client,
  void Function(int zeichen)? fortschritt,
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
      'maxOutputTokens': 32768,
    },
  };

  // Streaming (wie im Google-SDK: :streamGenerateContent?alt=sse, Zeilen "data: {...}"):
  // Die Zeitung kommt Stück für Stück, die Verbindung bleibt dabei aktiv –
  // eine minutenlang stumme Verbindung kappen manche Handys und Netze.
  final c = client ?? http.Client();
  final text = StringBuffer();
  String? grund;
  try {
    final anfrage = http.Request(
        'POST',
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/'
            '${Uri.encodeComponent(name)}:streamGenerateContent?alt=sse'))
      ..headers.addAll({'content-type': 'application/json', 'x-goog-api-key': apiKey.trim()})
      ..body = jsonEncode(body);
    final r = await c.send(anfrage).timeout(geminiStille);

    if (r.statusCode != 200) {
      final roh = await r.stream.bytesToString().timeout(geminiStille);
      Map? fehler;
      try {
        final j = jsonDecode(roh);
        fehler = ((j is List && j.isNotEmpty ? j.first : j) as Map)['error'] as Map?;
      } catch (_) {}
      final msg = (fehler?['message'] ?? 'unbekannter Fehler').toString();
      // 5xx (z. B. 503 „high demand“) ist meist kurz – wie ein Verbindungsproblem wiederholen
      throw KiFehler(status: r.statusCode, roh: msg, verbindung: r.statusCode >= 500, switch (r.statusCode) {
        400 when msg.toLowerCase().contains('api key') =>
          'Der Gemini-Schlüssel ist ungültig. Bitte in den Einstellungen prüfen.',
        401 || 403 => 'Kein Zugriff auf Gemini ($msg).',
        404 => 'Das Gemini-Modell „$name“ gibt es nicht (mehr). Bitte in den Einstellungen ein anderes eintragen.',
        429 => 'Das kostenlose Gemini-Kontingent ist erschöpft – später noch einmal oder anderes Modell wählen.',
        503 => 'Gemini ist gerade überlastet (503).',
        >= 500 => 'Gemini hat gerade Probleme (${r.statusCode}).',
        _ => 'Gemini-Fehler ${r.statusCode}: $msg',
      });
    }

    void stueck(String json) {
      final Object? j;
      try {
        j = jsonDecode(json);
      } catch (_) {
        return;
      }
      for (final ereignis in j is List ? j : [j]) {
        if (ereignis is! Map) continue;
        final fehler = ereignis['error'] as Map?;
        if (fehler != null) throw KiFehler('Gemini-Fehler: ${fehler['message'] ?? fehler}', roh: '${fehler['message']}');
        final block = (ereignis['promptFeedback'] as Map?)?['blockReason'];
        if (block != null) throw KiFehler('Gemini hat die Anfrage abgelehnt ($block).');
        final kandidaten = (ereignis['candidates'] as List?) ?? [];
        if (kandidaten.isEmpty) continue;
        final k = kandidaten.first as Map;
        grund = (k['finishReason'] as String?) ?? grund;
        for (final teil in (((k['content'] as Map?)?['parts'] as List?) ?? []).whereType<Map>()) {
          if (teil['thought'] != true && teil['text'] is String) text.write(teil['text']);
        }
      }
      fortschritt?.call(text.length);
    }

    final daten = <String>[];
    final alles = StringBuffer(); // falls der Server doch kein SSE schickt
    await for (final zeile
        in r.stream.timeout(geminiStille).transform(utf8.decoder).transform(const LineSplitter())) {
      alles.writeln(zeile);
      if (zeile.startsWith('data:')) {
        daten.add(zeile.substring(5).trimLeft());
      } else if (zeile.trim().isEmpty && daten.isNotEmpty) {
        stueck(daten.join('\n'));
        daten.clear();
      }
    }
    if (daten.isNotEmpty) stueck(daten.join('\n'));
    if (text.isEmpty && grund == null) stueck(alles.toString());
  } on KiFehler {
    rethrow;
  } on TimeoutException {
    throw KiFehler('Gemini hat zu lange nichts geschickt (Verbindung still).', verbindung: true);
  } catch (e) {
    final t = e.toString();
    if (t.contains('Failed host lookup') || t.contains('failed to connect')) {
      throw KiFehler(
          'Gemini ist in diesem Netz nicht erreichbar – vermutlich sperrt das WLAN die Adresse. '
          'Über mobile Daten oder ein anderes WLAN probieren.',
          roh: t,
          verbindung: true);
    }
    throw KiFehler('Gemini ist nicht erreichbar ($e).', verbindung: true);
  } finally {
    if (client == null) c.close();
  }

  if (text.isEmpty && grund == null) throw KiFehler('Gemini hat keine Antwort geliefert.');
  if (grund == 'MAX_TOKENS') throw KiFehler('Die Antwort war zu lang und wurde abgeschnitten.');
  if (grund != null && grund != 'STOP') throw KiFehler('Gemini hat die Zusammenfassung abgebrochen ($grund).');

  Map<String, dynamic> daten;
  try {
    daten = Map<String, dynamic>.from(jsonDecode(text.toString()) as Map);
  } catch (_) {
    final t = text.toString();
    throw KiFehler('Geminis Antwort war kein gültiges Format.', roh: t.length > 200 ? t.substring(0, 200) : t);
  }
  if (daten['aufmacher'] is! Map) throw KiFehler('Geminis Antwort war kein gültiges Format (kein Aufmacher).');
  return daten;
}
