package de.klaas.filament

import android.annotation.SuppressLint
import android.app.AlertDialog
import android.net.Uri
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.Base64
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.RenderProcessGoneDetail
import android.webkit.URLUtil
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLDecoder
import java.util.Collections
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean

// Browser in der App für Modellseiten (MakerWorld, Printables, Thingiverse …).
// Läuft in einem eigenen Prozess (android:process=":modelle"): Braucht eine Seite zu viel Speicher und stürzt ab,
// bleibt die App mit dem offenen Auftrag erhalten.
// Tippt man auf „Herunterladen“, lädt die App die Datei selbst direkt in eine Datei (nicht in den Speicher der Seite)
// und gibt sie über BrowserHandoff an den offenen Auftrag.
class ModelBrowserActivity : ComponentActivity() {

    companion object {
        const val EXTRA_URL = "url"
        private const val MAX_BYTES = 300L * 1024 * 1024
        private const val ARM_MS = 90_000L
        private val MODEL_FILE = Regex("""\.(3mf|stl|obj|zip)\s*/?$""", RegexOption.IGNORE_CASE)
        private val DISPOSITION_NAME = Regex("""filename\*?=\s*(?:UTF-8'')?["']?([^"';]+\.(?:3mf|stl|obj|zip))(?=["';]|\s*$)""", RegexOption.IGNORE_CASE)
        private val JSON_HEAD = Regex("""^[\[\{]\s*["\{\[\]\}]""")
        // Tipps auf „Herunterladen“ melden. Idempotent je Dokument, wird schon während des Ladens eingesetzt.
        private val ARM_JS = """(function(){var d=document;if(!d||d.__fmArm)return;d.__fmArm=1;d.addEventListener('click',function(e){try{
          var c=e.target&&e.target.closest?e.target.closest('a,button,[role=button],[class*=ownload]'):null,el=c||e.target;
          var a=function(n){return el.getAttribute&&el.getAttribute(n)||''};
          var t=(el.innerText||'').trim(),href=a('href'),short=t.length<=60,link=(el.tagName||'').toLowerCase()==='a';
          if((el.hasAttribute&&el.hasAttribute('download'))
            ||/download|herunterladen/i.test([short?a('class'):'',a('aria-label'),a('title'),a('data-testid')].join(' '))
            ||(short&&/\bdownload\b|herunterladen/i.test(t))
            ||/download|\.(3mf|stl|obj|zip)([?#&]|$)/i.test(href)
            ||(!link&&short&&/\b(3mf|stl)\b|\.zip\b/i.test(t)))FmDownload.arm();
        }catch(x){}},true);})();"""
        private const val IDLE = "Modell herunterladen – die Datei kommt automatisch in den Auftrag"
    }

    private var webView: WebView? = null
    private lateinit var status: TextView
    private lateinit var progress: ProgressBar
    private var startUrl = ""
    private val busy = AtomicBoolean(false)
    @Volatile private var done = false
    // Activity wird geschlossen: nichts mehr übernehmen
    @Volatile private var cancelled = false
    private var pageGone = false // nur im UI-Thread
    private val lock = Any() // schützt Abbruch, blob-Übertragung und Übergabe
    @Volatile private var connection: HttpURLConnection? = null
    @Volatile private var downloadFile: File? = null
    private var dialog: AlertDialog? = null
    // Adressen, die JSON statt einer Datei lieferten: künftig der Seite selbst überlassen
    private val rejected: MutableSet<String> = Collections.synchronizedSet(HashSet<String>())
    @Volatile private var pageUrl = ""
    @Volatile private var userAgent = ""
    // Zeitpunkt des letzten Tipps auf einen „Herunterladen“-Knopf: nur dann werden Modell-Dateien abgefangen
    // (sonst würde schon die 3D-Vorschau der Seite als Download zählen)
    @Volatile private var armedAt = 0L
    // Nur Dateien annehmen, die wir selbst angefordert haben (blob:-Downloads laufen über JavaScript)
    @Volatile private var blobToken: String? = null
    private var blobFile: File? = null
    private var blobOut: FileOutputStream? = null
    private var blobName = ""
    private var blobMime = ""

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startUrl = intent.getStringExtra(EXTRA_URL) ?: ""
        if (!startUrl.startsWith("https://") && !startUrl.startsWith("http://")) { finish(); return }
        pageUrl = startUrl

