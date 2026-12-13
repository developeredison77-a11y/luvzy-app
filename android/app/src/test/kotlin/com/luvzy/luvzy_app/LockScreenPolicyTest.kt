package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LockScreenPolicyTest {
    @Test fun neverShowsWithoutACallLaunch() {
        assertFalse(LockScreenPolicy.shouldShow(false, true, 9_000, 9_000, 1_000))
    }

    @Test fun showsWhileRingingInProgressOrGrace() {
        assertTrue(LockScreenPolicy.shouldShow(true, false, 2_000, 0, 1_000))
        assertTrue(LockScreenPolicy.shouldShow(true, true, null, 0, 1_000))
        assertTrue(LockScreenPolicy.shouldShow(true, false, null, 2_000, 1_000))
    }

    @Test fun hidesOnceRingAndGraceEnded() {
        assertFalse(LockScreenPolicy.shouldShow(true, false, 1_000, 1_000, 1_000))
        assertFalse(LockScreenPolicy.shouldShow(true, false, null, 0, 1_000))
    }

    @Test fun recheckIsAtTheEarliestFutureEnd() {
        assertEquals(1_100L, LockScreenPolicy.nextRecheckDelayMs(2_000, 5_000, 1_000))
        assertEquals(1_100L, LockScreenPolicy.nextRecheckDelayMs(null, 2_000, 1_000))
        assertEquals(4_100L, LockScreenPolicy.nextRecheckDelayMs(500, 5_000, 1_000))
        assertNull(LockScreenPolicy.nextRecheckDelayMs(null, 0, 1_000))
    }
}
