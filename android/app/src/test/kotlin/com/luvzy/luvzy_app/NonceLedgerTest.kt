package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NonceLedgerTest {
    @Test fun issuedNonceVerifiesOnlyForItsCall() {
        val ledger = NonceLedger()
        val nonce = ledger.issue("a", 5_000, 1_000) { "n1" }
        assertTrue(ledger.verify("a", nonce, 2_000))
        assertFalse(ledger.verify("a", "other", 2_000))
        assertFalse(ledger.verify("b", nonce, 2_000))
        assertFalse(ledger.verify("a", null, 2_000))
        assertFalse(ledger.verify("a", "", 2_000))
    }

    @Test fun expiredNonceIsRejected() {
        val ledger = NonceLedger()
        ledger.issue("a", 5_000, 1_000) { "n1" }
        assertFalse(ledger.verify("a", "n1", 5_000))
    }

    @Test fun reissueKeepsTheSameNonce() {
        val ledger = NonceLedger()
        ledger.issue("a", 5_000, 1_000) { "n1" }
        assertEquals("n1", ledger.issue("a", 6_000, 2_000) { "n2" })
        assertTrue(ledger.verify("a", "n1", 5_500))
    }

    @Test fun survivesSerialization() {
        val ledger = NonceLedger()
        ledger.issue("a|b", 5_000, 1_000) { "n1" }
        ledger.issue("old", 1_500, 1_000) { "n2" }
        val restored = NonceLedger.fromSerialized(ledger.serialize(), 2_000)
        assertTrue(restored.verify("a|b", "n1", 2_000))
        assertFalse(restored.verify("old", "n2", 2_000))
    }
}
