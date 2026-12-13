package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NotificationNonceLedgerTest {
    @Test fun nonceConsumesOnce() {
        val ledger = NotificationNonceLedger()
        ledger.add("n1")
        assertTrue(ledger.consume("n1"))
        assertFalse(ledger.consume("n1"))
    }

    @Test fun missingOrUnknownNonceRejected() {
        val ledger = NotificationNonceLedger()
        ledger.add("n1")
        assertFalse(ledger.consume(null))
        assertFalse(ledger.consume(""))
        assertFalse(ledger.consume("other"))
        assertTrue(ledger.consume("n1"))
    }

    @Test fun oldestEvictedAtCapacity() {
        val ledger = NotificationNonceLedger(3)
        listOf("a", "b", "c", "d").forEach { ledger.add(it) }
        assertEquals(3, ledger.size)
        assertFalse(ledger.consume("a"))
        assertTrue(ledger.consume("d"))
    }

    @Test fun serializationRoundTripKeepsOrderAndBound() {
        val ledger = NotificationNonceLedger(3)
        listOf("a", "b", "c").forEach { ledger.add(it) }
        val restored = NotificationNonceLedger.fromSerialized(ledger.serialize(), 3)
        restored.add("d")
        assertFalse(restored.consume("a"))
        assertTrue(restored.consume("b"))
        assertTrue(NotificationNonceLedger.fromSerialized(null).serialize().isEmpty())
    }
}
