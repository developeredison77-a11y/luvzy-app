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
import android.os.IBinder
import android.util.Log

/**
 * Keeps the process in the foreground during a call so the microphone (and the
 * camera for video calls) keep working when the app is sent to the background.
 * It owns no call logic: Dart starts it once the call's channel join begins and
 * stops it when the call is over.
 */
class CallForegroundService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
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
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // The microphone and camera service types exist from API 30.
            var type = ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            if (video) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
            startForeground(NOTIFICATION_ID, notification, type)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun buildNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Ongoing call",
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        val openApp = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        builder
            .setSmallIcon(R.drawable.ic_stat_call)
            .setContentTitle("LUVZY call in progress")
            .setContentText("Tap to return to the call.")
            .setCategory(Notification.CATEGORY_CALL)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openApp)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder.build()
    }

    /** Swiping the app away must not leave the microphone/camera service behind. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        leaveForeground()
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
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

        /** Throws when the system refuses (the caller reports it to Dart). */
        fun start(context: Context, video: Boolean) {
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
            val intent = Intent(context, CallForegroundService::class.java)
            try {
                context.startService(intent.setAction(ACTION_STOP))
            } catch (error: Exception) {
                context.stopService(intent)
            }
        }
    }
}
