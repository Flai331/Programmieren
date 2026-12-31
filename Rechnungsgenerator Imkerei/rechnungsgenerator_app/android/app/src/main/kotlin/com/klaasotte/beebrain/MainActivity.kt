package com.klaasotte.beebrain

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Nimmt von Dart den Auftrag an, ein geladenes Paket zu installieren.
 *
 * Installieren darf nur Android selbst, und es fragt den Imker dabei. Die
 * App kann nichts weiter tun als das Paket vorzulegen — über einen
 * FileProvider, denn seit Android 7 wirft ein `file://`-Verweis an eine
 * fremde App eine FileUriExposedException.
 *
 * Absichtlich eigenes Kotlin statt eines Pakets wie install_plugin: Dieses
 * Projekt hat file_picker wegen AGP 9 ganz verloren und den Bau an
 * connectivity_plus 5 fast. Diese fünfzig Zeilen tragen dieses Risiko nicht.
 *
 * Die Rückgaben sind Zeichenketten, die UpdateService.install in
 * InstallOutcome übersetzt: "started", "permission", "failed".
 */
class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Vor allem anderen: Kam der Start von einem Schnellknopf, muss der
        // Tipp liegen, bevor die Dart-Seite danach fragt. Dasselbe gilt
        // für eine Datei, die der Imker außerhalb angetippt hat.
        merkeTipp(intent)
        OpenedDocument.merke(this, intent)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, KANAL)
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "install" -> {
                        val pfad = aufruf.argument<String>("path")
                        if (pfad.isNullOrEmpty()) {
                            antwort.error(
                                "kein_pfad",
                                "Ohne Pfad gibt es nichts zu installieren.",
                                null
                            )
                        } else {
                            antwort.success(installiere(pfad))
                        }
                    }
                    else -> antwort.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FileChooser.KANAL)
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "pick" -> {
                        if (offeneAuswahl != null) {
                            // Zwei offene Wähler hätten eine wartende
                            // Dart-Seite, die niemand mehr beantwortet.
                            antwort.error(
                                "schon_offen",
                                "Der Dateiwähler ist schon auf.",
                                null
                            )
                        } else if (!FileChooser.oeffne(this)) {
                            antwort.error(
                                "kein_waehler",
                                "Auf diesem Gerät bietet keine App Dateien zum " +
                                    "Auswählen an.",
                                null
                            )
                        } else {
                            offeneAuswahl = antwort
                        }
                    }
                    else -> antwort.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OpenedDocument.KANAL)
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "take" -> antwort.success(OpenedDocument.abholen())
                    else -> antwort.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SpeechInput.KANAL)
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "available" -> antwort.success(SpeechInput.available(this))

                    "listen" -> {
                        if (offenesDiktat != null) {
                            // Zwei offene Fenster hätten eine wartende
                            // Dart-Seite, die niemand mehr beantwortet.
                            antwort.error(
                                "schon_offen",
                                "Die Spracheingabe ist schon auf.",
                                null
                            )
                        } else if (!SpeechInput.open(
                                this,
                                aufruf.argument<String>("prompt")
                            )
                        ) {
                            antwort.error(
                                "keine_spracheingabe",
                                "Auf diesem Gerät nimmt keine App Sprache an.",
                                null
                            )
                        } else {
                            offenesDiktat = antwort
                        }
                    }

                    else -> antwort.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LensInfo.KANAL)
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "linsen" -> antwort.success(LensInfo.linsen(this))
                    else -> antwort.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MailSender.KANAL)
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "send" -> {
                        val pfad = aufruf.argument<String>("path")
                        if (pfad.isNullOrEmpty()) {
                            antwort.error(
                                "kein_pfad",
                                "Ohne Datei gibt es nichts zu verschicken.",
                                null
                            )
                        } else {
                            antwort.success(
                                MailSender.send(
                                    this,
                                    pfad,
                                    aufruf.argument<String>("to"),
                                    aufruf.argument<String>("subject") ?: "",
                                    aufruf.argument<String>("body") ?: ""
                                )
                            )
                        }
                    }
                    else -> antwort.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WarmerAlarms.KANAL)
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "canNotify" ->
                        antwort.success(WarmerAlarms.canNotify(this))

                    "requestPermission" -> fordereMeldeRecht(antwort)

                    "schedule" -> {
                        val eimer = aufruf.argument<String>("bucketId")
                        val faellig = aufruf.argument<Number>("dueAtMillis")
                        // Die Art ist ein freier Text. Geprüft wird nur, dass
                        // sie nicht leer ist: eine Weckzeit ohne Art hinge an
                        // derselben Kennung wie die nächste und schöbe sie
                        // beiseite. Welche Arten es gibt, weiß Dart — es sagt
                        // beim Abnehmen, was abzunehmen ist.
                        val art = aufruf.argument<String>("kind")
                            ?.takeIf { it.isNotBlank() }
                            ?: WarmerAlarms.ARTEN.first()
                        if (eimer.isNullOrEmpty() || faellig == null) {
                            antwort.error(
                                "unvollstaendig",
                                "Ohne Eimer und Fälligkeit gibt es nichts zu wecken.",
                                null
                            )
                        } else {
                            antwort.success(
                                WarmerAlarms.schedule(
                                    this,
                                    eimer,
                                    art,
                                    faellig.toLong(),
                                    aufruf.argument<String>("title") ?: "Wärmeschrank",
                                    aufruf.argument<String>("text")
                                        ?: "Ein Eimer ist fertig.",
                                    // Unter welchem Namen die Meldung in den
                                    // Android-Einstellungen steht. Einen
                                    // unbekannten Kanal wischt die
                                    // Kotlin-Seite auf den Wärmeschrank
                                    // zurück — eine Meldung ohne Kanal käme
                                    // ab Oreo gar nicht an.
                                    aufruf.argument<String>("channel")
                                        ?: WarmerAlarms.MELDEKANAL_WARMER
                                )
                            )
                        }
                    }

                    "cancel" -> {
                        val eimer = aufruf.argument<String>("bucketId")
                        // Ohne Liste die beiden Wärmeschrank-Meldungen: so
                        // ruft es die Dart-Seite beim Herausnehmen.
                        val arten = aufruf.argument<List<String>>("kinds")
                            ?.filter { it.isNotBlank() }
                            ?.takeIf { it.isNotEmpty() }
                            ?: WarmerAlarms.ARTEN
                        if (eimer.isNullOrEmpty()) {
                            antwort.error("kein_eimer", "Welcher Eimer?", null)
                        } else {
                            WarmerAlarms.cancel(this, eimer, arten)
                            antwort.success(true)
                        }
                    }

                    else -> antwort.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "beebrain/widget")
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    // Neue Zahlen für den Startbildschirm. Abgelegt und
                    // sofort gezeichnet: Das Widget läuft, wenn die App
                    // nicht läuft, und kann die Datenbank nicht lesen.
                    "update" -> {
                        HomeWidgetStore.schreib(
                            this,
                            HomeWidgetStore.SCHLUESSEL_ZUSTAND,
                            aufruf.argument<String>("state")
                        )
                        HomeWidgetStore.aktualisiereAlle(this)
                        antwort.success(true)
                    }

                    // Der Tipp, mit dem die App gestartet wurde — und beim
                    // Abholen weggenommen, damit derselbe Tipp nicht bei
                    // jedem Wechsel in den Vordergrund noch einmal eine
                    // Schnellrechnung aufmacht.
                    "takeTap" -> {
                        val roh = HomeWidgetStore.lies(
                            this, HomeWidgetStore.SCHLUESSEL_TIPP
                        )
                        HomeWidgetStore.schreib(
                            this, HomeWidgetStore.SCHLUESSEL_TIPP, null
                        )
                        antwort.success(tippAlsKarte(roh))
                    }

                    else -> antwort.notImplemented()
                }
            }
    }

    /**
     * Die App lief schon und wird von einem Schnellknopf nach vorn geholt.
     *
     * `configureFlutterEngine` läuft dann nicht mehr — ohne diese Stelle
     * bliebe der Tipp beim zweiten Antippen liegen.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        merkeTipp(intent)
        OpenedDocument.merke(this, intent)
    }

    /**
     * Der Start kam von einem Schnellknopf: Kunde und Posten merken, damit
     * Dart sie abholen kann, sobald es bereit ist.
     *
     * Gemerkt und nicht gleich durchgereicht: Beim Start aus dem kalten
     * Zustand gibt es die Dart-Seite noch nicht, an die man es reichen
     * könnte.
     */
    private fun merkeTipp(absicht: Intent?) {
        val kunde = absicht?.getStringExtra(HomeWidgetStore.EXTRA_KUNDE)
        val posten = absicht?.getStringExtra(HomeWidgetStore.EXTRA_POSTEN)
        if (kunde.isNullOrEmpty() || posten.isNullOrEmpty()) return
        val menge = absicht.getDoubleExtra(HomeWidgetStore.EXTRA_MENGE, 1.0)
        HomeWidgetStore.schreib(
            this,
            HomeWidgetStore.SCHLUESSEL_TIPP,
            org.json.JSONObject()
                .put("customerId", kunde)
                .put("itemKey", posten)
                .put("quantity", menge)
                .toString()
        )
        // Sonst stünde derselbe Tipp beim nächsten Drehen des Geräts wieder
        // in der Absicht und machte die Schnellrechnung ein zweites Mal auf.
        absicht.removeExtra(HomeWidgetStore.EXTRA_KUNDE)
        absicht.removeExtra(HomeWidgetStore.EXTRA_POSTEN)
        absicht.removeExtra(HomeWidgetStore.EXTRA_MENGE)
    }

    /** Was Dart bekommt — oder null, wenn kein Tipp wartet. */
    private fun tippAlsKarte(roh: String?): Map<String, Any>? {
        if (roh.isNullOrEmpty()) return null
        return try {
            val daten = org.json.JSONObject(roh)
            mapOf(
                "customerId" to daten.optString("customerId"),
                "itemKey" to daten.optString("itemKey"),
                "quantity" to daten.optDouble("quantity", 1.0)
            )
        } catch (fehler: Exception) {
            null
        }
    }

    /**
     * Ab Android 13 braucht das Melden eine Erlaubnis. Gefragt wird nur,
     * wenn die App gerade eine Uhr startet — dann ist der Grund sichtbar.
     *
     * Die Antwort kommt nicht hier, sondern in [onRequestPermissionsResult];
     * bis dahin wartet Dart. Eine zweite Frage, während die erste offen ist,
     * wird abgewiesen statt die erste zu verlieren.
     */
    private fun fordereMeldeRecht(antwort: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            // Vorher gab es die Berechtigung nicht; es zählt allein, ob der
            // Imker die Meldungen der App in den Einstellungen abgeschaltet
            // hat.
            antwort.success(WarmerAlarms.canNotify(this))
            return
        }
        if (WarmerAlarms.canNotify(this)) {
            antwort.success(true)
            return
        }
        if (offeneFrage != null) {
            antwort.success(false)
            return
        }
        offeneFrage = antwort
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            MELDE_RECHT
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != MELDE_RECHT) return
        val antwort = offeneFrage ?: return
        offeneFrage = null
        antwort.success(
            grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
        )
    }

    /** Die wartende Dart-Seite, solange der Imker gefragt wird. */
    private var offeneFrage: MethodChannel.Result? = null

    /** Die wartende Dart-Seite, solange der Dateiwähler offen ist. */
    private var offeneAuswahl: MethodChannel.Result? = null

    /** Die wartende Dart-Seite, solange das Diktat-Fenster offen ist. */
    private var offenesDiktat: MethodChannel.Result? = null

    /** Stand die App still, während ein fremdes Fenster offen war? */
    private var fensterStand = false

    /**
     * Der zweite Weg, einen Wächter wieder loszuwerden.
     *
     * `onActivityResult` ist der erste — aber er kommt nicht immer: Räumt
     * Android die Aufgabe ab, während der Wähler offen ist, oder geht das
     * Ergebnis unterwegs verloren, bliebe `offeneAuswahl` für immer
     * stehen. Dann meldet jeder weitere Versuch „Der Dateiwähler ist
     * schon auf", obwohl nichts offen ist, und der Bildschirm ist tot,
     * bis die App ganz neu startet.
     *
     * Darum: Sind wir wieder da und hat niemand geantwortet, ist das
     * Fenster zu und es kam nichts. Das zählt wie Abbrechen.
     */
    override fun onStop() {
        super.onStop()
        if (offeneAuswahl != null || offenesDiktat != null) fensterStand = true
    }

    override fun onStart() {
        super.onStart()
        if (!fensterStand) return
        fensterStand = false
        offeneAuswahl?.let {
            offeneAuswahl = null
            it.success(emptyList<Map<String, Any?>>())
        }
        // Beim Diktat heißt null „nichts verstanden" — dasselbe wie ein
        // Abbruch, und die Dart-Seite lässt das Feld, wie es war.
        offenesDiktat?.let {
            offenesDiktat = null
            it.success(null)
        }
    }

    /**
     * Die Antwort des Dateiwählers.
     *
     * Abbrechen ist **kein** Fehler, sondern eine leere Liste: Wer den
     * Wähler zumacht, hat nichts falsch gemacht, und eine Meldung „Fehler:
     * abgebrochen" wäre eine Beschwerde über eine Entscheidung.
     */
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == SpeechInput.ANFRAGE) {
            val diktat = offenesDiktat ?: return
            offenesDiktat = null
            // Abbrechen und „nichts verstanden" sind dasselbe: null. Die
            // Dart-Seite lässt das Feld dann, wie es war.
            diktat.success(SpeechInput.result(resultCode, data))
            return
        }

        if (requestCode != FileChooser.ANFRAGE) return
        val antwort = offeneAuswahl ?: return
        offeneAuswahl = null
        if (resultCode != Activity.RESULT_OK) {
            antwort.success(emptyList<Map<String, Any?>>())
            return
        }
        antwort.success(FileChooser.sammle(this, data))
    }

    private fun installiere(pfad: String): String {
        val paket = File(pfad)
        if (!paket.exists() || paket.length() == 0L) return "failed"

        // Ab Android 8 darf nur installieren, wer die Erlaubnis „unbekannte
        // Apps installieren" hat. Die lässt sich nicht wie eine normale
        // Berechtigung erfragen — sie wird in den Einstellungen gegeben.
        // Also dorthin schicken, statt stumm zu scheitern.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            return try {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName")
                    )
                )
                "permission"
            } catch (fehler: Exception) {
                "failed"
            }
        }

        // packageName trägt bei Testbauten das Suffix ".test" — die Kennung
        // des Providers wächst mit, weil im Manifest ${applicationId} steht.
        val uri = try {
            FileProvider.getUriForFile(this, "$packageName.updates", paket)
        } catch (fehler: IllegalArgumentException) {
            // Die Datei liegt außerhalb der freigegebenen Pfade, siehe
            // res/xml/provider_paths.xml.
            return "failed"
        }

        return try {
            startActivity(
                Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            )
            "started"
        } catch (fehler: Exception) {
            "failed"
        }
    }

    companion object {
        private const val KANAL = "beebrain/installer"
        private const val MELDE_RECHT = 7301
    }
}
