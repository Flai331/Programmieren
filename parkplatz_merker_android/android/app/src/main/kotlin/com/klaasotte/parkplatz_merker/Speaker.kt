package com.klaasotte.parkplatz_merker

import android.content.ComponentName
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.ToneGenerator
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/** Vorlesen und Hinweiston mit Audiofokus. Alles läuft auf dem Hauptthread. */
object Speaker {
    private const val SAFETY_MS = 90_000L
    private const val TONE_MS = 600L
    private const val MAX_CHARS = 3900

    private val main = Handler(Looper.getMainLooper())
    private var tts: TextToSpeech? = null
    private var ready = false
    private var appContext: Context? = null
    private var settings: DriveSettings? = null

    /** Sätze, die auf das Ende der Initialisierung warten, mit ihrem Rückruf. */
    private val pending = ArrayList<Pair<String, (() -> Unit)?>>()

    /** Rückrufe der Sätze in [speaking]. */
    private val callbacks = HashMap<String, () -> Unit>()

    /** Während eines Sprach-Dialogs bleibt der Audiofokus erhalten. */
    private var held = false

    /** Kennungen der Sätze, die noch gesprochen werden. */
    private val speaking = HashSet<String>()
    private var counter = 0
    private var tone: ToneGenerator? = null
    private var focus: AudioFocusRequest? = null

    private val safety = Runnable {
        dropSpeaking()
        releaseTone()
        if (!held) abandonFocus()
    }

    private val toneEnd = Runnable {
        releaseTone()
        finishIfIdle()
    }

    private val attributes: AudioAttributes by lazy {
        AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
    }

    /**
     * [flush] bricht laufende Sätze ab (Knopf "Vorlesen"). [onDone] wird genau einmal auf dem
     * Hauptthread aufgerufen, auch bei Fehler oder Abbruch.
     */
    fun speak(
        ctx: Context,
        config: DriveSettings,
        text: String,
        flush: Boolean = false,
        onDone: (() -> Unit)? = null,
    ) {
        try {
            appContext = ctx.applicationContext
            settings = config
            if (flush) {
                dropPending()
                dropSpeaking()
                tts?.stop()
            }
            if (ready) {
                say(text, onDone)
                return
            }
            pending.add(text to onDone)
            if (tts == null) init(ctx.applicationContext)
        } catch (e: Exception) {
            // Schon eingereihte Rückrufe löst stop() aus.
            val queued = pending.any { it.second === onDone } || callbacks.values.any { it === onDone }
            if (!queued) fire(onDone)
            stop(ctx)
        }
    }

    /** Audiofokus bis [release] bzw. [stop] halten (Hörbuch bleibt pausiert). */
    fun hold(ctx: Context, config: DriveSettings) {
        appContext = ctx.applicationContext
        settings = config
        held = true
        requestFocus()
    }

    fun release() {
        held = false
        finishIfIdle()
    }

    /** Laufende Sätze abbrechen, die Sprachausgabe bleibt bereit. */
    fun silence() {
        dropPending()
        dropSpeaking()
        try {
            tts?.stop()
        } catch (e: Exception) {
            // schon beendet
        }
        finishIfIdle()
    }

    private fun fire(callback: (() -> Unit)?) {
        if (callback == null) return
        main.post {
            try {
                callback()
            } catch (e: Exception) {
                appContext?.let { EventLog.info(it, "Fahrmodus: Fehler nach der Ansage") }
            }
        }
    }

    private fun dropPending() {
        val dropped = pending.map { it.second }
        pending.clear()
        dropped.forEach { fire(it) }
    }

    private fun dropSpeaking() {
        val dropped = callbacks.values.toList()
        callbacks.clear()
        speaking.clear()
        dropped.forEach { fire(it) }
    }

    private fun init(ctx: Context) {
        var created: TextToSpeech? = null
        // Erst nach der Zuweisung auswerten: der Rückruf kann schon im Konstruktor kommen.
        created = TextToSpeech(ctx) { status ->
            main.post {
                if (created != null && created === tts) onInit(status)
            }
        }
        tts = created
    }

