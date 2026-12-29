package com.klaasotte.parkplatz_merker

import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import androidx.core.app.NotificationCompat
import androidx.core.app.RemoteInput

/**
 * Antworten-Funktion einer Benachrichtigung. Nur im Speicher halten, nie speichern.
 * [intent] == null ist die Schein-Antwort der Testnachricht.
 */
class DriveReply private constructor(
    private val intent: PendingIntent?,
    private val inputs: Array<RemoteInput>,
) {
    val isTest: Boolean
        get() = intent == null

    /** Schickt [text] über die App der Nachricht. false = nicht möglich. */
    fun send(ctx: Context, text: String): Boolean {
        val target = intent ?: return true
        return try {
            val fill = Intent()
            val results = Bundle()
            for (input in inputs) {
                if (input.allowFreeFormInput) results.putCharSequence(input.resultKey, text)
            }
            RemoteInput.addResultsToIntent(inputs, fill, results)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                RemoteInput.setResultsSource(fill, RemoteInput.SOURCE_FREE_FORM_INPUT)
            }
            target.send(ctx.applicationContext, 0, fill)
            true
        } catch (e: Exception) {
            false
        }
    }

    companion object {
        fun test(): DriveReply = DriveReply(null, emptyArray())

        /** Antworten-Aktion mit freiem Text, bevorzugt die als "Antworten" gekennzeichnete. */
        fun from(n: Notification): DriveReply? = try {
            val actions = ArrayList<NotificationCompat.Action>()
            for (i in 0 until NotificationCompat.getActionCount(n)) {
                NotificationCompat.getAction(n, i)?.let { actions.add(it) }
            }
            actions.addAll(NotificationCompat.WearableExtender(n).actions)
            val usable = actions.filter { action ->
                action.actionIntent != null && action.remoteInputs?.any { it.allowFreeFormInput } == true
            }
            val chosen = usable.firstOrNull {
                it.semanticAction == NotificationCompat.Action.SEMANTIC_ACTION_REPLY
            } ?: usable.firstOrNull()
            val target = chosen?.actionIntent
            val inputs = chosen?.remoteInputs
            if (target != null && inputs != null) DriveReply(target, inputs) else null
        } catch (e: Exception) {
            null
        }
    }
}
