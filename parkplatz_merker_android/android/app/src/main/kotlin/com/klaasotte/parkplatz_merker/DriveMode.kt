package com.klaasotte.parkplatz_merker

import android.app.Notification
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationCompat

/** Eine erkannte Nachricht. */
data class DriveMessage(
    val pkg: String,
    val sender: String,
    val text: String,
    val isGroup: Boolean,
    val groupName: String,
) {
    /** "Anna" bzw. "Anna in Familie". */
    val from: String
        get() = if (isGroup && groupName.isNotEmpty()) "$sender in $groupName" else sender

    /** Vorlesetext mit Inhalt. */
    val spoken: String
        get() = if (isGroup && groupName.isNotEmpty()) "$from: $text" else "Nachricht von $sender: $text"
}

/** Fahrmodus: Nachrichten im Auto anzeigen und vorlesen. */
object DriveMode {
    private const val DEDUP_MS = 3 * 60_000L

    /** Ältere Nachrichten sind nur neu eingeblendet (z. B. nach dem Lesen am anderen Gerät). */
    private const val MAX_AGE_MS = 2 * 60_000L
    private const val TEST_MS = 2 * 60 * 60_000L
    private const val MAX_HISTORY = 10
    private val recent = HashMap<String, Long>()
    private val main = Handler(Looper.getMainLooper())

    /** Angezeigte Nachricht für die Fahransicht. */
    private class Shown(val app: String, val message: DriveMessage, val time: Long, var reply: DriveReply?)

    /** Neueste zuerst. Nur im Speicher: nie speichern, nie protokollieren. */
    private val history = ArrayList<Shown>()

    /** Testnachricht kurz nach dem Start des Tests, sobald Maps offen ist. */
    private var testMessage: Runnable? = null

    /** Die App ist gerade in einer Bildschirmhaelfte zu sehen; dann keine Karte. */
    @Volatile var panelInSplit = false

    /** Maps nach vorne holen, mit Teilung falls gewuenscht und moeglich. */
    private fun showMaps(ctx: Context, config: DriveSettings, delayMs: Long, fromForeground: Boolean) {
        val service = ForceStopService.instance
        if (config.split && !panelInSplit && service != null) {
            main.postDelayed({
                try {
                    service.splitWithMaps()
                } catch (e: Exception) {
                    EventLog.info(service, "Splitscreen: Fehler ${e.javaClass.simpleName}")
                }
            }, delayMs)
        } else {
            if (config.split && service == null) {
                EventLog.info(ctx, "Splitscreen: Bedienungshilfe nicht aktiv")
            }
            // Schon geteilt: nichts oeffnen, sonst wuerde eine Haelfte ersetzt.
            if (!panelInSplit) AppLauncher.launchMaps(ctx, delayMs, fromForeground)
        }
    }

    /** Einsteigen: Maps nach den anderen Apps öffnen, damit es vorne liegt. */
    fun onCarStart(ctx: Context) {
        val config = DriveConfig.load()
        if (!config.enabled || !config.openMaps) return
        val others = try {
            org.json.JSONArray(Config.launchApps.ifEmpty { "[]" }).length()
        } catch (e: Exception) {
            0
        }
        showMaps(ctx.applicationContext, config, others * 1500L + 500L, false)
    }

    fun isTesting(): Boolean = Config.driveTestUntil > System.currentTimeMillis()

    /** Im Test auch ohne Sitzung und bei ausgeschaltetem Hauptschalter aktiv. */
    fun isActive(): Boolean =
        !Config.drivePaused && (isTesting() || (DriveConfig.load().enabled && Config.sessionActive))

