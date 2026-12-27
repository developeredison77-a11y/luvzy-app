package com.luvzy.luvzy_app

import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** `luvzy/incoming_call` and `luvzy/incoming_call/actions` for the Flutter side. */
class IncomingCallChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val onFlagsChanged: () -> Unit,
) {

    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "takeLaunchAction" -> result.success(IncomingCallEvents.takeLaunchAction())
                "dismiss" -> {
                    // Dart sends the id as an int or a string.
                    val callId = IncomingCallPayload.callIdArg(call.argument<Any>("callId"))
                    if (callId == null) {
                        result.error("bad_args", "callId is required", null)
                    } else {
                        dismiss(callId)
                        result.success(null)
                    }
                }
                "startRing" -> {
                    val callId = IncomingCallPayload.callIdArg(call.argument<Any>("callId"))
                    if (callId == null) result.error("bad_args", "callId is required", null) else {
                        startRing(callId)
                        result.success(null)
                    }
                }
                "stopRing" -> {
                    val callId = IncomingCallPayload.callIdArg(call.argument<Any>("callId"))
                    if (callId == null) result.error("bad_args", "callId is required", null) else {
                        IncomingRingAudio.stop(callId, "dart-stop")
                        result.success(null)
                    }
                }
                "setCallInProgress" -> {
                    AppVisibility.callInProgress = call.argument<Boolean>("active") ?: false
                    if (!AppVisibility.callInProgress) AppVisibility.endLaunchGrace()
                    onFlagsChanged()
                    result.success(null)
                }
                "setCallScreenVisible" -> {
                    AppVisibility.callScreenVisible = call.argument<Boolean>("visible") ?: false
                    if (AppVisibility.callScreenVisible) AppVisibility.endLaunchGrace()
                    onFlagsChanged()
                    result.success(null)
                }
                "isKeyguardLocked" -> result.success(isKeyguardLocked())
                "requestDismissKeyguard" -> requestDismissKeyguard(result)
                "readiness" -> result.success(readiness())
                "openNotificationSettings" -> guarded(result) { openNotificationSettings() }
                "openFullScreenSettings" -> guarded(result) { openFullScreenSettings() }
                "openBatterySettings" -> guarded(result) { openBatterySettings() }
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    IncomingCallEvents.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    IncomingCallEvents.attach(null)
                }
            },
        )
    }

    /** The in-app ring ended (answered, declined, cancelled, expired): stop the native one too. */
    private fun dismiss(callId: String) {
        HandledCallStore.markHandled(activity, callId)
        IncomingCallRinger.cancel(activity, callId)
        AppVisibility.clearPending(callId)
        AppVisibility.shortenLaunchGrace(System.currentTimeMillis(), DISMISS_GRACE_MS)
        onFlagsChanged()
    }

    /** The in-app incoming screen shows [callId]: ring until the push deadline (or the default ring length). */
    private fun startRing(callId: String) {
        if (AppVisibility.callInProgress) return
        val now = System.currentTimeMillis()
        val pending = AppVisibility.pending
        val deadline = if (pending != null && pending.payload.callId == callId) {
            pending.deadlineMs
        } else {
            now + IncomingCallPayload.DEFAULT_RING_SECONDS * 1000L
        }
        IncomingRingAudio.start(activity, callId, deadline, now)
    }

    private fun isKeyguardLocked(): Boolean =
        activity.getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == true

    /**
     * Asks the system to dismiss the lock screen (PIN, pattern or biometric). True when the phone
     * is already unlocked or the member unlocked it; false when cancelled, failed or below API 26.
     */
    private fun requestDismissKeyguard(result: MethodChannel.Result) {
        val keyguard = activity.getSystemService(KeyguardManager::class.java)
        if (keyguard == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(false)
            return
        }
        if (!keyguard.isKeyguardLocked) {
            result.success(true)
            return
        }
        var answered = false
        fun answer(value: Boolean) {
            if (answered) return
            answered = true
            result.success(value)
        }
        try {
            keyguard.requestDismissKeyguard(
                activity,
                object : KeyguardManager.KeyguardDismissCallback() {
                    override fun onDismissSucceeded() = answer(true)

                    override fun onDismissCancelled() = answer(false)

                    override fun onDismissError() = answer(false)
                },
            )
        } catch (error: Exception) {
            answer(false)
        }
    }

    private fun readiness(): Map<String, Any?> = CallReadinessProbe.read(activity)

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        } else {
            appDetailsIntent()
        }
        activity.startActivity(intent)
    }

    private fun openFullScreenSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                activity.startActivity(
                    Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                        .setData(Uri.parse("package:${activity.packageName}")),
                )
                return
            } catch (error: Exception) {
                // Fall through to the app notification settings.
            }
        }
        openNotificationSettings()
    }

    /** App details holds "App battery usage" (Unrestricted) on API 31+. Never asks for the battery-optimization exemption. */
    private fun openBatterySettings() {
        val attempts = listOf<() -> Intent>(
            { appDetailsIntent() },
            { Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS) },
        )
        for (attempt in attempts) {
            try {
                activity.startActivity(attempt())
                return
            } catch (error: Exception) {
                // Try the next screen.
            }
        }
        openNotificationSettings()
    }

    private fun appDetailsIntent(): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            .setData(Uri.parse("package:${activity.packageName}"))

    private fun guarded(result: MethodChannel.Result, action: () -> Unit) {
        try {
            action()
            result.success(null)
        } catch (error: Exception) {
            result.error("settings_unavailable", error.message, null)
        }
    }

    companion object {
        const val METHOD_CHANNEL = "luvzy/incoming_call"
        const val EVENT_CHANNEL = "luvzy/incoming_call/actions"

        /** Grace left after a ring is dismissed: enough to hand an answered call to the call screen. */
        const val DISMISS_GRACE_MS = 3_000L
    }
}
