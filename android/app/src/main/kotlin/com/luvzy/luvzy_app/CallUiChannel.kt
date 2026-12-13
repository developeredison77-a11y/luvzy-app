package com.luvzy.luvzy_app

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * `luvzy/call_ui` (update, setPipAllowed, minimize, status) plus the event channels
 * `luvzy/call_ui/actions` and `luvzy/call_ui/pip` for the Flutter side.
 */
class CallUiChannel(
    private val context: Context,
    messenger: BinaryMessenger,
    private val minimize: () -> String,
    private val status: () -> Map<String, Boolean>,
) {

    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    CallUiState.update(CallUiSnapshot.fromMap(call.arguments as? Map<*, *>))
                    CallForegroundService.refresh(context)
                    result.success(null)
                }
                "setPipAllowed" -> {
                    CallUiState.setPipAllowed(call.argument<Boolean>("allowed") ?: false)
                    result.success(null)
                }
                "minimize" -> result.success(safe("unavailable", minimize))
                "status" -> result.success(safe(mapOf("pipSupported" to false, "inPip" to false), status))
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, ACTIONS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    CallControlEvents.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    CallControlEvents.attach(null)
                }
            },
        )
        EventChannel(messenger, PIP_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    PipEvents.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    PipEvents.attach(null)
                }
            },
        )
    }

    private fun <T> safe(fallback: T, block: () -> T): T = try {
        block()
    } catch (error: RuntimeException) {
        fallback
    }

    companion object {
        const val METHOD_CHANNEL = "luvzy/call_ui"
        const val ACTIONS_CHANNEL = "luvzy/call_ui/actions"
        const val PIP_CHANNEL = "luvzy/call_ui/pip"
    }
}
