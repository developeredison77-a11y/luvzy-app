package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PlayBillingMappingTest {
    @Test fun mapsPurchaseStates() {
        assertEquals("purchased", PlayBillingMapping.purchaseState(1))
        assertEquals("pending", PlayBillingMapping.purchaseState(2))
        assertEquals("unspecified", PlayBillingMapping.purchaseState(0))
        assertEquals("unspecified", PlayBillingMapping.purchaseState(99))
    }

    @Test fun mapsPurchaseFields() {
        val m = PlayBillingMapping.purchase("tok", listOf("coins_a"), "GPA.1", 1, false, "acc", "lvz_cp_7")
        assertEquals("tok", m["purchaseToken"])
        assertEquals(listOf("coins_a"), m["productIds"])
        assertEquals("GPA.1", m["orderId"])
        assertEquals("purchased", m["purchaseState"])
        assertEquals(false, m["isAcknowledged"])
        assertEquals("acc", m["obfuscatedAccountId"])
        assertEquals("lvz_cp_7", m["obfuscatedProfileId"])
        assertEquals(7, m.size)
    }

    @Test fun keepsNullOrderAndIdentifiers() {
        val m = PlayBillingMapping.purchase("tok", emptyList(), null, 2, true, null, null)
        assertNull(m["orderId"])
        assertNull(m["obfuscatedAccountId"])
        assertNull(m["obfuscatedProfileId"])
        assertEquals("pending", m["purchaseState"])
        assertEquals(true, m["isAcknowledged"])
        assertTrue(m.containsKey("orderId"))
    }

    @Test fun mapsProduct() {
        val m = PlayBillingMapping.product("coins_a", "₹199.00", 199_000_000L, "INR")
        assertEquals("coins_a", m["productId"])
        assertEquals("₹199.00", m["formattedPrice"])
        assertEquals(199_000_000L, m["priceMicros"])
        assertEquals("INR", m["currencyCode"])
    }

    @Test fun buildsEvents() {
        val u = PlayBillingMapping.userChoice("ext", listOf("a", "b"))
        assertEquals("userChoice", u["type"])
        assertEquals("ext", u["externalTransactionToken"])
        assertEquals(listOf("a", "b"), u["productIds"])
        val p = PlayBillingMapping.purchasesEvent(0, emptyList())
        assertEquals("purchases", p["type"])
        assertEquals(0, p["responseCode"])
        assertEquals(emptyList<Any>(), p["purchases"])
    }
}
