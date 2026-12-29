package com.klaasotte.parkplatz_merker

import android.annotation.SuppressLint
import android.content.ComponentCallbacks
import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView

/** Karte bzw. Blase über der Navigation. Nur vom Hauptthread aufrufen. */
@SuppressLint("StaticFieldLeak") // nur mit applicationContext, wird in hide() freigegeben
object DriveOverlay {
    private val main = Handler(Looper.getMainLooper())

    /** Einziges Fenster; der Inhalt darin wird ausgetauscht. */
    private var host: FrameLayout? = null
    private var appContext: Context? = null
    private var config: DriveSettings? = null
    private var appName = ""
    private var message: DriveMessage? = null
    private var messageTime = 0L
    private var canReply = false

    /** Nutzer hat die Blase angetippt. */
    private var expanded = false
    private var orientation = Configuration.ORIENTATION_PORTRAIT
    private var screenWidthDp = 360

    private val timeout = Runnable { appContext?.let { hide(it) } }

    private val callbacks = object : ComponentCallbacks {
        override fun onConfigurationChanged(newConfig: Configuration) {
            try {
                val turned = newConfig.orientation != orientation || newConfig.screenWidthDp != screenWidthDp
                if (!turned) return
                orientation = newConfig.orientation
                screenWidthDp = newConfig.screenWidthDp
                render()
            } catch (e: Exception) {
                appContext?.let { hide(it) }
            }
        }

        @Deprecated("Deprecated in Java")
        override fun onLowMemory() {
        }
    }

    fun show(
        ctx: Context,
        settings: DriveSettings,
        app: String,
        msg: DriveMessage,
        time: Long,
        replyable: Boolean,
    ) {
        try {
            val context = ctx.applicationContext
            if (!Settings.canDrawOverlays(context)) return
            appContext = context
            config = settings
            appName = app
            message = msg
            messageTime = time
            canReply = replyable
            expanded = false
            val current = context.resources.configuration
            orientation = current.orientation
            screenWidthDp = current.screenWidthDp
            render()
            restartTimer()
        } catch (e: Exception) {
            hide(ctx)
        }
    }

    fun hide(ctx: Context) {
        main.removeCallbacks(timeout)
        val view = host ?: return
        host = null
        try {
            ctx.applicationContext.unregisterComponentCallbacks(callbacks)
        } catch (e: Exception) {
            // nicht angemeldet
        }
        try {
            windowManager(ctx).removeView(view)
        } catch (e: Exception) {
            // schon entfernt
        }
        message = null
    }

    /** Karte unten würde die Leiste des Sprach-Dialogs verdecken. */
    fun makeRoom(ctx: Context) {
        if (position() == "bottom") hide(ctx)
    }

    private fun windowManager(ctx: Context): WindowManager =
        ctx.applicationContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager

    private fun restartTimer() {
        main.removeCallbacks(timeout)
        main.postDelayed(timeout, (config?.seconds ?: 10) * 1000L)
    }

    private fun dp(ctx: Context, value: Int): Int =
        (value * ctx.resources.displayMetrics.density + 0.5f).toInt()

    private fun position(): String {
        val c = config ?: return "top"
        val landscape = orientation == Configuration.ORIENTATION_LANDSCAPE
        val chosen = if (landscape) c.landscape else c.portrait
        // Aufgeklappte Blase: hochkant oben, quer rechts.
        if (chosen == "bubble" && expanded) return if (landscape) "right" else "top"
        return chosen
    }

