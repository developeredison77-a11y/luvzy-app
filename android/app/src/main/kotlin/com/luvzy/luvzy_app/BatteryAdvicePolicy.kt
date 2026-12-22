package com.luvzy.luvzy_app

enum class BatteryAdvice { UNRESTRICT_BATTERY, POWER_SAVE_ON, SAMSUNG_SLEEP_TIP }

/** Pure advice rules for call reliability. Unknown (null) states never produce advice. */
object BatteryAdvicePolicy {
    fun advice(
        manufacturer: String,
        optimized: Boolean?,
        restricted: Boolean?,
        powerSave: Boolean?,
    ): Set<BatteryAdvice> = buildSet {
        if (optimized == true || restricted == true) add(BatteryAdvice.UNRESTRICT_BATTERY)
        if (powerSave == true) add(BatteryAdvice.POWER_SAVE_ON)
        if (manufacturer.trim().equals("samsung", ignoreCase = true)) add(BatteryAdvice.SAMSUNG_SLEEP_TIP)
    }
}
