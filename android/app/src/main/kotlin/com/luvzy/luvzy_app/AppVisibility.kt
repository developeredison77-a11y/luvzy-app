package com.luvzy.luvzy_app

/** A call that is ringing right now, with the device-clock moment the ring ends. */
data class ActiveRing(val payload: IncomingCallPayload, val deadlineMs: Long)

/** Pure lock-screen rules, kept free of Android types for unit tests. */
object LockScreenPolicy {
    private const val SLACK_MS = 100L

    /**
     * Show over the keyguard only for a call launch, while it rings or is handed over, or while a
     * live call has its full call screen up. A minimized call (in-app window) never shows over the lock screen.
     */
    fun shouldShow(
        launchedForCall: Boolean,
        callInProgress: Boolean,
        callScreenVisible: Boolean,
        ringDeadlineMs: Long?,
        graceUntilMs: Long,
        now: Long,
    ): Boolean = launchedForCall &&
        ((callInProgress && callScreenVisible) || (ringDeadlineMs != null && ringDeadlineMs > now) || graceUntilMs > now)

    /** Delay until the next moment the answer can change on its own (ring end or grace end), or null. */
    fun nextRecheckDelayMs(ringDeadlineMs: Long?, graceUntilMs: Long, now: Long): Long? =
        listOfNotNull(ringDeadlineMs, graceUntilMs)
            .filter { it > now }
            .minOrNull()
            ?.let { it - now + SLACK_MS }
}

/**
 * Process-wide state shared by the messaging service, the receivers and
 * MainActivity: whether the Flutter UI is on screen and which call is ringing.
 */
object AppVisibility {
    /** True between MainActivity.onResume and onStop: Flutter owns the ring. */
    @Volatile var resumed: Boolean = false

    /** True while MainActivity's window has input focus (false with the shade down, in the app switcher, or unfocused split screen). */
    @Volatile var focused: Boolean = false

    /** Flutter owns the incoming ring only while resumed AND focused; otherwise a notification rings. */
    fun flutterOwnsRing(): Boolean = RingOwnership.flutterOwns(resumed, focused)

    /** The unhandled call that is ringing, natively or in the Flutter overlay. */
    @Volatile var pending: ActiveRing? = null

    /** Reported by Dart: a live call is running. */
    @Volatile var callInProgress: Boolean = false

    /** Reported by Dart: the full-screen call page is mounted (false while the call is minimized to the window). */
    @Volatile var callScreenVisible: Boolean = false

    /** MainActivity was launched from a call notification (answer or tap). */
    @Volatile var launchedForCall: Boolean = false

    /** Device-clock moment until which a call launch (Answer or tap) is still being handed to Dart. */
    @Volatile var launchGraceUntilMs: Long = 0L

    /**
     * Ends the launch hand-over window: the call screen is up, the ring was dismissed or the call
     * is over, so nothing may keep the activity over the lock screen any more.
     */
    fun endLaunchGrace() {
        launchGraceUntilMs = 0L
    }

    /**
     * The ring was dismissed (answered, declined, cancelled, expired). An answer is followed within
     * a moment by the live call screen, so the window is cut short instead of ended: a declined or
     * missed launch no longer keeps the app over the lock screen for the rest of the grace.
     */
    fun shortenLaunchGrace(now: Long, maxMs: Long) {
        if (launchGraceUntilMs > now + maxMs) launchGraceUntilMs = now + maxMs
    }

    /**
     * Set by the live MainActivity (onStart..onStop); invoked on the main thread when the
     * ring state changes from outside the activity so it can re-check its lock-screen flags.
     */
    @Volatile var onCallStateChanged: (() -> Unit)? = null

    private val main by lazy { android.os.Handler(android.os.Looper.getMainLooper()) }

    fun notifyCallStateChanged() {
        val listener = onCallStateChanged ?: return
        main.post { listener() }
    }

    fun clearPending(callId: String) {
        val current = pending
        if (current != null && current.payload.callId == callId) {
            pending = null
            notifyCallStateChanged()
        }
    }
}
