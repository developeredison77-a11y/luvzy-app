package com.luvzy.luvzy_app

import android.content.Context
import java.security.MessageDigest
import java.security.SecureRandom

/** Pure bounded one-time nonce set; free of Android types for unit tests. */
class NotificationNonceLedger(private val capacity: Int = MAX_ENTRIES) {
    private val entries = LinkedHashSet<String>()

    fun add(nonce: String) {
        entries.remove(nonce)
        entries.add(nonce)
        while (entries.size > capacity) entries.remove(entries.first())
    }

    /** True once per issued nonce: a match is removed so a replay fails. */
    fun consume(nonce: String?): Boolean {
        if (nonce.isNullOrEmpty()) return false
        val match = entries.firstOrNull { MessageDigest.isEqual(it.toByteArray(), nonce.toByteArray()) }
            ?: return false
        entries.remove(match)
        return true
    }

    fun serialize(): String = entries.joinToString(",")

    val size: Int get() = entries.size

    companion object {
        const val MAX_ENTRIES = 50

        fun fromSerialized(raw: String?, capacity: Int = MAX_ENTRIES): NotificationNonceLedger {
            val ledger = NotificationNonceLedger(capacity)
            raw?.split(',')?.filter { it.isNotEmpty() }?.forEach { ledger.add(it) }
            return ledger
        }
    }
}

/**
 * Random per-notification secret carried in the general notification's immutable PendingIntent.
 * MainActivity is exported, so an open action without a live, unused nonce is ignored.
 */
object NotificationNonceStore {
    private const val PREFS = "luvzy_notification_nonces"
    private const val KEY = "nonces"
    private val random = SecureRandom()

    @Synchronized
    fun issue(context: Context): String {
        val prefs = prefs(context)
        val ledger = NotificationNonceLedger.fromSerialized(prefs.getString(KEY, null))
        val nonce = newNonce()
        ledger.add(nonce)
        prefs.edit().putString(KEY, ledger.serialize()).apply()
        return nonce
    }

    @Synchronized
    fun consume(context: Context, nonce: String?): Boolean {
        val prefs = prefs(context)
        val ledger = NotificationNonceLedger.fromSerialized(prefs.getString(KEY, null))
        if (!ledger.consume(nonce)) return false
        prefs.edit().putString(KEY, ledger.serialize()).commit()
        return true
    }

    private fun newNonce(): String {
        val bytes = ByteArray(16)
        random.nextBytes(bytes)
        return bytes.joinToString("") { "%02x".format(it) }
    }

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
