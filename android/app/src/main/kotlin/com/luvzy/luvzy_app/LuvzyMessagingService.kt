package com.luvzy.luvzy_app

import android.os.Handler
import android.os.Looper
import android.util.Log
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * Receives the high-priority `call.incoming` / `call.cancel` data messages. It
 * runs without the Flutter engine, so everything it needs is native.
 */
class LuvzyMessagingService : FirebaseMessagingService() {

    override fun onMessageReceived(message: RemoteMessage) {
        val data = message.data
        // General notifications (kind=notif) never touch the call path below.
        if (GeneralNotificationPayload.isGeneral(data)) {
            GeneralNotificationPayload.parse(data)?.let { GeneralNotificationPoster.handle(this, it) }
            return
        }
        val cancelId = IncomingCallPayload.parseCancel(data)
        if (cancelId != null) {
            onCancel(cancelId)
            return
        }
        val payload = IncomingCallPayload.parse(data) ?: return
        onIncoming(payload)
    }

    private fun onIncoming(payload: IncomingCallPayload) {
        val now = System.currentTimeMillis()
        if (HandledCallStore.isHandled(this, payload.callId, now)) return
        val current = AppVisibility.pending
        if (current != null && current.payload.callId == payload.callId) return
        val ring = ActiveRing(payload, RingDeadline.compute(now, payload.ringSeconds, payload.ringExpiresAtMs))
        AppVisibility.pending = ring
        if (AppVisibility.flutterOwnsRing()) {
            // On screen the notification is not posted: the native ring audio sounds at once (idempotent
            // by call id) and the poll is nudged so Flutter shows the incoming screen.
            if (BuildConfig.DEBUG) Log.d(RING_TAG, "fcm incoming while resumed call=${payload.callId}")
            // On the main thread, like onStop's hand-off to the notification, and re-checked there so the
            // two never both ring.
            val app = applicationContext
            Handler(Looper.getMainLooper()).post {
                if (AppVisibility.flutterOwnsRing()) {
                    if (!AppVisibility.callInProgress) IncomingRingAudio.start(app, payload.callId, ring.deadlineMs, now)
                } else if (!AppVisibility.callInProgress && !IncomingCallRinger.isRinging(app, payload.callId)) {
                    // Focus was lost between the check above and here: the notification rings instead.
                    IncomingCallRinger.post(app, payload, ring.deadlineMs, now)
                }
            }
            IncomingCallEvents.dispatch(IncomingCallEvents.HINT, payload.callId)
            return
        }
        if (!IncomingCallRinger.post(this, payload, ring.deadlineMs, now)) {
            Log.w(TAG, "Incoming call was not rung")
        }
    }

    private fun onCancel(callId: String) {
        HandledCallStore.markHandled(this, callId)
        IncomingCallRinger.cancel(this, callId)
        AppVisibility.clearPending(callId)
        IncomingCallEvents.dispatch(IncomingCallEvents.HINT, callId)
    }

    override fun onRegistered(id: String) {
        if (PushMode.current(this) == PushMode.FID) PushRegistrationEvents.emit(id)
    }

    override fun onNewToken(token: String) {
        // Only the token fallback mode uses the registration token as its push id.
        if (PushMode.current(this) == PushMode.TOKEN) PushRegistrationEvents.emit(token)
    }

    private companion object {
        const val TAG = "LuvzyMessaging"
        const val RING_TAG = "LuvzyRing"
    }
}
