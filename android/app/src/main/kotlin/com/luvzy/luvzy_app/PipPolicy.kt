package com.luvzy.luvzy_app

import android.app.AppOpsManager

/** The buttons a PiP window can show. */
enum class PipControl { MIC, CAMERA, HANG_UP }

/** Pure Picture-in-Picture rules, kept free of Android types for unit tests. */
object PipPolicy {
    /**
     * Dismissing the PiP window (X or swipe) keeps the call running in the background with its
     * notification; only the explicit End action or the notification ends it.
     */
    const val END_CALL_ON_DISMISS = false

    /** The user can switch PiP off per app in system settings: that is AppOps "ignored" or "errored". */
    fun allowedByAppOps(mode: Int): Boolean =
        mode != AppOpsManager.MODE_ERRORED && mode != AppOpsManager.MODE_IGNORED

    /** Only a call that is ringing (outgoing) or live may enter PiP on its own. */
    fun shouldAutoEnter(supported: Boolean, allowed: Boolean, phase: CallPhase): Boolean =
        supported && allowed && (phase == CallPhase.RINGING || phase == CallPhase.ONGOING)

    /** Buttons for the window, limited to [max] but always keeping the hang-up button. */
    fun actions(snapshot: CallUiSnapshot, max: Int): List<PipControl> {
        if (snapshot.phase == CallPhase.NONE || snapshot.phase == CallPhase.ENDING || max <= 0) return emptyList()
        val all = if (snapshot.video) {
            listOf(PipControl.MIC, PipControl.CAMERA, PipControl.HANG_UP)
        } else {
            listOf(PipControl.MIC, PipControl.HANG_UP)
        }
        if (all.size <= max) return all
        return all.filter { it != PipControl.HANG_UP }.take(max - 1) + PipControl.HANG_UP
    }

    /** Idempotent target action a [control] button sends for the current [snapshot]. */
    fun controlAction(control: PipControl, snapshot: CallUiSnapshot): String = when (control) {
        PipControl.HANG_UP -> CallActions.HANG_UP
        PipControl.MIC -> if (snapshot.muted) CallActions.UNMUTE else CallActions.MUTE
        PipControl.CAMERA -> if (snapshot.cameraOff) CallActions.CAMERA_ON else CallActions.CAMERA_OFF
    }

    /**
     * One request code per target action, so a stale button (PendingIntent updated in place) always
     * sends what its label says. [base] separates the notification from the PiP window.
     */
    fun requestCode(base: Int, action: String): Int = base + when (action) {
        CallActions.HANG_UP -> 1
        CallActions.MUTE -> 2
        CallActions.UNMUTE -> 3
        CallActions.CAMERA_OFF -> 4
        CallActions.CAMERA_ON -> 5
        else -> 0
    }

    /** Re-enabling the microphone or camera must not work from the lock screen. */
    fun requiresAuthentication(action: String): Boolean =
        action == CallActions.UNMUTE || action == CallActions.CAMERA_ON

    /** Width and height of the PiP window: portrait for video, square for audio. */
    fun aspect(video: Boolean): Pair<Int, Int> = if (video) 9 to 16 else 1 to 1
}
