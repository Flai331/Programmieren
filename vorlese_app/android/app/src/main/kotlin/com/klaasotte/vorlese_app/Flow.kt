package com.klaasotte.vorlese_app

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.os.PowerManager

/**
 * Ein Testablauf: Audiofokus, Ansage, Tastenfenster, Mikrofon, Dialog. Es wird nie etwas
 * verschickt. Alles auf dem Hauptthread; am Ende wird immer alles freigegeben.
 */
class Flow(private val service: ReadService, private val onEnd: () -> Unit) {

    private enum class Step { COMMAND, DICTATE, CONFIRM }

    companion object {
        private const val INTRO = "Testnachricht. Tippe einmal auf den Bud und sprich nach dem Piepton."
        private const val KEY_WINDOW_MS = 15_000L
        private const val TOTAL_MS = 180_000L
        private const val LISTEN_SECONDS = 8
        private const val DICTATE_SECONDS = 15
        private const val MAX_MISSES = 2
    }

    private val main = Handler(Looper.getMainLooper())
    private val audio = service.getSystemService(AudioManager::class.java)
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private val speech = Speech(service, attributes)
    private val keys = Keys(service) { tapped() }
    private val budMic = BudMic(service)
    private var listening: Listening? = null
    private var focus: AudioFocusRequest? = null
    private var wakeLock: PowerManager.WakeLock? = null

    private var done = false
    private var step = Step.COMMAND

    /** true, solange auf den Tipp gewartet wird. */
    private var window = false
    private var misses = 0
    private var askedAgain = false

    /** Die diktierte Antwort: nur im Speicher, nie im Protokoll. */
    private var answer = ""

    private val windowOver = Runnable {
        guard {
            window = false
            TestLog.add(service, "Tastenfenster abgelaufen, kein Tipp")
            finishWith("Zeit abgelaufen.")
        }
    }

    private val total = Runnable { abort("Gesamtzeit abgelaufen") }

