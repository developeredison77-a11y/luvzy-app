package com.luvzy.luvzy_app

import android.content.Context
import android.content.SharedPreferences

/** Pure bookkeeping for handled call ids with expiry; free of Android types for unit tests. */
class HandledLedger(private val entries: MutableMap<String, Long> = mutableMapOf()) {
    fun isHandled(callId: String, now: Long): Boolean {
        val expiry = entries[callId] ?: return false
        return expiry > now
    }

    fun mark(callId: String, expiresAt: Long, now: Long) {
        prune(now)
        val existing = entries[callId]
        if (existing == null || existing < expiresAt) entries[callId] = expiresAt
    }

    fun prune(now: Long) {
        entries.entries.removeAll { it.value <= now }
    }

    fun serialize(): Set<String> = entries.map { "${it.value}|${it.key}" }.toSet()

    companion object {
        fun fromSerialized(values: Set<String>?, now: Long): HandledLedger {
            val ledger = HandledLedger()
            values?.forEach { raw ->
                val split = raw.indexOf('|')
                if (split <= 0) return@forEach
                val expiry = raw.substring(0, split).toLongOrNull() ?: return@forEach
                val id = raw.substring(split + 1)
                if (id.isNotEmpty() && expiry > now) ledger.entries[id] = expiry
            }
            return ledger
        }
    }
}

/**
 * Call ids that were answered, declined, cancelled or timed out, so a late or
 * duplicate push never rings again and a cancel that outruns its call still wins.
 */
object HandledCallStore {
    private const val PREFS = "luvzy_incoming_calls"
    private const val KEY = "handled"
    private const val HANDLED_TTL_MS = 5 * 60 * 1000L

    @Synchronized
    fun isHandled(context: Context, callId: String, now: Long = System.currentTimeMillis()): Boolean =
        load(prefs(context), now).isHandled(callId, now)

    @Synchronized
    fun markHandled(context: Context, callId: String, now: Long = System.currentTimeMillis()) {
        val prefs = prefs(context)
        val ledger = load(prefs, now)
        ledger.mark(callId, now + HANDLED_TTL_MS, now)
        prefs.edit().putStringSet(KEY, ledger.serialize()).apply()
    }

    private fun load(prefs: SharedPreferences, now: Long): HandledLedger =
        HandledLedger.fromSerialized(prefs.getStringSet(KEY, null), now)

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
