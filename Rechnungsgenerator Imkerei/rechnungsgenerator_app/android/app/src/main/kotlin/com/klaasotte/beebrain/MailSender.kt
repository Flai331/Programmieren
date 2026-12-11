package com.klaasotte.beebrain

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import java.io.File

/**
 * Öffnet eine Mail mit der Kundenadresse im Empfängerfeld und dem Beleg als
 * Anhang.
 *
 * Warum eigenes Kotlin und nicht share_plus: Dessen `ShareParams` hat kein
 * Empfängerfeld. Das Teilen-Blatt kann eine Datei mitgeben, aber nicht sagen,
 * an wen — die Adresse müsste der Imker bei jeder Rechnung von Hand eintippen,
 * obwohl sie beim Kunden steht.
 *
 * Der Umweg über `selector` mit `mailto:` schränkt die Auswahl auf Mail-Apps
 * ein. Ohne ihn stünden WhatsApp und Bluetooth in der Liste, und der
 * Empfänger wäre wieder weg: Nur Mail-Apps lesen `EXTRA_EMAIL`.
 *
 * Die Rückgaben sind Zeichenketten, die MailService in MailOutcome
 * übersetzt: "started", "no_app", "failed".
 */
object MailSender {

    const val KANAL = "beebrain/mail"

    fun send(
        context: Context,
        pfad: String,
        an: String?,
        betreff: String,
        text: String
    ): String {
        val datei = File(pfad)
        if (!datei.exists() || datei.length() == 0L) return "failed"

        // packageName trägt bei Testbauten das Suffix ".test" — die Kennung
        // des Providers wächst mit, weil im Manifest ${applicationId} steht.
        val uri: Uri = try {
            FileProvider.getUriForFile(
                context,
                "${context.packageName}.updates",
                datei
            )
        } catch (fehler: IllegalArgumentException) {
            // Die Datei liegt außerhalb der freigegebenen Pfade, siehe
            // res/xml/provider_paths.xml.
            return "failed"
        }

        val mail = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            if (!an.isNullOrBlank()) {
                putExtra(Intent.EXTRA_EMAIL, arrayOf(an))
            }
            putExtra(Intent.EXTRA_SUBJECT, betreff)
            putExtra(Intent.EXTRA_TEXT, text)
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            selector = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
        }

        return try {
            context.startActivity(mail)
            "started"
        } catch (fehler: ActivityNotFoundException) {
            // Keine Mail-App auf dem Gerät. Kein Fehler: Die Dart-Seite
            // nimmt dann das Teilen-Blatt.
            "no_app"
        } catch (fehler: Exception) {
            "failed"
        }
    }
}
