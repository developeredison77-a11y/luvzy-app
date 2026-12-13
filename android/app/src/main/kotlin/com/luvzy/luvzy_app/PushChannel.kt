package com.luvzy.luvzy_app

import android.content.Context
import com.google.firebase.installations.FirebaseInstallations
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * `luvzy/push` (register, unregister) and `luvzy/push/registrations`. The id is
 * the Firebase installation id (FID); Dart treats it as opaque.
 */
class PushChannel(private val context: Context, messenger: BinaryMessenger) {

    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "register" -> {
                    call.argument<String>("apiHost")?.let { storeApiHost(it) }
                    register(result)
                }
                "setApiHost" -> {
                    val host = call.argument<String>("host")
                    if (host.isNullOrBlank()) {
                        result.error("bad_args", "host is required", null)
                    } else {
                        storeApiHost(host)
                        result.success(null)
                    }
                }
                "unregister" -> unregister(result)
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    PushRegistrationEvents.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    PushRegistrationEvents.attach(null)
                }
            },
        )
    }

    private fun register(result: MethodChannel.Result) {
        try {
            FirebaseMessaging.getInstance().register().addOnCompleteListener { registration ->
                if (!registration.isSuccessful) {
                    registerWithToken(result)
                    return@addOnCompleteListener
                }
                FirebaseInstallations.getInstance().id.addOnCompleteListener { fid ->
                    val id = if (fid.isSuccessful) fid.result else null
                    if (!id.isNullOrEmpty()) {
                        PushMode.save(context, PushMode.FID)
                        result.success(mapOf("id" to id, "appVersion" to appVersion()))
                    } else {
                        registerWithToken(result)
                    }
                }
            }
        } catch (error: Exception) {
            registerWithToken(result)
        }
    }

    /** Old Play Services: fall back to the registration token; the backend tells them apart by format. */
    private fun registerWithToken(result: MethodChannel.Result) {
        try {
            FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                val token = if (task.isSuccessful) task.result else null
                if (!token.isNullOrEmpty()) {
                    PushMode.save(context, PushMode.TOKEN)
                    result.success(mapOf("id" to token, "appVersion" to appVersion()))
                } else {
                    result.error("register_failed", task.exception?.message, null)
                }
            }
        } catch (error: Exception) {
            result.error("register_failed", error.message, null)
        }
    }

    private fun unregister(result: MethodChannel.Result) {
        try {
            val messaging = FirebaseMessaging.getInstance()
            val task = if (PushMode.current(context) == PushMode.TOKEN) messaging.deleteToken() else messaging.unregister()
            // Best effort: the server cascades the device row on logout anyway.
            task.addOnCompleteListener { result.success(null) }
        } catch (error: Exception) {
            result.success(null)
        }
    }

    /** Accepts a bare host or a full URL; only the host is kept. */
    private fun storeApiHost(value: String) {
        val host = try {
            if (value.contains("://")) java.net.URI(value.trim()).host else value.trim()
        } catch (error: Exception) {
            null
        }
        if (!host.isNullOrBlank()) ApiHostStore.set(context, host)
    }

    private fun appVersion(): String? = try {
        context.packageManager.getPackageInfo(context.packageName, 0).versionName
    } catch (error: Exception) {
        null
    }

    companion object {
        const val METHOD_CHANNEL = "luvzy/push"
        const val EVENT_CHANNEL = "luvzy/push/registrations"
    }
}
