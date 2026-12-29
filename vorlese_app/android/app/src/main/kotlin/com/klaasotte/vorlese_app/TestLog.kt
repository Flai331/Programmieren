package com.klaasotte.vorlese_app

import android.app.KeyguardManager
import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.PowerManager
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Protokoll in einer Datei im App-Speicher. Hier kommen nie Nachrichtentexte, Absender
 * oder diktierte Texte hinein.
 */
object TestLog {
    private const val MAX_LINES = 500
    private const val FILE = "protokoll.txt"

    /** Lief beim Start des laufenden Ablaufs Musik? (Waehrend des Ablaufs spielt die App selbst.) */
    var musicBefore: Boolean? = null

    @Synchronized
    fun add(ctx: Context, text: String) {
        try {
            val app = ctx.applicationContext
            val time = SimpleDateFormat("dd.MM. HH:mm:ss.SSS", Locale.GERMANY).format(Date())
            val file = File(app.filesDir, FILE)
            val lines = if (file.exists()) file.readLines().toMutableList() else mutableListOf()
            lines.add("$time [${state(app)}] ${text.replace('\n', ' ')}")
            while (lines.size > MAX_LINES) lines.removeAt(0)
            file.writeText(lines.joinToString("\n", postfix = "\n"))
        } catch (e: Exception) {
            // Das Protokoll darf nie den Ablauf stoeren.
        }
    }

    fun error(ctx: Context, what: String, e: Throwable) {
        add(ctx, "$what: ${e.javaClass.simpleName}: ${e.message}")
    }

    @Synchronized
    fun read(ctx: Context): String {
        val body = try {
            val file = File(ctx.applicationContext.filesDir, FILE)
            if (file.exists()) file.readText() else ""
        } catch (e: Exception) {
            ""
        }
        return header(ctx) + "\n" + body
    }

    @Synchronized
    fun clear(ctx: Context) {
        try {
            File(ctx.applicationContext.filesDir, FILE).delete()
        } catch (e: Exception) {
            // bleibt stehen
        }
    }

    private fun header(ctx: Context): String {
        val version = try {
            val info = ctx.packageManager.getPackageInfo(ctx.packageName, 0)
            "${info.versionName} (${info.longVersionCode})"
        } catch (e: Exception) {
            "?"
        }
        return "Geraet ${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE} " +
            "(API ${Build.VERSION.SDK_INT}), Vorleser $version"
    }

    private fun state(ctx: Context): String = try {
        val mode = if (Prefs.get(ctx, Prefs.PERMANENT)) "Dauerdienst" else "ohne Dienst"
        val keyguard = ctx.getSystemService(KeyguardManager::class.java)
        val power = ctx.getSystemService(PowerManager::class.java)
        val audio = ctx.getSystemService(AudioManager::class.java)
        val locked = if (keyguard.isKeyguardLocked) "ja" else "nein"
        val screen = if (power.isInteractive) "an" else "aus"
        val outputs = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .map { typeName(it.type) }.distinct().joinToString("+")
        val music = if (musicBefore ?: audio.isMusicActive) "ja" else "nein"
        "$mode, gesperrt=$locked, Bildschirm=$screen, Ausgabe=$outputs, Musik=$music"
    } catch (e: Exception) {
        "Zustand unbekannt"
    }

    fun typeName(type: Int): String = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "Hoermuschel"
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Lautsprecher"
        AudioDeviceInfo.TYPE_BUILTIN_MIC -> "Handymikro"
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "BT-A2DP"
        AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "BT-SCO"
        AudioDeviceInfo.TYPE_BLE_HEADSET -> "BLE-Headset"
        AudioDeviceInfo.TYPE_BLE_SPEAKER -> "BLE-Lautsprecher"
        AudioDeviceInfo.TYPE_WIRED_HEADSET -> "Kabel-Headset"
        AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Kabel-Kopfhoerer"
        AudioDeviceInfo.TYPE_USB_HEADSET -> "USB-Headset"
        AudioDeviceInfo.TYPE_TELEPHONY -> "Telefon"
        else -> "Typ$type"
    }
}