    fun start() {
        guard {
            TestLog.musicBefore = audio.isMusicActive
            TestLog.add(service, "Ablauf beginnt")
            val power = service.getSystemService(PowerManager::class.java)
            wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "vorleser:ablauf").also {
                it.setReferenceCounted(false)
                it.acquire(TOTAL_MS + 10_000L)
            }
            main.postDelayed(total, TOTAL_MS)
            requestFocus()
            // Schon vor der Ansage, damit die Tasten sicher bei uns landen.
            keys.start()
            say(INTRO) { openWindow(Step.COMMAND) }
        }
    }

    private fun requestFocus() {
        val pause = Prefs.get(service, Prefs.PAUSE_MUSIC)
        val gain = if (pause) {
            AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
        } else {
            AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
        }
        val request = AudioFocusRequest.Builder(gain)
            .setAudioAttributes(attributes)
            .setOnAudioFocusChangeListener({ change -> TestLog.add(service, "Audiofokus geaendert: $change") }, main)
            .build()
        focus = request
        val result = audio.requestAudioFocus(request)
        TestLog.add(
            service,
            "Audiofokus (${if (pause) "Musik pausieren" else "Musik leiser"}): " +
                if (result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) "erhalten" else "nicht erhalten ($result)",
        )
    }

    private fun guard(block: () -> Unit) {
        if (done) return
        try {
            block()
        } catch (e: Exception) {
            TestLog.error(service, "Fehler im Ablauf", e)
            release()
        }
    }

    private fun say(text: String, next: () -> Unit) {
        speech.speak(text) { guard(next) }
    }

    private fun finishWith(text: String) {
        window = false
        main.removeCallbacks(windowOver)
        say(text) { release() }
    }

    private fun openWindow(next: Step) {
        step = next
        window = true
        TestLog.add(service, "Tastenfenster offen (${stepName()}), 15 s")
        main.removeCallbacks(windowOver)
        main.postDelayed(windowOver, KEY_WINDOW_MS)
    }

    private fun stepName(): String = when (step) {
        Step.COMMAND -> "Befehl"
        Step.DICTATE -> "Diktat"
        Step.CONFIRM -> "Senden?"
    }

    private fun tapped() {
        guard {
            if (!window) {
                TestLog.add(service, "Tipp ausserhalb des Tastenfensters")
                return@guard
            }
            window = false
            main.removeCallbacks(windowOver)
            TestLog.add(service, "Tipp angenommen (${stepName()})")
            if (service.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                TestLog.add(service, "Mikrofon nicht erlaubt")
                finishWith("Das Mikrofon ist nicht erlaubt.")
                return@guard
            }
            service.tryMicrophoneType()
            if (Prefs.get(service, Prefs.BUD_MIC)) {
                budMic.open { guard { listen() } }
            } else {
                TestLog.add(service, "Mikrofon: Handy")
                listen()
            }
        }
    }

    private fun listen() {
        val current = step
        listening?.cancel()
        val created = Listening(
            context = service,
            dictation = current == Step.DICTATE,
            seconds = if (current == Step.DICTATE) DICTATE_SECONDS else LISTEN_SECONDS,
            headset = budMic.active,
            accept = { current == Step.COMMAND && Words.command(it) != "anderes" },
            onDone = { text, error -> guard { heard(current, text, error) } },
        )
        listening = created
        created.start()
    }

    private fun heard(current: Step, text: String, error: Int?) {
        listening = null
        budMic.close()
        if (text.isEmpty()) {
            if (error != null) {
                TestLog.add(service, "Mikrofon/Erkennung fehlgeschlagen (Code $error)")
                finishWith("Das Mikrofon geht nicht. Fehler $error.")
            } else {
                TestLog.add(service, "Nichts gehoert (${stepName()})")
                retry("Ich habe nichts gehört. Tippe und sprich noch einmal.", current)
            }
            return
        }
        when (current) {
            Step.COMMAND -> command(text)
            Step.DICTATE -> {
                TestLog.add(service, "Diktat erhalten, Woerter: ${Words.count(text)}")
                answer = text.trim()
                misses = 0
                askedAgain = false
                say("Deine Antwort: $answer. Senden?") { openWindow(Step.CONFIRM) }
            }
            Step.CONFIRM -> confirm(text)
        }
    }

    private fun retry(sentence: String, next: Step) {
        misses++
        if (misses > MAX_MISSES) {
            finishWith("Abgebrochen.")
        } else {
            say(sentence) { openWindow(next) }
        }
    }

    private fun command(text: String) {
        val command = Words.command(text)
        TestLog.add(service, "Gehoert (Befehl): $command, Woerter: ${Words.count(text)}")
        when (command) {
            "antworten" -> {
                misses = 0
                say("Was möchtest du antworten?") { openWindow(Step.DICTATE) }
            }
            "nochmal" -> {
                misses = 0
                say(INTRO) { openWindow(Step.COMMAND) }
            }
            "weiter" -> finishWith("Übersprungen.")
            else -> retry("Nicht verstanden. Tippe und sag antworten, nochmal oder weiter.", Step.COMMAND)
        }
    }

    private fun confirm(text: String) {
        val word = Words.confirm(text)
        TestLog.add(service, "Gehoert (Senden?): $word, Woerter: ${Words.count(text)}")
        when (word) {
            "ja" -> finishWith("Gesendet, nur Test. Es wurde nichts verschickt.")
            "nein" -> finishWith("Nicht gesendet.")
            else -> if (!askedAgain) {
                askedAgain = true
                say("Senden? Tippe und sag ja oder nein.") { openWindow(Step.CONFIRM) }
            } else {
                finishWith("Nicht gesendet.")
            }
        }
    }

    fun abort(reason: String) {
        if (done) return
        TestLog.add(service, "Ablauf abgebrochen: $reason")
        release()
    }

    private fun release() {
        if (done) return
        done = true
        window = false
        answer = ""
        main.removeCallbacksAndMessages(null)
        listening?.cancel()
        listening = null
        budMic.close()
        speech.shutdown()
        keys.release()
        try {
            focus?.let { audio.abandonAudioFocusRequest(it) }
        } catch (e: Exception) {
            TestLog.error(service, "Audiofokus freigeben", e)
        }
        focus = null
        TestLog.add(service, "Ablauf beendet, alles freigegeben")
        TestLog.musicBefore = null
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (e: Exception) {
            // Zeitlimit hat ihn schon freigegeben
        }
        wakeLock = null
        onEnd()
    }
}
