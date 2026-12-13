package com.luvzy.luvzy_app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * `luvzy/permissions` for the Flutter permissions page: what this device is (API level,
 * Picture-in-Picture) and the Picture-in-Picture settings page. Runtime permissions go through
 * permission_handler; the full-screen call access lives in [IncomingCallChannel].
 */
class PermissionAccessChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {

    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "access" -> result.success(access())
                "openPipSettings" -> try {
                    openPipSettings()
                    result.success(null)
                } catch (error: Exception) {
                    result.error("settings_unavailable", error.message, null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun access(): Map<String, Any> = mapOf(
        "sdk" to Build.VERSION.SDK_INT,
        "pipAvailable" to CallPip.featureAvailable(activity),
        // An unreadable switch counts as on: never offer a setting we cannot verify.
        "pipEnabled" to (CallPip.enabled(activity) ?: true),
    )

    private fun openPipSettings() {
        val uri = Uri.parse("package:${activity.packageName}")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                activity.startActivity(Intent(ACTION_PIP_SETTINGS).setData(uri))
                return
            } catch (error: Exception) {
                // Fall through to the app details page.
            }
        }
        activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).setData(uri))
    }

    companion object {
        /** Settings.ACTION_PICTURE_IN_PICTURE_SETTINGS (hidden from the public SDK stubs). */
        const val ACTION_PIP_SETTINGS = "android.settings.PICTURE_IN_PICTURE_SETTINGS"
        const val METHOD_CHANNEL = "luvzy/permissions"
    }
}
