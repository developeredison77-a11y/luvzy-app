package com.luvzy.luvzy_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.util.Log
import java.net.HttpURLConnection
import java.net.URL

/**
 * Decline from the notification, even with the app terminated: cancels the
 * ring, marks the call handled and POSTs the short-lived signed decline URL
 * (no bearer token) on a background thread. Also ends the ring on API < 26 at
 * the deadline.
 */
class IncomingCallDeclineReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val callId = intent.getStringExtra(IncomingCallRinger.EXTRA_CALL_ID) ?: return
        when (intent.action) {
            IncomingCallRinger.ACTION_RING_TIMEOUT -> {
                IncomingCallRinger.cancel(context, callId)
                HandledCallStore.markHandled(context, callId)
                AppVisibility.clearPending(callId)
            }
            IncomingCallRinger.ACTION_DECLINE_CALL -> decline(context, intent, callId)
        }
    }

    private fun decline(context: Context, intent: Intent, callId: String) {
        val app = context.applicationContext
        IncomingCallRinger.cancel(app, callId)
        HandledCallStore.markHandled(app, callId)
        AppVisibility.clearPending(callId)
        IncomingCallEvents.dispatch(IncomingCallEvents.DECLINE, callId)

        val url = intent.getStringExtra(IncomingCallRinger.EXTRA_DECLINE_URL)
        val allowHttp = (app.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (url.isNullOrBlank() || !IncomingCallPayload.isAllowedDeclineUrl(url, allowHttp, ApiHostStore.get(app))) return

        val pending = goAsync()
        Thread {
            try {
                post(url)
            } catch (error: Exception) {
                // Never log the URL: it carries a signature.
                Log.w(TAG, "Decline request failed: ${error.javaClass.simpleName}")
            } finally {
                pending.finish()
            }
        }.start()
    }

    private fun post(url: String) {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.connectTimeout = TIMEOUT_MS
            connection.readTimeout = TIMEOUT_MS
            connection.instanceFollowRedirects = false
            connection.doOutput = true
            connection.setFixedLengthStreamingMode(0)
            connection.setRequestProperty("Accept", "application/json")
            connection.outputStream.close()
            val code = connection.responseCode
            if (code !in 200..299) Log.w(TAG, "Decline request answered HTTP $code")
        } finally {
            connection.disconnect()
        }
    }

    private companion object {
        const val TAG = "CallDeclineReceiver"

        // Connect plus read stay under the ~10 s a goAsync receiver may run: 4 s + 4 s = 8 s.
        const val TIMEOUT_MS = 4_000
    }
}
