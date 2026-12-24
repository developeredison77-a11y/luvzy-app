package com.luvzy.luvzy_app

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.net.URI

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
        val link = canonicalStoreUrl(url) ?: return false
        return try {
            context.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(link)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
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
        private const val STORE_PATH = "/store/apps/details"
        private val PACKAGE_ID = Regex("^[a-zA-Z][a-zA-Z0-9_]*(\\.[a-zA-Z][a-zA-Z0-9_]*)+$")

        fun isPlayStoreUrl(url: String?): Boolean = canonicalStoreUrl(url) != null

        /**
         * Rebuilds a safe store link from `url`, or null. Parsed with java.net.URI, not android.net.Uri,
         * whose host parsing is fooled by a backslash on old Android (CVE-2017-13274). Accepts only
         * `https://play.google.com/store/apps/details?id=<package>` (host case-insensitive; other query
         * keys and the fragment are dropped). Rejects backslashes, user-info, ports, other schemes, hosts
         * or paths, and a missing, repeated or malformed `id`. The caller opens the rebuilt link, never
         * the raw string.
         */
        fun canonicalStoreUrl(url: String?): String? {
            if (url.isNullOrBlank()) return null
            val raw = url.trim()
            if (raw.contains('\\')) return null
            val uri = try {
                URI(raw)
            } catch (error: Exception) {
                return null
            }
            if (uri.scheme?.lowercase() != "https") return null
            if (uri.rawUserInfo != null || uri.port != -1) return null
            if (uri.host?.lowercase() != STORE_HOST) return null
            if (uri.rawPath != STORE_PATH) return null
            val ids = (uri.rawQuery ?: return null).split('&')
                .filter { it.startsWith("id=") }
                .map { it.substring(3) }
            val id = ids.singleOrNull() ?: return null
            if (!PACKAGE_ID.matches(id)) return null
            return "https://$STORE_HOST$STORE_PATH?id=$id"
        }
    }
}
