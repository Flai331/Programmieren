package com.klaasotte.parkplatz_merker

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/** Regel einer App: an/aus, Stufe für Einzelchats und für Gruppen. */
data class DriveApp(val on: Boolean, val level: String, val group: String)

/** Regel für einen Absender. */
data class DriveSender(val name: String, val level: String)

/** Alle Einstellungen des Fahrmodus, fehlende Werte sind mit dem Standard gefüllt. */
data class DriveSettings(
    val enabled: Boolean,
    val apps: Map<String, DriveApp>,
    val senders: List<DriveSender>,
    val audio: Map<String, String>,
    val media: String,
    val pauseApps: List<String>,
    val portrait: String,
    val landscape: String,
    val seconds: Int,
    val large: Boolean,
    val openMaps: Boolean,
    val split: Boolean,
    val handsFree: Boolean,
    val send: String,
    val listenSeconds: Int,
)

/** Lesen/Schreiben der Fahrmodus-Einstellungen und die Regeln für die Stufe einer Nachricht. */
object DriveConfig {
    const val FULL = "full"
    const val SENDER = "sender"
    const val SOUND = "sound"
    const val MUTE = "mute"

    /** Bekannte Messenger: Paket → Anzeigename. */
    val MESSENGERS: Map<String, String> = linkedMapOf(
        "com.whatsapp" to "WhatsApp",
        "com.whatsapp.w4b" to "WhatsApp Business",
        "com.google.android.apps.messaging" to "Google Messages",
        "com.samsung.android.messaging" to "Samsung Nachrichten",
        "org.thoughtcrime.securesms" to "Signal",
        "org.telegram.messenger" to "Telegram",
        "ch.threema.app" to "Threema",
        "ch.threema.app.libre" to "Threema",
        "ch.threema.app.work" to "Threema",
        "com.facebook.orca" to "Messenger",
        "com.instagram.android" to "Instagram",
        "com.microsoft.teams" to "Teams",
        "com.discord" to "Discord",
    )

    /** Hörbuch- und Podcast-Apps, die beim Vorlesen pausiert statt leiser werden. */
    val DEFAULT_PAUSE_APPS: List<String> = listOf(
        "com.audible.application",
        "grit.storytel.app",
        "com.bookbeat.android",
        "com.gtl.nextory",
        "com.podimo",
        "au.com.shiftyjelly.pocketcasts",
        "de.ard.audiothek",
        "de.danoeh.antennapod",
        "ak.alizandro.smartaudiobookplayer",
        "de.ph1b.audiobook",
        "com.overdrive.mobile.android.libby",
        "de.divibib.onleihe3",
        "com.audiobooks.androidapp",
    )

    private val LEVELS = listOf(MUTE, SOUND, SENDER, FULL) // aufsteigend

    private fun level(value: String, fallback: String): String =
        if (value in LEVELS) value else fallback

    fun load(): DriveSettings {
        val root = try {
            JSONObject(Config.drive.ifEmpty { "{}" })
        } catch (e: Exception) {
            JSONObject()
        }

        val apps = linkedMapOf<String, DriveApp>()
        root.optJSONObject("apps")?.let { obj ->
            val keys = obj.keys()
            while (keys.hasNext()) {
                val pkg = keys.next()
                val a = obj.optJSONObject(pkg) ?: continue
                apps[pkg] = DriveApp(
                    a.optBoolean("on", true),
                    level(a.optString("level"), FULL),
                    level(a.optString("group"), FULL),
                )
            }
        }

        val senders = mutableListOf<DriveSender>()
        root.optJSONArray("senders")?.let { ja ->
            for (i in 0 until ja.length()) {
                val s = ja.optJSONObject(i) ?: continue
                val name = s.optString("name").trim()
                if (name.isNotEmpty()) senders.add(DriveSender(name, level(s.optString("level"), FULL)))
            }
        }

        val audioObj = root.optJSONObject("audio")
        val audio = listOf("headphones", "bluetooth", "speaker").associateWith { key ->
            level(audioObj?.optString(key) ?: "", "")
        }

        val pause = root.optJSONArray("pauseApps")?.let { ja ->
            (0 until ja.length()).map { ja.optString(it) }.filter { it.isNotEmpty() }
        } ?: DEFAULT_PAUSE_APPS

        val overlay = root.optJSONObject("overlay") ?: JSONObject()
        val reply = root.optJSONObject("reply") ?: JSONObject()
        val send = reply.optString("send", "confirm")
        val media = root.optString("media", "auto")
        val portrait = overlay.optString("portrait", "top")
        val landscape = overlay.optString("landscape", "right")

        return DriveSettings(
            enabled = root.optBoolean("enabled", false),
            apps = apps,
            senders = senders,
            audio = audio,
            media = if (media in listOf("auto", "pause", "duck", "none")) media else "auto",
            pauseApps = pause,
            portrait = if (portrait in listOf("top", "bottom", "bubble")) portrait else "top",
            landscape = if (landscape in listOf("left", "right", "top", "bubble")) landscape else "right",
            seconds = overlay.optInt("seconds", 10).coerceIn(5, 30),
            large = overlay.optBoolean("large", false),
            openMaps = root.optBoolean("openMaps", true),
            split = root.optBoolean("split", true),
            handsFree = reply.optBoolean("handsFree", true),
            send = if (send in listOf("confirm", "countdown", "direct")) send else "confirm",
            listenSeconds = reply.optInt("listenSeconds", 5).coerceIn(3, 10),
        )
    }

