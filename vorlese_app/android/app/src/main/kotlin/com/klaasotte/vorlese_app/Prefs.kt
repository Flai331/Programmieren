package com.klaasotte.vorlese_app

import android.content.Context
import android.content.SharedPreferences

/** Die wenigen Schalter des Prototyps. */
object Prefs {
    const val PERMANENT = "permanent"
    const val PAUSE_MUSIC = "pauseMusic"
    const val BUD_MIC = "budMic"
    const val ARMED = "armed"

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.applicationContext.getSharedPreferences("vorleser", Context.MODE_PRIVATE)

    fun get(ctx: Context, key: String): Boolean =
        prefs(ctx).getBoolean(key, key == PERMANENT || key == PAUSE_MUSIC)

    fun set(ctx: Context, key: String, value: Boolean) {
        prefs(ctx).edit().putBoolean(key, value).apply()
    }
}
