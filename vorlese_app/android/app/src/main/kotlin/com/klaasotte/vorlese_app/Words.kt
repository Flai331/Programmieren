package com.klaasotte.vorlese_app

import java.util.Locale

/** Sprachbefehle. Ins Protokoll kommt nur die Art, nie das Gesagte. */
object Words {
    private val yes = setOf("ja", "jawohl", "jo", "klar", "senden", "okay", "ok")
    private val no = setOf("nein", "nee", "nicht", "stopp", "stop", "abbrechen")

    private fun split(text: String): List<String> =
        text.lowercase(Locale.GERMANY).split(Regex("[^\\p{L}]+")).filter { it.isNotEmpty() }

    fun count(text: String): Int = split(text).size

    /** "antworten", "nochmal", "weiter" oder "anderes". */
    fun command(text: String): String {
        val words = split(text)
        val joined = words.joinToString(" ")
        return when {
            words.any { it.startsWith("antwort") } -> "antworten"
            "nochmal" in words || "noch mal" in joined || words.any { it.startsWith("wiederhol") } -> "nochmal"
            words.any { it == "weiter" || it.startsWith("überspring") } -> "weiter"
            else -> "anderes"
        }
    }

    /** "ja", "nein" oder "anderes" (auch wenn beides vorkommt). */
    fun confirm(text: String): String {
        val words = split(text)
        val isNo = words.any { it in no }
        return when {
            "ja" in words && isNo -> "anderes"
            isNo -> "nein"
            words.any { it in yes } -> "ja"
            else -> "anderes"
        }
    }
}
