package com.luvzy.luvzy_app

import android.content.Context

/**
 * Which identifier feeds the registration channel: the Firebase installation id
 * (preferred) or the classic registration token (old Play Services fallback).
 */
enum class PushMode(val stored: String) {
    FID("fid"),
    TOKEN("token");

    companion object {
        private const val PREFS = "luvzy_push"
        private const val KEY = "mode"

        /** Unknown or missing values mean the preferred FID mode. */
        fun fromStored(value: String?): PushMode = values().firstOrNull { it.stored == value } ?: FID

        fun current(context: Context): PushMode =
            fromStored(context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null))

        fun save(context: Context, mode: PushMode) {
            context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(KEY, mode.stored).apply()
        }
    }
}
