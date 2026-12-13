package com.luvzy.luvzy_app

import android.view.WindowManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ScreenCapturePolicyTest {
    @Test
    fun secureFlagIsFlagSecure() {
        assertEquals(WindowManager.LayoutParams.FLAG_SECURE, ScreenCapturePolicy.SECURE_FLAG)
    }

    @Test
    fun alwaysSecureWithNoOverride() {
        for (flags in listOf(0, 0x2000, 0x7fffffff, 0x80000)) {
            assertTrue(ScreenCapturePolicy.secured(flags) and ScreenCapturePolicy.SECURE_FLAG != 0)
        }
    }

    @Test
    fun keepsOtherFlags() {
        assertEquals(0x80000 or 0x2000, ScreenCapturePolicy.secured(0x80000))
    }
}
