package com.klaasotte.parkplatz_merker

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.IntentCompat
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * App-Update direkt in der App: neueste APK herunterladen und dem Android-Installer
 * übergeben (PackageInstaller). Beim ersten Mal fragt Android nach; hat die App sich
 * einmal selbst installiert, kann Android ab Version 12 ohne Nachfrage aktualisieren.
 */
object Updater {
    const val APK_URL =
        "https://github.com/Flai331/Programmieren/releases/download/parkplatz-merker-android/Parkplatz-Merker.apk"
    private const val ACTION_STATUS = "com.klaasotte.parkplatz_merker.UPDATE_STATUS"

    /** Fortschritt in Prozent (0–100), -1 = läuft nicht. */
    @Volatile
    var progress: Int = -1
        private set

    @Volatile
    private var running = false

    /** Darf die App Apps installieren? Sonst öffnet [openInstallPermission] die Einstellung. */
    fun canInstall(ctx: Context): Boolean = ctx.packageManager.canRequestPackageInstalls()

    fun openInstallPermission(ctx: Context) {
        val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${ctx.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            ctx.startActivity(intent)
        } catch (e: Exception) {
            EventLog.info(ctx, "Update: Einstellung „Apps installieren“ nicht zu öffnen: ${e.message}")
        }
    }

    /**
     * Lädt die APK und startet die Installation. [done] kommt einmal auf dem Hauptthread:
     * null = Installation gestartet, sonst Fehlertext für den Nutzer.
     */
    fun start(ctx: Context, done: (String?) -> Unit) {
        val app = ctx.applicationContext
        val main = Handler(Looper.getMainLooper())
        if (running) {
            done("Update läuft schon")
            return
        }
        if (!canInstall(app)) {
            done("install_permission")
            return
        }
        running = true
        progress = 0
        Thread {
            val error = try {
                val file = download(app)
                install(app, file)
                EventLog.info(app, "Update: heruntergeladen, Installation gestartet")
                null
            } catch (e: Exception) {
                EventLog.info(app, "Update fehlgeschlagen: ${e.javaClass.simpleName} ${e.message}")
                "Update fehlgeschlagen: ${e.message ?: e.javaClass.simpleName}"
            }
            running = false
            progress = -1
            main.post { done(error) }
        }.start()
    }

    private fun download(ctx: Context): File {
        val file = File(ctx.cacheDir, "update.apk")
        var url = URL(APK_URL)
        var conn: HttpURLConnection
        // GitHub leitet auf einen anderen Server um – Umleitungen selbst folgen.
        var hops = 0
        while (true) {
            conn = url.openConnection() as HttpURLConnection
            conn.instanceFollowRedirects = true
            conn.connectTimeout = 15_000
            conn.readTimeout = 30_000
            val code = conn.responseCode
            if (code in 300..399 && hops < 5) {
                val next = conn.getHeaderField("Location") ?: throw IllegalStateException("Umleitung ohne Ziel")
                conn.disconnect()
                url = URL(url, next)
                hops++
                continue
            }
            if (code != HttpURLConnection.HTTP_OK) {
                conn.disconnect()
                throw IllegalStateException("Server antwortet $code")
            }
            break
        }
        val total = conn.contentLengthLong
        try {
            conn.inputStream.use { input ->
                file.outputStream().use { output ->
                    val buf = ByteArray(64 * 1024)
                    var read = 0L
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        output.write(buf, 0, n)
                        read += n
                        if (total > 0) progress = ((read * 100) / total).toInt().coerceIn(0, 99)
                    }
                }
            }
        } finally {
            conn.disconnect()
        }
        if (file.length() < 1_000_000L) throw IllegalStateException("Datei unvollständig")
        progress = 100
        return file
    }

    private fun install(ctx: Context, file: File) {
        val installer = ctx.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(ctx.packageName)
        if (Build.VERSION.SDK_INT >= 31) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        params.setSize(file.length())
        val sessionId = installer.createSession(params)
        installer.openSession(sessionId).use { session ->
            session.openWrite("update.apk", 0, file.length()).use { out ->
                file.inputStream().use { it.copyTo(out) }
                session.fsync(out)
            }
            val intent = Intent(ctx, UpdateReceiver::class.java).setAction(ACTION_STATUS)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
            val pi = PendingIntent.getBroadcast(ctx, sessionId, intent, flags)
            session.commit(pi.intentSender)
        }
    }
}

/** Rückmeldung des Installers: Nachfrage anzeigen oder Ergebnis ins Protokoll. */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirm = IntentCompat.getParcelableExtra(intent, Intent.EXTRA_INTENT, Intent::class.java)
                if (confirm != null) {
                    confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    try {
                        context.startActivity(confirm)
                    } catch (e: Exception) {
                        EventLog.info(context, "Update: Bestätigung nicht zu öffnen: ${e.message}")
                    }
                }
            }
            PackageInstaller.STATUS_SUCCESS -> EventLog.info(context, "Update installiert")
            else -> {
                val msg = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: "Status $status"
                EventLog.info(context, "Update nicht installiert: $msg")
            }
        }
    }
}