    /**
     * Test starten bzw. beenden. Die Auto-Sitzung bleibt unberührt. Nach 2 Stunden
     * endet der Test von selbst, falls man das Beenden vergisst.
     */
    fun setTesting(ctx: Context, on: Boolean) {
        if (on) {
            Config.drivePaused = false
            Config.driveTestUntil = System.currentTimeMillis() + TEST_MS
            EventLog.info(ctx, "Fahrmodus-Test: gestartet")
            val config = DriveConfig.load()
            if (config.openMaps) {
                showMaps(ctx.applicationContext, config, 300L, true)
                val app = ctx.applicationContext
                testMessage?.let { main.removeCallbacks(it) }
                testMessage = Runnable { if (isTesting()) test(app) }.also { main.postDelayed(it, if (config.split) 9000L else 5000L) }
            }
        } else {
            Config.driveTestUntil = 0L
            EventLog.info(ctx, "Fahrmodus-Test: beendet")
            stop(ctx)
        }
    }

    /** Für diese Fahrt aus bzw. wieder an. Die Nachrichtenliste bleibt erhalten. */
    fun setPaused(ctx: Context, paused: Boolean) {
        Config.drivePaused = paused
        if (paused) {
            val app = ctx.applicationContext
            onMain {
                VoiceActivity.cancel()
                DriveOverlay.hide(app)
                Speaker.stop(app)
            }
        }
    }

    /** Letzte Nachrichten für den MethodChannel, neueste zuerst. */
    fun messages(): List<Map<String, Any>> = synchronized(history) {
        history.map {
            mapOf(
                "app" to it.app,
                "from" to it.message.from,
                "text" to it.message.text,
                "time" to it.time,
                "canReply" to (it.reply != null),
            )
        }
    }

    /**
     * Liest eine Nachricht der Liste komplett vor. [time] geht vor [index], falls inzwischen
     * neue Nachrichten dazugekommen sind.
     */
    fun speakMessage(ctx: Context, index: Int, time: Long?) {
        val entry = synchronized(history) {
            if (time != null) history.firstOrNull { it.time == time } else history.getOrNull(index)
        } ?: return
        VoiceActivity.cancel()
        Speaker.speak(ctx.applicationContext, DriveConfig.load(), entry.message.spoken, flush = true)
    }

    /** Knopf "Antworten" (Karte bzw. Fahransicht): gleich diktieren. */
    fun reply(ctx: Context, time: Long) {
        val entry = synchronized(history) { history.firstOrNull { it.time == time } } ?: return
        val app = ctx.applicationContext
        val config = DriveConfig.load()
        val reply = entry.reply
        if (reply == null) {
            Speaker.speak(app, config, "Bei ${entry.app} kann ich nicht antworten.", flush = true)
            return
        }
        VoiceActivity.start(app, config, VoiceActivity.Request(entry.app, entry.message, reply, false))
    }

    fun clearMessages() {
        synchronized(history) { history.clear() }
    }

