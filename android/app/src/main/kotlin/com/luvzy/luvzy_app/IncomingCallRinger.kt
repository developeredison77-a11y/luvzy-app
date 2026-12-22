package com.luvzy.luvzy_app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person

/**
 * Posts and cancels the native incoming-call notification: a CallStyle
 * notification with a full-screen intent and an insistent ringtone, ended by
 * its own timeout at the ring deadline.
 */
object IncomingCallRinger {
    const val CHANNEL_ID = "luvzy_incoming_call"
    const val ACTION_ANSWER_CALL = "com.luvzy.luvzy_app.action.ANSWER_CALL"
    const val ACTION_SHOW_INCOMING = "com.luvzy.luvzy_app.action.SHOW_INCOMING"
    const val ACTION_DECLINE_CALL = "com.luvzy.luvzy_app.action.DECLINE_CALL"
    const val ACTION_RING_TIMEOUT = "com.luvzy.luvzy_app.action.RING_TIMEOUT"
    const val EXTRA_CALL_ID = "call_id"
    const val EXTRA_DECLINE_URL = "decline_url"
    const val EXTRA_NONCE = "nonce"
    private const val NONCE_GRACE_MS = 60_000L

    private const val TAG = "IncomingCallRinger"
    private const val NOTIFICATION_TAG = "luvzy_incoming_call"
    private const val MIN_REMAINING_MS = 1_000L
    private val VIBRATION = longArrayOf(0, 800, 600, 800, 600)

    fun notificationId(callId: String): Int = callId.hashCode()

    /** Creates the ringing channel (idempotent) and returns it, or null below API 26. */
    fun ensureChannel(context: Context): NotificationChannel? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.getNotificationChannel(CHANNEL_ID)?.let { return it }
        val channel = NotificationChannel(
            CHANNEL_ID,
            context.getString(R.string.incoming_call_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = context.getString(R.string.incoming_call_channel_description)
            setSound(
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            enableVibration(true)
            vibrationPattern = VIBRATION
            lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
        return channel
    }

    /** True when the user has not blocked notifications or the ringing channel. */
    fun notificationsReady(context: Context): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
        val channel = ensureChannel(context) ?: return true
        return channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    /**
     * Rings until [deadlineMs] (device clock). Returns false when there is
     * nothing to ring (deadline passed) or posting failed.
     */
    fun post(
        context: Context,
        payload: IncomingCallPayload,
        deadlineMs: Long,
        now: Long = System.currentTimeMillis(),
    ): Boolean {
        val remaining = deadlineMs - now
        if (remaining < MIN_REMAINING_MS) return false
        val app = context.applicationContext
        ensureChannel(app)
        // post() only runs once the app left the screen (hand-off or background push), so the in-app ring must
        // end here even when nothing can replace it; otherwise it would loop unseen until its deadline.
        IncomingRingAudio.stop(payload.callId, "notification-takeover")
        // Blocked notifications ring nothing: report it instead of posting silently.
        if (!notificationsReady(app)) {
            Log.w(TAG, "notifications blocked")
            return false
        }
        val nonce = CallNonceStore.issue(app, payload.callId, deadlineMs + NONCE_GRACE_MS, now)
        // CallStyle can be rejected while building or by the OS at notify() time on some OEM builds.
        val posted = tryPost(app, payload, remaining, nonce, callStyle = true) ||
            tryPost(app, payload, remaining, nonce, callStyle = false)
        if (!posted) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) scheduleTimeout(app, payload.callId, deadlineMs)
        return true
    }

    private fun tryPost(
        app: Context,
        payload: IncomingCallPayload,
        remainingMs: Long,
        nonce: String,
        callStyle: Boolean,
    ): Boolean = try {
        val notification = build(app, payload, remainingMs, nonce, callStyle)
        notification.flags = notification.flags or Notification.FLAG_INSISTENT
        NotificationManagerCompat.from(app).notify(NOTIFICATION_TAG, notificationId(payload.callId), notification)
        true
    } catch (error: Exception) {
        Log.w(TAG, (if (callStyle) "CallStyle notification failed: " else "Plain notification failed: ") + error.javaClass.simpleName)
        false
    }

    fun cancel(context: Context, callId: String) {
        val app = context.applicationContext
        IncomingRingAudio.stop(callId, "cancel")
        NotificationManagerCompat.from(app).cancel(NOTIFICATION_TAG, notificationId(callId))
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) cancelTimeout(app, callId)
    }