    private fun onInit(status: Int) {
        try {
            val engine = tts ?: return
            if (status != TextToSpeech.SUCCESS) {
                appContext?.let { EventLog.info(it, "Fahrmodus: Sprachausgabe nicht verfügbar") }
                shutdown()
                dropPending()
                finishIfIdle()
                return
            }
            engine.language = Locale.GERMANY
            engine.setAudioAttributes(attributes)
            engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}

                override fun onDone(utteranceId: String?) = finished(utteranceId)

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = finished(utteranceId)

                override fun onError(utteranceId: String?, errorCode: Int) = finished(utteranceId)

                override fun onStop(utteranceId: String?, interrupted: Boolean) = finished(utteranceId)
            })
            ready = true
            val queued = ArrayList(pending)
            pending.clear()
            for ((text, onDone) in queued) say(text, onDone)
        } catch (e: Exception) {
            shutdown()
            dropPending()
            finishIfIdle()
        }
    }

    private fun say(text: String, onDone: (() -> Unit)?) {
        val engine = tts
        if (engine == null) {
            fire(onDone)
            return
        }
        requestFocus()
        counter++
        val id = "drive$counter"
        speaking.add(id)
        if (onDone != null) callbacks[id] = onDone
        armSafety()
        val result = engine.speak(text.take(MAX_CHARS), TextToSpeech.QUEUE_ADD, null, id)
        if (result != TextToSpeech.SUCCESS) {
            shutdown()
            finishIfIdle()
        }
    }

    /** Rückrufe kommen aus einem anderen Thread. */
    private fun finished(utteranceId: String?) {
        main.post {
            if (utteranceId != null) {
                speaking.remove(utteranceId)
                fire(callbacks.remove(utteranceId))
            }
            finishIfIdle()
        }
    }

    /** Kurzer Hinweiston (Medienlautstärke, wie die Ansage). */
    fun sound(ctx: Context, config: DriveSettings) {
        try {
            appContext = ctx.applicationContext
            settings = config
            requestFocus()
            releaseTone()
            val generator = ToneGenerator(AudioManager.STREAM_MUSIC, 90)
            tone = generator
            generator.startTone(ToneGenerator.TONE_PROP_BEEP2, 300)
            armSafety()
            main.removeCallbacks(toneEnd)
            main.postDelayed(toneEnd, TONE_MS)
        } catch (e: Exception) {
            releaseTone()
            finishIfIdle()
        }
    }

    fun stop(ctx: Context) {
        appContext = ctx.applicationContext
        held = false
        dropPending()
        dropSpeaking()
        main.removeCallbacks(safety)
        main.removeCallbacks(toneEnd)
        shutdown()
        releaseTone()
        abandonFocus()
    }

    private fun shutdown() {
        ready = false
        dropSpeaking()
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (e: Exception) {
            // schon beendet
        }
        tts = null
    }

    private fun releaseTone() {
        try {
            tone?.release()
        } catch (e: Exception) {
            // schon freigegeben
        }
        tone = null
    }

    private fun armSafety() {
        main.removeCallbacks(safety)
        main.postDelayed(safety, SAFETY_MS)
    }

    private fun finishIfIdle() {
        if (speaking.isEmpty() && pending.isEmpty() && tone == null) {
            main.removeCallbacks(safety)
            if (!held) abandonFocus()
        }
    }

    private fun requestFocus() {
        // Schon gehalten: nicht neu bestimmen (der pausierte Player spielt dann ja nicht mehr).
        if (focus != null) return
        val ctx = appContext ?: return
        val config = settings ?: return
        val gain = when (config.media) {
            "none" -> return
            "pause" -> AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
            "duck" -> AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
            else -> if (playingPackage(ctx) in config.pauseApps) {
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
            } else {
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
            }
        }
        try {
            val am = ctx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            val request = AudioFocusRequest.Builder(gain)
                .setAudioAttributes(attributes)
                .build()
            am.requestAudioFocus(request)
            focus = request
        } catch (e: Exception) {
            // ohne Fokus weiterlesen
        }
    }

    private fun abandonFocus() {
        val request = focus ?: return
        focus = null
        try {
            val am = appContext?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            am?.abandonAudioFocusRequest(request)
        } catch (e: Exception) {
            // nichts zu tun
        }
    }

    /** Paket der App, die gerade abspielt (über den Benachrichtigungszugriff). */
    private fun playingPackage(ctx: Context): String = try {
        val msm = ctx.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
        msm?.getActiveSessions(ComponentName(ctx, NotifListener::class.java))
            ?.firstOrNull { it.playbackState?.state == PlaybackState.STATE_PLAYING }
            ?.packageName ?: ""
    } catch (e: Exception) {
        ""
    }
}
