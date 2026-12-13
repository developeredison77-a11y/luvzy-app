package com.luvzy.luvzy_app

import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Delivers general-notification events to Dart. A tap that finds no listener
 * (cold start, engine not up yet) is kept for `initialTap`; foreground
 * messages are not kept.
 */
object NotificationTapEvents {
    const val TAP = "tap"
    const val FOREGROUND = "foreground"

    @Volatile private var sink: EventChannel.EventSink? = null
    @Volatile private var launch: Map<String, String>? = null
    private val main = Handler(Looper.getMainLooper())

    fun attach(newSink: EventChannel.EventSink?) {
        sink = newSink
    }

    /** A tap on a general notification: [intent] carries the link and ids. */
    fun dispatchTap(intent: Intent) {
        val event = mapOf(
            "type" to TAP,
            "nid" to intent.getStringExtra(GeneralNotificationPoster.EXTRA_NOTIF_ID).orEmpty(),
            "did" to intent.getStringExtra(GeneralNotificationPoster.EXTRA_DELIVERY_ID).orEmpty(),
            "link" to intent.getStringExtra(GeneralNotificationPoster.EXTRA_LINK).orEmpty(),
        )
        val current = sink
        if (current == null) {
            launch = event
            return
        }
        main.post { current.success(event) }
    }

    /** A notification arrived while the app is on screen: Dart shows it in-app. */
    fun dispatchForeground(payload: GeneralNotificationPayload) {
        val current = sink ?: return
        val event = mapOf(
            "type" to FOREGROUND,
            "nid" to payload.inboxId,
            "did" to payload.deliveryId,
            "title" to payload.title,
            "body" to payload.body,
            "link" to payload.link,
        )
        main.post { current.success(event) }
    }

    /** Returns and clears the tap that arrived before Dart was listening. */
    fun takeInitialTap(): Map<String, String>? {
        val taken = launch ?: return null
        launch = null
        return taken
    }
}

/** `luvzy/notification_taps` (method) and `luvzy/notification_taps/events` (stream) for Dart. */
class NotificationTapChannel(messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "initialTap" -> result.success(NotificationTapEvents.takeInitialTap())
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    NotificationTapEvents.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    NotificationTapEvents.attach(null)
                }
            },
        )
    }

    private companion object {
        const val METHOD_CHANNEL = "luvzy/notification_taps"
        const val EVENT_CHANNEL = "luvzy/notification_taps/events"
    }
}
