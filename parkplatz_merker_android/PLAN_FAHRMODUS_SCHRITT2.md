# Fahrmodus – Schritt 2: Antworten per Sprache

Baut auf Schritt 1 (`PLAN_FAHRMODUS_SCHRITT1.md`) und der Fahransicht auf.

## Ablauf
1. Nachricht kommt (Stufe `full`), wird vorgelesen.
2. Kann die Nachricht beantwortet werden (Antworten-Aktion mit RemoteInput vorhanden) und ist
   „Freihändig“ an: die App fragt „Antworten?“ und hört ca. 5 s zu.
   - „ja“ / „antworten“ → 3. „nein“ / „stopp“ / nichts → Ende. „nochmal“ → erneut vorlesen, wieder fragen.
3. „Was möchtest du antworten?“ → Diktat (bis zu ca. 15 s, Ende bei Sprechpause).
4. Je nach Einstellung „Senden“:
   - `confirm` (Standard): „Deine Antwort: …. Senden?“ → „ja“/„senden“ → senden; „nein“/„stopp“ → verwerfen;
     „ändern“ → zurück zu 3. Nichts gehört → nicht senden.
   - `countdown`: „Deine Antwort: …. Wird gesendet.“ → 5 s Zeit für „stopp“; sonst senden.
   - `direct`: sofort senden.
5. Bestätigung „Gesendet.“ bzw. „Nicht gesendet.“
- Knopf „Antworten“ auf der Karte und in der Fahransicht (je Nachricht) startet direkt bei 3.
- Nur-Antippen-Modus (`handsFree = false`): kein automatisches Fragen, nur über die Knöpfe.

## Einstellungen (in `drive`-JSON, Abschnitt `reply`)
```json
"reply": { "handsFree": true, "send": "confirm", "listenSeconds": 5 }
```
`send`: `confirm` | `countdown` | `direct`. `listenSeconds` 3–10.

## Technik (Kotlin)
- Berechtigung `RECORD_AUDIO` im Manifest; `<queries>` um
  `<intent><action android:name="android.speech.RecognitionService" /></intent>` ergänzen.
- **Mikrofon nur aus einer sichtbaren Activity** (Android erlaubt das Mikrofon im Hintergrund nicht):
  neue `VoiceActivity` mit durchsichtigem Theme (Maps bleibt dahinter sichtbar),
  `excludeFromRecents`, eigene `taskAffinity`, `launchMode="singleInstance"`, `exported=false`,
  `showWhenLocked`/`turnScreenOn` nicht nötig. Sie zeigt unten bzw. quer rechts nur eine kleine
  Leiste „Hört zu …“ / erkannter Text / „Abbrechen“ und schließt sich am Ende selbst (`finish`).
  Start aus dem Hintergrund ist erlaubt, weil die App „Über anderen Apps einblenden“ hat
  (ohne diese Berechtigung: keine freihändige Frage, nur Knöpfe).
- `SpeechRecognizer.createSpeechRecognizer(activity)` im Hauptthread; Intent
  `RecognizerIntent.ACTION_RECOGNIZE_SPEECH`, `LANGUAGE_MODEL_FREE_FORM`, `EXTRA_LANGUAGE = "de-DE"`,
  `EXTRA_PARTIAL_RESULTS = true`, Stille-Zeiten per `EXTRA_SPEECH_INPUT_*`-Extras.
  Für die Ja/Nein-Frage eigener Timer `listenSeconds` → danach `stopListening`/`cancel`, gilt als „nichts“.
  Fehler (`ERROR_NO_MATCH`, `ERROR_SPEECH_TIMEOUT`) = nichts gehört. `ERROR_INSUFFICIENT_PERMISSIONS`
  → Protokoll „Fahrmodus: Mikrofon nicht erlaubt“ und Ende. Recognizer immer `destroy()`.
- Wörter erkennen: kleingeschrieben, Satzzeichen weg; ja = ja, jo, jap, klar, okay, ok, antworten,
  senden, ja bitte; nein = nein, nee, stopp, stop, abbrechen, nicht; nochmal = nochmal, noch mal,
  wiederholen; ändern = ändern, neu, korrigieren. Diese Zuordnung als reine Funktion in Kotlin
  (`VoiceWords.kt`) **und** gleich in Dart (`lib/logic/voice_words.dart`) mit Tests
  (`test/voice_words_test.dart`), damit die Liste geprüft ist. Kotlin und Dart müssen dieselben Listen haben.
- Sprechen und danach zuhören: `Speaker` braucht `speak(ctx, config, text, onDone: () -> Unit)`
  (Rückruf auf dem Hauptthread, auch bei Fehler/Abbruch). Den Audiofokus während des ganzen
  Dialogs halten (Hörbuch bleibt pausiert, Musik leise), erst am Ende freigeben.
  Kurzer Ton (`ToneGenerator`) direkt bevor das Mikrofon startet.
- Antworten senden: In `DriveMode.onPosted` zur Nachricht die Antworten-Aktion merken
  (`NotificationCompat.Action` mit `remoteInputs`, die freien Text erlauben; bevorzugt
  `SEMANTIC_ACTION_REPLY`). Senden: `Intent()` + `RemoteInput.addResultsToIntent(inputs, intent, bundle)`
  mit `bundle.putCharSequence(input.resultKey, text)`, dann `actionIntent.send(ctx, 0, intent)`.
  Ab API 28 `RemoteInput.setResultsSource(intent, RemoteInput.SOURCE_FREE_FORM_INPUT)`.
  Ohne Aktion: „Bei <App> kann ich nicht antworten“, Knopf „Antworten“ ausgeblendet.
  Die Aktion nur im Speicher halten (zur Nachricht in der History), nie speichern.
- Die Testnachricht bekommt eine Schein-Antwort: Senden heißt hier nur „Gesendet (Test)“, nichts geht raus.
- Protokoll: „Fahrmodus: Antwort an <App> gesendet“ / „… nicht gesendet“ / „Mikrofon nicht erlaubt“ –
  **nie** Text oder Absender.
- MethodChannel: `driveReply(time)` startet die Antwort für eine Nachricht der Liste (aus der Fahransicht);
  `driveState.messages[]` bekommt `canReply`.

## Dart
- `drive_page.dart`: Abschnitt „Antworten“: Schalter „Freihändig fragen“, Auswahl „Senden“
  (Bestätigen / 5 s zum Abbrechen / sofort), Zuhörzeit (3–10 s); Berechtigungs-Kachel „Mikrofon“
  (Runtime-Anfrage über vorhandenen Weg, siehe wie andere Berechtigungen angefragt werden).
- `drive_view.dart`: je Nachricht mit `canReply` ein Knopf „Antworten“ (groß).
- Karte (`drive_card.xml`/`DriveOverlay`): dritter Knopf „Antworten“, nur wenn möglich.
- Anleitung (`help_page.dart`) + README: Sprachbefehle, Einstellungen, Mikrofon-Berechtigung.

## Regeln
Wie in Schritt 1: Deutsch, „du“, gerade ASCII-Anführungszeichen in Kotlin/XML, alles in try/catch,
Hauptthread für UI/TTS/Recognizer, nichts Privates ins Protokoll.
