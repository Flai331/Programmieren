package com.klaasotte.vorlese_app

import android.app.Notification
import android.content.ComponentName
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Nur Ausloeser fuer den Test: Vom Inhalt fremder Benachrichtigungen wird nichts gelesen,
 * gespeichert oder protokolliert.
 */
class NotifListener : NotificationListenerService() {

    companion object {
        var connected = false
            private set
    }

    override fun onListenerConnected() {
        connected = true
    }

    override fun onListenerDisconnected() {
        connected = false
        try {
            requestRebind(ComponentName(this, NotifListener::class.java))
        } catch (e: Exception) {
            TestLog.error(this, "Benachrichtigungszugriff neu verbinden", e)
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        try {
            if (sbn == null || !Prefs.get(this, Prefs.ARMED)) return
            if (sbn.packageName == packageName || sbn.isOngoing) return
            val notification = sbn.notification ?: return
            if (notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
            // Nur Art der Benachrichtigung, nicht ihr Inhalt.
            val messaging = notification.extras
                ?.getString(Notification.EXTRA_TEMPLATE)
                ?.endsWith("MessagingStyle") == true
            if (!messaging && notification.category != Notification.CATEGORY_MESSAGE) return
            if (ReadService.busy) return
            Prefs.set(this, Prefs.ARMED, false)
            TestLog.add(this, "Ausloeser: echte Nachricht (Inhalt wird nicht gelesen)")
            Trigger.fire(this)
        } catch (e: Exception) {
            TestLog.error(this, "Fehler beim Ausloesen", e)
        }
    }
}
