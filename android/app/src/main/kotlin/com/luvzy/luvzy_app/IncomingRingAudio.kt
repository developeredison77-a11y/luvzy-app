package com.luvzy.luvzy_app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log

/** What the ringer mode allows while a call rings. */
data class RingPlan(val sound: Boolean, val vibrate: Boolean) {
    companion object {
        /** Normal: sound and vibration. Vibrate: vibration only. Silent: nothing. */
        fun forRingerMode(ringerMode: Int): RingPlan = when (ringerMode) {
            AudioManager.RINGER_MODE_NORMAL -> RingPlan(sound = true, vibrate = true)
            AudioManager.RINGER_MODE_VIBRATE -> RingPlan(sound = false, vibrate = true)
            else -> RingPlan(sound = false, vibrate = false)
        }
    }
}

/** The device side of a ring: start and stop must both be safe to repeat. */
interface RingPlayer {
    fun start()
    fun stop()
}

/**
 * Which call is ringing audibly. One call id rings once however many sources
 * (push, realtime, the in-app screen) ask for it, and every terminal source stops it.
 */
class RingSession(private val player: RingPlayer) {
    private var activeId: String? = null

    /** Starts the ring for [callId]; false when it already rings or its deadline has passed. */
    @Synchronized
    fun start(callId: String, deadlineMs: Long, now: Long): Boolean {
        if (deadlineMs <= now) return false
        if (activeId == callId) return false
        if (activeId != null) player.stop()
        activeId = callId
        player.start()
        return true
    }

    /** Stops the ring when it is for [callId]; true when something was stopped. */
    @Synchronized
    fun stop(callId: String): Boolean {
        if (activeId != callId) return false
        activeId = null
        player.stop()
        return true
    }

    @Synchronized
    fun isActive(callId: String): Boolean = activeId == callId
}

/**
 * The one audible incoming-call ring while the app is on screen: the default
 * ringtone looped with ringtone attributes, vibration and transient audio focus.
 * The incoming-call notification rings by itself when the app is not on screen
 * (and while it is posted this stays silent); this takes over when that
 * notification is not posted. It is stopped by [IncomingCallRinger.cancel], by
 * the notification taking over, or at the deadline.
 */
object IncomingRingAudio {
    private const val TAG = "LuvzyRing"
    private val VIBRATION = longArrayOf(0, 800, 600, 800, 600)

    private val main = Handler(Looper.getMainLooper())
    private val player = AndroidRingPlayer()
    private val session = RingSession(player)
    private val timeouts = HashMap<String, Runnable>()

    /** Starts the ring once for [callId] unless it is handled, over or already alerting. */
    fun start(
        context: Context,
        callId: String,
        deadlineMs: Long,
        now: Long = System.currentTimeMillis(),
        checkNotification: Boolean = true,
    ) {
        val app = context.applicationContext
        if (HandledCallStore.isHandled(app, callId, now)) {
            if (BuildConfig.DEBUG) Log.d(TAG, "start skipped call=$callId reason=handled")
            return
        }
        // The posted notification already rings (insistent): a second sound would double it.
        if (checkNotification && IncomingCallRinger.isRinging(app, callId)) {
            if (BuildConfig.DEBUG) Log.d(TAG, "start skipped call=$callId reason=notification-rings")
            return
        }
        player.attach(app)
        if (!session.start(callId, deadlineMs, now)) {
            if (BuildConfig.DEBUG) Log.d(TAG, "start skipped call=$callId reason=already-ringing-or-expired")
            return
        }
        if (BuildConfig.DEBUG) Log.d(TAG, "start call=$callId remainingMs=${deadlineMs - now}")
        val timeout = Runnable { stop(callId, "deadline") }
        synchronized(timeouts) { timeouts.put(callId, timeout)?.let { main.removeCallbacks(it) } }
        main.postDelayed(timeout, deadlineMs - now)
    }

    fun stop(callId: String, reason: String) {
        synchronized(timeouts) { timeouts.remove(callId)?.let { main.removeCallbacks(it) } }
        if (session.stop(callId) && BuildConfig.DEBUG) Log.d(TAG, "stop call=$callId reason=$reason")
    }

    /** True while the in-app ring for [callId] is the active one. */
    fun isActive(callId: String): Boolean = session.isActive(callId)

