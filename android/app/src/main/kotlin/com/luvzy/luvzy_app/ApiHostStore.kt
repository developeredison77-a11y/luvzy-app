package com.luvzy.luvzy_app

import android.content.Context

/**
 * The backend host Dart reported (`luvzy/push` `setApiHost` or the `apiHost`
 * argument of `register`). A decline URL is only POSTed to this host, so a
 * forged push cannot make the app call an arbitrary server.
 */
object ApiHostStore {
    private const val PREFS = "luvzy_push"
    private const val KEY = "api_host"

    fun get(context: Context): String? =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)

    fun set(context: Context, host: String) {
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY, host.trim().lowercase()).apply()
    }
}
