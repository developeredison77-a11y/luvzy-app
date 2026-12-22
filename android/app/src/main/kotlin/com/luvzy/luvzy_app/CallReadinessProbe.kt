package com.luvzy.luvzy_app

import android.app.ActivityManager
import android.app.NotificationManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build
import android.os.PowerManager

/** Reads whether this phone can ring a call reliably. Battery fields are advice only (null = unknown). */
object CallReadinessProbe {
    fun read(context: Context): Map<String, Any?> {
        val app = context.applicationContext
        return mapOf(
            "notifications" to (probe { IncomingCallRinger.notificationsReady(app) } ?: false),
            "callChannel" to (probe { callChannelOk(app) } ?: true),
            "fullScreen" to (probe { fullScreenOk(app) } ?: true),
            "batteryOptimized" to probe { batteryOptimized(app) },
            "powerSaveMode" to probe { app.getSystemService(PowerManager::class.java).isPowerSaveMode },
            "backgroundRestricted" to probe { backgroundRestricted(app) },
            "manufacturer" to Build.MANUFACTURER.orEmpty().lowercase(),
        )
    }

    private fun <T> probe(block: () -> T?): T? = try {
        block()
    } catch (error: Exception) {
        null
    }

    private fun callChannelOk(app: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val channel = IncomingCallRinger.ensureChannel(app) ?: return true
        return channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    private fun fullScreenOk(app: Context): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            app.getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
        } else {
            true
        }

    private fun batteryOptimized(app: Context): Boolean =
        !app.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(app.packageName)

    private fun backgroundRestricted(app: Context): Boolean? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return null
        if (app.getSystemService(ActivityManager::class.java).isBackgroundRestricted) return true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bucket = app.getSystemService(UsageStatsManager::class.java).appStandbyBucket
            if (bucket == UsageStatsManager.STANDBY_BUCKET_RESTRICTED) return true
        }
        return false
    }
}
