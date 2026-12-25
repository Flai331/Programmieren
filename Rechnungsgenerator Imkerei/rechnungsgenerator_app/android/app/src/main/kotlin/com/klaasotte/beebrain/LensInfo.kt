package com.klaasotte.beebrain

import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager

/**
 * Was Android über die rückwärtigen Kameras weiß: wie nah sie scharf stellen
 * und welche Brennweite sie haben.
 *
 * Flutter gibt das nicht heraus (`CameraDescription` hat weder Brennweite
 * noch Naheinstellgrenze), Android schon — über Camera2. Die Kennung, die
 * `CameraDescription.name` auf Android trägt, ist dieselbe Camera2-Kennung.
 *
 * Geliefert wird je rückwärtiger Kamera eine Karte:
 * `{"id", "naheCm", "brennweiteMm"}`. Ein Wert, den das Gerät nicht meldet,
 * ist `null` — geraten wird hier nichts.
 *
 * Ob `naheCm` gesetzt ist, entscheidet `LENS_INFO_MINIMUM_FOCUS_DISTANCE`:
 * Ein Wert über 0 wird in Zentimeter umgerechnet (100 / Dioptrien). `0`
 * heißt Fixfokus, und Fixfokus hat keine Naheinstellgrenze, die man nennen
 * könnte — also bleibt es `null`.
 */
object LensInfo {

    const val KANAL = "beebrain/lens"

    /**
     * Die Karten aller rückwärtigen Kameras. Geht gar nichts, eine leere
     * Liste — keine Ausnahme, denn die Lupe fragt, ohne dass der Imker etwas
     * davon merken soll.
     *
     * Jede Kamera hat ihr eigenes try: Antwortet eine nicht, fehlen nur
     * deren Angaben, die anderen kommen trotzdem.
     */
    fun linsen(context: Context): List<Map<String, Any?>> {
        val kameras = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager
            ?: return emptyList()
        val kennungen = try {
            kameras.cameraIdList.toList()
        } catch (fehler: Exception) {
            return emptyList()
        }
        return kennungen.mapNotNull { kennung ->
            try {
                karte(kameras, kennung)
            } catch (fehler: Exception) {
                null
            }
        }
    }

    /** Die Karte einer Kamera — oder `null`, wenn sie keine rückwärtige ist. */
    private fun karte(kameras: CameraManager, kennung: String): Map<String, Any?>? {
        val merkmale = kameras.getCameraCharacteristics(kennung)
        if (merkmale.get(CameraCharacteristics.LENS_FACING) !=
            CameraCharacteristics.LENS_FACING_BACK
        ) {
            return null
        }

        val dioptrien = merkmale.get(CameraCharacteristics.LENS_INFO_MINIMUM_FOCUS_DISTANCE)
        // 0 ist Fixfokus: keine Zahl, die man nennen dürfte.
        val naheCm = dioptrien?.takeIf { it > 0f }?.let { 100.0 / it.toDouble() }

        // Die kleinste verfügbare Brennweite. Mehr als eine gibt es nur bei
        // Geräten, die zwischen Brennweiten umschalten; die Zahl steht hier
        // nur als Angabe, nicht als Beschriftung.
        val brennweiteMm = merkmale
            .get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
            ?.minOrNull()
            ?.toDouble()

        return mapOf(
            "id" to kennung,
            "naheCm" to naheCm,
            "brennweiteMm" to brennweiteMm
        )
    }
}
