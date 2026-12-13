package com.luvzy.luvzy_app

import android.app.Activity
import android.os.Build
import android.view.WindowManager

/**
 * Screenshots, screen recording and Recents thumbnails are blocked on every screen of every
 * build type through FLAG_SECURE. There is no override and no debuggable exception.
 */
object ScreenCapturePolicy {
    const val SECURE_FLAG = WindowManager.LayoutParams.FLAG_SECURE

    /** Window flags with FLAG_SECURE always set. */
    fun secured(flags: Int): Int = flags or SECURE_FLAG

    fun apply(activity: Activity) {
        val window = activity.window ?: return
        window.addFlags(SECURE_FLAG)
        if (Build.VERSION.SDK_INT >= 33) activity.setRecentsScreenshotEnabled(false)
    }
}
