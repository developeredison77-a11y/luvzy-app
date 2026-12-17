package com.luvzy.luvzy_app

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import androidx.core.content.ContextCompat
import com.google.android.gms.auth.api.identity.GetPhoneNumberHintIntentRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.auth.api.phone.SmsRetriever
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Status
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * `luvzy/phone_auth` for the sign-in pages. Two Google APIs, neither needs a permission:
 * the phone number hint (the SIM number picker) and the SMS User Consent API (the member
 * approves one message). The full message never leaves this class: Dart only gets the first
 * standalone 6-digit code. Every failure is silent; Dart gets null or nothing.
 */
class PhoneAuthChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, METHOD_CHANNEL)
    private var pendingHint: MethodChannel.Result? = null
    private var receiver: BroadcastReceiver? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPhoneHint" -> requestPhoneHint(result)
                "startSmsConsent" -> {
                    startSmsConsent()
                    result.success(null)
                }
                "stopSmsConsent" -> {
                    stopSmsConsent()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestPhoneHint(result: MethodChannel.Result) {
        if (pendingHint != null) {
            result.success(null)
            return
        }
        pendingHint = result
        try {
            Identity.getSignInClient(activity)
                .getPhoneNumberHintIntent(GetPhoneNumberHintIntentRequest.builder().build())
                .addOnSuccessListener { pending ->
                    try {
                        activity.startIntentSenderForResult(
                            pending.intentSender, REQUEST_HINT, null, 0, 0, 0,
                        )
                    } catch (error: Exception) {
                        finishHint(null)
                    }
                }
                .addOnFailureListener { finishHint(null) }
        } catch (error: Throwable) {
            finishHint(null)
        }
    }

    private fun finishHint(number: String?) {
        val result = pendingHint ?: return
        pendingHint = null
        try {
            result.success(number)
        } catch (error: Exception) {
            // The engine is gone: nobody is waiting.
        }
    }

    /** Keeps a listen that is already running: Dart starts it before the code is requested. */
    private fun startSmsConsent() {
        if (receiver != null) return
        try {
            val created = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    if (intent?.action != SmsRetriever.SMS_RETRIEVED_ACTION) return
                    // One message per start: the API is finished after this broadcast.
                    stopSmsConsent()
                    val extras = intent.extras ?: return
                    @Suppress("DEPRECATION")
                    val status = extras.get(SmsRetriever.EXTRA_STATUS) as? Status ?: return
                    if (status.statusCode != CommonStatusCodes.SUCCESS) return
                    @Suppress("DEPRECATION")
                    val consent = extras.getParcelable<Intent>(SmsRetriever.EXTRA_CONSENT_INTENT) ?: return
                    if (!isGoogleConsent(consent)) return
                    try {
                        activity.startActivityForResult(consent, REQUEST_CONSENT)
                    } catch (error: Exception) {
                        // No consent screen: nothing to fill.
                    }
                }
            }
            ContextCompat.registerReceiver(
                activity,
                created,
                IntentFilter(SmsRetriever.SMS_RETRIEVED_ACTION),
                SmsRetriever.SEND_PERMISSION,
                null,
                ContextCompat.RECEIVER_EXPORTED,
            )
            receiver = created
            SmsRetriever.getClient(activity).startSmsUserConsent(null)
                .addOnFailureListener { if (receiver === created) stopSmsConsent() }
        } catch (error: Throwable) {
            stopSmsConsent()
        }
    }

    /** Only Google Play services' consent screen, with no URI grants, may be launched. */
    private fun isGoogleConsent(consent: Intent): Boolean {
        val grants = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        if (consent.flags and grants != 0) return false
        return try {
            consent.resolveActivity(activity.packageManager)?.packageName == GMS_PACKAGE
        } catch (error: Exception) {
            false
        }
    }

    /** Safe to call twice. */
    fun stopSmsConsent() {
        val current = receiver ?: return
        receiver = null
        try {
            activity.unregisterReceiver(current)
        } catch (error: Exception) {
            // Already unregistered.
        }
    }

    /** Returns true when the result belonged to this channel. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        when (requestCode) {
            REQUEST_HINT -> {
                var number: String? = null
                if (resultCode == Activity.RESULT_OK && data != null) {
                    try {
                        number = Identity.getSignInClient(activity).getPhoneNumberFromIntent(data)
                    } catch (error: Exception) {
                        number = null
                    }
                }
                finishHint(number)
                return true
            }
            REQUEST_CONSENT -> {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val code = extractCode(data.getStringExtra(SmsRetriever.EXTRA_SMS_MESSAGE))
                    if (code != null) {
                        try {
                            channel.invokeMethod("smsCode", code)
                        } catch (error: Exception) {
                            // The engine is gone.
                        }
                    }
                }
                return true
            }
        }
        return false
    }

    /** Unregisters the receiver and drops a waiting hint request. */
    fun dispose() {
        stopSmsConsent()
        finishHint(null)
        channel.setMethodCallHandler(null)
    }

    companion object {
        const val METHOD_CHANNEL = "luvzy/phone_auth"
        const val REQUEST_HINT = 7301
        const val REQUEST_CONSENT = 7302
        private const val GMS_PACKAGE = "com.google.android.gms"
        private val CODE = Regex("(?<!\\d)\\d{6}(?!\\d)")

        /** The first standalone 6-digit code in [message], or null. */
        fun extractCode(message: String?): String? = message?.let { CODE.find(it)?.value }
    }
}
