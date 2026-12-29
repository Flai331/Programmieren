package com.klaasotte.vorlese_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder

/**
 * Vordergrunddienst. Entweder dauerhaft (aus der sichtbaren App gestartet, mit Mikrofon-Typ)
 * oder nur fuer einen Ablauf (aus dem Hintergrund als mediaPlayback gestartet).
 */
class ReadService : Service() {

    companion object {
        const val ACTION_PERMANENT = "com.klaasotte.vorlese_app.PERMANENT"
        const val ACTION_RUN = "com.klaasotte.vorlese_app.RUN"
        const val ACTION_STOP = "com.klaasotte.vorlese_app.STOP"
        private const val CHANNEL = "dienst"
        private const val ID = 1
        private const val MEDIA = ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
        private const val MIC_AND_MEDIA =
            ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK

        var instance: ReadService? = null
            private set

        /** Laeuft gerade ein Ablauf? */
        val busy: Boolean
            get() = instance?.flow != null

        /** Nur aus der sichtbaren Activity aufrufen. */
        fun startPermanent(ctx: Context) {
            try {
                ctx.startForegroundService(Intent(ctx, ReadService::class.java).setAction(ACTION_PERMANENT))
            } catch (e: Exception) {
                TestLog.error(ctx, "Dauerdienst-Start fehlgeschlagen", e)
            }
        }

        fun stop(ctx: Context) {
            try {
                ctx.stopService(Intent(ctx, ReadService::class.java))
            } catch (e: Exception) {
                TestLog.error(ctx, "Dienst beenden", e)
            }
        }
    }

    /** true = Dauerdienst mit Mikrofon-Typ laeuft. */
    var permanent = false
        private set

    private var flow: Flow? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PERMANENT -> {
                if (foreground(MIC_AND_MEDIA, "Dauerdienst starten (microphone|mediaPlayback)")) {
                    permanent = true
                } else {
                    // Nach startForegroundService muss ein startForeground folgen, sonst Absturz.
                    foreground(MEDIA, "Ersatzweise nur mediaPlayback vor dem Beenden")
                    end()
                }
            }
            ACTION_RUN -> {
                if (flow == null && !permanent) {
                    if (foreground(MEDIA, "Vordergrunddienst mediaPlayback aus dem Hintergrund")) {
                        startFlow()
                    } else {
                        end()
                    }
                }
            }
            ACTION_STOP -> {
                TestLog.add(this, "Beenden ueber die Benachrichtigung")
                end()
            }
            else -> end()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        flow?.abort("Dienst wird beendet")
        flow = null
        permanent = false
        if (instance === this) instance = null
        TestLog.add(this, "Dienst beendet")
        super.onDestroy()
    }

    private fun end() {
        flow?.abort("Dienst wird beendet")
        permanent = false
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun foreground(type: Int, what: String): Boolean = try {
        startForeground(ID, notification(), type)
        TestLog.add(this, "$what: Erfolg")
        true
    } catch (e: Exception) {
        TestLog.error(this, "$what: fehlgeschlagen", e)
        false
    }

    /** Beim Bud-Tipp ohne Dauerdienst: Mikrofon-Typ nachholen (darf scheitern). */
    fun tryMicrophoneType() {
        if (permanent) {
            TestLog.add(this, "Dienst hat den Mikrofon-Typ seit dem Start")
            return
        }
        foreground(MIC_AND_MEDIA, "Mikrofon-Typ beim Tipp nachholen")
    }

    fun startFlow() {
        if (flow != null) return
        var created: Flow? = null
        created = Flow(this) {
            if (flow === created) {
                flow = null
                if (!permanent) end()
            }
        }
        flow = created
        created.start()
    }

    private fun notification(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, "Vorleser-Dienst", NotificationManager.IMPORTANCE_LOW),
        )
        val stop = PendingIntent.getService(
            this,
            0,
            Intent(this, ReadService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle("Vorleser ist bereit")
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, "Beenden", stop).build())
            .build()
    }
}
