package com.klaasotte.beebrain

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File

/**
 * Der Dateiwähler von Android, als eigenes Kotlin.
 *
 * Nicht aus Vorliebe: Dieses Projekt hat `file_picker` wegen AGP 9 ganz
 * verloren — derselbe Grund, der schon den Installer hier unten stehen
 * lässt. Diese Zeilen tragen das Risiko nicht, dass ein Paket beim
 * nächsten Gradle-Sprung den Bau anhält.
 *
 * `ACTION_OPEN_DOCUMENT` braucht **keine** Berechtigung im Manifest: Der
 * Imker wählt die Datei selbst aus, und das Aussuchen ist die Zustimmung.
 * Gelesen wird sie sofort und in den Zwischenordner kopiert; eine
 * dauerhafte URI-Erlaubnis wird darum nicht genommen. Wo die Kopie
 * danach liegt, entscheidet Dart.
 */
object FileChooser {
    const val KANAL = "beebrain/files"
    const val ANFRAGE = 7302

    /** Macht den Wähler auf. `false`, wenn es auf dem Gerät keinen gibt. */
    fun oeffne(activity: Activity): Boolean {
        val absicht = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            // Mehrere Vorlagen auf einmal — sonst wird das Hinterlegen zur
            // Fleißarbeit.
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        }
        return try {
            activity.startActivityForResult(absicht, ANFRAGE)
            true
        } catch (fehler: Exception) {
            false
        }
    }

    /**
     * Die gewählten Dateien, in den Zwischenordner kopiert.
     *
     * Eine Datei, die sich nicht lesen lässt, wird übergangen und nicht
     * gemeldet: Wer fünf Vorlagen aussucht und bei der dritten einen
     * Fehler bekommt, hat hinterher keine. Was ankam, steht in der Liste,
     * und der Bildschirm sieht an ihrer Länge, dass etwas fehlt.
     */
    fun sammle(activity: Activity, daten: Intent?): List<Map<String, Any?>> {
        val uris = ArrayList<Uri>()
        val mehrere = daten?.clipData
        if (mehrere != null) {
            for (i in 0 until mehrere.itemCount) uris.add(mehrere.getItemAt(i).uri)
        } else {
            daten?.data?.let { uris.add(it) }
        }

        val gewaehlt = ArrayList<Map<String, Any?>>()
        for (uri in uris) gewaehlt.add(kopiere(activity, uri) ?: continue)
        return gewaehlt
    }

    /**
     * Eine einzelne Datei in den Zwischenordner holen.
     *
     * Hier und nicht zweimal: „Öffnen mit" bringt eine Datei auf
     * demselben Weg herein wie der Wähler, und was dort ankommt, muss
     * genauso aussehen — sonst behandelt Dart die beiden verschieden.
     *
     * `null` heißt: Die Datei war nicht lesbar.
     */
    fun kopiere(activity: Activity, uri: Uri): Map<String, Any?>? {
        val ordner = File(activity.cacheDir, "auswahl")
        ordner.mkdirs()
        val name = anzeigeName(activity.contentResolver, uri)
        val ziel = File(ordner, "${System.nanoTime()}_${sicher(name)}")
        try {
            val quelle = activity.contentResolver.openInputStream(uri)
                ?: return null
            quelle.use { herein ->
                ziel.outputStream().use { herein.copyTo(it) }
            }
        } catch (fehler: Exception) {
            ziel.delete()
            return null
        }
        return mapOf(
            "path" to ziel.absolutePath,
            "name" to name,
            "mime" to activity.contentResolver.getType(uri),
            // Die Größe der Kopie, nicht die gemeldete: Was auf der
            // Platte liegt, ist die Zahl, die stimmt.
            "size" to ziel.length()
        )
    }

    /**
     * Der Name, den die andere App anzeigt — oder der letzte Teil des
     * Pfads, oder „Datei".
     */
    private fun anzeigeName(resolver: ContentResolver, uri: Uri): String {
        try {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { zeiger ->
                    val spalte = zeiger.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (spalte >= 0 && zeiger.moveToFirst()) {
                        val name = zeiger.getString(spalte)
                        if (!name.isNullOrBlank()) return name
                    }
                }
        } catch (fehler: Exception) {
            // Ein Anbieter, der diese Spalte nicht führt, ist kein Fehler.
        }
        val letzter = uri.lastPathSegment?.substringAfterLast('/')
        return if (letzter.isNullOrBlank()) "Datei" else letzter
    }

    /**
     * Ein Name aus einer fremden App darf keinen Pfad mitbringen: Er
     * steht hier im Dateinamen der Kopie, und „../../" wäre ein Weg aus
     * dem Zwischenordner heraus.
     */
    private fun sicher(name: String): String {
        val sauber = name.replace(Regex("[^A-Za-z0-9._-]"), "_")
        return if (sauber.length > 80) sauber.takeLast(80) else sauber
    }
}
