package com.luvzy.luvzy_app

import android.app.Activity
import android.app.Application
import android.os.Bundle

/** Puts FLAG_SECURE on every activity of the process, including SDK and plugin activities. */
class LuvzyApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        registerActivityLifecycleCallbacks(object : ActivityLifecycleCallbacks {
            override fun onActivityPreCreated(activity: Activity, savedInstanceState: Bundle?) =
                ScreenCapturePolicy.apply(activity)

            override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) =
                ScreenCapturePolicy.apply(activity)

            override fun onActivityStarted(activity: Activity) = ScreenCapturePolicy.apply(activity)
            override fun onActivityResumed(activity: Activity) = ScreenCapturePolicy.apply(activity)
            override fun onActivityPaused(activity: Activity) {}
            override fun onActivityStopped(activity: Activity) {}
            override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}
            override fun onActivityDestroyed(activity: Activity) {}
        })
    }
}
