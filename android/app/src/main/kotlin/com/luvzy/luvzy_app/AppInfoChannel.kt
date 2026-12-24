package com.luvzy.luvzy_app

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * `luvzy/app_info` for the app status gate: the installed version and the Play Store page.
 * `version` answers {name, code}. `openStore(url)` only opens https links on play.google.com
 * and answers false for anything else or when no app can open it.
 */
class AppInfoChannel(
    private val context: Context,
    messenger: BinaryMessenger,
) {
    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "version" -> result.success(version())
                "openStore" -> result.success(openStore(call.arguments as? String))
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun version(): Map<String, Any?>? = try {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        mapOf("name" to info.versionName, "code" to info.versionCode.toLong())
    } catch (error: Exception) {
        null
    }

    private fun openStore(url: String?): Boolean {
        if (!isPlayStoreUrl(url)) return false
        return try {
            context.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(url!!.trim())).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            true
        } catch (error: ActivityNotFoundException) {
            false
        } catch (error: SecurityException) {
            false
        }
    }

    companion object {
        const val METHOD_CHANNEL = "luvzy/app_info"
        private const val STORE_HOST = "play.google.com"

        fun isPlayStoreUrl(url: String?): Boolean {
            if (url.isNullOrBlank()) return false
            val uri = try {
                Uri.parse(url.trim())
            } catch (error: Exception) {
                return false
            }
            return uri.scheme == "https" && uri.host == STORE_HOST
        }
    }
}
