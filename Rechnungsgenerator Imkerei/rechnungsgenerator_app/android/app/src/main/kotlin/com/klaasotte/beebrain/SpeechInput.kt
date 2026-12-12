package com.klaasotte.beebrain

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.speech.RecognizerIntent

/**
 * Diktieren statt tippen – über Androids eigenes Spracheingabe-Fenster.
 *
 * Warum der Weg über [RecognizerIntent] und nicht über `SpeechRecognizer`
 * oder ein Paket wie speech_to_text:
 *
 * * **Kein Mikrofonrecht.** Aufgenommen wird in der Spracheingabe-App, nicht
 *   bei uns. Die App braucht darum `RECORD_AUDIO` nicht – und an klebrigen
 *   Händen ist eine Berechtigungsfrage das Letzte, was man will.
 * * **Kein neues Gradle-Paket.** Dieses Projekt hat file_picker an AGP 9
 *   verloren und kann flutter_local_notifications nicht benutzen. Diese
 *   sechzig Zeilen tragen das Risiko nicht.
 * * **Offline, wenn das Handy es kann.** Ob mit oder ohne Netz entscheidet
 *   die Spracheingabe-App; wir geben nur [EXTRA_PREFER_OFFLINE] mit.
 *
 * Was wir nicht können: laufend mitschreiben, während gesprochen wird. Dafür
 * bräuchte es `SpeechRecognizer` samt Mikrofonrecht. Das Fenster kommt,
 * nimmt einen Satz und geht wieder.
 */
object SpeechInput {

    const val KANAL = "beebrain/speech"

    /** Die Kennung, unter der [MainActivity] die Antwort wiedererkennt. */
    const val ANFRAGE = 7302

    /**
     * Gibt es auf diesem Gerät überhaupt eine Spracheingabe?
     *
     * Ohne diese Frage stünde ein Mikrofon-Knopf da, der nichts tut. Damit
     * Android ab Version 11 ehrlich antwortet, steht die passende
     * `<queries>`-Zeile im Manifest.
     */
    fun available(context: Context): Boolean =
        RecognizerIntent.getVoiceDetailsIntent(context) != null ||
            context.packageManager.queryIntentActivities(absicht(null), 0).isNotEmpty()

    /**
     * Öffnet das Fenster. Gibt `false` zurück, wenn keine App es annimmt –
     * dann hat die Dart-Seite nichts, worauf sie warten müsste.
     */
    fun open(activity: Activity, prompt: String?): Boolean =
        try {
            activity.startActivityForResult(absicht(prompt), ANFRAGE)
            true
        } catch (fehler: Exception) {
            false
        }

    /**
     * Was gesprochen wurde – oder `null`, wenn abgebrochen oder nichts
     * erkannt wurde.
     *
     * Abbrechen ist **kein** Fehler: Wer das Fenster zumacht, hat nichts
     * falsch gemacht.
     */
    fun result(resultCode: Int, data: Intent?): String? {
        if (resultCode != Activity.RESULT_OK) return null
        return data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            ?.firstOrNull { it.isNotBlank() }
            ?.trim()
    }

    private fun absicht(prompt: String?): Intent =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            // Deutsch, und zwar fest: Die App ist auf Deutsch, und eine
            // englische Erkennung macht aus „Schiede" „she had".
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, SPRACHE)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, SPRACHE)
            putExtra(RecognizerIntent.EXTRA_ONLY_RETURN_LANGUAGE_PREFERENCE, false)
            // Am Bienenstand ist oft kein Netz. Hat das Handy das deutsche
            // Sprachpaket geladen, läuft es damit; sonst entscheidet die
            // Spracheingabe-App selbst.
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            if (!prompt.isNullOrBlank()) {
                putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
            }
        }

    /**
     * Deutsch, und zwar als geschriebene Kennung statt über `Locale`: So
     * steht im Quelltext, was wirklich mitgegeben wird — und ein Wächter
     * kann es prüfen (siehe `test/speech_platform_test.dart`).
     */
    private const val SPRACHE = "de-DE"
}
