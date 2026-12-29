package com.klaasotte.parkplatz_merker

import android.accessibilityservice.AccessibilityService
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.core.content.ContextCompat

class ForceStopService : AccessibilityService() {

    companion object {
        @Volatile var instance: ForceStopService? = null
        private val pendingPkgs: ArrayDeque<String> = ArrayDeque()
        private var pendingSince = 0L

        fun isEnabled(ctx: Context): Boolean {
            val enabled = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            val myComponent = ComponentName(ctx, ForceStopService::class.java).flattenToString()
            return enabled?.split(":")?.any { it.equals(myComponent, ignoreCase = true) } ?: false
        }

        fun request(ctx: Context, pkg: String) {
            if (!pendingPkgs.contains(pkg)) {
                pendingPkgs.addLast(pkg)
            }
            if (pendingSince == 0L) {
                pendingSince = System.currentTimeMillis()
            }
            instance?.tryRun()
            if (instance == null) {
                EventLog.info(ctx, "Bedienungshilfe nicht aktiv")
            }
        }
    }

    /**
     * Fahrmodus: Google Maps oeffnen, Bildschirm teilen und Parkplatz-Merker in die
     * andere Haelfte setzen. Jeder Schritt steht im Protokoll.
     */
    fun splitWithMaps() {
        val maps = packageManager.getLaunchIntentForPackage("com.google.android.apps.maps")
        if (maps == null) {
            EventLog.info(this, "Splitscreen: Google Maps nicht gefunden")
            return
        }
        try {
            startActivity(maps.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            EventLog.info(this, "Splitscreen: Maps nicht geoeffnet (${e.javaClass.simpleName})")
            return
        }
        handler.postDelayed({
            val toggled = performGlobalAction(GLOBAL_ACTION_TOGGLE_SPLIT_SCREEN)
            EventLog.info(this, "Splitscreen: Teilung ${if (toggled) "ausgeloest" else "abgelehnt"}")
            handler.postDelayed({
                try {
                    startActivity(
                        Intent(this, MainActivity::class.java).addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_LAUNCH_ADJACENT,
                        ),
                    )
                } catch (e: Exception) {
                    EventLog.info(this, "Splitscreen: App nicht geoeffnet (${e.javaClass.simpleName})")
                }
                handler.postDelayed({
                    EventLog.info(
                        this,
                        if (DriveMode.panelInSplit) "Splitscreen: geklappt" else "Splitscreen: nicht geteilt",
                    )
                }, 2500L)
            }, 1200L)
        }, 2500L)
    }

    private val FORCE_TEXTS = listOf("beenden erzwingen", "stopp erzwingen", "erzwungenes beenden",
        "erzwungener stopp", "force stop", "stoppen erzwingen")
    private val FORCE_IDS = listOf("com.android.settings:id/force_stop_button",
        "com.android.settings:id/button3", "com.miui.securitycenter:id/am_force_stop")
    private val OK_IDS = listOf("android:id/button1")
        private var step = 0
    private var stepSince = 0L
    private val handler = Handler(Looper.getMainLooper())
    private var unlockReceiver: BroadcastReceiver? = null
    private var unlockRunnable: Runnable? = null