    /** True while the call's notification is still posted. */
    fun isRinging(context: Context, callId: String): Boolean = try {
        val id = notificationId(callId)
        context.getSystemService(NotificationManager::class.java).activeNotifications
            .any { it.id == id && it.tag == NOTIFICATION_TAG }
    } catch (error: Exception) {
        false
    }

    private fun build(
        context: Context,
        payload: IncomingCallPayload,
        remainingMs: Long,
        nonce: String,
        callStyle: Boolean,
    ): Notification {
        val name = payload.callerName.ifBlank { context.getString(R.string.incoming_call_fallback_caller) }
        val text = context.getString(
            if (payload.isVideo) R.string.incoming_call_video else R.string.incoming_call_audio,
        )
        val showIntent = activityIntent(context, payload.callId, ACTION_SHOW_INCOMING, 0, nonce)
        val answerIntent = activityIntent(context, payload.callId, ACTION_ANSWER_CALL, 1, nonce)
        val declineIntent = declineIntent(context, payload)

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_call)
            .setContentTitle(name)
            .setContentText(text)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion(context))
            .setOngoing(true)
            .setAutoCancel(false)
            .setWhen(System.currentTimeMillis())
            .setShowWhen(false)
            .setContentIntent(showIntent)
            .setFullScreenIntent(showIntent, true)
            .setTimeoutAfter(remainingMs)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE), AudioManager.STREAM_RING)
                .setVibrate(VIBRATION)
        }
        if (callStyle) {
            val person = Person.Builder().setName(name).setImportant(true).build()
            builder.setStyle(NotificationCompat.CallStyle.forIncomingCall(person, declineIntent, answerIntent))
        } else {
            builder
                .addAction(0, context.getString(R.string.incoming_call_decline), declineIntent)
                .addAction(0, context.getString(R.string.incoming_call_answer), answerIntent)
        }
        return builder.build()
    }

    /** Lock-screen version when sensitive content is hidden: no caller name. */
    private fun publicVersion(context: Context): Notification =
        NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_call)
            .setContentTitle(context.getString(R.string.incoming_call_public))
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .build()

    /**
     * Direct activity PendingIntent (no trampoline); one request code per call and action.
     * The nonce proves the intent came from this notification, not another app.
     */
    private fun activityIntent(context: Context, callId: String, action: String, slot: Int, nonce: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(action)
            .putExtra(EXTRA_CALL_ID, callId)
            .putExtra(EXTRA_NONCE, nonce)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(
            context,
            requestCode(callId, slot),
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun declineIntent(context: Context, payload: IncomingCallPayload): PendingIntent {
        val intent = Intent(context, IncomingCallDeclineReceiver::class.java)
            .setAction(ACTION_DECLINE_CALL)
            .putExtra(EXTRA_CALL_ID, payload.callId)
            .putExtra(EXTRA_DECLINE_URL, payload.declineUrl)
        return PendingIntent.getBroadcast(
            context,
            requestCode(payload.callId, 2),
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun timeoutIntent(context: Context, callId: String) =
        Intent(context, IncomingCallDeclineReceiver::class.java)
            .setAction(ACTION_RING_TIMEOUT)
            .putExtra(EXTRA_CALL_ID, callId)

    /** Notification timeouts exist from API 26; older devices get an exact alarm instead. */
    private fun scheduleTimeout(context: Context, callId: String, deadlineMs: Long) {
        val pending = PendingIntent.getBroadcast(
            context,
            requestCode(callId, 3),
            timeoutIntent(context, callId),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        context.getSystemService(AlarmManager::class.java)
            .setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, deadlineMs, pending)
    }

    private fun cancelTimeout(context: Context, callId: String) {
        val pending = PendingIntent.getBroadcast(
            context,
            requestCode(callId, 3),
            timeoutIntent(context, callId),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_NO_CREATE,
        ) ?: return
        context.getSystemService(AlarmManager::class.java).cancel(pending)
        pending.cancel()
    }

    private fun requestCode(callId: String, slot: Int): Int = callId.hashCode() * 31 + slot
}
