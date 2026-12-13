package com.luvzy.luvzy_app

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Buttons on the ongoing-call notification and the PiP window. Forwards the action to Dart;
 * when Dart is not listening a hang-up still stops the foreground service so nothing is left behind.
 */
class CallControlReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_CALL_CONTROL) return
        val action = intent.getStringExtra(EXTRA_ACTION) ?: return
        if (action !in CallActions.all) return
        val delivered = CallControlEvents.dispatch(action)
        if (!delivered && action == CallActions.HANG_UP) {
            CallForegroundService.stop(context.applicationContext)
        }
    }

    companion object {
        const val ACTION_CALL_CONTROL = "com.luvzy.luvzy_app.action.CALL_CONTROL"
        const val EXTRA_ACTION = "action"

        /** Explicit (own class), immutable broadcast; [requestCode] keeps each button's intent distinct. */
        fun pendingIntent(context: Context, requestCode: Int, action: String): PendingIntent {
            val intent = Intent(context, CallControlReceiver::class.java)
                .setAction(ACTION_CALL_CONTROL)
                .putExtra(EXTRA_ACTION, action)
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }
}
