package com.klaasotte.parkplatz_merker

import android.app.Notification
import android.content.Context
import android.os.Handler
import android.os.Looper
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
    private class Shown(val app: String, val message: DriveMessage, val time: Long)

    /** Neueste zuerst. Nur im Speicher: nie speichern, nie protokollieren. */
    private val history = ArrayList<Shown>()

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
                DriveOverlay.hide(app)
                Speaker.stop(app)
            }
        }
    }

    /** Letzte Nachrichten für den MethodChannel, neueste zuerst. */
    fun messages(): List<Map<String, Any>> = synchronized(history) {
        history.map {
            mapOf("app" to it.app, "from" to it.message.from, "text" to it.message.text, "time" to it.time)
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
        Speaker.speak(ctx.applicationContext, DriveConfig.load(), entry.message.spoken, flush = true)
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
        if (recent.containsKey(key)) return
        recent[key] = now

        handle(ctx.applicationContext, message)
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
        return handle(ctx.applicationContext, message)
    }

    private fun handle(ctx: Context, message: DriveMessage): String {
        val config = DriveConfig.load()
        val output = DriveConfig.outputKind(ctx)
        val level = DriveConfig.levelFor(config, message.pkg, message.sender, message.isGroup, output)
            ?: return "off"
        val app = DriveConfig.MESSENGERS[message.pkg] ?: message.pkg
        // Nie den Nachrichtentext protokollieren.
        EventLog.info(ctx, "Fahrmodus: Nachricht von $app (Stufe $level, Ausgabe $output)")
        if (level == DriveConfig.MUTE) return level

        synchronized(history) {
            history.add(0, Shown(app, message, System.currentTimeMillis()))
            while (history.size > MAX_HISTORY) history.removeAt(history.size - 1)
        }
        DriveOverlay.show(ctx, config, app, message)
        when (level) {
            DriveConfig.FULL -> Speaker.speak(ctx, config, message.spoken)
            DriveConfig.SENDER -> Speaker.speak(ctx, config, "Nachricht von ${message.sender}")
            DriveConfig.SOUND -> Speaker.sound(ctx, config)
        }
        return level
    }

    /** Karte weg, Vorlesen beenden, Liste leeren (Sitzungs- bzw. Testende). */
    fun stop(ctx: Context) {
        val app = ctx.applicationContext
        clearMessages()
        onMain {
            recent.clear()
            DriveOverlay.hide(app)
            Speaker.stop(app)
        }
    }
}
