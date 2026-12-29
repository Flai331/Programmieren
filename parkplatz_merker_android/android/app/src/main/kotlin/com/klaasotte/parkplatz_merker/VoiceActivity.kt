package com.klaasotte.parkplatz_merker

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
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
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Sprach-Dialog zum Antworten. Eine sichtbare Activity ist nötig, weil Android das Mikrofon
 * im Hintergrund nicht erlaubt. Unten bzw. quer rechts erscheint nur eine kleine Leiste.
 * Alles läuft auf dem Hauptthread.
 */
class VoiceActivity : Activity() {

    /** Worauf gerade gewartet wird. */
    private enum class Listen { ASK, DICTATE, CONFIRM, COUNTDOWN }

    /** Eine Nachricht, auf die geantwortet werden soll. */
    class Request(
        val app: String,
        val message: DriveMessage,
        val reply: DriveReply,
        /** true = "Antworten?" fragen, false = gleich diktieren (Knopf). */
        val ask: Boolean,
    )

    companion object {
        private const val EXPIRE_MS = 80_000L
        private const val LAUNCH_MS = 5_000L
        private const val TOTAL_MS = 60_000L
        private const val START_MS = 100L
        private const val READY_SECONDS = 4
        private const val GRACE_MS = 2_500L
        private const val RESTART_MS = 200L
        private const val DICTATE_SECONDS = 15
        private const val COUNTDOWN_SECONDS = 5
        private const val CONFIRM_SECONDS = 8

        private val main = Handler(Looper.getMainLooper())
        private var appContext: Context? = null

        /** Wird noch vorgelesen, danach folgt die Frage. */
        private var pending: Request? = null

        /** Fenster wird gerade geöffnet. */
        private var launching: Request? = null

        @SuppressLint("StaticFieldLeak") // wird in cleanup() freigegeben
        private var current: VoiceActivity? = null

        private val expire = Runnable { cancelPending() }

        private val launchFailed = Runnable {
            if (launching != null) {
                launching?.let { request -> appContext?.let { log(it, "${request.app}: Fenster nicht geöffnet") } }
                launching = null
                Speaker.release()
            }
        }

        /** Läuft ein Dialog? Dann wird nichts Neues vorgelesen. */
        val running: Boolean
            get() = launching != null || current != null

        private fun log(ctx: Context, text: String) = EventLog.info(ctx, "Fahrmodus: $text")

        fun hasMicrophone(ctx: Context): Boolean =
            ctx.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

        /** Liest [text] vor und fragt danach "Antworten?". */
        fun askAfterReading(ctx: Context, config: DriveSettings, request: Request, text: String) {
            val app = ctx.applicationContext
            appContext = app
            pending = request
            main.removeCallbacks(expire)
            main.postDelayed(expire, EXPIRE_MS)
            Speaker.hold(app, config)
            Speaker.speak(app, config, text) {
                if (pending === request) {
                    pending = null
                    main.removeCallbacks(expire)
                    start(app, config, request)
                }
            }
        }

        /** Die noch nicht gestellte Frage verwerfen. */
        fun cancelPending() {
            main.removeCallbacks(expire)
            if (pending == null) return
            pending = null
            if (!running) Speaker.release()
        }

        /** Frage und Dialog sofort abbrechen, ohne Ansage. */
        fun cancel() {
            cancelPending()
            main.removeCallbacks(launchFailed)
            if (launching != null) {
                launching = null
                Speaker.release()
            }
            current?.end(null)
        }

        /** Öffnet den Dialog, sofern keiner läuft. */
        fun start(ctx: Context, config: DriveSettings, request: Request) {
            if (running) return
            cancelPending()
            val app = ctx.applicationContext
            appContext = app
            if (!hasMicrophone(app)) {
                log(app, "Mikrofon nicht erlaubt")
                if (!request.ask) Speaker.speak(app, config, "Mikrofon nicht erlaubt.", flush = true)
                Speaker.release()
                return
            }
            if (!SpeechRecognizer.isRecognitionAvailable(app)) {
                log(app, "Spracherkennung nicht verfügbar")
                if (!request.ask) Speaker.speak(app, config, "Spracherkennung nicht verfügbar.", flush = true)
                Speaker.release()
                return
            }
            try {
                launching = request
                Speaker.hold(app, config)
                DriveOverlay.makeRoom(app)
                app.startActivity(
                    Intent(app, VoiceActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                main.removeCallbacks(launchFailed)
                main.postDelayed(launchFailed, LAUNCH_MS)
            } catch (e: Exception) {
                launching = null
                Speaker.release()
                log(app, "Antworten-Fenster nicht geöffnet")
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var request: Request? = null
    private lateinit var settings: DriveSettings
    private lateinit var statusView: TextView
    private lateinit var barView: LinearLayout

    /** Grosser Knopf fuer den naechsten Schritt ("Antworten" bzw. "Senden"). */
    private lateinit var primaryView: TextView
    private var primaryAction: (() -> Unit)? = null

    /** Bei "Senden?" wurde schon einmal nachgefragt. */
    private var askedAgain = false

    /** Letzter Fehler der Erkennung in diesem Schritt, 0 = keiner. */
    private var lastError = 0

    private var started = false
    private var done = false

    /** Ab der Diktat-Frage wird ein Abbruch als "Nicht gesendet" gemeldet. */
    private var answering = false
    private var answer = ""

    /** Zählt bei jedem Schritt hoch; Rückrufe älterer Schritte werden ignoriert. */
    private var step = 0

    /** Zählt jeden Recognizer. */
    private var session = 0
    private var recognizer: SpeechRecognizer? = null
    private var tone: ToneGenerator? = null
    private var partial = ""
    private var deadline = 0L
    private var stopping = false
    private var retries = 0
    /** Erkennung direkt auf dem Handy (ohne Netz) verwenden. */
    private var onDevice = false

    /** Nach einem Fehler wurde schon einmal die andere Erkennung versucht. */
    private var switched = false

    /** Das Mikrofon war in diesem Schritt schon offen (Ton gespielt, Zeit laeuft). */
    private var ready = false
    private var startTimer: Runnable? = null
    private var timeUpTimer: Runnable? = null
    private var graceTimer: Runnable? = null

    private val total = Runnable { abort() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val taken = launching
        launching = null
        main.removeCallbacks(launchFailed)
        if (taken == null) {
            done = true
            finishAndRemoveTask()
            return
        }
        request = taken
        current = this
        handler.postDelayed(total, TOTAL_MS)
        try {
            settings = DriveConfig.load()
            onDevice = onDeviceAvailable()
            setFinishOnTouchOutside(false)
            buildViews(taken)
            place()
        } catch (e: Exception) {
            end(null)
        }
    }

    override fun onResume() {
        super.onResume()
        if (done || started) return
        started = true
        guard {
            if (request?.ask == true) ask() else prompt(flush = true)
        }
    }

    override fun onStop() {
        super.onStop()
        // Nicht mehr sichtbar: ohne Mikrofon geht es nicht weiter.
        if (!done) log(applicationContext, "Antworten-Fenster wurde verdeckt")
        abort()
    }

    override fun onDestroy() {
        if (!done) {
            cleanup()
            Speaker.silence()
            Speaker.release()
        }
        super.onDestroy()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        try {
            place()
        } catch (e: Exception) {
            // Lage bleibt
        }
    }

    // --- Oberfläche ---

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density + 0.5f).toInt()

    private fun text(size: Float): TextView {
        val view = TextView(this)
        view.setTextColor(Color.WHITE)
        view.setTextSize(TypedValue.COMPLEX_UNIT_SP, size * (if (settings.large) 1.3f else 1f))
        return view
    }

    private fun rounded(color: String, radius: Int): GradientDrawable =
        GradientDrawable().apply {
            setColor(Color.parseColor(color))
            cornerRadius = dp(radius).toFloat()
        }

    private fun buildViews(taken: Request) {
        val bar = LinearLayout(this)
        bar.orientation = LinearLayout.VERTICAL
        bar.setPadding(dp(12), dp(12), dp(12), dp(12))
        bar.background = rounded("#F51B222D", 20)

        val title = text(16f)
        title.text = "Antwort an ${taken.message.from}"
        title.setTextColor(Color.parseColor("#FF9FB0C8"))
        title.maxLines = 2
        bar.addView(title)

        statusView = text(18f)
        statusView.maxLines = 4
        statusView.setPadding(0, dp(6), 0, dp(10))
        bar.addView(statusView)

        primaryView = text(20f)
        primaryView.gravity = Gravity.CENTER
        primaryView.minHeight = dp(56)
        primaryView.background = rounded("#FF2E7D32", 14)
        primaryView.visibility = View.INVISIBLE
        primaryView.setOnClickListener {
            val action = primaryAction
            if (!done && action != null) guard(action)
        }

        val cancel = text(20f)
        cancel.text = "✕"
        cancel.contentDescription = "Abbrechen"
        cancel.gravity = Gravity.CENTER
        cancel.minHeight = dp(56)
        cancel.background = rounded("#FF2A3342", 14)
        cancel.setOnClickListener { abort() }

        val row = LinearLayout(this)
        row.orientation = LinearLayout.HORIZONTAL
        row.addView(primaryView, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        val cancelParams = LinearLayout.LayoutParams(dp(64), ViewGroup.LayoutParams.WRAP_CONTENT)
        cancelParams.marginStart = dp(8)
        row.addView(cancel, cancelParams)
        bar.addView(row)
        barView = bar
        setContentView(bar)
    }

    /** Kleines Fenster unten bzw. quer unten rechts; der Rest bleibt bedienbar. */
    private fun place() {
        val landscape = resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        window.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
        window.addFlags(
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val params = window.attributes
            params.setFitInsetsTypes(WindowInsets.Type.systemBars())
            window.attributes = params
            // Seit Android 15 zeichnet das Fenster hinter die Navigationsleiste: Platz lassen.
            val nav = windowManager.currentWindowMetrics.windowInsets
                .getInsetsIgnoringVisibility(WindowInsets.Type.navigationBars())
            barView.setPadding(
                dp(12),
                dp(12),
                dp(12) + if (landscape) nav.right else 0,
                dp(12) + nav.bottom,
            )
        }
        window.setGravity(if (landscape) Gravity.BOTTOM or Gravity.END else Gravity.BOTTOM)
        window.setLayout(
            if (landscape) resources.displayMetrics.widthPixels * 40 / 100 else ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
        )
    }

    private fun status(text: String) {
        statusView.text = text
    }

    /** Zeigt den grossen Knopf; ohne [label] wird er ausgeblendet. */
    private fun offer(label: String?, action: (() -> Unit)? = null) {
        primaryAction = action
        primaryView.text = label ?: ""
        primaryView.visibility = if (label == null) View.INVISIBLE else View.VISIBLE
    }

    // --- Ablauf ---

    private fun guard(block: () -> Unit) {
        try {
            block()
        } catch (e: Exception) {
            abort()
        }
    }

    /** Spricht [text] und macht danach mit [next] weiter. */
    private fun say(text: String, flush: Boolean = false, next: () -> Unit) {
        stopListening()
        val mine = step
        Speaker.speak(applicationContext, settings, text, flush) {
            if (!done && mine == step) guard(next)
        }
    }

    private fun ask(flush: Boolean = false) {
        status("Antworten?")
        offer("Antworten") { prompt(flush = true) }
        say("Antworten?", flush) { listen(Listen.ASK, settings.listenSeconds) }
    }

    private fun prompt(flush: Boolean = false) {
        answering = true
        askedAgain = false
        offer(null)
        status("Was möchtest du antworten?")
        say("Was möchtest du antworten?", flush) { listen(Listen.DICTATE, DICTATE_SECONDS) }
    }

    private fun readBack() {
        status("„$answer“ Senden?")
        offer("Senden") { send() }
        say("Deine Antwort: $answer. Senden?") { listen(Listen.CONFIRM, confirmSeconds()) }
    }

    /** Bei "Senden?" laenger zuhoeren: ein verpasstes "Ja" kostet die ganze Antwort. */
    private fun confirmSeconds(): Int = maxOf(settings.listenSeconds, CONFIRM_SECONDS)

    private fun dictated(text: String) {
        answer = text.trim()
        if (answer.isEmpty() || VoiceWords.cancelsDictation(answer)) {
            abort()
            return
        }
        status(answer)
        when (settings.send) {
            "direct" -> send()
            "countdown" -> {
                offer("Jetzt senden") { send() }
                say("Deine Antwort: $answer. Wird gesendet.") {
                    listen(Listen.COUNTDOWN, COUNTDOWN_SECONDS)
                }
            }
            else -> readBack()
        }
    }

    private fun send() {
        val taken = request ?: return end(null)
        val ok = taken.reply.send(applicationContext, answer)
        val result = when {
            !ok -> "nicht gesendet"
            taken.reply.isTest -> "gesendet (Test)"
            else -> "gesendet"
        }
        log(applicationContext, "Antwort an ${taken.app} $result")
        end(
            when {
                !ok -> "Nicht gesendet."
                taken.reply.isTest -> "Gesendet (Test)."
                else -> "Gesendet."
            },
        )
    }

    /** Ende ohne Senden. */
    private fun abort() {
        if (done) return
        val taken = request
        if (answering && taken != null) {
            log(applicationContext, "Antwort an ${taken.app} nicht gesendet")
            end("Nicht gesendet.")
        } else {
            end(null)
        }
    }

    /** Alles freigeben und Fenster schließen; [text] wird zum Schluss noch angesagt. */
    private fun end(text: String?) {
        if (done) return
        cleanup()
        try {
            val context = applicationContext
            // flush bricht auch eine noch laufende Ansage des Dialogs ab.
            if (text != null) Speaker.speak(context, settings, text, flush = true)
            else Speaker.silence()
        } catch (e: Exception) {
            // ohne Ansage
        }
        Speaker.release()
        finishAndRemoveTask()
    }

    private fun cleanup() {
        done = true
        stopListening()
        handler.removeCallbacksAndMessages(null)
        releaseTone()
        if (current === this) current = null
    }

    // --- Zuhören ---

    private fun releaseTone() {
        try {
            tone?.release()
        } catch (e: Exception) {
            // schon freigegeben
        }
        tone = null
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

    /** Beendet den laufenden Schritt samt Recognizer und Zeitgebern. */
    private fun stopListening() {
        step++
        startTimer?.let { handler.removeCallbacks(it) }
        timeUpTimer?.let { handler.removeCallbacks(it) }
        graceTimer?.let { handler.removeCallbacks(it) }
        destroyRecognizer()
    }

    private fun listen(kind: Listen, seconds: Int) {
        stopListening()
        val mine = step
        partial = ""
        stopping = false
        retries = 0
        status(
            when (kind) {
                Listen.ASK -> "Antworten? Hört zu …"
                Listen.DICTATE -> "Hört zu …"
                Listen.CONFIRM -> "„$answer“ Senden?\nHört zu …"
                Listen.COUNTDOWN -> "$answer\nWird gesendet – sag „Stopp“ zum Abbrechen."
            },
        )
        ready = false
        deadline = 0L
        lastError = 0
        startTimer = Runnable {
            if (done || mine != step) return@Runnable
            releaseTone()
            // Sicherung, falls das Mikrofon nie bereit meldet.
            armTimeUp(kind, mine, seconds + READY_SECONDS)
            guard { startRecognizer(kind, mine, seconds) }
        }.also { handler.postDelayed(it, START_MS) }
    }

    private fun armTimeUp(kind: Listen, mine: Int, seconds: Int) {
        timeUpTimer?.let { handler.removeCallbacks(it) }
        deadline = SystemClock.elapsedRealtime() + seconds * 1000L
        val expired = Runnable { timeUp(kind, mine) }
        timeUpTimer = expired
        handler.postDelayed(expired, seconds * 1000L)
    }

    /** Das Mikrofon ist offen: jetzt Ton spielen und die Zuhoerzeit starten. */
    private fun micOpen(kind: Listen, mine: Int, seconds: Int) {
        if (ready || stopping) return
        ready = true
        log(applicationContext, "Mikrofon bereit (${stepName(kind)}, ${if (onDevice) "auf dem Handy" else "online"})")
        armTimeUp(kind, mine, seconds)
        try {
            releaseTone()
            tone = ToneGenerator(AudioManager.STREAM_MUSIC, 90).also {
                it.startTone(ToneGenerator.TONE_PROP_BEEP, 150)
            }
        } catch (e: Exception) {
            releaseTone()
        }
    }

    private fun onDeviceAvailable(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(this)

    /** Zeit abgelaufen: noch kurz auf das Ergebnis des bereits Gesagten warten. */
    private fun timeUp(kind: Listen, mine: Int) {
        if (done || mine != step) return
        stopping = true
        try {
            recognizer?.stopListening()
        } catch (e: Exception) {
            // Ergebnis kommt dann nicht mehr
        }
        val grace = Runnable {
            if (!done && mine == step) guard { nothing(kind) }
        }
        graceTimer = grace
        handler.postDelayed(grace, GRACE_MS)
    }

    private fun startRecognizer(kind: Listen, mine: Int, seconds: Int) {
        destroyRecognizer()
        val own = session
        val created = if (onDevice && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
        } else {
            SpeechRecognizer.createSpeechRecognizer(this)
        }
        recognizer = created
        fun valid() = !done && mine == step && own == session
        created.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                if (valid()) guard { micOpen(kind, mine, seconds) }
            }

            override fun onBeginningOfSpeech() {}

            override fun onRmsChanged(rmsdB: Float) {}

            override fun onBufferReceived(buffer: ByteArray?) {}

            override fun onEndOfSpeech() {}

            override fun onEvent(eventType: Int, params: Bundle?) {}

            override fun onError(error: Int) {
                if (valid()) guard { failed(kind, mine, seconds, error) }
            }

            override fun onResults(results: Bundle?) {
                if (valid()) guard { results(kind, mine, seconds, words(results)) }
            }

            override fun onPartialResults(partialResults: Bundle?) {
                if (valid()) guard { partialResult(kind, words(partialResults)) }
            }
        })
        created.startListening(recognizeIntent(kind))
    }

    private fun recognizeIntent(kind: Listen): Intent {
        val silence = if (kind == Listen.DICTATE) 2000 else 1000
        return Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "de-DE")
            .putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
            .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            .putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, silence)
            .putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, silence)
    }

    private fun words(bundle: Bundle?): List<String> =
        bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
            ?.filter { it.isNotBlank() } ?: emptyList()

    private fun partialResult(kind: Listen, found: List<String>) {
        val first = found.firstOrNull() ?: return
        partial = first
        when (kind) {
            Listen.DICTATE -> status(first)
            Listen.ASK -> status("Antworten? Gehört: $first")
            Listen.CONFIRM -> status("$answer\nSenden? Gehört: $first")
            Listen.COUNTDOWN -> Unit
        }
        // Bei "Antworten?" sofort annehmen: manche Erkennung liefert nur Zwischenergebnisse.
        if (kind == Listen.ASK) {
            val command = VoiceWords.classify(first)
            if (command != VoiceCommand.NONE) {
                stopListening()
                heard(kind, command)
                return
            }
        }
        // "Stopp" beim Herunterzählen sofort annehmen.
        if (kind == Listen.COUNTDOWN && VoiceWords.classify(first) == VoiceCommand.NO) abort()
    }

    /** Kann noch einmal neu zugehört werden? */
    private fun timeLeft(): Boolean = !stopping && deadline - SystemClock.elapsedRealtime() > 1000L

    private fun restart(kind: Listen, mine: Int, seconds: Int) {
        destroyRecognizer()
        val again = Runnable {
            if (!done && mine == step && !stopping) guard { startRecognizer(kind, mine, seconds) }
        }
        startTimer = again
        handler.postDelayed(again, RESTART_MS)
    }

    private fun results(kind: Listen, mine: Int, seconds: Int, found: List<String>) {
        // Leeres Endergebnis: das zuletzt gehoerte Zwischenergebnis zaehlt.
        val first = found.firstOrNull() ?: partial
        if (kind == Listen.DICTATE) {
            if (first.isEmpty()) nothing(kind) else dictated(first)
            return
        }
        // Beim Herunterzählen zählt jede Deutung, die nach Abbrechen klingt.
        val command = if (kind == Listen.COUNTDOWN) {
            val all = (found + partial).map { VoiceWords.classify(it) }
            when {
                VoiceCommand.EDIT in all -> VoiceCommand.EDIT
                VoiceCommand.NO in all -> VoiceCommand.NO
                else -> VoiceCommand.NONE
            }
        } else {
            VoiceWords.classify(first)
        }
        if (command == VoiceCommand.NONE) {
            // Etwas anderes (z. B. Gespräch): bis zum Zeitende weiter zuhören.
            // Das Endergebnis gilt, nicht ein frueheres Zwischenergebnis ("ja" in "ja schau mal").
            partial = first
            if (timeLeft()) restart(kind, mine, seconds) else nothing(kind)
            return
        }
        stopListening()
        heard(kind, command)
    }

    /** Fuers Protokoll, ohne Inhalt. */
    private fun stepName(kind: Listen): String = when (kind) {
        Listen.ASK -> "Frage"
        Listen.DICTATE -> "Diktat"
        Listen.CONFIRM -> "Senden?"
        Listen.COUNTDOWN -> "Abbruchzeit"
    }

    private fun heard(kind: Listen, command: VoiceCommand) {
        val word = when (command) {
            VoiceCommand.YES -> "ja"
            VoiceCommand.NO -> "nein"
            VoiceCommand.AGAIN -> "nochmal"
            VoiceCommand.EDIT -> "aendern"
            VoiceCommand.NONE -> "nichts"
        }
        log(applicationContext, "Verstanden (${stepName(kind)}): $word")
        when (kind) {
            Listen.ASK -> when (command) {
                VoiceCommand.YES -> prompt()
                VoiceCommand.AGAIN -> {
                    val message = request?.message ?: return abort()
                    say(message.spoken) { ask() }
                }
                else -> abort()
            }
            Listen.CONFIRM -> when (command) {
                VoiceCommand.YES -> send()
                VoiceCommand.EDIT -> prompt()
                VoiceCommand.AGAIN -> readBack()
                else -> abort()
            }
            Listen.COUNTDOWN -> if (command == VoiceCommand.EDIT) prompt() else abort()
            Listen.DICTATE -> abort()
        }
    }

    /** Bis zum Zeitende nichts Verwertbares gehört. */
    private fun nothing(kind: Listen) {
        val last = partial
        stopListening()
        // Auch ein Befehl, der nur als Zwischenergebnis ankam, zaehlt.
        if (kind == Listen.ASK || kind == Listen.CONFIRM) {
            val command = VoiceWords.classify(last)
            if (command != VoiceCommand.NONE) {
                heard(kind, command)
                return
            }
        }
        if (last.isEmpty()) {
            val code = if (lastError != 0) ", Code $lastError" else ""
            log(applicationContext, "Nichts verstanden (${stepName(kind)})" + (if (ready) "" else ", Mikrofon war nicht bereit") + code)
        } else if (kind != Listen.DICTATE) {
            // Nur die Anzahl, nie den Inhalt.
            log(applicationContext, "Kein Befehl erkannt (${stepName(kind)}), Woerter: ${last.trim().split(" ").size}")
        }
        when (kind) {
            // Ohne Widerspruch wird gesendet.
            Listen.COUNTDOWN -> if (VoiceWords.classify(last) == VoiceCommand.EDIT) prompt() else send()
            // Bei "sofort senden" nie ein halbes Ergebnis verschicken.
            Listen.DICTATE -> if (last.isNotEmpty() && settings.send != "direct") dictated(last) else abort()
            Listen.ASK -> abort()
            Listen.CONFIRM -> if (!askedAgain) {
                askedAgain = true
                status("$answer\nSenden? Sag „Ja“ oder tippe auf „Senden“.")
                say("Senden? Ja oder nein.") { listen(Listen.CONFIRM, confirmSeconds()) }
            } else {
                abort()
            }
        }
    }

    /** Netz-, Server- oder Sprachpaket-Fehler: die andere Erkennung kann helfen. */
    private fun otherRecognizerMayHelp(error: Int): Boolean =
        error == SpeechRecognizer.ERROR_NETWORK ||
            error == SpeechRecognizer.ERROR_NETWORK_TIMEOUT ||
            error == SpeechRecognizer.ERROR_SERVER ||
            error == SpeechRecognizer.ERROR_SERVER_DISCONNECTED ||
            error == SpeechRecognizer.ERROR_TOO_MANY_REQUESTS ||
            error == SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED ||
            error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE

    /** Deutsches Sprachpaket fuer die Erkennung ohne Netz anfordern (ab Android 13). */
    private fun requestLanguagePack(kind: Listen) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        try {
            recognizer?.triggerModelDownload(recognizeIntent(kind))
            log(applicationContext, "Deutsches Sprachpaket angefordert")
        } catch (e: Exception) {
            // Download bietet dieses Handy nicht an
        }
    }

