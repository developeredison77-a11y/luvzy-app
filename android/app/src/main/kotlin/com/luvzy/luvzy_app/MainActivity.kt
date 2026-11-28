package com.luvzy.luvzy_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_SERVICE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> guarded(result, "start_failed") {
                        CallForegroundService.start(
                            applicationContext,
                            call.argument<Boolean>("video") ?: false,
                        )
                    }
                    "stop" -> guarded(result, "stop_failed") {
                        CallForegroundService.stop(applicationContext)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Never lets a service failure crash the app; Dart gets an error instead. */
    private fun guarded(result: MethodChannel.Result, code: String, action: () -> Unit) {
        try {
            action()
            result.success(null)
        } catch (error: Exception) {
            result.error(code, error.message, null)
        }
    }

    private companion object {
        const val CALL_SERVICE_CHANNEL = "luvzy/call_service"
    }
}
