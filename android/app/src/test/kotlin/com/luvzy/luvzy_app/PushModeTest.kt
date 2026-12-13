package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Test

class PushModeTest {
    @Test fun storedValuesRoundTrip() {
        assertEquals(PushMode.FID, PushMode.fromStored(PushMode.FID.stored))
        assertEquals(PushMode.TOKEN, PushMode.fromStored(PushMode.TOKEN.stored))
    }

    @Test fun unknownOrMissingDefaultsToFid() {
        assertEquals(PushMode.FID, PushMode.fromStored(null))
        assertEquals(PushMode.FID, PushMode.fromStored("garbage"))
    }
}
