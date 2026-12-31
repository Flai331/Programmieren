package com.klaasotte.beebrain

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build

/**
 * Eine Datei, die der Imker außerhalb von BeeBrain angetippt hat.
 *
 * „Öffnen mit" in der Dateien-App, ein Anhang in der Mail, eine
 * Weitergabe aus einem Chat: Android startet BeeBrain und legt die Datei
 * in die Absicht. Was damit geschieht, entscheidet Dart — hier wird sie
 * nur in den Zwischenordner geholt und gemerkt, bis Dart sie abholt.
 *
 * Gemerkt und nicht gleich durchgereicht, aus demselben Grund wie beim
 * Schnellknopf: Beim Start aus dem kalten Zustand gibt es die Dart-Seite
 * noch nicht, an die man sie reichen könnte.
 */
object OpenedDocument {
    const val KANAL = "beebrain/opened"

    private var wartend: Map<String, Any?>? = null

    /**
     * Die Datei aus der Absicht holen, wenn eine darin liegt.
     *
     * Danach wird sie aus der Absicht genommen: Sonst stünde dieselbe
     * Datei beim nächsten Drehen des Geräts wieder darin und ginge ein
     * zweites Mal auf.
     */
    fun merke(activity: Activity, absicht: Intent?) {
        val uri = ausAbsicht(absicht) ?: return
        val datei = FileChooser.kopiere(activity, uri)
        // Nicht lesbar: Dann gibt es nichts zu merken, und der Imker
        // steht vor der App wie nach einem gewöhnlichen Start.
        if (datei != null) wartend = datei
        absicht?.data = null
        absicht?.removeExtra(Intent.EXTRA_STREAM)
    }

    /** Was wartet — und zwar nur einmal. */
    fun abholen(): Map<String, Any?>? {
        val datei = wartend
        wartend = null
        return datei
    }

    private fun ausAbsicht(absicht: Intent?): Uri? = when (absicht?.action) {
        Intent.ACTION_VIEW -> absicht.data
        Intent.ACTION_SEND -> stream(absicht)
        else -> null
    }

    @Suppress("DEPRECATION")
    private fun stream(absicht: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            absicht.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            absicht.getParcelableExtra(Intent.EXTRA_STREAM)
        }
}
