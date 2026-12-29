package com.klaasotte.vorlese_app

import android.content.Context
import android.media.AudioAttributes
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/** Sprachausgabe, immer nur ein Satz. Alles auf dem Hauptthread. */
class Speech(private val context: Context, private val attributes: AudioAttributes) {

    private val main = Handler(Looper.getMainLooper())
    private var tts: TextToSpeech? = null
    private var ready = false
    private var closed = false
    private var text = ""
    private var callback: ((Boolean) -> Unit)? = null
    private var id = 0
    private var startedAt = 0L

    private val safety = Runnable {
        TestLog.add(context, "Sprachausgabe meldet sich nicht")
        finish(false)
    }

    /** [done] wird genau einmal aufgerufen, ausser nach [shutdown]. */
    fun speak(sentence: String, done: (Boolean) -> Unit) {
        text = sentence
        callback = done
        id++
        main.removeCallbacks(safety)
        main.postDelayed(safety, 30_000L)
        try {
            if (ready) {
                say()
            } else if (tts == null) {
                tts = TextToSpeech(context) { status -> main.post { init(status) } }
            }
        } catch (e: Exception) {
            TestLog.error(context, "Sprachausgabe", e)
            main.post { finish(false) }
        }
    }

    private fun init(status: Int) {
        if (closed) return
        val engine = tts ?: return
        try {
            if (status != TextToSpeech.SUCCESS) {
                TestLog.add(context, "Sprachausgabe nicht verfuegbar (Status $status)")
                // Beim naechsten Satz neu versuchen.
                engine.shutdown()
                tts = null
                finish(false)
                return
            }
            val language = engine.setLanguage(Locale.GERMANY)
            if (language < TextToSpeech.LANG_AVAILABLE) TestLog.add(context, "Sprache de-DE fehlt (Code $language)")
            engine.setAudioAttributes(attributes)
            engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}

                override fun onDone(utteranceId: String?) = result(utteranceId, true)

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = result(utteranceId, false)

                override fun onError(utteranceId: String?, errorCode: Int) = result(utteranceId, false)

                override fun onStop(utteranceId: String?, interrupted: Boolean) = result(utteranceId, false)
            })
            ready = true
            say()
        } catch (e: Exception) {
            TestLog.error(context, "Sprachausgabe", e)
            finish(false)
        }
    }

    private fun say() {
        startedAt = SystemClock.elapsedRealtime()
        val code = tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, id.toString())
        if (code != TextToSpeech.SUCCESS) {
            TestLog.add(context, "Sprachausgabe abgelehnt (Code $code)")
            main.post { finish(false) }
        }
    }

    /** Kommt aus einem anderen Thread. */
    private fun result(utteranceId: String?, ok: Boolean) {
        main.post {
            if (utteranceId == id.toString()) {
                val ms = SystemClock.elapsedRealtime() - startedAt
                TestLog.add(context, "Sprachausgabe ${if (ok) "fertig" else "abgebrochen"} nach $ms ms")
                finish(ok)
            }
        }
    }

    private fun finish(ok: Boolean) {
        main.removeCallbacks(safety)
        val done = callback ?: return
        callback = null
        if (!closed) done(ok)
    }

    fun shutdown() {
        closed = true
        callback = null
        main.removeCallbacks(safety)
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (e: Exception) {
            // schon beendet
        }
        tts = null
        ready = false
    }
}
