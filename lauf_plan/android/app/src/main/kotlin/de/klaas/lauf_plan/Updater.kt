package de.klaas.lauf_plan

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
import android.util.Log
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

// Update direkt in der App (fuer lib/update.dart), Vorlage: Parkplatz-Merker.
// version.json und Laufplan.apk liegen im GitHub-Release "lauf-plan" und werden
// vom Workflow bei jedem Build ersetzt. Die Daten der App bleiben erhalten.
object Updater {
    private const val BASE =
        "https://github.com/Flai331/Programmieren/releases/download/lauf-plan/"
    private const val TAG = "LaufplanUpdate"

    /** Download in Prozent (0-100), -1 = laeuft nicht. */
    @Volatile
    var progress: Int = -1
        private set

    /** Fehler des Android-Installers, einmal abholbar. */
    @Volatile
    private var installError: String? = null

    @Volatile
    private var running = false

    private val main = Handler(Looper.getMainLooper())

    fun setInstallError(msg: String) {
        Log.w(TAG, "Nicht installiert: $msg")
        installError = msg
    }

    fun takeInstallError(): String? = installError.also { installError = null }

    fun installedCode(ctx: Context): Int {
        val info = ctx.packageManager.getPackageInfo(ctx.packageName, 0)
        return versionCode(info)
    }

    @Suppress("DEPRECATION")
    private fun versionCode(info: android.content.pm.PackageInfo): Int =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode.toInt() else info.versionCode

    /** Inhalt von version.json oder null (kein Netz, kein Release). */
    fun check(ctx: Context, done: (String?) -> Unit) {
        val installed = installedCode(ctx)
        Thread {
            val json = try {
                val conn = open("version.json")
                try {
                    conn.inputStream.bufferedReader().use { it.readText() }
                } finally {
                    conn.disconnect()
                }
            } catch (e: Exception) {
                Log.i(TAG, "Pruefung nicht moeglich: ${e.message}")
                null
            }
            Log.i(TAG, "installiert=$installed, Server=$json")
            main.post { done(json) }
        }.start()
    }

    fun openInstallPermission(ctx: Context) {
        ctx.startActivity(
            Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${ctx.packageName}")
            )
        )
    }

    /**
     * APK laden und dem Installer uebergeben. [done]: null = Installer gestartet,
     * "permission" = Erlaubnis fehlt, sonst Fehlertext.
     */
    fun start(ctx: Context, done: (String?) -> Unit) {
        val app = ctx.applicationContext
        if (running) return done("Update läuft schon")
        if (Build.VERSION.SDK_INT >= 26 && !app.packageManager.canRequestPackageInstalls()) {
            return done("permission")
        }
        running = true
        progress = 0
        installError = null
        Thread {
            val error = try {
                val file = download(app)
                verify(app, file)
                install(app, file)
                null
            } catch (e: Exception) {
                Log.w(TAG, "Update fehlgeschlagen", e)
                e.message ?: e.javaClass.simpleName
            }
            running = false
            progress = -1
            main.post { done(error) }
        }.start()
    }

    // GitHub leitet auf einen anderen Server um: Umleitungen selbst folgen.
    private fun open(name: String): HttpURLConnection {
        var url = URL(BASE + name)
        repeat(6) {
            val conn = url.openConnection() as HttpURLConnection
            conn.connectTimeout = 15_000
            conn.readTimeout = 30_000
            conn.useCaches = false
            val code = conn.responseCode
            if (code == HttpURLConnection.HTTP_OK) return conn
            val next = conn.getHeaderField("Location")
            conn.disconnect()
            if (code !in 300..399 || next == null) {
                throw IllegalStateException("Server antwortet $code")
            }
            url = URL(url, next)
        }
        throw IllegalStateException("Zu viele Umleitungen")
    }

    private fun download(ctx: Context): File {
        val file = File(ctx.cacheDir, "update.apk")
        val conn = open("Laufplan.apk")
        try {
            val total = conn.contentLengthLong
            var read = 0L
            conn.inputStream.use { input ->
                file.outputStream().use { output ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        output.write(buf, 0, n)
                        read += n
                        if (total > 0) progress = ((read * 100) / total).toInt().coerceIn(0, 100)
                    }
                }
            }
            if (total > 0 && read != total) throw IllegalStateException("Download unvollständig")
        } finally {
            conn.disconnect()
        }
        return file
    }

    private fun verify(ctx: Context, file: File) {
        val info = ctx.packageManager.getPackageArchiveInfo(file.absolutePath, 0)
            ?: throw IllegalStateException("Die geladene Datei ist keine gültige App")
        if (info.packageName != ctx.packageName) {
            throw IllegalStateException("Die geladene App ist nicht der Laufplan")
        }
        if (versionCode(info) <= installedCode(ctx)) {
            throw IllegalStateException("Die geladene Version ist nicht neuer")
        }
    }

    private fun install(ctx: Context, file: File) {
        val installer = ctx.packageManager.packageInstaller
        val params =
            PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(ctx.packageName)
        params.setSize(file.length())
        // Ab dem zweiten Mal darf Android ohne Nachfrage aktualisieren.
        if (Build.VERSION.SDK_INT >= 31) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            session.openWrite("update.apk", 0, file.length()).use { out ->
                file.inputStream().use { it.copyTo(out) }
                session.fsync(out)
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
            val intent = Intent(ctx, UpdateReceiver::class.java)
            session.commit(PendingIntent.getBroadcast(ctx, id, intent, flags).intentSender)
        }
        file.delete()
    }
}

/** Rueckmeldung des Installers: Nachfrage anzeigen oder Fehler merken. */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (val status =
            intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
                try {
                    context.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                } catch (e: Exception) {
                    Updater.setInstallError("Android-Nachfrage ließ sich nicht öffnen")
                }
            }
            PackageInstaller.STATUS_SUCCESS -> {}
            PackageInstaller.STATUS_FAILURE_ABORTED -> Updater.setInstallError("Abgebrochen")
            else -> Updater.setInstallError(
                intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: "Status $status"
            )
        }
    }
}
