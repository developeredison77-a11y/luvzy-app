package com.luvzy.luvzy_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person

/**
 * Keeps the process in the foreground during a call so the microphone (and the
 * camera for video calls) keep working when the app is sent to the background, and
 * shows the ongoing-call notification (CallStyle, timer, End and Mute actions).
 * It owns no call logic: Dart starts it when the call starts ringing or joins and
 * stops it when the call is over; button presses go back to Dart.
 */
class CallForegroundService : Service() {

    private val main = Handler(Looper.getMainLooper())
    private val safetyStop = Runnable { stopSelf() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // A new start or stop supersedes the safety stop armed by a swipe from Recents.
        main.removeCallbacks(safetyStop)
        if (intent?.action == ACTION_STOP) {
            // Queued behind the start intent, so a start that was requested
            // first has already reached startForeground by now. A start that
            // came after this stop keeps the service alive.
            stopSelf(startId)
            return START_NOT_STICKY
        }
        val video = intent?.getBooleanExtra(EXTRA_VIDEO, false) ?: false
        try {
            enterForeground(video)
            runningVideo = video
            running = true
        } catch (error: Exception) {
            // Android 14+ refuses a microphone/camera service started without
            // the runtime permission or from the background. The call itself
            // keeps running in the foreground.
            Log.w(TAG, "Could not start the call foreground service", error)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun enterForeground(video: Boolean) {
        val notification = buildNotification(this, video)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // The microphone and camera service types exist from API 30.
            var type = ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            if (video) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
            startForeground(NOTIFICATION_ID, notification, type)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    /**
     * Swiping the app away must not leave the microphone/camera service or the call behind.
     * The manifest sets stopWithTask="false": with "true" the system stops the service and never
     * calls this. Dart may still be alive in this process, so it gets the chance to hang up the
     * server call first; its end-of-call path stops this service. When nobody listens, stop now;
     * otherwise a safety stop covers a Flutter engine torn down before Dart finished.
     */
    override fun onTaskRemoved(rootIntent: Intent?) {
        val delivered = CallControlEvents.dispatch(CallActions.HANG_UP)
        if (delivered) {
            main.removeCallbacks(safetyStop)
            main.postDelayed(safetyStop, TASK_REMOVED_STOP_MS)
        } else {
            running = false
            stopSelf()
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        main.removeCallbacks(safetyStop)
        running = false
        leaveForeground()
        super.onDestroy()
    }

    private fun leaveForeground() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    companion object {
        private const val TAG = "CallForegroundService"
        private const val CHANNEL_ID = "luvzy_call"
        private const val NOTIFICATION_ID = 4101
        private const val EXTRA_VIDEO = "video"
        private const val ACTION_STOP = "com.luvzy.luvzy_app.action.STOP_CALL_SERVICE"
        private const val REQUEST_OPEN = 0
        private const val REQUEST_BASE = 5110
        private const val TASK_REMOVED_STOP_MS = 7_000L

        @Volatile private var running = false
        @Volatile private var runningVideo = false

        /**
         * Throws when the system refuses (the caller reports it to Dart). Already running with the
         * same media type: only refreshes the notification, so a second start is harmless.
         */
        fun start(context: Context, video: Boolean) {
            if (running && runningVideo == video) {
                refresh(context)
                return
            }
            val intent = Intent(context, CallForegroundService::class.java)
                .putExtra(EXTRA_VIDEO, video)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        /**
         * Stops the service after any start that was already requested: the stop
         * intent queues behind it, so onStartCommand reaches startForeground
         * first. When the system refuses to start a service (app in the
         * background and the service not running), there is nothing queued and
         * stopService is enough.
         */
        fun stop(context: Context) {
            // A start right after this stop must launch a fresh service, not take the refresh-only path.
            running = false
            val intent = Intent(context, CallForegroundService::class.java)
            try {
                context.startService(intent.setAction(ACTION_STOP))
            } catch (error: Exception) {
                context.stopService(intent)
            }
        }

        /** Re-posts the notification under the same id after the call state changed. No-op when not running. */
        fun refresh(context: Context) {
            if (!running) return
            try {
                val notification = buildNotification(context, runningVideo)
                NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
            } catch (error: SecurityException) {
                Log.w(TAG, "Notification refresh refused: ${error.javaClass.simpleName}")
            } catch (error: IllegalArgumentException) {
                Log.w(TAG, "Notification refresh invalid: ${error.javaClass.simpleName}")
            }
        }

        private fun buildNotification(context: Context, video: Boolean): Notification {
            ensureChannel(context)
            val snapshot = CallUiState.snapshot
            return try {
                build(context, video, snapshot, callStyle = true)
            } catch (error: RuntimeException) {
                // CallStyle can be rejected on some OEM builds: fall back to a plain notification.
                Log.w(TAG, "CallStyle notification failed: ${error.javaClass.simpleName}")
                build(context, video, snapshot, callStyle = false)
            }
        }

        private fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Ongoing call", NotificationManager.IMPORTANCE_LOW),
            )
        }

        /** Re-enabling the mic or camera needs the device unlocked (API 31+); End and Mute never do. */
        private fun controlAction(context: Context, action: String, icon: Int, label: Int): NotificationCompat.Action {
            val builder = NotificationCompat.Action.Builder(
                icon,
                context.getString(label),
                CallControlReceiver.pendingIntent(context, PipPolicy.requestCode(REQUEST_BASE, action), action),
            )
            if (PipPolicy.requiresAuthentication(action)) builder.setAuthenticationRequired(true)
            return builder.build()
        }

        private fun build(
            context: Context,
            video: Boolean,
            snapshot: CallUiSnapshot,
            callStyle: Boolean,
        ): Notification {
            val name = snapshot.peerName.ifBlank { context.getString(R.string.call_ongoing_title_fallback) }
            val isVideo = snapshot.video || (snapshot.phase == CallPhase.NONE && video)
            val text = when {
                snapshot.phase == CallPhase.RINGING -> context.getString(R.string.call_ongoing_ringing)
                isVideo -> context.getString(R.string.call_ongoing_video)
                else -> context.getString(R.string.call_ongoing_audio)
            }
            val openApp = PendingIntent.getActivity(
                context,
                REQUEST_OPEN,
                Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                },
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val hangUp = CallControlReceiver.pendingIntent(
                context,
                PipPolicy.requestCode(REQUEST_BASE, CallActions.HANG_UP),
                CallActions.HANG_UP,
            )
            val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_call)
                .setContentTitle(name)
                .setContentText(text)
                .setCategory(NotificationCompat.CATEGORY_CALL)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setContentIntent(openApp)
                .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                .setPublicVersion(
                    NotificationCompat.Builder(context, CHANNEL_ID)
                        .setSmallIcon(R.drawable.ic_stat_call)
                        .setContentTitle(context.getString(R.string.call_ongoing_public))
                        .build(),
                )
            if (snapshot.phase == CallPhase.ONGOING && snapshot.ongoingSinceMs != null) {
                builder.setUsesChronometer(true).setShowWhen(true).setWhen(snapshot.ongoingSinceMs)
            }
            if (snapshot.phase == CallPhase.RINGING || snapshot.phase == CallPhase.ONGOING) {
                val muteAction = PipPolicy.controlAction(PipControl.MIC, snapshot)
                val muted = muteAction == CallActions.UNMUTE
                builder.addAction(
                    controlAction(
                        context,
                        muteAction,
                        if (muted) R.drawable.ic_mic_off else R.drawable.ic_mic,
                        if (muted) R.string.call_action_unmute else R.string.call_action_mute,
                    ),
                )
                if (isVideo) {
                    val cameraAction = PipPolicy.controlAction(PipControl.CAMERA, snapshot)
                    val cameraWasOff = cameraAction == CallActions.CAMERA_ON
                    builder.addAction(
                        controlAction(
                            context,
                            cameraAction,
                            if (cameraWasOff) R.drawable.ic_videocam_off else R.drawable.ic_videocam,
                            if (cameraWasOff) R.string.call_action_camera_on else R.string.call_action_camera_off,
                        ),
                    )
                }
            }
            if (callStyle) {
                val person = Person.Builder().setName(name).setImportant(true).build()
                builder.setStyle(NotificationCompat.CallStyle.forOngoingCall(person, hangUp))
            } else {
                builder.addAction(R.drawable.ic_call_end, context.getString(R.string.call_action_hang_up), hangUp)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                builder.setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            }
            return builder.build()
        }
    }
}
