package com.klaasotte.parkplatz_merker

import java.util.Locale

/** Was mit einem gesprochenen Satz gemeint ist. */
enum class VoiceCommand { YES, NO, AGAIN, EDIT, NONE }

/**
 * Sprachbefehle des Fahrmodus. Gleiche Listen wie in lib/logic/voice_words.dart
 * (der Test test/voice_words_test.dart vergleicht beide).
 */
object VoiceWords {
    val YES = listOf("ja", "jo", "jap", "jep", "jawohl", "jaja", "yes", "yeah", "klar", "okay", "ok", "antworten", "senden", "ja bitte")
    val NO = listOf("nein", "nee", "stopp", "stop", "abbrechen", "nicht")
    val AGAIN = listOf("nochmal", "noch mal", "wiederholen")
    val EDIT = listOf("ändern", "neu", "korrigieren")

    /** Brechen auch das Diktat ab, aber nur, wenn sonst nichts gesagt wurde. */
    val CANCEL_DICTATION = listOf("stopp", "stop", "abbrechen")

    private val OTHER = Regex("[^\\p{L}\\p{N}]+")

    /** Kleingeschrieben, ohne Satzzeichen, einfache Leerzeichen. */
    fun normalize(text: String): String =
        text.lowercase(Locale.GERMANY).replace(OTHER, " ").trim()

    /**
     * Ändern, Nein und Nochmal zählen, sobald sie im Satz vorkommen. Ja nur, wenn der
     * Satz allein aus Ja-Wörtern besteht – so wird nichts versehentlich gesendet.
     */
    fun classify(text: String): VoiceCommand {
        val normalized = normalize(text)
        if (normalized.isEmpty()) return VoiceCommand.NONE
        val padded = " $normalized "
        fun has(list: List<String>) = list.any { padded.contains(" $it ") }
        if (has(EDIT)) return VoiceCommand.EDIT
        if (has(NO)) return VoiceCommand.NO
        if (has(AGAIN)) return VoiceCommand.AGAIN
        val yesWords = YES.flatMap { it.split(" ") }.toSet()
        val words = normalized.split(" ")
        if (words.all { it in yesWords } && words.any { it != "bitte" }) return VoiceCommand.YES
        return VoiceCommand.NONE
    }

    fun cancelsDictation(text: String): Boolean = normalize(text) in CANCEL_DICTATION
}
