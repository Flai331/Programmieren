package de.klaas.filament

import android.Manifest
import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.util.Base64
import android.util.Log
import android.webkit.ConsoleMessage
import android.webkit.JavascriptInterface
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.webkit.WebViewAssetLoader
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.nio.charset.Charset

// Die App ist eine Hülle um die Web-App (assets = filament_manager/web).
// Sie ergänzt, was der Browser sonst selbst kann: Dateiauswahl, Kamera, Speichern, Teilen, Selbst-Update.
class MainActivity : ComponentActivity() {

    private lateinit var webView: WebView
    private val host = "appassets.androidplatform.net"
    private val startUrl = "https://$host/assets/index.html"

    private var fileCallback: ValueCallback<Array<Uri>>? = null

    companion object {
        // Per „Teilen“ / „Öffnen mit“ empfangene Druckdatei; die Web-App holt sie mit AndroidBridge.takeSharedFile() ab.
        // Liegt außerhalb der Activity, damit sie ein recreate() (z. B. nach einem Seitenabsturz) übersteht.
        @Volatile private var sharedFile: String? = null
    }

    // WebView-Prozess ist weg: das alte WebView nicht mehr anfassen
    private var crashed = false

    private fun deliver(uris: Array<Uri>?) {
        fileCallback?.onReceiveValue(uris)
        fileCallback = null
    }

