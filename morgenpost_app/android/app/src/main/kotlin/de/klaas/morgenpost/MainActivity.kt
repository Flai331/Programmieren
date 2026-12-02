package de.klaas.morgenpost

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Absturzbericht für das Fehlerprotokoll (lib/absturz.dart):
 * - Java/Kotlin-Abstürze schreibt ein UncaughtExceptionHandler nach files/absturz.txt,
 * - warum Android die App zuletzt beendet hat (Absturz, nativer Absturz, zu wenig
 *   Speicher, hängt), liefert ab Android 11 ApplicationExitInfo.
 * Nichts davon verlässt das Handy, es landet nur im lokalen Protokoll.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        absturzMerken(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "morgenpost/absturz").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "beendet" -> result.success(beendet())
                    "javaAbsturz" -> {
                        val f = File(filesDir, "absturz.txt")
                        val text = if (f.exists()) f.readText().take(3000) else null
                        f.delete()
                        result.success(text)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("absturz", e.toString(), null)
            }
        }
    }

    private fun beendet(): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyList()
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        return am.getHistoricalProcessExitReasons(packageName, 0, 10).map { info ->
            var spur = ""
            if (info.reason == ApplicationExitInfo.REASON_ANR) {
                try {
                    info.traceInputStream?.use { spur = it.bufferedReader().readText().take(1500) }
                } catch (_: Exception) {
                }
            }
            mapOf(
                "zeit" to info.timestamp,
                "grund" to info.reason,
                "text" to (info.description ?: ""),
                "prozess" to info.processName,
                "wichtig" to info.importance,
                "speicherKb" to info.pss,
                "spur" to spur,
            )
        }
    }

    companion object {
        private var gemerkt = false

        fun absturzMerken(context: Context) {
            if (gemerkt) return
            gemerkt = true
            val vorher = Thread.getDefaultUncaughtExceptionHandler()
            val datei = File(context.filesDir, "absturz.txt")
            Thread.setDefaultUncaughtExceptionHandler { thread, e ->
                try {
                    val spur = e.stackTrace.take(12).joinToString(" | ") { it.toString() }
                    datei.writeText("${System.currentTimeMillis()}\n${thread.name}: $e\n$spur")
                } catch (_: Exception) {
                }
                vorher?.uncaughtException(thread, e)
            }
        }
    }
}
