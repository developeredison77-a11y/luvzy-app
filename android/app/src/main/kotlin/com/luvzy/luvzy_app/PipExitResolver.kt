package com.luvzy.luvzy_app

/** What the activity saw while the PiP window went away. */
enum class PipExitEvent { MODE_EXITED, RESUMED, STOPPED, SETTLE_TIMEOUT }

/** WAIT: not decided yet. EXPANDED: back to full screen. DISMISSED: window closed (X or swipe). */
enum class PipExitOutcome { WAIT, EXPANDED, DISMISSED }

/**
 * Pure decision for leaving PiP, kept free of Android types for unit tests. AOSP stops the
 * activity BEFORE it reports `onPictureInPictureModeChanged(false)` when the window is
 * dismissed, so an exit report that arrives while the activity is not started is already a dismissal.
 * Expanding resumes the activity after the report.
 */
object PipExitResolver {
    fun resolve(event: PipExitEvent, started: Boolean): PipExitOutcome = when (event) {
        PipExitEvent.MODE_EXITED -> if (started) PipExitOutcome.WAIT else PipExitOutcome.DISMISSED
        PipExitEvent.RESUMED -> PipExitOutcome.EXPANDED
        PipExitEvent.STOPPED -> PipExitOutcome.DISMISSED
        // Some versions skip onResume on expand: an activity that is still started is expanded.
        PipExitEvent.SETTLE_TIMEOUT -> if (started) PipExitOutcome.EXPANDED else PipExitOutcome.DISMISSED
    }
}