    private class AndroidRingPlayer : RingPlayer {
        private var context: Context? = null
        private var ringtone: Ringtone? = null
        private var focusRequest: AudioFocusRequest? = null
        private var focusHeld = false
        private var looper: Runnable? = null
        private var vibrating = false

        /**
         * Another app took the audio (a cellular or VoIP call, an alarm): the sound stops so it does
         * not talk over it. The vibration and the incoming screen stay until the call ends.
         */
        private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
            if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
                if (BuildConfig.DEBUG) Log.d(TAG, "audio focus lost ($change): sound stopped")
                silenceSound()
            }
        }

        fun attach(app: Context) {
            context = app
        }

        private fun attributes() = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        private fun vibrator(app: Context): Vibrator =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (app.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                app.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }

        @Synchronized
        override fun start() {
            val app = context ?: return
            try {
                val audio = app.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                val plan = RingPlan.forRingerMode(audio.ringerMode)
                if (BuildConfig.DEBUG) Log.d(TAG, "player start ringerMode=${audio.ringerMode} sound=${plan.sound} vibrate=${plan.vibrate}")
                if (plan.sound) playSound(app, audio)
                if (plan.vibrate) vibrate(app)
            } catch (error: Throwable) {
                Log.w(TAG, "ring start failed: ${error.javaClass.simpleName}")
            }
        }

        @Suppress("DEPRECATION")
        private fun requestFocus(audio: AudioManager): Int {
            val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attributes())
                    .setOnAudioFocusChangeListener(focusListener)
                    .build()
                focusRequest = request
                audio.requestAudioFocus(request)
            } else {
                audio.requestAudioFocus(focusListener, AudioManager.STREAM_RING, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            }
            focusHeld = true
            return result
        }

        @Suppress("DEPRECATION")
        private fun abandonFocus(audio: AudioManager) {
            if (!focusHeld) return
            focusHeld = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { audio.abandonAudioFocusRequest(it) }
                focusRequest = null
            } else {
                audio.abandonAudioFocus(focusListener)
            }
        }

        private fun playSound(app: Context, audio: AudioManager) {
            try {
                val focusResult = requestFocus(audio)
                if (BuildConfig.DEBUG) Log.d(TAG, "audio focus result=$focusResult")
                val tone = RingtoneManager.getRingtone(app, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE))
                if (tone == null) {
                    Log.w(TAG, "no default ringtone")
                    return
                }
                tone.audioAttributes = attributes()
                ringtone = tone
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    tone.isLooping = true
                } else {
                    // No looping API below 28: restart it whenever it ends.
                    val restart = object : Runnable {
                        override fun run() {
                            val current = ringtone ?: return
                            if (!current.isPlaying) current.play()
                            main.postDelayed(this, 500)
                        }
                    }
                    looper = restart
                    main.postDelayed(restart, 500)
                }
                tone.play()
                if (BuildConfig.DEBUG) Log.d(TAG, "ringtone playing=${tone.isPlaying}")
            } catch (error: Throwable) {
                Log.w(TAG, "ringtone failed: ${error.javaClass.simpleName}")
            }
        }

        @Suppress("DEPRECATION")
        private fun vibrate(app: Context) {
            try {
                val vibrator = vibrator(app)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createWaveform(VIBRATION, 0), attributes())
                } else {
                    vibrator.vibrate(VIBRATION, 0)
                }
                vibrating = true
            } catch (error: Throwable) {
                Log.w(TAG, "vibration failed: ${error.javaClass.simpleName}")
            }
        }

        /** Stops the sound and gives the audio focus back; vibration is left alone. */
        @Synchronized
        private fun silenceSound() {
            looper?.let { main.removeCallbacks(it) }
            looper = null
            try {
                ringtone?.stop()
            } catch (error: Throwable) {
                Log.w(TAG, "ringtone stop failed: ${error.javaClass.simpleName}")
            }
            ringtone = null
            val app = context ?: return
            try {
                abandonFocus(app.getSystemService(Context.AUDIO_SERVICE) as AudioManager)
            } catch (error: Throwable) {
                Log.w(TAG, "focus release failed: ${error.javaClass.simpleName}")
            }
        }

        @Synchronized
        override fun stop() {
            silenceSound()
            val app = context ?: return
            try {
                if (vibrating) vibrator(app).cancel()
            } catch (error: Throwable) {
                Log.w(TAG, "vibration stop failed: ${error.javaClass.simpleName}")
            }
            vibrating = false
        }
    }
}
