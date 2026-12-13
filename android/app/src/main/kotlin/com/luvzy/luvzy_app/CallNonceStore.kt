package com.luvzy.luvzy_app

import android.content.Context
import java.security.MessageDigest
import java.security.SecureRandom

/** Pure bookkeeping for per-ring nonces; free of Android types for unit tests. */
class NonceLedger(private val entries: MutableMap<String, Pair<String, Long>> = mutableMapOf()) {
    /** Returns the live nonce for the call, or stores and returns a fresh one. */
    fun issue(callId: String, expiresAt: Long, now: Long, fresh: () -> String): String {
        prune(now)
        val existing = entries[callId]
        if (existing != null) {
            if (existing.second < expiresAt) entries[callId] = existing.first to expiresAt
            return existing.first
        }
        val nonce = fresh()
        entries[callId] = nonce to expiresAt
        return nonce
    }

    fun verify(callId: String, nonce: String?, now: Long): Boolean {
        if (nonce.isNullOrEmpty()) return false
        val entry = entries[callId] ?: return false
        if (entry.second <= now) return false
        return MessageDigest.isEqual(entry.first.toByteArray(), nonce.toByteArray())
    }

    fun prune(now: Long) {
        entries.entries.removeAll { it.value.second <= now }
    }

    fun serialize(): Set<String> = entries.map { "${it.value.second}|${it.value.first}|${it.key}" }.toSet()

    companion object {
        fun fromSerialized(values: Set<String>?, now: Long): NonceLedger {
            val ledger = NonceLedger()
            values?.forEach { raw ->
                val parts = raw.split('|', limit = 3)
                if (parts.size != 3) return@forEach
                val expiry = parts[0].toLongOrNull() ?: return@forEach
                if (expiry > now && parts[1].isNotEmpty() && parts[2].isNotEmpty()) {
                    ledger.entries[parts[2]] = parts[1] to expiry
                }
            }
            return ledger
        }
    }
}

/**
 * Random per-ring secret carried in the notification's immutable PendingIntents.
 * MainActivity is exported, so answer/show intents without it are ignored.
 */
object CallNonceStore {
    private const val PREFS = "luvzy_call_nonces"
    private const val KEY = "nonces"
    private val random = SecureRandom()

    @Synchronized
    fun issue(context: Context, callId: String, expiresAt: Long, now: Long = System.currentTimeMillis()): String {
        val prefs = prefs(context)
        val ledger = NonceLedger.fromSerialized(prefs.getStringSet(KEY, null), now)
        val nonce = ledger.issue(callId, expiresAt, now) { newNonce() }
        prefs.edit().putStringSet(KEY, ledger.serialize()).apply()
        return nonce
    }

    @Synchronized
    fun verify(context: Context, callId: String, nonce: String?, now: Long = System.currentTimeMillis()): Boolean =
        NonceLedger.fromSerialized(prefs(context).getStringSet(KEY, null), now).verify(callId, nonce, now)

    private fun newNonce(): String {
        val bytes = ByteArray(16)
        random.nextBytes(bytes)
        return bytes.joinToString("") { "%02x".format(it) }
    }

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
