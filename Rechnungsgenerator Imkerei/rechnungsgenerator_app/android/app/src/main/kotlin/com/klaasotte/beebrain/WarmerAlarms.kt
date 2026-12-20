package com.klaasotte.beebrain

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * Die Wärmeschrank-Uhr meldet sich, wenn die Zeit um ist.
 *
 * Absichtlich eigenes Kotlin statt flutter_local_notifications: das Paket
 * verlangt *core library desugaring*, und dieses Projekt steht auf AGP 9.1.0,
 * wo file_picker ganz verloren ging. Diese Datei trägt dieses Risiko nicht —
 * sie braucht nichts, was nicht schon da ist (androidx.core liegt wegen des
 * FileProviders bereits bei).
 *
 * Geweckt wird ungenau: `setAndAllowWhileIdle` kommt auch im Doze durch,
 * braucht aber keines der eingeschränkten Alarm-Rechte
 * (SCHEDULE_EXACT_ALARM / USE_EXACT_ALARM), die Google rechtfertigen lässt.
 * Bei einer Uhr über 48 Stunden sind ein paar Minuten Verzug ohne Belang.
 *
 * Was ein Neustart des Handys löscht, sind die Weckzeiten — nicht die Uhren.
 * Die Wahrheit steht in der Datenbank, und die App meldet die offenen Uhren
 * beim Start neu an (siehe WarmerAlarms in Dart).
 */
object WarmerAlarms {
    /** Der Kanal zu Dart. */
    const val KANAL = "beebrain/warmer"

    /**
     * Die Benachrichtigungskanäle, die Android ab Oreo verlangt — einer je
     * Sache, über die die App meldet.
     *
     * Mehrere und nicht einer: In den Android-Einstellungen steht der
     * Kanalname über der Meldung, und eine Zahlungserinnerung unter
     * „Wärmeschrank" wäre dort eine falsche Auskunft. Außerdem kann der
     * Imker so das eine abschalten und das andere behalten.
     */
    const val MELDEKANAL_WARMER = "waermeschrank"
    const val MELDEKANAL_ZAHLUNGEN = "zahlungen"
    const val MELDEKANAL_SAISON = "saison"
    const val MELDEKANAL_REPARATUR = "reparatur"

    /**
     * Name und Beschreibung je Kanal — das, was in den Android-Einstellungen
     * steht.
     *
     * Hier und nicht in Dart: Der Receiver meldet auch dann, wenn die App
     * nicht läuft, und müsste die Namen sonst aus einer Weckzeit von
     * vorgestern mitschleppen.
     */
    private val MELDEKANAELE = mapOf(
        MELDEKANAL_WARMER to Pair(
            "Wärmeschrank",
            "Meldet, wenn ein Eimer im Wärmeschrank fertig ist."
        ),
        MELDEKANAL_ZAHLUNGEN to Pair(
            "Zahlungen",
            "Meldet, wenn eine Rechnung überfällig ist."
        ),
        MELDEKANAL_SAISON to Pair(
            "Saisonarbeiten",
            "Meldet am Stichtag, den du für einen Gang gesetzt hast."
        ),
        MELDEKANAL_REPARATUR to Pair(
            "Reparaturen",
            "Meldet am Termin, den du für eine Reparatur gesetzt hast."
        )
    )

    const val EXTRA_TITEL = "titel"
    const val EXTRA_TEXT = "text"
    const val EXTRA_EIMER = "eimer"
    const val EXTRA_ART = "art"
    const val EXTRA_MELDEKANAL = "meldekanal"

    /**
     * Die beiden Wärmeschrank-Meldungen, genau wie WarmerAlarmKind in Dart:
     * „fertig" ist die Einladung, den Eimer zu holen, „zuLang" die Warnung um
     * den Honig. Sie hängen an verschiedenen Kennungen, damit die eine die
     * andere nicht überschreibt.
     *
     * **Keine abschließende Liste mehr.** Eine Art ist ein freier Text: die
     * Uhren an den Eimern (Maßnahmen, Intervalltimer) stehen in der
     * Datenbank, und welche es gerade gibt, weiß allein Dart. Diese zwei
     * bleiben als Vorgabe stehen, damit ein `cancel` ohne Angabe weiter das
     * tut, was es immer tat.
     */
    val ARTEN = listOf("fertig", "zuLang")

