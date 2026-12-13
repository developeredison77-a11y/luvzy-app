package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class HandledLedgerTest {
    @Test fun markedIdIsHandledUntilExpiry() {
        val ledger = HandledLedger()
        ledger.mark("a", 2_000, 1_000)
        assertTrue(ledger.isHandled("a", 1_500))
        assertFalse(ledger.isHandled("a", 2_000))
        assertFalse(ledger.isHandled("b", 1_500))
    }

    @Test fun roundTripPrunesExpired() {
        val ledger = HandledLedger()
        ledger.mark("a", 5_000, 1_000)
        ledger.mark("b|c", 1_500, 1_000)
        val restored = HandledLedger.fromSerialized(ledger.serialize(), 2_000)
        assertTrue(restored.isHandled("a", 2_000))
        assertFalse(restored.isHandled("b|c", 2_000))
        assertEquals(1, restored.serialize().size)
    }

    @Test fun laterExpiryWins() {
        val ledger = HandledLedger()
        ledger.mark("a", 5_000, 1_000)
        ledger.mark("a", 3_000, 1_000)
        assertTrue(ledger.isHandled("a", 4_000))
    }
}
