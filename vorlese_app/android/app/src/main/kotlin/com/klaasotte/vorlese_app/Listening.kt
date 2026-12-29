package com.klaasotte.vorlese_app

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer

/**
 * Ein Mal zuhoeren: auf dem Handy bevorzugt, sonst online. Piepton und Zuhoerzeit erst bei
 * onReadyForSpeech, Zwischenergebnisse zaehlen. Alles auf dem Hauptthread.
 *
 * [accept] darf ein Zwischenergebnis sofort annehmen. [onDone] bekommt den gehoerten Text
 * (leer = nichts) und bei einem echten Fehler dessen Code.
 */
class Listening(
    private val context: Context,
    private val dictation: Boolean,
    private val seconds: Int,
    private val headset: Boolean,
    private val accept: (String) -> Boolean,
    private val onDone: (String, Int?) -> Unit,
) {
    companion object {
        private const val READY_EXTRA_SECONDS = 5
        private const val GRACE_MS = 2_500L
        private const val RESTART_MS = 200L
    }

    private val main = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var tone: ToneGenerator? = null

    /** Zaehlt jeden Recognizer; Rueckrufe aelterer werden ignoriert. */
    private var session = 0
    private var done = false
    private var stopping = false
    private var ready = false
    private var switched = false
    private var retries = 0
    private var partial = ""
    private var deadline = 0L
    private var maxRms = -100f
    private var onDevice = false

    private val timeUp = Runnable {
        stopping = true
        try {
            recognizer?.stopListening()
        } catch (e: Exception) {
            // Ergebnis kommt dann nicht mehr
        }
        main.postDelayed(grace, GRACE_MS)
    }

    private val grace = Runnable { finish(partial, null) }

    private val restarter = Runnable { if (!done && !stopping) create() }

    private val recordingCheck = Runnable {
        try {
            val audio = context.getSystemService(AudioManager::class.java)
            val found = audio.activeRecordingConfigurations.joinToString("; ") {
                val device = it.audioDevice?.let { d -> TestLog.typeName(d.type) } ?: "unbekannt"
                "Geraet=$device stummgeschaltet=${it.isClientSilenced}"
            }
            TestLog.add(context, "Aufnahmen: ${found.ifEmpty { "keine sichtbar" }}")
        } catch (e: Exception) {
            TestLog.error(context, "Aufnahmen pruefen", e)
        }
    }

    fun start() {
        try {
            val available = SpeechRecognizer.isRecognitionAvailable(context)
            val local = SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
            TestLog.add(context, "Spracherkennung verfuegbar=$available, auf dem Handy=$local")
            if (!available && !local) {
                finish("", SpeechRecognizer.ERROR_CLIENT)
                return
            }
            onDevice = local
            // Sicherung, falls das Mikrofon nie bereit meldet.
            arm(seconds + READY_EXTRA_SECONDS)
            create()
        } catch (e: Exception) {
            TestLog.error(context, "Spracherkennung starten", e)
            finish("", SpeechRecognizer.ERROR_CLIENT)
        }
    }

    private fun arm(wait: Int) {
        main.removeCallbacks(timeUp)
        deadline = SystemClock.elapsedRealtime() + wait * 1000L
        main.postDelayed(timeUp, wait * 1000L)
    }

    private fun name(): String = if (onDevice) "auf dem Handy" else "online"

    private fun intent(): Intent {
        val silence = if (dictation) 2000 else 1000
        return Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "de-DE")
            .putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, context.packageName)
            .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            .putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, silence)
            .putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, silence)
    }

    private fun destroyRecognizer() {
        session++
        val old = recognizer ?: return
        recognizer = null
        try {
            old.cancel()
        } catch (e: Exception) {
            // schon beendet
        }
        try {
            old.destroy()
        } catch (e: Exception) {
            // schon beendet
        }
    }

    private fun create() {
        destroyRecognizer()
        val own = session
        fun valid() = !done && own == session
        try {
            val created = if (onDevice) {
                SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
            } else {
                SpeechRecognizer.createSpeechRecognizer(context)
            }
            recognizer = created
            created.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    if (valid()) micOpen()
                }

                override fun onBeginningOfSpeech() {}

                override fun onRmsChanged(rmsdB: Float) {
                    if (valid() && rmsdB > maxRms) maxRms = rmsdB
                }

                override fun onBufferReceived(buffer: ByteArray?) {}

                override fun onEndOfSpeech() {}

                override fun onEvent(eventType: Int, params: Bundle?) {}

                override fun onError(error: Int) {
                    if (valid()) failed(error)
                }

                override fun onResults(results: Bundle?) {
                    if (!valid()) return
                    // Leeres Endergebnis: das letzte Zwischenergebnis zaehlt.
                    val first = words(results) ?: partial
                    if (first.isNotEmpty() || !timeLeft()) finish(first, null) else restart()
                }

                override fun onPartialResults(partialResults: Bundle?) {
                    if (!valid()) return
                    val first = words(partialResults) ?: return
                    partial = first
                    if (accept(first)) finish(first, null)
                }
            })
            created.startListening(intent())
        } catch (e: Exception) {
            TestLog.error(context, "Spracherkennung ${name()}", e)
            finish(partial, SpeechRecognizer.ERROR_CLIENT)
        }
    }

    private fun words(bundle: Bundle?): String? =
        bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull { it.isNotBlank() }

    /** Das Mikrofon ist offen: jetzt Ton spielen und die Zuhoerzeit starten. */
    private fun micOpen() {
        if (ready || stopping) return
        ready = true
        TestLog.add(context, "Mikrofon bereit (${name()})")
        arm(seconds)
        main.postDelayed(recordingCheck, 500L)
        try {
            val stream = if (headset) AudioManager.STREAM_VOICE_CALL else AudioManager.STREAM_MUSIC
            tone = ToneGenerator(stream, 90).also { it.startTone(ToneGenerator.TONE_PROP_BEEP, 150) }
        } catch (e: Exception) {
            TestLog.error(context, "Piepton", e)
        }
    }

    private fun timeLeft(): Boolean = !stopping && deadline - SystemClock.elapsedRealtime() > 1000L

    private fun restart() {
        destroyRecognizer()
        main.removeCallbacks(restarter)
        main.postDelayed(restarter, RESTART_MS)
    }

    private fun failed(error: Int) {
        TestLog.add(context, "Spracherkennung ${name()}: Fehlercode $error")
        val mayHelp = error == SpeechRecognizer.ERROR_NETWORK ||
            error == SpeechRecognizer.ERROR_NETWORK_TIMEOUT ||
            error == SpeechRecognizer.ERROR_SERVER ||
            error == SpeechRecognizer.ERROR_SERVER_DISCONNECTED ||
            error == SpeechRecognizer.ERROR_TOO_MANY_REQUESTS ||
            error == SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED ||
            error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE
        val otherAvailable = if (onDevice) {
            SpeechRecognizer.isRecognitionAvailable(context)
        } else {
            SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
        }
        if (onDevice && error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE) requestLanguagePack()
        when {
            stopping -> finish(partial, null)
            mayHelp && !switched && otherAvailable -> {
                switched = true
                onDevice = !onDevice
                ready = false
                TestLog.add(context, "Versuche die Erkennung ${name()}")
                arm(seconds + READY_EXTRA_SECONDS)
                restart()
            }
            error == SpeechRecognizer.ERROR_NO_MATCH || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> {
                if (partial.isEmpty() && timeLeft()) restart() else finish(partial, null)
            }
            (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY || error == SpeechRecognizer.ERROR_CLIENT) &&
                retries < 2 -> {
                retries++
                restart()
            }
            else -> finish(partial, error)
        }
    }

    private fun requestLanguagePack() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        try {
            recognizer?.triggerModelDownload(intent())
            TestLog.add(context, "Deutsches Sprachpaket angefordert")
        } catch (e: Exception) {
            TestLog.error(context, "Sprachpaket anfordern", e)
        }
    }

    private fun finish(text: String, error: Int?) {
        if (done) return
        TestLog.add(context, "Zuhoeren beendet, Mikrofon war bereit=$ready, lautester Pegel=$maxRms dB")
        cancel()
        onDone(text, error)
    }

    /** Gibt alles frei, ohne [onDone]. */
    fun cancel() {
        done = true
        main.removeCallbacksAndMessages(null)
        destroyRecognizer()
        val old = tone ?: return
        tone = null
        // Den Piepton noch ausklingen lassen.
        main.postDelayed(
            {
                try {
                    old.release()
                } catch (e: Exception) {
                    // schon freigegeben
                }
            },
            200L,
        )
    }
}