    private fun failed(kind: Listen, mine: Int, seconds: Int, error: Int) {
        val used = if (onDevice) "auf dem Handy" else "online"
        val otherAvailable = onDevice || onDeviceAvailable()
        lastError = error
        when {
            error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> {
                log(applicationContext, "Mikrofon nicht erlaubt")
                abort()
            }
            stopping -> nothing(kind)
            otherRecognizerMayHelp(error) && !switched && otherAvailable -> {
                log(applicationContext, "Spracherkennung $used: Code $error, versuche die andere")
                if (onDevice && error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE) requestLanguagePack(kind)
                switched = true
                onDevice = !onDevice
                // Neue Erkennung braucht wieder Zeit zum Starten.
                ready = false
                armTimeUp(kind, mine, seconds + READY_SECONDS)
                restart(kind, mine, seconds)
            }
            error == SpeechRecognizer.ERROR_NO_MATCH || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> {
                val heardSomething = kind == Listen.DICTATE && partial.isNotEmpty()
                if (!heardSomething && timeLeft()) restart(kind, mine, seconds) else nothing(kind)
            }
            (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY || error == SpeechRecognizer.ERROR_CLIENT) &&
                retries < 2 -> {
                retries++
                restart(kind, mine, seconds)
            }
            // Ohne funktionierendes Mikrofon nie senden (auch kein "Stopp" möglich).
            else -> {
                log(applicationContext, "Spracherkennung $used fehlgeschlagen (Code $error)")
                abort()
            }
        }
    }
}
