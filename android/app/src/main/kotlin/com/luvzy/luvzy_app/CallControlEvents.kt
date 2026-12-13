package com.luvzy.luvzy_app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/** Notification / PiP button presses on their way to Dart (`luvzy/call_ui/actions`). */
object CallControlEvents {
    @Volatile private var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())

    fun attach(newSink: EventChannel.EventSink?) {
        sink = newSink
    }

    /** Returns false when Dart is not listening, so the caller can fall back (stop the service). */
    fun dispatch(action: String): Boolean {
        val current = sink ?: return false
        main.post { current.success(action) }
        return true
    }
}

/** PiP window transitions for Dart (`luvzy/call_ui/pip`). */
object PipEvents {
    @Volatile private var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())

    fun attach(newSink: EventChannel.EventSink?) {
        sink = newSink
    }

    fun emit(inPip: Boolean, dismissed: Boolean) {
        val current = sink ?: return
        main.post { current.success(mapOf("inPip" to inPip, "dismissed" to dismissed)) }
    }
}
