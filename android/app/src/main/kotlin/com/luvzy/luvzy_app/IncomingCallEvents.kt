package com.luvzy.luvzy_app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Delivers native call actions to Dart. A show/answer/decline that finds no
 * listener (engine not up yet) is kept for `takeLaunchAction`; `hint` is not kept.
 */
object IncomingCallEvents {
    const val ANSWER = "answer"
    const val SHOW = "show"
    const val DECLINE = "decline"
    const val HINT = "hint"

    @Volatile private var sink: EventChannel.EventSink? = null
    @Volatile private var launch: Pair<String, String>? = null
    private val main = Handler(Looper.getMainLooper())

    fun attach(newSink: EventChannel.EventSink?) {
        sink = newSink
    }

    fun dispatch(action: String, callId: String) {
        val current = sink
        if (current == null) {
            if (action != HINT) launch = action to callId
            return
        }
        main.post { current.success(mapOf("action" to action, "callId" to callId)) }
    }

    /** Returns and clears the action that arrived before Dart was listening. */
    fun takeLaunchAction(): Map<String, String>? {
        val taken = launch ?: return null
        launch = null
        return mapOf("action" to taken.first, "callId" to taken.second)
    }
}

/** FID registration events for `luvzy/push/registrations`. */
object PushRegistrationEvents {
    @Volatile private var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())

    fun attach(newSink: EventChannel.EventSink?) {
        sink = newSink
    }

    fun emit(id: String) {
        val current = sink ?: return
        main.post { current.success(id) }
    }
}
