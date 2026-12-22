package com.luvzy.luvzy_app

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RingOwnershipTest {
    @Test fun flutterOwnsOnlyWhenResumedAndFocused() {
        assertTrue(RingOwnership.flutterOwns(resumed = true, focused = true))
        assertFalse(RingOwnership.flutterOwns(resumed = true, focused = false))
        assertFalse(RingOwnership.flutterOwns(resumed = false, focused = true))
        assertFalse(RingOwnership.flutterOwns(resumed = false, focused = false))
    }

    @Test fun handOffWhenFocusStaysLost() {
        assertTrue(RingOwnership.shouldHandOffOnFocusLoss(true, false, true, false, false))
    }

    @Test fun noHandOffWhenAnyConditionFails() {
        assertFalse(RingOwnership.shouldHandOffOnFocusLoss(true, true, true, false, false))
        assertFalse(RingOwnership.shouldHandOffOnFocusLoss(false, false, true, false, false))
        assertFalse(RingOwnership.shouldHandOffOnFocusLoss(true, false, false, false, false))
        assertFalse(RingOwnership.shouldHandOffOnFocusLoss(true, false, true, true, false))
        assertFalse(RingOwnership.shouldHandOffOnFocusLoss(true, false, true, false, true))
    }
}
