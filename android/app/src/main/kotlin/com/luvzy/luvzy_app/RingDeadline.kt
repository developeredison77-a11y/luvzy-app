package com.luvzy.luvzy_app

/** Pure ring-deadline rule, free of Android types for unit tests. */
object RingDeadline {
    /** Floor after receipt, so a skewed device clock never ends a ring at once. */
    const val MIN_RING_MS = 5_000L

    /**
     * Device-clock moment the ring ends: the server expiry, clamped to between
     * receipt + 5 s and receipt + ringSeconds. No server expiry: receipt + ringSeconds.
     */
    fun compute(receiptMs: Long, ringSeconds: Int, serverExpiryMs: Long?): Long {
        val cap = receiptMs + ringSeconds * 1000L
        val expiry = serverExpiryMs ?: return cap
        val floor = minOf(receiptMs + MIN_RING_MS, cap)
        return expiry.coerceIn(floor, cap)
    }
}

/** Pure rule for who owns the incoming ring: the Flutter UI only while resumed AND focused. */
object RingOwnership {
    fun flutterOwns(resumed: Boolean, focused: Boolean): Boolean = resumed && focused

    /** Focus stayed lost after the debounce: hand the ring to the notification. */
    fun shouldHandOffOnFocusLoss(
        resumed: Boolean,
        focused: Boolean,
        hasPending: Boolean,
        callInProgress: Boolean,
        launchedForCall: Boolean,
    ): Boolean = resumed && !focused && hasPending && !callInProgress && !launchedForCall
}
