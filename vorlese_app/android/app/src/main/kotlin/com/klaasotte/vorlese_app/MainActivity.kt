package com.klaasotte.vorlese_app

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vorleser")
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "status" -> result.success(status())
                "request" -> {
                    request(call.arguments as? String ?: "")
                    result.success(null)
                }
                "set" -> {
                    val key = call.argument<String>("key")
                    val value = call.argument<Boolean>("value")
                    if (key != null && value != null) set(key, value)
                    result.success(null)
                }
                "testRun" -> {
                    Trigger.countdown(this, call.arguments as? Int ?: 20)
                    result.success(null)
                }
                "startService" -> {
                    if (granted(Manifest.permission.RECORD_AUDIO)) {
                        ReadService.startPermanent(this)
                    } else {
                        TestLog.add(this, "Dauerdienst nicht gestartet: Mikrofon nicht erlaubt")
                    }
                    result.success(null)
                }
                "stopService" -> {
                    ReadService.stop(this)
                    result.success(null)
                }
                "log" -> result.success(TestLog.read(this))
                "clearLog" -> {
                    TestLog.clear(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            TestLog.error(this, "Fehler bei ${call.method}", e)
            result.error("native", e.message, null)
        }
    }

    private fun granted(permission: String): Boolean =
        checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun status(): Map<String, Boolean> {
        val notifications = getSystemService(NotificationManager::class.java)
        val power = getSystemService(PowerManager::class.java)
        return mapOf(
            "notifications" to notifications.areNotificationsEnabled(),
            "microphone" to granted(Manifest.permission.RECORD_AUDIO),
            "bluetooth" to granted(Manifest.permission.BLUETOOTH_CONNECT),
            "listener" to notifications.isNotificationListenerAccessGranted(
                ComponentName(this, NotifListener::class.java),
            ),
            "battery" to power.isIgnoringBatteryOptimizations(packageName),
            "service" to (ReadService.instance?.permanent == true),
            Prefs.PERMANENT to Prefs.get(this, Prefs.PERMANENT),
            Prefs.PAUSE_MUSIC to Prefs.get(this, Prefs.PAUSE_MUSIC),
            Prefs.BUD_MIC to Prefs.get(this, Prefs.BUD_MIC),
            Prefs.ARMED to Prefs.get(this, Prefs.ARMED),
        )
    }

    private fun set(key: String, value: Boolean) {
        Prefs.set(this, key, value)
        if (key == Prefs.PERMANENT && !value) ReadService.stop(this)
    }

    @SuppressLint("BatteryLife") // App wird nicht ueber Play verteilt
    private fun request(what: String) {
        val own = Uri.parse("package:$packageName")
        when (what) {
            "notifications" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                } else {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, own))
                }
            "microphone" -> requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 2)
            "bluetooth" -> requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT), 3)
            "listener" -> startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
            "battery" -> startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, own))
            "appInfo" -> startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, own))
        }
    }
}
