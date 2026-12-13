package com.luvzy.luvzy_app

import android.media.AudioManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RingSessionTest {
    private class FakePlayer : RingPlayer {
        var starts = 0
        var stops = 0
        override fun start() { starts++ }
        override fun stop() { stops++ }
    }

    @Test fun startsOncePerCallIdFromPushAndRealtime() {
        val player = FakePlayer()
        val session = RingSession(player)
        assertTrue(session.start("5", 10_000, 1_000))
        assertFalse(session.start("5", 10_000, 1_500))
        assertEquals(1, player.starts)
    }

    @Test fun expiredCallNeverStarts() {
        val player = FakePlayer()
        assertFalse(RingSession(player).start("5", 1_000, 1_000))
        assertEquals(0, player.starts)
    }

    @Test fun stopsOnTerminalEventAndIgnoresOtherCalls() {
        val player = FakePlayer()
        val session = RingSession(player)
        session.start("5", 10_000, 1_000)
        assertFalse(session.stop("6"))
        assertTrue(session.stop("5"))
        assertFalse(session.stop("5"))
        assertEquals(1, player.stops)
        assertFalse(session.isActive("5"))
    }

    @Test fun newCallReplacesTheOldRing() {
        val player = FakePlayer()
        val session = RingSession(player)
        session.start("5", 10_000, 1_000)
        assertTrue(session.start("6", 10_000, 1_000))
        assertEquals(2, player.starts)
        assertEquals(1, player.stops)
    }

    @Test fun sameCallCanRingAgainAfterItWasStopped() {
        val player = FakePlayer()
        val session = RingSession(player)
        session.start("5", 10_000, 1_000)
        session.stop("5")
        assertTrue(session.start("5", 10_000, 2_000))
        assertEquals(2, player.starts)
    }

    @Test fun ringerModeDecidesSoundAndVibration() {
        assertEquals(RingPlan(true, true), RingPlan.forRingerMode(AudioManager.RINGER_MODE_NORMAL))
        assertEquals(RingPlan(false, true), RingPlan.forRingerMode(AudioManager.RINGER_MODE_VIBRATE))
        assertEquals(RingPlan(false, false), RingPlan.forRingerMode(AudioManager.RINGER_MODE_SILENT))
    }
}
