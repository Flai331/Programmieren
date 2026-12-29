package com.klaasotte.vorlese_app

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Handler
import android.os.Looper

/** Schaltet auf das Mikrofon des Headsets (Bluetooth LE oder SCO) und wieder zurueck. */
class BudMic(private val context: Context) {

    private val main = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(AudioManager::class.java)
    private var listener: AudioManager.OnCommunicationDeviceChangedListener? = null
    private var waiting: Runnable? = null

    /** true, solange auf das Headset umgeschaltet ist. */
    var active = false
        private set

    /** Ruft [then] auf, sobald die Umschaltung steht (oder nach 3 s / bei Fehler). */
    fun open(then: () -> Unit) {
        close()
        try {
            val devices = audio.availableCommunicationDevices
            val target = devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BLE_HEADSET }
                ?: devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO }
            if (target == null) {
                TestLog.add(context, "Kein Headset-Mikrofon gefunden, nehme das Handy")
                then()
                return
            }
            active = true
            // Ohne diesen Modus verwirft Android die Umschaltung unter Umstaenden.
            audio.mode = AudioManager.MODE_IN_COMMUNICATION
            var finished = false
            fun finish(why: String, delay: Long) {
                if (finished) return
                finished = true
                stopWaiting()
                TestLog.add(context, "Headset-Mikrofon (${TestLog.typeName(target.type)}): $why")
                val next = Runnable {
                    waiting = null
                    then()
                }
                waiting = next
                main.postDelayed(next, delay)
            }
            val changed = AudioManager.OnCommunicationDeviceChangedListener { device ->
                if (device?.type == target.type) finish("umgeschaltet", 400L)
            }
            listener = changed
            audio.addOnCommunicationDeviceChangedListener(context.mainExecutor, changed)
            val alreadyThere = audio.communicationDevice?.type == target.type
            val accepted = audio.setCommunicationDevice(target)
            if (!accepted) {
                close()
                finish("Umschaltung abgelehnt", 0L)
                return
            }
            if (alreadyThere) {
                finish("war schon aktiv", 400L)
                return
            }
            if (!finished) {
                val timeout = Runnable { finish("keine Rueckmeldung nach 3 s", 0L) }
                waiting = timeout
                main.postDelayed(timeout, 3_000L)
            }
        } catch (e: Exception) {
            TestLog.error(context, "Headset-Mikrofon", e)
            close()
            then()
        }
    }

    private fun stopWaiting() {
        waiting?.let { main.removeCallbacks(it) }
        waiting = null
        val old = listener ?: return
        listener = null
        try {
            audio.removeOnCommunicationDeviceChangedListener(old)
        } catch (e: Exception) {
            // war nicht angemeldet
        }
    }

    fun close() {
        stopWaiting()
        if (!active) return
        active = false
        try {
            audio.clearCommunicationDevice()
            audio.mode = AudioManager.MODE_NORMAL
        } catch (e: Exception) {
            TestLog.error(context, "Headset-Mikrofon freigeben", e)
        }
    }
}
