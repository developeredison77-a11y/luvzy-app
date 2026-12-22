package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Test

class RingDeadlineTest {
    private val receipt = 1_000_000L

    @Test fun noServerExpiryUsesRingSeconds() {
        assertEquals(receipt + 45_000, RingDeadline.compute(receipt, 45, null))
    }

    @Test fun earlierServerExpiryWins() {
        assertEquals(receipt + 20_000, RingDeadline.compute(receipt, 45, receipt + 20_000))
    }

    @Test fun laterServerExpiryIsCappedToRingSeconds() {
        assertEquals(receipt + 45_000, RingDeadline.compute(receipt, 45, receipt + 300_000))
    }

    @Test fun pastOrSkewedExpiryKeepsFiveSecondFloor() {
        assertEquals(receipt + 5_000, RingDeadline.compute(receipt, 45, receipt - 60_000))
        assertEquals(receipt + 5_000, RingDeadline.compute(receipt, 45, receipt + 1_000))
    }

    @Test fun shortRingSecondsNeverThrows() {
        assertEquals(receipt + 2_000, RingDeadline.compute(receipt, 2, receipt - 10))
        assertEquals(receipt + 1_000, RingDeadline.compute(receipt, 1, receipt + 9_000))
    }
}
