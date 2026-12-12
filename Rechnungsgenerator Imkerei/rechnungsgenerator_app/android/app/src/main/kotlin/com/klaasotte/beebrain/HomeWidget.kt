package com.klaasotte.beebrain

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * Das Widget auf dem Startbildschirm: was offen ist, und vier Schnellknöpfe.
 *
 * Android malt es, wenn die App **nicht** läuft. Es kann die Datenbank darum
 * nicht lesen. Stattdessen legt die App die fertigen Zeilen in den
 * SharedPreferences ab — siehe `HomeWidgetService` in Dart —, und hier wird
 * nur noch abgeschrieben. Auch die Beträge kommen fertig gesetzt herüber:
 * Zweimal deutsch zu rechnen hieße, dieselbe Regel zweimal zu haben.
 *
 * Absichtlich eigenes Kotlin statt eines Pakets wie home_widget: Dieses
 * Projekt hat file_picker an AGP 9 verloren und den Bau an connectivity_plus
 * fast. Diese Datei trägt dieses Risiko nicht.
 *
 * **Ein Tipp verschickt nichts.** Er merkt sich das Paar aus Kunde und
 * Posten und öffnet die App; angelegt wird die Rechnung erst dort.
 */
object HomeWidgetStore {
    const val PREFS = "beebrain_widget"
    const val SCHLUESSEL_ZUSTAND = "state"
    const val SCHLUESSEL_TIPP = "tap"

    /** Extras, mit denen ein Knopf die App startet. */
    const val EXTRA_KUNDE = "beebrain.widget.customerId"
    const val EXTRA_POSTEN = "beebrain.widget.itemKey"
    const val EXTRA_MENGE = "beebrain.widget.quantity"

    fun lies(context: Context, schluessel: String): String? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(schluessel, null)

    fun schreib(context: Context, schluessel: String, wert: String?) {
        val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
        if (wert == null) p.remove(schluessel) else p.putString(schluessel, wert)
        p.apply()
    }

    /**
     * Zeichnet jedes aufgelegte Widget neu.
     *
     * Wird von Dart nach jeder Änderung an den Belegen gerufen und von
     * Android selbst, wenn ein Widget neu aufgelegt wird.
     */
    fun aktualisiereAlle(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(
            android.content.ComponentName(context, HomeWidgetProvider::class.java)
        )
        for (id in ids) HomeWidgetProvider.zeichne(context, manager, id)
    }
}

class HomeWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray
    ) {
        for (id in ids) zeichne(context, manager, id)
    }

    companion object {

        fun zeichne(context: Context, manager: AppWidgetManager, id: Int) {
            val bild = RemoteViews(context.packageName, R.layout.home_widget)
            val roh = HomeWidgetStore.lies(context, HomeWidgetStore.SCHLUESSEL_ZUSTAND)

            // Die ganze Fläche öffnet die App. Auch ohne Zahlen: Dann ist
            // genau das der nächste Schritt.
            bild.setOnClickPendingIntent(R.id.widget_root, appOeffnen(context))

            if (roh.isNullOrEmpty()) {
                bild.setTextViewText(R.id.widget_zahl, "—")
                bild.setTextViewText(R.id.widget_summe, "")
                bild.setTextViewText(
                    R.id.widget_entwuerfe,
                    "BeeBrain einmal öffnen, dann stehen die Zahlen hier."
                )
                for (i in 0 until 3) bild.setViewVisibility(nameId(i), View.GONE)
                for (i in 0 until 4) bild.setViewVisibility(knopfId(i), View.GONE)
                manager.updateAppWidget(id, bild)
                return
            }

            val daten = try {
                JSONObject(roh)
            } catch (fehler: Exception) {
                JSONObject()
            }

            val offen = daten.optInt("openCount", 0)
            val entwuerfe = daten.optInt("draftCount", 0)
            bild.setTextViewText(
                R.id.widget_zahl,
                if (offen == 1) "1 offene Rechnung" else "$offen offene Rechnungen"
            )
            bild.setTextViewText(R.id.widget_summe, daten.optString("openTotalLabel", ""))
            bild.setTextViewText(
                R.id.widget_entwuerfe,
                when {
                    offen == 0 -> "Alles bezahlt."
                    entwuerfe == 0 -> "Alle gestellt."
                    entwuerfe == 1 -> "davon 1 Entwurf"
                    else -> "davon $entwuerfe Entwürfe"
                }
            )

            val namen = daten.optJSONArray("openNames")
            for (i in 0 until 3) {
                val name = if (namen != null && i < namen.length()) {
                    namen.optString(i, "")
                } else {
                    ""
                }
                if (name.isEmpty()) {
                    bild.setViewVisibility(nameId(i), View.GONE)
                } else {
                    bild.setViewVisibility(nameId(i), View.VISIBLE)
                    bild.setTextViewText(nameId(i), name)
                }
            }

            val knoepfe = daten.optJSONArray("buttons")
            for (i in 0 until 4) {
                val knopf = if (knoepfe != null && i < knoepfe.length()) {
                    knoepfe.optJSONObject(i)
                } else {
                    null
                }
                if (knopf == null) {
                    bild.setViewVisibility(knopfId(i), View.GONE)
                    continue
                }
                bild.setViewVisibility(knopfId(i), View.VISIBLE)
                bild.setTextViewText(
                    knopfId(i),
                    knopf.optString("customerName") + "\n" + knopf.optString("label")
                )
                bild.setOnClickPendingIntent(
                    knopfId(i),
                    schnellrechnung(
                        context,
                        i,
                        knopf.optString("customerId"),
                        knopf.optString("itemKey"),
                        knopf.optDouble("quantity", 1.0)
                    )
                )
            }

            manager.updateAppWidget(id, bild)
        }

        private fun nameId(i: Int) = when (i) {
            0 -> R.id.widget_name1
            1 -> R.id.widget_name2
            else -> R.id.widget_name3
        }

        private fun knopfId(i: Int) = when (i) {
            0 -> R.id.widget_knopf1
            1 -> R.id.widget_knopf2
            2 -> R.id.widget_knopf3
            else -> R.id.widget_knopf4
        }

        private fun appOeffnen(context: Context): PendingIntent {
            val absicht = Intent(context, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            return PendingIntent.getActivity(
                context, 0, absicht,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        /**
         * Der Knopf. Jeder bekommt seine eigene Kennung, sonst überschreibt
         * Android den vorigen PendingIntent und alle vier öffneten denselben
         * Kunden.
         */
        private fun schnellrechnung(
            context: Context,
            platz: Int,
            kunde: String,
            posten: String,
            menge: Double
        ): PendingIntent {
            val absicht = Intent(context, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra(HomeWidgetStore.EXTRA_KUNDE, kunde)
                .putExtra(HomeWidgetStore.EXTRA_POSTEN, posten)
                .putExtra(HomeWidgetStore.EXTRA_MENGE, menge)
                // Ohne eigene Daten-Uri hält Android zwei Absichten mit
                // gleichen Extras-Schlüsseln für dieselbe.
                .setData(android.net.Uri.parse("beebrain://widget/$platz"))
            return PendingIntent.getActivity(
                context, 100 + platz, absicht,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}
