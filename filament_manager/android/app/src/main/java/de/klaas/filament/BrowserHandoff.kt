package de.klaas.filament

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.util.UUID

// Übergabe vom Modell-Browser (eigener Prozess) an die App: Die Datei liegt im Cache-Ordner „shared“,
// die App liest sie über https://appassets.androidplatform.net/shared/<id> (WebViewAssetLoader).
// So muss die Datei nie als riesiger Text durch den Speicher – große 3MF-Dateien führten sonst zum Absturz.
object BrowserHandoff {
    const val PATH = "/shared/"
    private const val PENDING = "pending.json"
    private const val MAX_AGE_MS = 24L * 60 * 60 * 1000

    fun dir(context: Context): File = File(context.cacheDir, "shared").apply { mkdirs() }

    // Neue leere Datei für einen Download
    fun newFile(context: Context): File = File(dir(context), UUID.randomUUID().toString())

    // Download fertig → für die App bereitlegen (atomar, damit nie eine halbe Datei gelesen wird)
    fun publish(context: Context, file: File, name: String, mime: String, text: String) {
        val json = JSONObject()
            .put("files", JSONArray().put(JSONObject()
                .put("name", name)
                .put("type", mime)
                .put("url", "https://appassets.androidplatform.net$PATH${file.name}")))
            .put("text", text)
        val tmp = File(dir(context), "$PENDING.tmp")
        tmp.writeText(json.toString())
        if (!tmp.renameTo(File(dir(context), PENDING))) {
            tmp.delete()
            throw IOException("Übergabe an die App fehlgeschlagen")
        }
    }

    fun hasPending(context: Context): Boolean = File(dir(context), PENDING).exists()

    // Erst aufrufen, wenn die Seite die Datei wirklich abholt: einmalig
    fun take(context: Context): String? {
        val f = File(dir(context), PENDING)
        if (!f.exists()) return null
        return try { f.readText() } catch (e: Exception) { null } finally { f.delete() }
    }

    // Alte Downloads wegräumen
    fun cleanup(context: Context) {
        val now = System.currentTimeMillis()
        dir(context).listFiles()?.forEach { if (now - it.lastModified() > MAX_AGE_MS) it.delete() }
    }
}
