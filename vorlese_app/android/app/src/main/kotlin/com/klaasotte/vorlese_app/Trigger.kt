package com.klaasotte.vorlese_app

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock

/** Beide Ausloeser muenden hier. Alles auf dem Hauptthread. */
object Trigger {
    private val main = Handler(Looper.getMainLooper())
    private var countdown: Runnable? = null
    private var lock: PowerManager.WakeLock? = null

    private val releaseLock = Runnable { releaseWakeLock() }

    fun fire(ctx: Context) {
        val app = ctx.applicationContext
        if (ReadService.busy) {
            TestLog.add(app, "Ablauf laeuft schon, Ausloeser ignoriert")
            return
        }
        if (Prefs.get(app, Prefs.PERMANENT)) {
            val service = ReadService.instance
            if (service == null || !service.permanent) {
                TestLog.add(app, "Dauerdienst laeuft nicht - erst in der App starten. Abbruch.")
                return
            }
            service.startFlow()
            return
        }
        try {
            app.startForegroundService(
                Intent(app, ReadService::class.java).setAction(ReadService.ACTION_RUN),
            )
            TestLog.add(app, "Dienststart aus dem Hintergrund angefordert")
        } catch (e: Exception) {
            TestLog.error(app, "Dienststart aus dem Hintergrund fehlgeschlagen", e)
        }
    }

    /** Testlauf nach [seconds] Sekunden, ohne AlarmManager (der wuerde den Test verfaelschen). */
    fun countdown(ctx: Context, seconds: Int) {
        val app = ctx.applicationContext
        cancel()
        try {
            val power = app.getSystemService(PowerManager::class.java)
            val wake = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "vorleser:countdown")
            wake.setReferenceCounted(false)
            wake.acquire(seconds * 1000L + 15_000L)
            lock = wake
        } catch (e: Exception) {
            TestLog.error(app, "WakeLock", e)
        }
        val started = SystemClock.elapsedRealtime()
        TestLog.add(
            app,
            "Testlauf in $seconds s geplant, Benachrichtigungszugriff verbunden=${NotifListener.connected}",
        )
        val run = Runnable {
            countdown = null
            val after = (SystemClock.elapsedRealtime() - started) / 1000
            TestLog.add(app, "Ausloeser: Testlauf nach $after s")
            fire(app)
            // Kurz wach bleiben, bis der Dienst seinen eigenen WakeLock hat.
            main.postDelayed(releaseLock, 10_000L)
        }
        countdown = run
        main.postDelayed(run, seconds * 1000L)
    }

    private fun cancel() {
        countdown?.let { main.removeCallbacks(it) }
        countdown = null
        main.removeCallbacks(releaseLock)
        releaseWakeLock()
    }

    private fun releaseWakeLock() {
        try {
            lock?.let { if (it.isHeld) it.release() }
        } catch (e: Exception) {
            // schon freigegeben
        }
        lock = null
    }
}
