package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class CallUiSnapshotTest {
    @Test fun parsesAnOngoingVideoCall() {
        val snapshot = CallUiSnapshot.fromMap(
            mapOf(
                "phase" to "ongoing",
                "video" to true,
                "muted" to true,
                "cameraOff" to false,
                "peerName" to "  Asha ",
                "ongoingSinceMs" to 1_700_000_000_000L,
            ),
        )
        assertEquals(CallPhase.ONGOING, snapshot.phase)
        assertTrue(snapshot.video)
        assertTrue(snapshot.muted)
        assertEquals("Asha", snapshot.peerName)
        assertEquals(1_700_000_000_000L, snapshot.ongoingSinceMs)
    }

    @Test fun acceptsIntegerTimestamps() {
        val snapshot = CallUiSnapshot.fromMap(mapOf("phase" to "ongoing", "ongoingSinceMs" to 12345))
        assertEquals(12345L, snapshot.ongoingSinceMs)
    }

    @Test fun ringingHasNoTimestamp() {
        val snapshot = CallUiSnapshot.fromMap(mapOf("phase" to "ringing", "peerName" to "Asha"))
        assertEquals(CallPhase.RINGING, snapshot.phase)
        assertNull(snapshot.ongoingSinceMs)
    }

    @Test fun badInputCollapsesToNone() {
        assertEquals(CallUiSnapshot.NONE, CallUiSnapshot.fromMap(null))
        assertEquals(CallUiSnapshot.NONE, CallUiSnapshot.fromMap(emptyMap<String, Any>()))
        assertEquals(CallUiSnapshot.NONE, CallUiSnapshot.fromMap(mapOf("phase" to 7)))
        assertEquals(CallUiSnapshot.NONE, CallUiSnapshot.fromMap(mapOf("phase" to "bogus", "video" to true)))
        assertEquals(CallUiSnapshot.NONE, CallUiSnapshot.fromMap(mapOf("phase" to "none")))
    }

    @Test fun wrongFieldTypesFallBackToDefaults() {
        val snapshot = CallUiSnapshot.fromMap(
            mapOf("phase" to "ongoing", "video" to "yes", "peerName" to 5, "ongoingSinceMs" to "soon"),
        )
        assertEquals(CallPhase.ONGOING, snapshot.phase)
        assertEquals(false, snapshot.video)
        assertEquals("", snapshot.peerName)
        assertNull(snapshot.ongoingSinceMs)
    }
}