    private fun onMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) block() else main.post { block() }
    }

    /** Von [NotifListener] auf dem Hauptthread aufgerufen. */
    fun onPosted(ctx: Context, sbn: StatusBarNotification) {
        if (sbn.packageName == ctx.packageName) return
        if (sbn.packageName !in DriveConfig.MESSENGERS) return
        if (!isActive()) return
        val n = sbn.notification ?: return
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        if (n.flags and Notification.FLAG_ONGOING_EVENT != 0) return
        val message = read(sbn.packageName, n) ?: return

        val now = System.currentTimeMillis()
        recent.entries.removeAll { now - it.value >= DEDUP_MS }
        val key = "${message.pkg}|${message.sender}|${message.text}"
        val reply = DriveReply.from(n)
        if (recent.containsKey(key)) {
            // Neu eingeblendet: die frischere Antworten-Funktion übernehmen.
            if (reply != null) {
                synchronized(history) { history.firstOrNull { it.message == message }?.reply = reply }
            }
            return
        }
        recent[key] = now

        handle(ctx.applicationContext, message, reply)
    }

    private fun read(pkg: String, n: Notification): DriveMessage? {
        val style = NotificationCompat.MessagingStyle.extractMessagingStyleFromNotification(n)
        if (style != null) {
            val last = style.messages.lastOrNull() ?: return null
            // Ohne Person stammt die Nachricht von mir selbst.
            val person = last.person ?: return null
            if (last.timestamp > 0 && System.currentTimeMillis() - last.timestamp > MAX_AGE_MS) return null
            val sender = person.name?.toString()?.trim() ?: ""
            val text = last.text?.toString()?.trim() ?: ""
            if (sender.isEmpty() || text.isEmpty()) return null
            return DriveMessage(
                pkg, sender, text,
                style.isGroupConversation,
                style.conversationTitle?.toString()?.trim() ?: "",
            )
        }
        if (n.`when` > 0 && System.currentTimeMillis() - n.`when` > MAX_AGE_MS) return null
        val extras = n.extras ?: return null
        val sender = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: ""
        if (sender.isEmpty() || text.isEmpty()) return null
        return DriveMessage(pkg, sender, text, false, "")
    }

    /**
     * Testnachricht aus der App: ohne [isActive] und ohne Doppel-Filter.
     * Liefert die angewendete Stufe, "off" wenn die App ausgeschaltet ist.
     */
    fun test(ctx: Context): String {
        val message = DriveMessage(
            "com.whatsapp", "Anna", "Bin gleich da, wartest du am Eingang?", false, "",
        )
        return handle(ctx.applicationContext, message, DriveReply.test())
    }

    private fun handle(ctx: Context, message: DriveMessage, reply: DriveReply?): String {
        val config = DriveConfig.load()
        val output = DriveConfig.outputKind(ctx)
        val level = DriveConfig.levelFor(config, message.pkg, message.sender, message.isGroup, output)
            ?: return "off"
        val app = DriveConfig.MESSENGERS[message.pkg] ?: message.pkg
        // Nie den Nachrichtentext protokollieren.
        EventLog.info(ctx, "Fahrmodus: Nachricht von $app (Stufe $level, Ausgabe $output)")
        if (level == DriveConfig.MUTE) return level

        val time = System.currentTimeMillis()
        synchronized(history) {
            history.add(0, Shown(app, message, time, reply))
            while (history.size > MAX_HISTORY) history.removeAt(history.size - 1)
        }
        // In der geteilten Ansicht steht die Nachricht schon unten.
        if (!panelInSplit) DriveOverlay.show(ctx, config, app, message, time, reply != null)
        // Während eines Dialogs nichts überlagern: nur Karte und Liste.
        if (VoiceActivity.running) return level
        when (level) {
            DriveConfig.FULL -> {
                // Eine neue Ansage ersetzt eine noch nicht gestellte Frage.
                VoiceActivity.cancelPending()
                if (reply != null && mayAsk(ctx, config)) {
                    val request = VoiceActivity.Request(app, message, reply, true)
                    VoiceActivity.askAfterReading(ctx, config, request, message.spoken)
                } else {
                    Speaker.speak(ctx, config, message.spoken)
                }
            }
            DriveConfig.SENDER -> {
                VoiceActivity.cancelPending()
                Speaker.speak(ctx, config, "Nachricht von ${message.sender}")
            }
            DriveConfig.SOUND -> Speaker.sound(ctx, config)
        }
        return level
    }

    /** Freihändig fragen: braucht das Einblenden (Start aus dem Hintergrund) und das Mikrofon. */
    private fun mayAsk(ctx: Context, config: DriveSettings): Boolean {
        if (!config.handsFree || !Settings.canDrawOverlays(ctx)) return false
        if (VoiceActivity.hasMicrophone(ctx)) return true
        EventLog.info(ctx, "Fahrmodus: Mikrofon nicht erlaubt")
        return false
    }

    /** Karte weg, Vorlesen beenden, Liste leeren (Sitzungs- bzw. Testende). */
    fun stop(ctx: Context) {
        val app = ctx.applicationContext
        clearMessages()
        onMain {
            testMessage?.let { main.removeCallbacks(it) }
            testMessage = null
            recent.clear()
            VoiceActivity.cancel()
            DriveOverlay.hide(app)
            Speaker.stop(app)
        }
    }
}