        // eigener Prozess braucht eigenen WebView-Datenordner (Anmeldungen bleiben dort gespeichert)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            try { WebView.setDataDirectorySuffix("modelle") } catch (e: IllegalStateException) { /* schon gesetzt */ }
        }

        val density = resources.displayMetrics.density
        val pad = (8 * density).toInt()
        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(pad, pad / 2, pad / 2, pad / 2)
            setBackgroundColor(Color.parseColor("#10a06e"))
        }
        status = TextView(this).apply {
            text = IDLE
            setTextColor(Color.WHITE)
            textSize = 13f
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        val close = Button(this).apply {
            text = "✕"
            setOnClickListener { confirmClose() }
        }
        bar.addView(status)
        bar.addView(close)
        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, (3 * density).toInt())
        }
        val wv = WebView(this).apply {
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f)
        }
        webView = wv
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            addView(bar)
            addView(progress)
            addView(wv)
        }
        setContentView(root)

        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(wv, true)
        wv.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            databaseEnabled = true
            loadWithOverviewMode = true
            useWideViewPort = true
            setSupportMultipleWindows(false) // window.open / target=_blank im selben Fenster
            javaScriptCanOpenWindowsAutomatically = true
            // ohne „; wv“, sonst lassen manche Seiten die Anmeldung nicht zu
            userAgentString = userAgentString.replace("; wv", "")
        }
        userAgent = wv.settings.userAgentString
        wv.addJavascriptInterface(DownloadBridge(), "FmDownload")

        wv.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                val scheme = request.url.scheme ?: ""
                if (scheme == "http" || scheme == "https") return false
                // „In Bambu Studio öffnen“ (bambustudio://) u. ä. geht hier nicht
                toast("Bitte „Herunterladen“ (3MF/STL) wählen – „In Bambu Studio öffnen“ geht hier nicht.")
                return true
            }

            override fun onPageStarted(view: WebView, url: String, favicon: android.graphics.Bitmap?) {
                pageUrl = url
                armedAt = 0L
                // neue Seite → das Skript der blob:-Übertragung ist weg
                if (url.startsWith("http") && blobToken != null) {
                    abortBlob()
                    downloadFailed("Download abgebrochen: Die Seite wurde gewechselt.")
                }
                view.evaluateJavascript(ARM_JS, null)
            }

            override fun doUpdateVisitedHistory(view: WebView, url: String, isReload: Boolean) {
                // Seitenwechsel ohne Neuladen (History-API): anderer Pfad → altes „Herunterladen“ gilt nicht mehr.
                // Nur Query/# geändert (z. B. Download-Fenster) → bleibt gültig.
                if (rejectKey(url) != rejectKey(pageUrl)) armedAt = 0L
                pageUrl = url
            }

            override fun onPageFinished(view: WebView, url: String) {
                view.evaluateJavascript(ARM_JS, null)
            }

            // Die Seite lädt die Modell-Datei selbst (MakerWorld: mit Prozentanzeige) → stattdessen direkt in eine Datei laden
            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
                if (request.isForMainFrame || request.method != "GET" || busy.get() || done || cancelled) return null
                if (SystemClock.elapsedRealtime() - armedAt > ARM_MS) return null
                val url = request.url.toString()
                if (rejected.contains(rejectKey(url))) return null
                val name = modelName(request.url) ?: return null
                val ref = request.requestHeaders["Referer"] ?: pageUrl
                if (!download(url, name, "", ref, request.requestHeaders)) return null
                // der Seite eine leere Antwort geben – sie muss die Datei nicht mehr selbst halten
                return WebResourceResponse("text/plain", "utf-8", 204, "No Content", mapOf("Access-Control-Allow-Origin" to "*"), ByteArrayInputStream(ByteArray(0)))
            }

            // Zu wenig Speicher: Seite ist abgestürzt. Nicht die App mitreißen, sondern Hinweis zeigen.
            @android.annotation.TargetApi(26)
            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                Log.e("Filament", "Modell-Browser: Seite abgestürzt (crash=${detail.didCrash()})")
                pageGone = true
                destroyWebView()
                val blob = blobToken != null // die Übertragung kam aus der Seite und kann nie mehr fertig werden
                if (blob) abortBlob()
                if (blob || (!busy.get() && !done)) {
                    Toast.makeText(applicationContext, "Die Seite hat zu viel Speicher gebraucht und wurde geschlossen. Bitte nochmal versuchen – oder das Modell am PC herunterladen.", Toast.LENGTH_LONG).show()
                    finish()
                } else {
                    setStatus("Seite geschlossen – Download läuft weiter …")
                }
                return true
            }
        }
        wv.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView, newProgress: Int) {
                view.evaluateJavascript(ARM_JS, null)
                if (busy.get()) return
                progress.progress = newProgress
                progress.visibility = if (newProgress < 100) View.VISIBLE else View.INVISIBLE
            }
        }
        wv.setDownloadListener { url, ua, contentDisposition, mimeType, _ ->
            if (busy.get() || done) return@setDownloadListener
            armedAt = 0L
            val name = URLUtil.guessFileName(url, contentDisposition, mimeType)
            when {
                url.startsWith("blob:") -> fetchBlob(url, name)
                url.startsWith("data:") -> saveDataUrl(url, name, mimeType ?: "")
                else -> download(url, name, mimeType ?: "", pageUrl, emptyMap(), ua)
            }
        }

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                val w = webView
                if (w != null && w.canGoBack() && !busy.get()) w.goBack() else confirmClose()
            }
        })

        if (savedInstanceState == null || wv.restoreState(savedInstanceState) == null) wv.loadUrl(startUrl)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        webView?.saveState(outState)
    }

    override fun onDestroy() {
        CookieManager.getInstance().flush() // angemeldet bleiben
        cancelDownload()
        dialog?.dismiss()
        dialog = null
        destroyWebView()
        super.onDestroy()
    }

    // Schließen: läuft noch ein Download, erst nachfragen
    private fun confirmClose() {
        if (!busy.get() || done) { finish(); return }
        if (dialog?.isShowing == true) return
        dialog = AlertDialog.Builder(this)
            .setTitle("Download abbrechen?")
            .setMessage("Die Datei ist noch nicht fertig geladen.")
            .setPositiveButton("Abbrechen und schließen") { _, _ -> cancelDownload(); finish() }
            .setNegativeButton("Weiter laden", null)
            .show()
    }

    private fun cancelDownload() {
        synchronized(lock) {
            if (done) return
            cancelled = true
            abortBlob()
            downloadFile?.delete()
        }
        // disconnect kann Netzwerkzugriff auslösen → nicht im UI-Thread
        connection?.let { c -> Thread { try { c.disconnect() } catch (e: Exception) { } }.start() }
    }

    private fun abortBlob() = synchronized(lock) {
        blobToken = null
        try { blobOut?.close() } catch (e: Exception) { }
        blobOut = null
        blobFile?.delete()
        blobFile = null
    }

    // Fehler melden und wieder bereit sein. Ist die Seite schon weg, bliebe ein leeres Fenster → schließen.
    private fun downloadFailed(message: String) = runOnUiThread {
        if (cancelled) return@runOnUiThread
        busy.set(false)
        Toast.makeText(applicationContext, message, Toast.LENGTH_LONG).show()
        dialog?.dismiss()
        if (pageGone) finish() else {
            status.text = IDLE
            progress.visibility = View.INVISIBLE
        }
    }

    private fun destroyWebView() {
        val w = webView ?: return
        webView = null
        (w.parent as? ViewGroup)?.removeView(w)
        try { w.destroy() } catch (e: Exception) { }
    }

    private fun toast(text: String) = runOnUiThread { Toast.makeText(this, text, Toast.LENGTH_LONG).show() }

    private fun setStatus(text: String) = runOnUiThread { status.text = text }

    private fun setPct(pct: Int) = runOnUiThread {
        progress.visibility = View.VISIBLE
        progress.progress = pct
    }

    // Modell-Datei nur am Pfad oder an den Dateinamen-Parametern erkennen (S3/CDN-Links),
    // nicht an beliebigen Parametern (Tracking-Anfragen tragen oft die ganze Seitenadresse mit)
    private fun modelName(uri: Uri): String? {
        if (!uri.isHierarchical) return null
        for (key in uri.queryParameterNames) {
            val value = uri.getQueryParameter(key) ?: continue
            if (key.equals("response-content-disposition", true)) {
                val found = DISPOSITION_NAME.find(value)?.groupValues?.get(1) ?: continue
                return try { URLDecoder.decode(found.replace("+", "%2B"), "UTF-8") } catch (e: Exception) { found }
            }
            if (key.equals("filename", true) && MODEL_FILE.containsMatchIn(value)) return value.substringAfterLast('/').trim()
        }
        val path = uri.path ?: return null
        return if (MODEL_FILE.containsMatchIn(path)) path.trimEnd('/').substringAfterLast('/') else null
    }

    private fun rejectKey(url: String): String = url.substringBefore('?').substringBefore('#')

    private fun mimeOf(type: String): String = type.substringBefore(';').trim().lowercase()

    private fun isJson(type: String): Boolean = mimeOf(type).let { it == "application/json" || it == "text/json" || it.endsWith("+json") }

    private fun isHtml(type: String): Boolean = mimeOf(type).let { it == "text/html" || it == "application/xhtml+xml" }

    // Fehlerseiten kommen manchmal mit falschem Typ
    private fun looksLikeHtml(file: File): Boolean = try {
        val head = ByteArray(256)
        val n = file.inputStream().use { it.read(head) }
        val start = String(head, 0, maxOf(n, 0), Charsets.ISO_8859_1).removePrefix("\u00EF\u00BB\u00BF").trimStart()
        start.startsWith("<!doctype html", true) || start.startsWith("<html", true) || JSON_HEAD.containsMatchIn(start)
    } catch (e: Exception) { false }

    // Download direkt in eine Datei: mit den Cookies und dem Browser-Kennzeichen der Seite, damit angemeldete Downloads gehen.
    // false = nicht gestartet (es läuft schon einer)
    private fun download(url: String, name: String, mime: String, ref: String, headers: Map<String, String>, ua: String? = null): Boolean {
        if (done || cancelled || !busy.compareAndSet(false, true)) return false
        armedAt = 0L
        setStatus("Lade $name …")
        setPct(0)
        Thread {
            val file = BrowserHandoff.newFile(this)
            downloadFile = file
            var conn: HttpURLConnection? = null
            try {
                var current = URL(url)
                var hops = 0
                var c = open(current, ua ?: userAgent, ref, headers)
                conn = c
                connection = c
                while (c.responseCode in 300..399 && hops < 8) {
                    val loc = c.getHeaderField("Location") ?: break
                    c.disconnect()
                    current = URL(current, loc)
                    c = open(current, ua ?: userAgent, ref, emptyMap())
                    conn = c
                    connection = c
                    hops++
                }
                if (cancelled) throw IllegalStateException("abgebrochen")
                val code = c.responseCode
                if (code !in 200..299) throw IllegalStateException("Server antwortet mit $code")
                val total = c.contentLengthLong
                if (total > MAX_BYTES) throw IllegalStateException("Datei über 300 MB")
                val type = c.contentType ?: mime
                if (isJson(type)) rejected.add(rejectKey(url))
                if (isJson(type) || isHtml(type)) throw IllegalStateException("Der Server liefert eine Webseite statt der Datei. Bitte nochmal auf „Herunterladen“ tippen.")
                var finalName = URLUtil.guessFileName(current.toString(), c.getHeaderField("Content-Disposition"), type)
                if (finalName.endsWith(".bin") || (!finalName.contains('.') && name.contains('.'))) finalName = name
                var got = 0L
                var lastPct = -1
                var lastMb = -1L
                c.inputStream.use { inp ->
                    FileOutputStream(file).use { out ->
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            if (cancelled) throw IllegalStateException("abgebrochen")
                            val n = inp.read(buf)
                            if (n < 0) break
                            out.write(buf, 0, n)
                            got += n
                            if (got > MAX_BYTES) throw IllegalStateException("Datei über 300 MB")
                            if (total > 0) {
                                val pct = (got * 100 / total).toInt()
                                if (pct != lastPct) { lastPct = pct; setPct(pct); setStatus("Lade $finalName … $pct %") }
                            } else if (got / (1024 * 1024) != lastMb) {
                                lastMb = got / (1024 * 1024); setStatus("Lade $finalName … $lastMb MB")
                            }
                        }
                    }
                }
                if (total > 0 && got < total) throw IllegalStateException("Verbindung abgebrochen")
                deliver(file, finalName, type)
            } catch (e: Throwable) {
                Log.e("Filament", "Download fehlgeschlagen", e)
                file.delete()
                downloadFailed("Download fehlgeschlagen: ${e.message}")
            } finally {
                conn?.disconnect()
                connection = null
            }
        }.start()
        return true
    }

    private fun open(url: URL, ua: String, ref: String, headers: Map<String, String>): HttpURLConnection {
        val c = url.openConnection() as HttpURLConnection
        c.instanceFollowRedirects = false
        c.connectTimeout = 20000
        c.readTimeout = 60000
        // Kopfzeilen der Seite übernehmen (z. B. Authorization bei MakerWorld), aber keine, die die Antwort verändern
        for ((k, v) in headers) {
            if (k.equals("Range", true) || k.equals("Accept-Encoding", true) || k.equals("Cookie", true)) continue
            c.setRequestProperty(k, v)
        }
        if (ua.isNotEmpty()) c.setRequestProperty("User-Agent", ua)
        CookieManager.getInstance().getCookie(url.toString())?.let { c.setRequestProperty("Cookie", it) }
        if (ref.isNotEmpty()) c.setRequestProperty("Referer", ref)
        return c
    }

    private fun saveDataUrl(url: String, name: String, mime: String) {
        val comma = url.indexOf(',')
        if (comma <= 0 || !url.substring(0, comma).contains(";base64")) { toast("Download nicht lesbar"); return }
        if (!busy.compareAndSet(false, true)) return
        Thread {
            val file = BrowserHandoff.newFile(this)
            try {
                file.writeBytes(Base64.decode(url.substring(comma + 1), Base64.DEFAULT))
                deliver(file, name, mime)
            } catch (e: Throwable) {
                file.delete()
                downloadFailed("Download nicht lesbar")
            }
        }.start()
    }

    // blob:-Adressen gibt es nur in der Seite selbst → dort stückweise (1 MB) auslesen und hier in eine Datei schreiben
    private fun fetchBlob(url: String, name: String) {
        if (!busy.compareAndSet(false, true)) return
        val token = UUID.randomUUID().toString()
        blobToken = token
        setStatus("Übernehme $name …")
        val t = JSONObject.quote(token)
        val js = """
            (async function(){try{
              var b=await (await fetch(${JSONObject.quote(url)})).blob();
              if(!FmDownload.begin($t,${JSONObject.quote(name)},b.type||'',b.size))return;
              var C=1048576;
              for(var o=0;o<b.size;o+=C){
                var a=new Uint8Array(await b.slice(o,o+C).arrayBuffer()),s='';
                for(var i=0;i<a.length;i+=32768)s+=String.fromCharCode.apply(null,a.subarray(i,i+32768));
                if(!FmDownload.chunk($t,btoa(s)))return;
              }
              FmDownload.end($t);
            }catch(e){FmDownload.fail($t);}})();
        """.trimIndent()
        val w = webView
        if (w == null) {
            abortBlob()
            downloadFailed("Download fehlgeschlagen")
        } else w.evaluateJavascript(js, null)
    }

    inner class DownloadBridge {
        @JavascriptInterface
        fun arm() { armedAt = SystemClock.elapsedRealtime() }

        @JavascriptInterface
        fun begin(token: String, name: String, mime: String, size: Double): Boolean = synchronized(lock) {
            if (token != blobToken) return false
            if (size > MAX_BYTES) { abortBlob(); downloadFailed("Datei über 300 MB"); return false }
            try {
                val f = BrowserHandoff.newFile(this@ModelBrowserActivity)
                blobFile = f
                blobOut = FileOutputStream(f)
                blobName = name.ifBlank { "Modell" }
                blobMime = mime
                true
            } catch (e: Exception) { fail(token); false }
        }

        @JavascriptInterface
        fun chunk(token: String, b64: String): Boolean = synchronized(lock) {
            if (token != blobToken) return false
            try {
                val out = blobOut ?: throw IllegalStateException("keine Datei")
                out.write(Base64.decode(b64, Base64.DEFAULT))
                true
            } catch (e: Exception) { fail(token); false }
        }

        @JavascriptInterface
        fun end(token: String) {
            val f = synchronized(lock) {
                if (token != blobToken) return
                val file = blobFile ?: return
                try { blobOut?.close() } catch (e: Exception) { fail(token); return }
                blobOut = null
                blobFile = null
                blobToken = null
                file
            }
            deliver(f, blobName, blobMime)
        }

        @JavascriptInterface
        fun fail(token: String) {
            synchronized(lock) {
                if (token != blobToken) return
                abortBlob()
            }
            downloadFailed("Download fehlgeschlagen")
        }
    }

    // Fertig: Datei für die App bereitlegen, Browser schließen. Die App holt sie beim Zurückkehren ab.
    private fun deliver(file: File, name: String, mime: String) {
        val error: String? = synchronized(lock) {
            if (cancelled) { file.delete(); return }
            if (file.length() == 0L) "Leere Datei"
            else if (isJson(mime) || isHtml(mime) || looksLikeHtml(file)) "Das war eine Webseite, keine Modell-Datei."
            else try {
                BrowserHandoff.publish(this, file, name, mime, startUrl)
                done = true
                null
            } catch (e: Exception) {
                Log.e("Filament", "Übergabe fehlgeschlagen", e)
                "Datei konnte nicht übernommen werden: ${e.message}"
            }
        }
        if (error != null) {
            file.delete()
            downloadFailed(error)
            return
        }
        runOnUiThread {
            dialog?.dismiss()
            Toast.makeText(applicationContext, "„$name“ übernommen", Toast.LENGTH_SHORT).show()
            finish()
        }
    }
}