    private val pickOne = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        deliver(if (uri != null) arrayOf(uri) else null)
    }
    private val pickMany = registerForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
        deliver(if (uris.isNotEmpty()) uris.toTypedArray() else null)
    }

    // Foto für einen Auftrag: Kamera-App nimmt in eine Datei im Cache auf
    private var photoUri: Uri? = null
    private val takePhoto = registerForActivityResult(ActivityResultContracts.TakePicture()) { ok ->
        val uri = photoUri
        deliver(if (ok && uri != null) arrayOf(uri) else null)
    }
    private val photoPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) launchCamera() else {
            toast("Ohne Kamera-Freigabe kein Foto")
            deliver(null)
        }
    }

    private fun launchCamera() {
        try {
            val dir = File(cacheDir, "shared").apply { mkdirs() }
            val file = File(dir, "foto-${System.currentTimeMillis()}.jpg")
            val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
            photoUri = uri
            takePhoto.launch(uri)
        } catch (e: Exception) {
            toast("Keine Kamera-App gefunden")
            deliver(null)
        }
    }

    // „Sicherung speichern“ und Datei-Anhänge: Android fragt nach Ordner und Dateiname
    private class CreateDoc : ActivityResultContracts.CreateDocument("*/*") {
        var mime = "*/*"
        override fun createIntent(context: android.content.Context, input: String): Intent =
            super.createIntent(context, input).setType(mime)
    }
    private val createDoc = CreateDoc()
    private var pendingSave: ByteArray? = null
    private val saveDoc = registerForActivityResult(createDoc) { uri ->
        val bytes = pendingSave
        pendingSave = null
        if (uri == null || bytes == null) return@registerForActivityResult
        try {
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
            toast("Gespeichert")
        } catch (e: Exception) {
            Log.e("Filament", "Speichern fehlgeschlagen", e)
            toast("Speichern fehlgeschlagen: ${e.message}")
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        BrowserHandoff.cleanup(this)
        val assetLoader = WebViewAssetLoader.Builder()
            .setDomain(host)
            .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(this))
            // Downloads aus dem Modell-Browser (BrowserHandoff)
            .addPathHandler(BrowserHandoff.PATH, WebViewAssetLoader.InternalStoragePathHandler(this, BrowserHandoff.dir(this)))
            .build()

        webView = WebView(this)
        setContentView(webView)
        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            databaseEnabled = true
            allowFileAccess = false
            allowContentAccess = false
        }
        webView.addJavascriptInterface(Bridge(), "AndroidBridge")

        webView.webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? =
                assetLoader.shouldInterceptRequest(request.url)

            // WebView-Prozess beendet (z. B. Speicher knapp): App neu aufbauen statt abzustürzen
            @android.annotation.TargetApi(26)
            override fun onRenderProcessGone(view: WebView, detail: android.webkit.RenderProcessGoneDetail): Boolean {
                Log.e("Filament", "WebView-Prozess beendet (crash=${detail.didCrash()})")
                crashed = true
                (view.parent as? android.view.ViewGroup)?.removeView(view)
                view.destroy()
                recreate()
                return true
            }

            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (request.url.host == host) return false
                // Modell-Links (MakerWorld, Printables …), mailto:, tel: in anderen Apps öffnen
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, request.url))
                } catch (e: ActivityNotFoundException) {
                    toast("Keine App zum Öffnen gefunden")
                }
                return true
            }
        }

        webView.webChromeClient = object : WebChromeClient() {
            override fun onShowFileChooser(
                view: WebView,
                callback: ValueCallback<Array<Uri>>,
                params: FileChooserParams
            ): Boolean {
                fileCallback?.onReceiveValue(null)
                fileCallback = callback
                val image = params.acceptTypes.any { it.startsWith("image/") }
                if (image && params.isCaptureEnabled) {
                    if (ContextCompat.checkSelfPermission(this@MainActivity, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) launchCamera()
                    else photoPermission.launch(Manifest.permission.CAMERA)
                    return true
                }
                // .3mf/.gcode haben auf Android keinen festen Dateityp → alle Dateien anbieten, die Web-App prüft selbst
                val types = if (image) arrayOf("image/*") else arrayOf("*/*")
                return try {
                    if (params.mode == FileChooserParams.MODE_OPEN_MULTIPLE) pickMany.launch(types) else pickOne.launch(types)
                    true
                } catch (e: ActivityNotFoundException) {
                    fileCallback = null
                    false
                }
            }

            override fun onConsoleMessage(msg: ConsoleMessage): Boolean {
                Log.println(
                    if (msg.messageLevel() == ConsoleMessage.MessageLevel.ERROR) Log.ERROR else Log.INFO,
                    "FilamentJS",
                    "${msg.message()} (${msg.sourceId()}:${msg.lineNumber()})"
                )
                return true
            }
        }

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (crashed) return
                // Offenes Fenster schließen statt die App zu beenden (bei Eingaben fragt die Web-App nach)
                webView.evaluateJavascript(
                    "(function(){return !!(window.fmBack&&window.fmBack())})()"
                ) { closed ->
                    if (closed != "true") {
                        isEnabled = false
                        onBackPressedDispatcher.onBackPressed()
                        isEnabled = true
                    }
                }
            }
        })

        receiveFile(intent)
        // nach einem Absturz ist nichts gespeichert → restoreState liefert null → neu laden
        if (savedInstanceState == null || webView.restoreState(savedInstanceState) == null) webView.loadUrl(startUrl)
    }

    override fun onResume() {
        super.onResume()
        // Download aus dem Modell-Browser (eigener Prozess) wartet: Die Seite holt ihn mit takeSharedFile() ab.
        // Lädt sie noch, fragt sie beim Start selbst – bis dahin bleibt er liegen.
        if (sharedFile != null || BrowserHandoff.hasPending(this)) notifyShared()
    }

    private fun notifyShared() {
        if (!crashed && ::webView.isInitialized) webView.evaluateJavascript("window.onSharedFile&&window.onSharedFile()", null)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (receiveFile(intent)) notifyShared()
    }

    // Dateien/Text aus ACTION_SEND / ACTION_SEND_MULTIPLE (Teilen, z. B. aus WhatsApp) bzw. ACTION_VIEW (Öffnen mit).
    // Nur content:-Adressen. Ergebnis für die Web-App: {files:[{name,type,data}], text}
    private fun receiveFile(i: Intent?): Boolean {
        if (i == null) return false
        val uris = mutableListOf<Uri>()
        var text: String? = null
        when (i.action) {
            Intent.ACTION_SEND -> {
                (if (Build.VERSION.SDK_INT >= 33) i.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                    else @Suppress("DEPRECATION") i.getParcelableExtra(Intent.EXTRA_STREAM))?.let { uris.add(it) }
                text = i.getStringExtra(Intent.EXTRA_TEXT)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                (if (Build.VERSION.SDK_INT >= 33) i.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                    else @Suppress("DEPRECATION") i.getParcelableArrayListExtra(Intent.EXTRA_STREAM))?.let { uris.addAll(it) }
                text = i.getStringExtra(Intent.EXTRA_TEXT)
            }
            Intent.ACTION_VIEW -> i.data?.let { uris.add(it) }
            else -> return false
        }
        val files = JSONArray()
        var total = 0L
        for (uri in uris) {
            if (uri.scheme != "content") continue
            try {
                var name = uri.lastPathSegment?.substringAfterLast('/') ?: "Datei"
                contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                    if (c.moveToFirst() && !c.isNull(0)) name = c.getString(0)
                }
                val type = contentResolver.getType(uri) ?: i.type ?: ""
                // Name ohne Endung (manche Apps): Endung aus dem Dateityp ergänzen, sonst erkennt die Web-App sie am Inhalt
                if (!name.contains('.')) {
                    val ext = when {
                        type.contains("stl") || type == "application/sla" -> ".stl"
                        type.contains("3mf") || type.contains("3dmanufacturing") -> ".3mf"
                        type == "model/obj" -> ".obj"
                        type.contains("gcode") -> ".gcode"
                        else -> ""
                    }
                    name += ext
                }
                val bytes = contentResolver.openInputStream(uri)?.use { inp ->
                    val out = java.io.ByteArrayOutputStream()
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = inp.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        if (total + out.size() > 60L * 1024 * 1024) throw IllegalStateException("zusammen über 60 MB")
                    }
                    out.toByteArray()
                } ?: continue
                total += bytes.size
                files.put(JSONObject().put("name", name).put("type", type).put("data", Base64.encodeToString(bytes, Base64.NO_WRAP)))
            } catch (e: Exception) {
                toast("Datei konnte nicht gelesen werden: ${e.message}")
            }
        }
        if (files.length() == 0 && text.isNullOrBlank()) return false
        sharedFile = JSONObject().put("files", files).put("text", text ?: "").toString()
        i.action = Intent.ACTION_MAIN // nach Drehen/Neustart nicht erneut übernehmen
        return true
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        if (!crashed) webView.saveState(outState)
    }

    private fun toast(text: String) = runOnUiThread {
        Toast.makeText(this, text, Toast.LENGTH_LONG).show()
    }

    private fun sendUpdate(state: JSONObject) = runOnUiThread {
        if (!crashed) webView.evaluateJavascript("window.fmUpdate&&window.fmUpdate(" + state.toString() + ")", null)
    }

    // Meldung ist für die Anzeige in der Web-App gedacht
    private class PageError(message: String) : Exception(message)

    // Lädt eine Webseite; Rückgabe: End-Adresse und Text. Blockiert, daher nur im Hintergrund-Thread aufrufen.
    // Weiterleitungen selbst verfolgen: HttpURLConnection folgt keinem Wechsel zwischen http und https.
    private fun loadPage(start: String): Pair<String, String> {
        val maxBytes = 3 * 1024 * 1024
        val deadline = System.nanoTime() + 30_000_000_000L // gegen tröpfelnde Server
        var url = URL(start.trim())
        for (hop in 0..10) {
            if (url.protocol != "http" && url.protocol != "https") throw PageError("Nur http- und https-Adressen werden unterstützt")
            // Android sperrt unverschlüsseltes http (targetSdk ≥ 28) → immer über https laden
            if (url.protocol == "http") url = URL("https", url.host, if (url.port == 80) -1 else url.port, url.file)
            val conn = url.openConnection() as HttpURLConnection
            try {
                conn.instanceFollowRedirects = false
                conn.connectTimeout = 15_000
                conn.readTimeout = 15_000
                // Accept-Encoding nicht setzen: sonst entpackt Android gzip nicht mehr selbst
                conn.setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36")
                conn.setRequestProperty("Accept", "text/html,application/xhtml+xml,text/*;q=0.9,*/*;q=0.5")
                conn.setRequestProperty("Accept-Language", "de-DE,de;q=0.9,en;q=0.8")
                val code = conn.responseCode
                if (code in intArrayOf(301, 302, 303, 307, 308)) {
                    val location = conn.getHeaderField("Location") ?: throw PageError("Weiterleitung ohne Ziel")
                    url = URL(url, location)
                    continue
                }
                if (code !in 200..299) throw PageError("Die Webseite antwortet mit Fehler $code")
                val contentType = conn.contentType ?: ""
                val mime = contentType.substringBefore(';').trim().lowercase(java.util.Locale.ROOT)
                if (!mime.startsWith("text/") && mime != "application/xhtml+xml") throw PageError("Die Adresse liefert keine Textseite")
                val bytes = conn.inputStream.use { inp ->
                    val out = java.io.ByteArrayOutputStream()
                    val buf = ByteArray(16 * 1024)
                    while (true) {
                        val n = inp.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        if (out.size() > maxBytes) throw PageError("Die Webseite ist größer als 3 MB")
                        if (System.nanoTime() > deadline) throw PageError("Zeitüberschreitung beim Laden")
                    }
                    out.toByteArray()
                }
                val name = Regex("charset\\s*=\\s*\"?([^\";\\s]+)", RegexOption.IGNORE_CASE).find(contentType)?.groupValues?.get(1)
                val charset = try {
                    if (name != null) Charset.forName(name) else Charsets.UTF_8
                } catch (e: IllegalArgumentException) {
                    Charsets.UTF_8
                }
                return Pair(url.toString(), String(bytes, charset))
            } finally {
                conn.disconnect()
            }
        }
        throw PageError("Zu viele Weiterleitungen")
    }

    private fun sendPage(result: JSONObject) {
        // U+2028/2029 lässt JSONObject stehen; ältere WebViews lehnen sie in JS-Zeichenketten ab
        val json = result.toString().replace("\u2028", "\\u2028").replace("\u2029", "\\u2029")
        runOnUiThread {
            if (!crashed && !isDestroyed) webView.evaluateJavascript("window.onPageFetched&&window.onPageFetched($json)", null)
        }
    }

    inner class Bridge {
        // Empfangene Datei als JSON {name, data(Base64)} – einmalig, danach leer
        @JavascriptInterface
        fun takeSharedFile(): String {
            val f = sharedFile
            if (f != null) {
                sharedFile = null
                return f
            }
            return BrowserHandoff.take(this@MainActivity) ?: ""
        }

        // Modellseite (MakerWorld, Printables …) im App-Browser öffnen; Downloads kommen als geteilte Datei zurück
        @JavascriptInterface
        fun openModelBrowser(url: String) {
            if (!url.startsWith("https://") && !url.startsWith("http://")) return
            runOnUiThread {
                startActivity(Intent(this@MainActivity, ModelBrowserActivity::class.java).putExtra(ModelBrowserActivity.EXTRA_URL, url))
            }
        }

        // Webseite laden (z. B. Herstellerseite zum Filament); Antwort über window.onPageFetched({id, ok, url, html | error})
        @JavascriptInterface
        fun fetchPage(id: String, url: String) {
            Thread {
                val result = JSONObject().put("id", id)
                try {
                    val (endUrl, html) = loadPage(url)
                    result.put("ok", true).put("url", endUrl).put("html", html)
                } catch (e: Exception) {
                    Log.w("Filament", "Seite nicht geladen", e)
                    val msg = when (e) {
                        is PageError -> e.message
                        is java.net.MalformedURLException -> "Ungültige Adresse"
                        is java.net.UnknownHostException -> "Server nicht gefunden – besteht eine Internetverbindung?"
                        is java.net.SocketTimeoutException -> "Zeitüberschreitung beim Laden"
                        is javax.net.ssl.SSLException -> "Keine sichere Verbindung (https) zur Webseite möglich"
                        else -> "Die Webseite konnte nicht geladen werden"
                    }
                    result.put("ok", false).put("url", url).put("error", msg)
                }
                sendPage(result)
            }.start()
        }

        // Datei speichern (Sicherung, Anhang): Android fragt nach dem Speicherort
        @JavascriptInterface
        fun saveFile(name: String, mime: String, b64: String) {
            val bytes = try { Base64.decode(b64, Base64.DEFAULT) } catch (e: Exception) { toast("Speichern fehlgeschlagen"); return }
            runOnUiThread {
                pendingSave = bytes
                createDoc.mime = mime.ifEmpty { "application/octet-stream" }
                saveDoc.launch(name)
            }
        }

        // Datei mit einer anderen App öffnen (Galerie zum Zoomen, PDF-Viewer, Slicer …)
        @JavascriptInterface
        fun openFile(name: String, mime: String, b64: String) {
            try {
                val bytes = Base64.decode(b64, Base64.DEFAULT)
                val dir = File(cacheDir, "shared").apply { mkdirs() }
                val safe = name.replace(Regex("[^\\p{L}\\p{N}._ -]"), "_").take(100).ifBlank { "datei" }
                val file = File(dir, safe)
                file.writeBytes(bytes)
                val uri = FileProvider.getUriForFile(this@MainActivity, "$packageName.files", file)
                val view = Intent(Intent.ACTION_VIEW)
                    .setDataAndType(uri, mime.ifEmpty { "application/octet-stream" })
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                runOnUiThread {
                    try {
                        startActivity(Intent.createChooser(view, "Öffnen mit"))
                    } catch (e: ActivityNotFoundException) {
                        toast("Keine App zum Öffnen gefunden")
                    }
                }
            } catch (e: Exception) {
                toast("Öffnen fehlgeschlagen: ${e.message}")
            }
        }

        // ---------- Selbst-Update (siehe Updater); Antworten kommen über window.fmUpdate({state, …}) ----------

        @JavascriptInterface
        fun appVersion(): String = Updater.versionJson()

        @JavascriptInterface
        fun updateCheck() = Updater.check { sendUpdate(it) }

        @JavascriptInterface
        fun updateDownload() = Updater.download(this@MainActivity) { sendUpdate(it) }

        @JavascriptInterface
        fun updateCanInstall(): Boolean = Updater.canInstall(this@MainActivity)

        // Rückgabe: "installer" | "settings" | "error"
        @JavascriptInterface
        fun updateInstall(): String {
            var result = "error"
            val latch = java.util.concurrent.CountDownLatch(1)
            runOnUiThread {
                result = Updater.install(this@MainActivity)
                latch.countDown()
            }
            latch.await(5, java.util.concurrent.TimeUnit.SECONDS)
            return result
        }
    }
}
