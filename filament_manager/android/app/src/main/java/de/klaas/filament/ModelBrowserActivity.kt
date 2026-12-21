package de.klaas.filament

import android.annotation.SuppressLint
import android.graphics.Color
import android.os.Bundle
import android.util.Base64
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.URLUtil
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID

// Browser in der App für Modellseiten (MakerWorld, Printables, Thingiverse …).
// Man meldet sich dort wie gewohnt an und tippt auf „Herunterladen“. Die Datei wird hier abgefangen
// und an die Web-App übergeben (wie „Teilen“): Ist ein Auftrag offen, landet sie direkt darin und wird berechnet.
class ModelBrowserActivity : ComponentActivity() {

    companion object {
        const val EXTRA_URL = "url"
        private const val MAX_BYTES = 80L * 1024 * 1024
    }

    private lateinit var webView: WebView
    private lateinit var status: TextView
    private lateinit var progress: ProgressBar
    private var startUrl = ""
    @Volatile private var busy = false
    // Nur Dateien annehmen, die wir selbst angefordert haben (blob:-Downloads laufen über JavaScript)
    @Volatile private var blobToken: String? = null

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startUrl = intent.getStringExtra(EXTRA_URL) ?: ""
        if (!startUrl.startsWith("https://") && !startUrl.startsWith("http://")) { finish(); return }