    /** Vollständige Einstellungen für den MethodChannel. */
    fun toMap(): Map<String, Any?> {
        val c = load()
        return mapOf(
            "enabled" to c.enabled,
            "openMaps" to c.openMaps,
            "split" to c.split,
            "apps" to c.apps.mapValues { (_, a) -> mapOf("on" to a.on, "level" to a.level, "group" to a.group) },
            "senders" to c.senders.map { mapOf("name" to it.name, "level" to it.level) },
            "audio" to c.audio,
            "media" to c.media,
            "pauseApps" to c.pauseApps,
            "overlay" to mapOf(
                "portrait" to c.portrait,
                "landscape" to c.landscape,
                "seconds" to c.seconds,
                "large" to c.large,
            ),
            "reply" to mapOf(
                "handsFree" to c.handsFree,
                "send" to c.send,
                "listenSeconds" to c.listenSeconds,
            ),
        )
    }

    fun save(map: Map<*, *>) {
        Config.drive = (toJson(map) as JSONObject).toString()
    }

    private fun toJson(value: Any?): Any = when (value) {
        null -> JSONObject.NULL
        is Map<*, *> -> JSONObject().also { obj ->
            for ((k, v) in value) obj.put(k.toString(), toJson(v))
        }
        is List<*> -> JSONArray().also { ja ->
            for (v in value) ja.put(toJson(v))
        }
        else -> value
    }

    /**
     * Stufe einer Nachricht für die Ausgabe [output]. null = App unbekannt oder ausgeschaltet.
     * Absenderregel vor Gruppen- bzw. App-Stufe; die Ausgabe kann die Stufe nur begrenzen.
     */
    fun levelFor(c: DriveSettings, pkg: String, sender: String, isGroup: Boolean, output: String): String? {
        if (pkg !in MESSENGERS) return null
        val app = c.apps[pkg] ?: DriveApp(true, FULL, FULL)
        if (!app.on) return null
        val name = sender.trim()
        val base = c.senders.firstOrNull { it.name.equals(name, ignoreCase = true) }?.level
            ?: if (isGroup) app.group else app.level
        val limit = c.audio[output] ?: ""
        if (limit.isEmpty()) return base
        return if (LEVELS.indexOf(limit) < LEVELS.indexOf(base)) limit else base
    }

    /** Aktuelle Ausgabe: "headphones", "bluetooth" oder "speaker". */
    fun outputKind(ctx: Context): String {
        try {
            val am = ctx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return "speaker"
            var bluetooth = false
            for (d in am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)) {
                val type = d.type
                if (type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                    type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                    type == AudioDeviceInfo.TYPE_USB_HEADSET
                ) return "headphones"
                val isBluetooth = type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                    type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                    (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        (type == AudioDeviceInfo.TYPE_BLE_HEADSET || type == AudioDeviceInfo.TYPE_BLE_SPEAKER))
                if (isBluetooth) {
                    if (isChosenHeadphone(d)) return "headphones"
                    bluetooth = true
                }
            }
            return if (bluetooth) "bluetooth" else "speaker"
        } catch (e: Exception) {
            return "speaker"
        }
    }

    /** Ist das Gerät einer der gewählten Kopfhörer? Adresse (ab Android 9), sonst Gerätename. */
    private fun isChosenHeadphone(device: AudioDeviceInfo): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && Headphones.isChosen(device.address)) return true
        return try {
            val product = device.productName?.toString() ?: ""
            val ja = JSONArray(Config.headphones.ifEmpty { "[]" })
            product.isNotEmpty() && (0 until ja.length()).any {
                ja.getJSONObject(it).optString("name").equals(product, ignoreCase = true)
            }
        } catch (e: Exception) {
            false
        }
    }

    /** Installierte bekannte Messenger als [{package, label}]. */
    fun installedMessengers(ctx: Context): List<Map<String, String>> =
        MESSENGERS.entries.filter { (pkg, _) ->
            try {
                ctx.packageManager.getPackageInfo(pkg, 0)
                true
            } catch (e: Exception) {
                false
            }
        }.map { (pkg, label) -> mapOf("package" to pkg, "label" to label) }
}
