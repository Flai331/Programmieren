package de.klaas.filament

import android.annotation.SuppressLint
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
import java.util.UUID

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
        private val MODEL_URL = Regex("""\.(3mf|stl|obj|zip)(["'&?#;]|$)""", RegexOption.IGNORE_CASE)
        private const val IDLE = "Modell herunterladen – die Datei kommt automatisch in den Auftrag"
    }

    private var webView: WebView? = null
    private lateinit var status: TextView
    private lateinit var progress: ProgressBar
    private var startUrl = ""
    @Volatile private var busy = false
    @Volatile private var done = false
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
            setOnClickListener { finish() }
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
            }

            override fun doUpdateVisitedHistory(view: WebView, url: String, isReload: Boolean) {
                pageUrl = url
            }

            override fun onPageFinished(view: WebView, url: String) {
                // Tipps auf „Herunterladen“ melden (auch in später nachgeladenen Fenstern der Seite)
                view.evaluateJavascript(
                    """(function(){if(window.__fmArm)return;window.__fmArm=1;document.addEventListener('click',function(e){try{
                      var el=e.target&&e.target.closest?e.target.closest('a,button,[role=button],[class*=ownload]'):null;el=el||e.target;
                      var t=((el.innerText||'')+' '+(el.getAttribute&&(el.getAttribute('href')||'')||'')+' '+(el.className||'')).slice(0,400);
                      if(/download|herunterladen|3mf|stl|\.zip/i.test(t))FmDownload.arm();}catch(x){}},true);})();""",
                    null
                )
            }

            // Die Seite lädt die Modell-Datei selbst (MakerWorld: mit Prozentanzeige) → stattdessen direkt in eine Datei laden
            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
                if (request.isForMainFrame || request.method != "GET" || busy || done) return null
                if (SystemClock.elapsedRealtime() - armedAt > ARM_MS) return null
                val url = request.url.toString()
                val plain = try { URLDecoder.decode(url, "UTF-8") } catch (e: Exception) { url }
                val path = request.url.path ?: ""
                if (!MODEL_URL.containsMatchIn(path) && !MODEL_URL.containsMatchIn(plain)) return null
                val name = nameFrom(plain, path)
                val ref = request.requestHeaders["Referer"] ?: pageUrl
                download(url, name, "", ref, request.requestHeaders)
                // der Seite eine leere Antwort geben – sie muss die Datei nicht mehr selbst halten
                return WebResourceResponse("text/plain", "utf-8", 204, "No Content", mapOf("Access-Control-Allow-Origin" to "*"), ByteArrayInputStream(ByteArray(0)))
            }

            // Zu wenig Speicher: Seite ist abgestürzt. Nicht die App mitreißen, sondern Hinweis zeigen.
            @android.annotation.TargetApi(26)
            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                Log.e("Filament", "Modell-Browser: Seite abgestürzt (crash=${detail.didCrash()})")
                destroyWebView()
                if (!busy && !done) {
                    Toast.makeText(this@ModelBrowserActivity, "Die Seite hat zu viel Speicher gebraucht und wurde geschlossen. Bitte nochmal versuchen – oder das Modell am PC herunterladen.", Toast.LENGTH_LONG).show()
                    finish()
                } else {
                    setStatus("Seite geschlossen – Download läuft weiter …")
                }
                return true
            }
        }
        wv.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView, newProgress: Int) {
                if (busy) return
                progress.progress = newProgress
                progress.visibility = if (newProgress < 100) View.VISIBLE else View.INVISIBLE
            }
        }
        wv.setDownloadListener { url, ua, contentDisposition, mimeType, _ ->
            if (busy || done) return@setDownloadListener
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
                if (w != null && w.canGoBack() && !busy) w.goBack() else finish()
            }
        })

        if (savedInstanceState != null) wv.restoreState(savedInstanceState) else wv.loadUrl(startUrl)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        webView?.saveState(outState)
    }

    override fun onDestroy() {
        CookieManager.getInstance().flush() // angemeldet bleiben
        destroyWebView()
        try { blobOut?.close() } catch (e: Exception) { }
        super.onDestroy()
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

    private fun nameFrom(plain: String, path: String): String {
        // response-content-disposition=attachment; filename="Modell.3mf" (S3/CDN-Links)
        Regex("""filename\*?=(?:UTF-8'')?["']?([^"'&;]+\.(?:3mf|stl|obj|zip))""", RegexOption.IGNORE_CASE).find(plain)?.let { return it.groupValues[1] }
        return path.substringAfterLast('/').ifBlank { "Modell.3mf" }
    }

    // Download direkt in eine Datei: mit den Cookies und dem Browser-Kennzeichen der Seite, damit angemeldete Downloads gehen
    private fun download(url: String, name: String, mime: String, ref: String, headers: Map<String, String>, ua: String? = null) {
        if (busy || done) return
        busy = true
        setStatus("Lade $name …")
        setPct(0)
        Thread {
            val file = BrowserHandoff.newFile(this)
            try {
                var current = URL(url)
                var hops = 0
                var conn = open(current, ua ?: userAgent, ref, headers)
                while (conn.responseCode in 300..399 && hops < 8) {
                    val loc = conn.getHeaderField("Location") ?: break
                    conn.disconnect()
                    current = URL(current, loc)
                    conn = open(current, ua ?: userAgent, ref, emptyMap())
                    hops++
                }
                val code = conn.responseCode
                if (code !in 200..299) throw IllegalStateException("Server antwortet mit $code")
                val total = conn.contentLengthLong
                if (total > MAX_BYTES) throw IllegalStateException("Datei über 300 MB")
                val type = conn.contentType ?: mime
                var finalName = URLUtil.guessFileName(current.toString(), conn.getHeaderField("Content-Disposition"), type)
                if (finalName.endsWith(".bin") || (!finalName.contains('.') && name.contains('.'))) finalName = name
                var got = 0L
                var lastPct = -1
                var lastMb = -1L
                conn.inputStream.use { inp ->
                    FileOutputStream(file).use { out ->
                        val buf = ByteArray(64 * 1024)
                        while (true) {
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
                conn.disconnect()
                deliver(file, finalName, type)
            } catch (e: Throwable) {
                Log.e("Filament", "Download fehlgeschlagen", e)
                file.delete()
                toast("Download fehlgeschlagen: ${e.message}")
                setStatus(IDLE)
                busy = false
            }
        }.start()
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
        busy = true
        Thread {
            val file = BrowserHandoff.newFile(this)
            try {
                file.writeBytes(Base64.decode(url.substring(comma + 1), Base64.DEFAULT))
                deliver(file, name, mime)
            } catch (e: Throwable) {
                file.delete(); toast("Download nicht lesbar"); busy = false
            }
        }.start()
    }

    // blob:-Adressen gibt es nur in der Seite selbst → dort stückweise (1 MB) auslesen und hier in eine Datei schreiben
    private fun fetchBlob(url: String, name: String) {
        val token = UUID.randomUUID().toString()
        blobToken = token
        busy = true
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
        webView?.evaluateJavascript(js, null)
    }

    inner class DownloadBridge {
        @JavascriptInterface
        fun arm() { armedAt = SystemClock.elapsedRealtime() }

        @JavascriptInterface
        fun begin(token: String, name: String, mime: String, size: Double): Boolean {
            if (token != blobToken) return false
            if (size > MAX_BYTES) { fail(token); toast("Datei über 300 MB"); return false }
            return try {
                val f = BrowserHandoff.newFile(this@ModelBrowserActivity)
                blobFile = f
                blobOut = FileOutputStream(f)
                blobName = name.ifBlank { "Modell" }
                blobMime = mime
                true
            } catch (e: Exception) { fail(token); false }
        }

        @JavascriptInterface
        fun chunk(token: String, b64: String): Boolean {
            if (token != blobToken) return false
            return try { blobOut?.write(Base64.decode(b64, Base64.DEFAULT)); true } catch (e: Exception) { fail(token); false }
        }

        @JavascriptInterface
        fun end(token: String) {
            if (token != blobToken) return
            blobToken = null
            val f = blobFile ?: return
            try { blobOut?.close() } catch (e: Exception) { }
            blobOut = null
            deliver(f, blobName, blobMime)
        }

        @JavascriptInterface
        fun fail(token: String) {
            if (token != blobToken) return
            blobToken = null
            try { blobOut?.close() } catch (e: Exception) { }
            blobOut = null
            blobFile?.delete()
            busy = false
            toast("Download fehlgeschlagen")
            setStatus(IDLE)
        }
    }

    // Fertig: Datei für die App bereitlegen, Browser schließen. Die App holt sie beim Zurückkehren ab.
    private fun deliver(file: File, name: String, mime: String) {
        if (file.length() == 0L) { file.delete(); toast("Leere Datei"); busy = false; setStatus(IDLE); return }
        done = true
        BrowserHandoff.publish(this, file, name, mime, startUrl)
        runOnUiThread {
            Toast.makeText(this, "„$name“ übernommen", Toast.LENGTH_SHORT).show()
            finish()
        }
    }
}
