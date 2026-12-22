package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Test

class BatteryAdvicePolicyTest {
    @Test fun unknownStatesGiveNoAdvice() {
        assertEquals(emptySet<BatteryAdvice>(), BatteryAdvicePolicy.advice("google", null, null, null))
    }

    @Test fun optimizedOrRestrictedAdvisesUnrestricted() {
        assertEquals(setOf(BatteryAdvice.UNRESTRICT_BATTERY), BatteryAdvicePolicy.advice("google", true, null, null))
        assertEquals(setOf(BatteryAdvice.UNRESTRICT_BATTERY), BatteryAdvicePolicy.advice("google", false, true, null))
    }

    @Test fun fineStatesGiveNoAdvice() {
        assertEquals(emptySet<BatteryAdvice>(), BatteryAdvicePolicy.advice("google", false, false, false))
    }

    @Test fun powerSaveAdvice() {
        assertEquals(setOf(BatteryAdvice.POWER_SAVE_ON), BatteryAdvicePolicy.advice("xiaomi", false, false, true))
    }

    @Test fun samsungTipOnlyForSamsung() {
        assertEquals(setOf(BatteryAdvice.SAMSUNG_SLEEP_TIP), BatteryAdvicePolicy.advice("samsung", false, false, false))
        assertEquals(setOf(BatteryAdvice.SAMSUNG_SLEEP_TIP), BatteryAdvicePolicy.advice("Samsung", null, null, null))
        assertEquals(emptySet<BatteryAdvice>(), BatteryAdvicePolicy.advice("samsungx", null, null, null))
    }

    @Test fun combinesAdvice() {
        assertEquals(
            setOf(BatteryAdvice.UNRESTRICT_BATTERY, BatteryAdvice.POWER_SAVE_ON, BatteryAdvice.SAMSUNG_SLEEP_TIP),
            BatteryAdvicePolicy.advice("samsung", true, true, true),
        )
    }
}
