package com.klaasotte.vorlese_app

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.KeyEvent

/**
 * Holt die Kopfhoerertasten zur App: aktive MediaSession im Zustand "spielt" und dazu
 * eine stille Tonausgabe (Android gibt die Tasten an die App, die zuletzt Ton gespielt hat).
 */
class Keys(private val context: Context, private val onTap: () -> Unit) {

    private var session: MediaSession? = null
    private var track: AudioTrack? = null
    private var lastTap = 0L

    fun start() {
        startSilence()
        try {
            val created = MediaSession(context, "Vorleser")
            session = created
            created.setCallback(
                object : MediaSession.Callback() {
                    override fun onMediaButtonEvent(mediaButtonIntent: Intent): Boolean {
                        @Suppress("DEPRECATION")
                        val event = mediaButtonIntent.getParcelableExtra<KeyEvent>(Intent.EXTRA_KEY_EVENT)
                            ?: return false
                        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) key(event.keyCode)
                        // Alles verbraucht: so folgt kein zusaetzliches onPlay/onPause.
                        return true
                    }

                    // Nur fuer Befehle, die nicht als Taste kommen.
                    override fun onPlay() = key(KeyEvent.KEYCODE_MEDIA_PLAY)

                    override fun onPause() = key(KeyEvent.KEYCODE_MEDIA_PAUSE)

                    override fun onSkipToNext() = key(KeyEvent.KEYCODE_MEDIA_NEXT)

                    override fun onSkipToPrevious() = key(KeyEvent.KEYCODE_MEDIA_PREVIOUS)
                },
                Handler(Looper.getMainLooper()),
            )
            val actions = PlaybackState.ACTION_PLAY or
                PlaybackState.ACTION_PAUSE or
                PlaybackState.ACTION_PLAY_PAUSE or
                PlaybackState.ACTION_SKIP_TO_NEXT or
                PlaybackState.ACTION_SKIP_TO_PREVIOUS
            created.setPlaybackState(
                PlaybackState.Builder()
                    .setActions(actions)
                    .setState(PlaybackState.STATE_PLAYING, 0L, 1f)
                    .build(),
            )
            created.isActive = true
        } catch (e: Exception) {
            TestLog.error(context, "MediaSession", e)
        }
    }

    private fun key(code: Int) {
        TestLog.add(context, "Taste empfangen: $code (${KeyEvent.keyCodeToString(code)})")
        val tap = code == KeyEvent.KEYCODE_MEDIA_PLAY ||
            code == KeyEvent.KEYCODE_MEDIA_PAUSE ||
            code == KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE ||
            code == KeyEvent.KEYCODE_HEADSETHOOK
        if (!tap) return
        val now = SystemClock.elapsedRealtime()
        if (now - lastTap < 800L) return
        lastTap = now
        onTap()
    }

    private fun startSilence() {
        try {
            val rate = 48_000
            val samples = ShortArray(rate)
            val created = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build(),
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(rate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setTransferMode(AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(samples.size * 2)
                .build()
            track = created
            created.write(samples, 0, samples.size)
            created.setLoopPoints(0, samples.size, -1)
            created.play()
            TestLog.add(context, "Stille Tonausgabe laeuft=${created.playState == AudioTrack.PLAYSTATE_PLAYING}")
        } catch (e: Exception) {
            TestLog.error(context, "Stille Tonausgabe", e)
        }
    }

    fun release() {
        try {
            session?.isActive = false
            session?.release()
        } catch (e: Exception) {
            // schon freigegeben
        }
        session = null
        try {
            track?.stop()
        } catch (e: Exception) {
            // lief nicht
        }
        try {
            track?.release()
        } catch (e: Exception) {
            // schon freigegeben
        }
        track = null
    }
}