    /** Inhalt und Lage passend zur Ausrichtung setzen. */
    private fun render() {
        val ctx = appContext ?: return
        if (message == null) return
        val position = position()
        val bubble = position == "bubble"
        val content = if (bubble) bubbleView(ctx) else cardView(ctx)

        val existing = host
        val view = existing ?: FrameLayout(ctx)
        view.removeAllViews()
        view.addView(
            content,
            FrameLayout.LayoutParams(
                if (bubble) dp(ctx, 56) else FrameLayout.LayoutParams.MATCH_PARENT,
                if (bubble) dp(ctx, 56) else FrameLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        val params = layoutParams(ctx, position)
        if (existing == null) {
            windowManager(ctx).addView(view, params)
            host = view
            ctx.registerComponentCallbacks(callbacks)
        } else {
            windowManager(ctx).updateViewLayout(view, params)
        }
    }

    private fun layoutParams(ctx: Context, position: String): WindowManager.LayoutParams {
        val margin = dp(ctx, 8)
        val screen = dp(ctx, screenWidthDp)
        val landscape = orientation == Configuration.ORIENTATION_LANDSCAPE
        val width = when {
            position == "bubble" -> dp(ctx, 56)
            !landscape -> screen - 2 * margin
            position == "top" -> screen * 60 / 100
            else -> screen * 40 / 100
        }
        val params = WindowManager.LayoutParams(
            width,
            if (position == "bubble") dp(ctx, 56) else WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        )
        // Ab Android 11 hält das System das Fenster selbst frei von den Leisten,
        // davor muss die Höhe der Statusleiste dazugerechnet werden.
        var top = margin
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            params.setFitInsetsTypes(WindowInsets.Type.systemBars())
        } else {
            top += statusBarHeight(ctx)
        }
        when (position) {
            "bubble" -> {
                params.gravity = Gravity.END or Gravity.CENTER_VERTICAL
                params.x = margin
            }
            "bottom" -> {
                params.gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
                params.y = margin
            }
            "left" -> {
                params.gravity = Gravity.TOP or Gravity.START
                params.x = margin
                params.y = top
            }
            "right" -> {
                params.gravity = Gravity.TOP or Gravity.END
                params.x = margin
                params.y = top
            }
            else -> {
                params.gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
                params.y = top
            }
        }
        return params
    }

    @SuppressLint("DiscouragedApi", "InternalInsetResource")
    private fun statusBarHeight(ctx: Context): Int {
        val id = ctx.resources.getIdentifier("status_bar_height", "dimen", "android")
        return if (id > 0) ctx.resources.getDimensionPixelSize(id) else dp(ctx, 24)
    }

    private fun background(color: Int, radius: Float): GradientDrawable =
        GradientDrawable().apply {
            setColor(color)
            cornerRadius = radius
        }

    private fun bubbleView(ctx: Context): View {
        val view = TextView(ctx)
        view.text = message?.sender?.take(1)?.uppercase() ?: "?"
        view.gravity = Gravity.CENTER
        view.setTextColor(Color.WHITE)
        view.setTypeface(view.typeface, Typeface.BOLD)
        view.setTextSize(TypedValue.COMPLEX_UNIT_SP, if (config?.large == true) 29f else 22f)
        view.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.parseColor("#F2333333"))
        }
        view.setOnClickListener {
            try {
                expanded = true
                render()
                restartTimer()
            } catch (e: Exception) {
                hide(ctx)
            }
        }
        return view
    }

    private fun cardView(ctx: Context): View {
        val themed = ContextThemeWrapper(ctx, android.R.style.Theme_DeviceDefault)
        val card = LayoutInflater.from(themed).inflate(R.layout.drive_card, null)
        val msg = message
        val title = card.findViewById<TextView>(R.id.drive_title)
        val text = card.findViewById<TextView>(R.id.drive_text)
        val read = card.findViewById<TextView>(R.id.drive_read)
        val close = card.findViewById<TextView>(R.id.drive_close)
        val answer = card.findViewById<TextView>(R.id.drive_reply)

        title.text = "${msg?.from ?: ""} · $appName"
        text.text = msg?.text ?: ""
        val factor = if (config?.large == true) 1.3f else 1f
        title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f * factor)
        text.setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f * factor)
        read.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f * factor)
        close.setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f * factor)
        answer.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f * factor)
        answer.visibility = if (canReply) View.VISIBLE else View.GONE
        // Ohne Antworten-Funktion steht an der Stelle "Vorlesen"; Antippen des Textes liest immer vor.
        read.visibility = if (canReply) View.GONE else View.VISIBLE
        answer.background = background(Color.parseColor("#FF2F4BD6"), dp(ctx, 14).toFloat())
        val time = messageTime
        answer.setOnClickListener {
            try {
                DriveMode.reply(ctx, time)
                restartTimer()
            } catch (e: Exception) {
                hide(ctx)
            }
        }

        card.background = background(Color.parseColor("#F51B222D"), dp(ctx, 20).toFloat())
        read.background = background(Color.parseColor("#FF2F4BD6"), dp(ctx, 14).toFloat())
        close.background = background(Color.parseColor("#FF2A3342"), dp(ctx, 14).toFloat())

        val readAloud = View.OnClickListener {
            val c = config
            if (c != null && msg != null) {
                VoiceActivity.cancel()
                Speaker.speak(ctx, c, msg.spoken, flush = true)
                restartTimer()
            }
        }
        read.setOnClickListener(readAloud)
        title.setOnClickListener(readAloud)
        text.setOnClickListener(readAloud)
        close.setOnClickListener {
            VoiceActivity.cancel()
            Speaker.stop(ctx)
            hide(ctx)
        }
        return card
    }
}
