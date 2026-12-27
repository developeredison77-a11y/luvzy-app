package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LockScreenPolicyTest {
    @Test fun neverShowsWithoutACallLaunch() {
        assertFalse(LockScreenPolicy.shouldShow(false, true, true, 9_000, 9_000, 1_000))
    }

    @Test fun showsWhileRingingInProgressOrGrace() {
        assertTrue(LockScreenPolicy.shouldShow(true, false, false, 2_000, 0, 1_000))
        assertTrue(LockScreenPolicy.shouldShow(true, true, true, null, 0, 1_000))
        assertTrue(LockScreenPolicy.shouldShow(true, false, false, null, 2_000, 1_000))
    }

    @Test fun aMinimizedLiveCallNeverShowsOverTheLockScreen() {
        assertFalse(LockScreenPolicy.shouldShow(true, true, false, null, 0, 1_000))
        assertTrue(LockScreenPolicy.shouldShow(true, true, true, null, 0, 1_000))
    }

    @Test fun theCallScreenAloneNeverShowsWithoutACall() {
        assertFalse(LockScreenPolicy.shouldShow(true, false, true, null, 0, 1_000))
    }

    @Test fun hidesOnceRingAndGraceEnded() {
        assertFalse(LockScreenPolicy.shouldShow(true, false, false, 1_000, 1_000, 1_000))
        assertFalse(LockScreenPolicy.shouldShow(true, false, false, null, 0, 1_000))
    }

    @Test fun endingTheLaunchGraceHidesADeclinedOrEndedCallLaunch() {
        AppVisibility.launchGraceUntilMs = 16_000
        assertTrue(LockScreenPolicy.shouldShow(true, false, false, null, AppVisibility.launchGraceUntilMs, 1_000))
        AppVisibility.endLaunchGrace()
        assertEquals(0L, AppVisibility.launchGraceUntilMs)
        assertFalse(LockScreenPolicy.shouldShow(true, false, false, null, AppVisibility.launchGraceUntilMs, 1_000))
    }

    @Test fun endingTheGraceKeepsAVisibleLiveCallOnScreen() {
        AppVisibility.launchGraceUntilMs = 16_000
        AppVisibility.endLaunchGrace()
        assertTrue(LockScreenPolicy.shouldShow(true, true, true, null, AppVisibility.launchGraceUntilMs, 1_000))
        assertFalse(LockScreenPolicy.shouldShow(true, true, false, null, AppVisibility.launchGraceUntilMs, 1_000))
    }

    @Test fun aDismissedRingCutsTheGraceShortButNeverLongerThanItWas() {
        AppVisibility.launchGraceUntilMs = 16_000
        AppVisibility.shortenLaunchGrace(1_000, 3_000)
        assertEquals(4_000L, AppVisibility.launchGraceUntilMs)
        assertFalse(LockScreenPolicy.shouldShow(true, false, false, null, AppVisibility.launchGraceUntilMs, 4_000))
        AppVisibility.launchGraceUntilMs = 2_000
        AppVisibility.shortenLaunchGrace(1_000, 3_000)
        assertEquals(2_000L, AppVisibility.launchGraceUntilMs)
    }

    @Test fun recheckIsAtTheEarliestFutureEnd() {
        assertEquals(1_100L, LockScreenPolicy.nextRecheckDelayMs(2_000, 5_000, 1_000))
        assertEquals(1_100L, LockScreenPolicy.nextRecheckDelayMs(null, 2_000, 1_000))
        assertEquals(4_100L, LockScreenPolicy.nextRecheckDelayMs(500, 5_000, 1_000))
        assertNull(LockScreenPolicy.nextRecheckDelayMs(null, 0, 1_000))
    }
}