    /**
     * Eine Weckzeit setzen. Eine zweite derselben Art für denselben Eimer
     * ersetzt die erste, weil der PendingIntent an derselben Kennung hängt;
     * die andere Art bleibt stehen.
     */
    fun schedule(
        context: Context,
        bucketId: String,
        art: String,
        dueAtMillis: Long,
        titel: String,
        text: String,
        meldekanal: String = MELDEKANAL_WARMER
    ): Boolean {
        val wecker = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return false
        val absicht =
            pendingIntent(context, bucketId, art, titel, text, meldekanal) ?: return false

        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                wecker.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, dueAtMillis, absicht)
            } else {
                wecker.set(AlarmManager.RTC_WAKEUP, dueAtMillis, absicht)
            }
            true
        } catch (fehler: Exception) {
            false
        }
    }

    /**
     * Weckzeiten eines Eimers wieder abnehmen — die genannten Arten.
     *
     * Ohne Angabe die beiden Wärmeschrank-Meldungen. Alles andere sagt der
     * Aufruf, weil nur Dart weiß, welche Uhren laufen.
     */
    fun cancel(context: Context, bucketId: String, arten: List<String> = ARTEN) {
        val wecker = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        for (art in arten) {
            // FLAG_NO_CREATE: nur holen, was es schon gibt. Die Extras spielen
            // beim Zuordnen keine Rolle, Kennung und Absicht genügen.
            val vorhanden = PendingIntent.getBroadcast(
                context,
                kennung(bucketId, art),
                Intent(context, WarmerAlarmReceiver::class.java),
                PendingIntent.FLAG_NO_CREATE or flaggen()
            ) ?: continue
            wecker?.cancel(vorhanden)
            vorhanden.cancel()
        }
    }

    /** Darf die App überhaupt melden? */
    fun canNotify(context: Context): Boolean =
        NotificationManagerCompat.from(context).areNotificationsEnabled()

    /**
     * Die Meldung selbst – gerufen aus dem Receiver, wenn die Zeit um ist.
     */
    fun notify(
        context: Context,
        bucketId: String,
        art: String,
        titel: String,
        text: String,
        meldekanal: String = MELDEKANAL_WARMER
    ) {
        val kanal = ensureChannel(context, meldekanal)

        val oeffnen = PendingIntent.getActivity(
            context,
            kennung(bucketId, art),
            Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or flaggen()
        )

        val meldung = NotificationCompat.Builder(context, kanal)
            // Ein Systemsymbol: garantiert vorhanden, weiße Silhouette, und
            // die App muss dafür kein eigenes Bild mitbringen.
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(titel)
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setAutoCancel(true)
            .setContentIntent(oeffnen)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(kennung(bucketId, art), meldung)
        } catch (fehler: SecurityException) {
            // Ab Android 13 ohne erteilte Erlaubnis. Die Uhr läuft trotzdem,
            // sie meldet sich nur nicht.
        }
    }

    /**
     * Legt den Kanal an, wenn er fehlt, und gibt die Kennung zurück, unter
     * der gemeldet werden kann.
     *
     * Einen unbekannten Namen wischt sie auf den Wärmeschrank zurück: Eine
     * Meldung auf einem Kanal, den es nicht gibt, verschwindet ab Oreo
     * stillschweigend.
     */
    private fun ensureChannel(context: Context, meldekanal: String): String {
        val kanal =
            if (MELDEKANAELE.containsKey(meldekanal)) meldekanal
            else MELDEKANAL_WARMER
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return kanal
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return kanal
        if (manager.getNotificationChannel(kanal) != null) return kanal
        val (name, beschreibung) = MELDEKANAELE.getValue(kanal)
        manager.createNotificationChannel(
            NotificationChannel(
                kanal,
                name,
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = beschreibung
            }
        )
        return kanal
    }

    private fun pendingIntent(
        context: Context,
        bucketId: String,
        art: String,
        titel: String,
        text: String,
        meldekanal: String
    ): PendingIntent? = try {
        PendingIntent.getBroadcast(
            context,
            kennung(bucketId, art),
            Intent(context, WarmerAlarmReceiver::class.java).apply {
                putExtra(EXTRA_EIMER, bucketId)
                putExtra(EXTRA_ART, art)
                putExtra(EXTRA_TITEL, titel)
                putExtra(EXTRA_TEXT, text)
                putExtra(EXTRA_MELDEKANAL, meldekanal)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or flaggen()
        )
    } catch (fehler: Exception) {
        null
    }

    /**
     * Ab Android 12 muss ein PendingIntent sagen, ob er sich noch ändern
     * lässt. Unsere ändern sich nicht.
     */
    private fun flaggen(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_IMMUTABLE else 0

    /**
     * Eine stabile Zahl je Eimer **und Art**. Gerechnet wird sie immer hier,
     * damit Setzen und Abnehmen auf dieselbe kommen — Dart und Kotlin streuen
     * ihre Zeichenketten-Hashes unterschiedlich.
     *
     * Die Art gehört hinein: mit der Kennung des Eimers allein würde die
     * Warnung „steht zu lange" die Meldung „fertig" überschreiben, und von
     * den beiden Weckzeiten bliebe die letzte gesetzte übrig.
     */
    private fun kennung(bucketId: String, art: String): Int =
        "$bucketId#$art".hashCode()
}

/**
 * Nimmt die Weckzeit an und macht daraus eine Meldung.
 *
 * Steht im Manifest, exportiert ist er nicht: wecken darf nur Android selbst.
 */
class WarmerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val eimer = intent.getStringExtra(WarmerAlarms.EXTRA_EIMER) ?: return
        val art = intent.getStringExtra(WarmerAlarms.EXTRA_ART)
            ?: WarmerAlarms.ARTEN.first()
        val titel = intent.getStringExtra(WarmerAlarms.EXTRA_TITEL)
            ?: "Wärmeschrank"
        val text = intent.getStringExtra(WarmerAlarms.EXTRA_TEXT)
            ?: "Ein Eimer ist fertig."
        val kanal = intent.getStringExtra(WarmerAlarms.EXTRA_MELDEKANAL)
            ?: WarmerAlarms.MELDEKANAL_WARMER
        WarmerAlarms.notify(context, eimer, art, titel, text, kanal)
    }
}
