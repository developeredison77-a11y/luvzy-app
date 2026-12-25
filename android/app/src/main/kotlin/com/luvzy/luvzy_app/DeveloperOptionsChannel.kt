package com.luvzy.luvzy_app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * `luvzy/developer_options` for the Flutter developer-options gate: whether the Developer options
 * switch is on, the Developer options settings page, and closing the app. While registered it also
 * tells Flutter (`changed`, with the new value) whenever the switch flips, so a switch turned on
 * while the app stays alive (Picture-in-Picture, split screen) is noticed at once. Call [dispose]
 * when the engine goes away.
 */
class DeveloperOptionsChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {

    private val channel = MethodChannel(messenger, METHOD_CHANNEL)

    private val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
        override fun onChange(selfChange: Boolean) {
            channel.invokeMethod("changed", isEnabled())
        }
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isEnabled" -> result.success(isEnabled())
                "openSettings" -> result.success(openSettings())
                "closeApp" -> {
                    activity.finishAndRemoveTask()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        try {
            activity.contentResolver.registerContentObserver(
                Settings.Global.getUriFor(Settings.Global.DEVELOPMENT_SETTINGS_ENABLED),
                false,
                observer,
            )
        } catch (error: Exception) {
            // Without the observer the resume check still covers most cases.
        }
    }

    /** Stops listening and answering; the engine is going away. */
    fun dispose() {
        try {
            activity.contentResolver.unregisterContentObserver(observer)
        } catch (error: Exception) {
            // Already gone.
        }
        channel.setMethodCallHandler(null)
    }

    private fun isEnabled(): Boolean = try {
        Settings.Global.getInt(
            activity.contentResolver,
            Settings.Global.DEVELOPMENT_SETTINGS_ENABLED,
            0,
        ) != 0
    } catch (error: Exception) {
        false
    }

    /** Opens Developer options, or the main Settings page when this device has none. */
    private fun openSettings(): Boolean {
        for (action in listOf(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS, Settings.ACTION_SETTINGS)) {
            try {
                activity.startActivity(Intent(action))
                return true
            } catch (error: ActivityNotFoundException) {
                // Try the next page.
            } catch (error: SecurityException) {
                // Try the next page.
            }
        }
        return false
    }

    companion object {
        const val METHOD_CHANNEL = "luvzy/developer_options"
    }
}