    override fun onServiceConnected() {
        instance = this
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                tryRun()
            }
        }
        unlockReceiver = receiver
        if (Build.VERSION.SDK_INT >= 34) {
            ContextCompat.registerReceiver(
                this, receiver,
                IntentFilter(Intent.ACTION_USER_PRESENT),
                ContextCompat.RECEIVER_EXPORTED
            )
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, IntentFilter(Intent.ACTION_USER_PRESENT))
        }
    }

    override fun onUnbind(intent: Intent?): Boolean {
        unlockReceiver?.let { unregisterReceiver(it) }
        unlockReceiver = null
        instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        unlockReceiver?.let { unregisterReceiver(it) }
        unlockReceiver = null
        instance = null
        super.onDestroy()
    }

    private fun tryRun() {
        if (step != 0) return
        val pkg = pendingPkgs.firstOrNull() ?: return
        val now = System.currentTimeMillis()
        if (now - pendingSince > (30 * 60 * 1000L)) {
            pendingPkgs.clear()
            pendingSince = 0L
            return
        }

        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        if (!pm.isInteractive) return

        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager ?: return
        if (km.isKeyguardLocked) return

        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", pkg, null))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_HISTORY or Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS)
        try {
            startActivity(intent)
        } catch (e: Exception) {
            finish("Fehler beim App-Oeffnen")
            return
        }

        step = 1
        stepSince = now
        unlockRunnable?.let { handler.removeCallbacks(it) }
        unlockRunnable = Runnable { finish("Zeitlimit") }
        handler.postDelayed(unlockRunnable!!, 8000L)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (step == 0) return
        val root = rootInActiveWindow ?: return

        when (step) {
            1 -> handleFindButton(root)
            2 -> handleClickOK(root)
        }
    }

    private fun handleFindButton(root: AccessibilityNodeInfo) {
        for (id in FORCE_IDS) {
            val nodes = root.findAccessibilityNodeInfosByViewId(id)
            for (node in nodes) {
                // Nur klicken, wenn der Knopf wirklich „Beenden erzwingen“ heißt –
                // gleiche IDs können auf manchen Handys z. B. „Deinstallieren“ sein.
                if (!isForceNode(node)) continue
                if (!node.isEnabled) {
                    finish("lief nicht mehr")
                    return
                }
                if (click(node)) {
                    step = 2
                    stepSince = System.currentTimeMillis()
                    unlockRunnable?.let { handler.removeCallbacks(it) }
                    unlockRunnable = Runnable { finish("Zeitlimit") }
                    handler.postDelayed(unlockRunnable!!, 8000L)
                    return
                }
            }
        }

        for (text in FORCE_TEXTS) {
            val nodes = root.findAccessibilityNodeInfosByText(text)
            for (node in nodes) {
                if ((node.text?.toString()?.lowercase()?.contains(text)) == true) {
                    if (!node.isEnabled) {
                        finish("lief nicht mehr")
                        return
                    }
                    if (click(node)) {
                        step = 2
                        stepSince = System.currentTimeMillis()
                        unlockRunnable?.let { handler.removeCallbacks(it) }
                        unlockRunnable = Runnable { finish("Zeitlimit") }
                        handler.postDelayed(unlockRunnable!!, 8000L)
                        return
                    }
                }
            }
        }
    }

    private fun isForceNode(node: AccessibilityNodeInfo): Boolean {
        val texts = mutableListOf<String>()
        node.text?.let { texts.add(it.toString().lowercase()) }
        node.contentDescription?.let { texts.add(it.toString().lowercase()) }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            child.text?.let { texts.add(it.toString().lowercase()) }
        }
        return texts.any { t -> FORCE_TEXTS.any { f -> t.contains(f) } }
    }

    private fun handleClickOK(root: AccessibilityNodeInfo) {
        // Dem Bestätigungsdialog kurz Zeit geben – vorher ist noch die App-Info zu sehen,
        // deren eigener Knopf „Stopp erzwingen“ heißt (daran ist der alte Ablauf gescheitert).
        if (System.currentTimeMillis() - stepSince < 400L) return
        // Nur den positiven Knopf eines echten Dialogs drücken (AlertDialog: android:id/button1).
        // Der heißt je nach Handy „OK“ oder „Stopp erzwingen“ – der Knopf der App-Info hat eine andere ID.
        for (id in OK_IDS) {
            val nodes = root.findAccessibilityNodeInfosByViewId(id)
            for (node in nodes) {
                if (!node.isEnabled) continue
                if (click(node)) {
                    confirmed()
                    return
                }
            }
        }
    }

    /** Nach dem Bestätigen prüfen, ob die App wirklich aus ist, und das ehrlich protokollieren. */
    private fun confirmed() {
        val pkg = pendingPkgs.firstOrNull() ?: ""
        step = 3 // wartet auf Prüfung, nichts mehr klicken
        unlockRunnable?.let { handler.removeCallbacks(it) }
        handler.postDelayed({
            val stillRunning = pkg.isNotEmpty() && NotifListener.hasNotification(pkg)
            finish(if (stillRunning) "Dialog bestätigt, App läuft aber noch" else "beendet")
        }, 2000L)
    }

    private fun click(node: AccessibilityNodeInfo): Boolean {
        var current: AccessibilityNodeInfo? = node
        var depth = 0
        while (current != null && depth < 5) {
            if (current.isClickable) {
                current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                return true
            }
            current = current.parent
            depth++
        }
        return false
    }

    private fun finish(reason: String) {
        val pkg = pendingPkgs.firstOrNull() ?: ""
        EventLog.info(this, "Beenden erzwingen ($pkg): $reason")
        pendingPkgs.removeFirstOrNull()
        if (pendingPkgs.isEmpty()) pendingSince = 0L
        step = 0
        unlockRunnable?.let { handler.removeCallbacks(it) }
        handler.postDelayed({
            performGlobalAction(GLOBAL_ACTION_HOME)
            handler.postDelayed({
                tryRun()
            }, 1500L)
        }, 500L)
    }

    override fun onInterrupt() {
    }
}