        val density = resources.displayMetrics.density
        val pad = (8 * density).toInt()
        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(pad, pad / 2, pad / 2, pad / 2)
            setBackgroundColor(Color.parseColor("#10a06e"))
        }
        status = TextView(this).apply {
            text = "Modell herunterladen – die Datei kommt automatisch in den Auftrag"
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
        webView = WebView(this).apply {
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f)
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            addView(bar)
            addView(progress)
            addView(webView)
        }
        setContentView(root)

        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(webView, true)
        webView.settings.apply {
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
        webView.addJavascriptInterface(DownloadBridge(), "FmDownload")

        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                val scheme = request.url.scheme ?: ""
                if (scheme == "http" || scheme == "https") return false
                // „In Bambu Studio öffnen“ (bambustudio://) u. ä. geht hier nicht
                toast("Bitte „Herunterladen“ (3MF/STL) wählen – „In Bambu Studio öffnen“ geht hier nicht.")
                return true
            }
        }
        webView.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView, newProgress: Int) {
                progress.progress = newProgress
                progress.visibility = if (newProgress < 100) View.VISIBLE else View.INVISIBLE
            }
        }
        webView.setDownloadListener { url, userAgent, contentDisposition, mimeType, _ ->
            val name = URLUtil.guessFileName(url, contentDisposition, mimeType)
            when {
                url.startsWith("blob:") -> fetchBlob(url, name)
                url.startsWith("data:") -> {
                    val comma = url.indexOf(',')
                    val bytes = if (comma > 0 && url.substring(0, comma).contains(";base64")) Base64.decode(url.substring(comma + 1), Base64.DEFAULT) else null
                    if (bytes != null) deliver(name, mimeType ?: "", bytes) else toast("Download nicht lesbar")
                }
                else -> download(url, userAgent, name, mimeType ?: "")
            }
        }

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (webView.canGoBack()) webView.goBack() else finish()
            }
        })

        if (savedInstanceState != null) webView.restoreState(savedInstanceState) else webView.loadUrl(startUrl)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        webView.saveState(outState)
    }

    override fun onDestroy() {
        CookieManager.getInstance().flush() // angemeldet bleiben
        super.onDestroy()
    }

    private fun toast(text: String) = runOnUiThread { Toast.makeText(this, text, Toast.LENGTH_LONG).show() }

    private fun setStatus(text: String) = runOnUiThread { status.text = text }

    // Normaler Download (https): mit den Cookies der Seite laden, damit angemeldete Downloads funktionieren
    private fun download(url: String, userAgent: String?, name: String, mime: String) {
        if (busy) return
        busy = true
        referer = webView.url ?: startUrl
        setStatus("Lade $name …")
        Thread {
            try {
                var current = URL(url)
                var hops = 0
                var conn = open(current, userAgent)
                while (conn.responseCode in 300..399 && hops < 8) {
                    val loc = conn.getHeaderField("Location") ?: break
                    conn.disconnect()
                    current = URL(current, loc)
                    conn = open(current, userAgent)
                    hops++
                }
                val code = conn.responseCode
                if (code !in 200..299) throw IllegalStateException("Server antwortet mit $code")
                val finalName = URLUtil.guessFileName(current.toString(), conn.getHeaderField("Content-Disposition"), conn.contentType ?: mime)
                    .let { if (it.endsWith(".bin") && !name.endsWith(".bin")) name else it }
                val bytes = conn.inputStream.use { inp ->
                    val out = java.io.ByteArrayOutputStream()
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = inp.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        if (out.size() > MAX_BYTES) throw IllegalStateException("Datei über 80 MB")
                        if (out.size() % (1024 * 1024) < buf.size) setStatus("Lade $finalName … ${out.size() / (1024 * 1024)} MB")
                    }
                    out.toByteArray()
                }
                deliver(finalName, conn.contentType ?: mime, bytes)
            } catch (e: Exception) {
                Log.e("Filament", "Download fehlgeschlagen", e)
                toast("Download fehlgeschlagen: ${e.message}")
                setStatus("Modell herunterladen – die Datei kommt automatisch in den Auftrag")
            } finally {
                busy = false
            }
        }.start()
    }

    private fun open(url: URL, userAgent: String?): HttpURLConnection {
        val c = url.openConnection() as HttpURLConnection
        c.instanceFollowRedirects = false
        c.connectTimeout = 20000
        c.readTimeout = 60000
        if (!userAgent.isNullOrEmpty()) c.setRequestProperty("User-Agent", userAgent)
        CookieManager.getInstance().getCookie(url.toString())?.let { c.setRequestProperty("Cookie", it) }
        c.setRequestProperty("Referer", referer)
        return c
    }

    // Seite, von der der Download kommt (WebView darf nur im UI-Thread gefragt werden)
    @Volatile private var referer = ""

    // blob:-Adressen gibt es nur in der Seite selbst → dort auslesen und an FmDownload.onBlob übergeben
    private fun fetchBlob(url: String, name: String) {
        val token = UUID.randomUUID().toString()
        blobToken = token
        setStatus("Lade $name …")
        val js = """
            (function(){fetch(${JSONObject.quote(url)}).then(function(r){return r.blob();}).then(function(b){
              var fr=new FileReader();fr.onload=function(){var s=String(fr.result);FmDownload.onBlob(${JSONObject.quote(token)},${JSONObject.quote(name)},b.type||'',s.substring(s.indexOf(',')+1));};
              fr.readAsDataURL(b);}).catch(function(e){FmDownload.onBlob(${JSONObject.quote(token)},'','','');});})();
        """.trimIndent()
        webView.evaluateJavascript(js, null)
    }

    inner class DownloadBridge {
        @JavascriptInterface
        fun onBlob(token: String, name: String, mime: String, b64: String) {
            if (token != blobToken) return
            blobToken = null
            if (b64.isEmpty()) { toast("Download fehlgeschlagen"); return }
            try {
                deliver(name.ifBlank { "Modell" }, mime, Base64.decode(b64, Base64.DEFAULT))
            } catch (e: Exception) {
                toast("Download nicht lesbar")
            }
        }
    }

    // Wie „Teilen“: {files:[{name,type,data}], text} an MainActivity; die Web-App holt es beim Zurückkehren ab
    private fun deliver(name: String, mime: String, bytes: ByteArray) {
        if (bytes.isEmpty()) { toast("Leere Datei"); return }
        val json = JSONObject()
            .put("files", JSONArray().put(JSONObject().put("name", name).put("type", mime).put("data", Base64.encodeToString(bytes, Base64.NO_WRAP))))
            .put("text", startUrl)
            .toString()
        MainActivity.fromBrowser = json
        runOnUiThread {
            Toast.makeText(this, "„$name“ übernommen", Toast.LENGTH_SHORT).show()
            finish()
        }
    }
}
