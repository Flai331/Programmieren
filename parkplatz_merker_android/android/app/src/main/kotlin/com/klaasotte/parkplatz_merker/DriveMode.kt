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
    private val recent = HashMap<String, Long>()
    private val main = Handler(Looper.getMainLooper())

    fun isActive(): Boolean = Config.sessionActive && DriveConfig.load().enabled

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

        DriveOverlay.show(ctx, config, app, message)
        when (level) {
            DriveConfig.FULL -> Speaker.speak(ctx, config, message.spoken)
            DriveConfig.SENDER -> Speaker.speak(ctx, config, "Nachricht von ${message.sender}")
            DriveConfig.SOUND -> Speaker.sound(ctx, config)
        }
        return level
    }

    /** Karte weg und Vorlesen beenden (Sitzungsende). */
    fun stop(ctx: Context) {
        val app = ctx.applicationContext
        val run = Runnable {
            recent.clear()
            DriveOverlay.hide(app)
            Speaker.stop(app)
        }
        if (Looper.myLooper() == Looper.getMainLooper()) run.run() else main.post(run)
    }
}
