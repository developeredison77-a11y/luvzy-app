package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class IncomingCallPayloadTest {
    private fun incoming(vararg extra: Pair<String, String>) = mapOf(
        "type" to "call.incoming",
        "call_id" to "42",
        "call_type" to "video",
        "caller_name" to " Ria ",
        "ring_seconds" to "45",
        "decline_url" to "https://x.test/d?sig=1",
    ) + extra

    @Test fun parsesIncoming() {
        val p = IncomingCallPayload.parse(incoming())!!
        assertEquals("42", p.callId)
        assertTrue(p.isVideo)
        assertEquals("Ria", p.callerName)
        assertEquals(45, p.ringSeconds)
        assertEquals("https://x.test/d?sig=1", p.declineUrl)
    }

    @Test fun rejectsWrongTypeOrMissingId() {
        assertNull(IncomingCallPayload.parse(incoming("type" to "call.cancel")))
        assertNull(IncomingCallPayload.parse(incoming("call_id" to " ")))
    }

    @Test fun clampsAndDefaultsRingSeconds() {
        assertEquals(120, IncomingCallPayload.parse(incoming("ring_seconds" to "9999"))!!.ringSeconds)
        assertEquals(45, IncomingCallPayload.parse(incoming("ring_seconds" to "abc"))!!.ringSeconds)
        assertEquals(45, IncomingCallPayload.parse(incoming("ring_seconds" to "0"))!!.ringSeconds)
    }

    @Test fun audioIsDefaultAndBlankUrlIsNull() {
        val p = IncomingCallPayload.parse(incoming("call_type" to "audio", "decline_url" to ""))!!
        assertFalse(p.isVideo)
        assertNull(p.declineUrl)
    }

    @Test fun parsesRingExpiresAtMs() {
        assertNull(IncomingCallPayload.parse(incoming())!!.ringExpiresAtMs)
        assertEquals(1_766_000_000_000L, IncomingCallPayload.parse(incoming("ring_expires_at_ms" to " 1766000000000 "))!!.ringExpiresAtMs)
    }

    @Test fun badRingExpiresAtMsIsNull() {
        for (bad in listOf("abc", "0", "-5", "", "1.5", "99999999999999999999")) {
            assertNull(bad, IncomingCallPayload.parse(incoming("ring_expires_at_ms" to bad))!!.ringExpiresAtMs)
        }
    }

    @Test fun parsesCancel() {
        assertEquals("7", IncomingCallPayload.parseCancel(mapOf("type" to "call.cancel", "call_id" to "7")))
        assertNull(IncomingCallPayload.parseCancel(mapOf("type" to "call.incoming", "call_id" to "7")))
    }

    @Test fun declineUrlSchemes() {
        assertTrue(IncomingCallPayload.isAllowedDeclineUrl("https://a.test/x?s=1", false, "a.test"))
        assertFalse(IncomingCallPayload.isAllowedDeclineUrl("http://a.test/x", false, "a.test"))
        assertTrue(IncomingCallPayload.isAllowedDeclineUrl("http://a.test/x", true, "A.test"))
        assertFalse(IncomingCallPayload.isAllowedDeclineUrl("file:///a", true, "a"))
    }

    @Test fun declineUrlHostMustMatchApiHost() {
        assertFalse(IncomingCallPayload.isAllowedDeclineUrl("https://evil.test/x", false, "a.test"))
        assertFalse(IncomingCallPayload.isAllowedDeclineUrl("https://a.test.evil.test/x", false, "a.test"))
        assertFalse(IncomingCallPayload.isAllowedDeclineUrl("https://a.test@evil.test/x", false, "a.test"))
        assertFalse(IncomingCallPayload.isAllowedDeclineUrl("https://a.test/x", false, null))
        assertFalse(IncomingCallPayload.isAllowedDeclineUrl("https://a.test/x", false, " "))
    }

    @Test fun callIdArgAcceptsIntAndString() {
        assertEquals("42", IncomingCallPayload.callIdArg(42))
        assertEquals("42", IncomingCallPayload.callIdArg(" 42 "))
        assertEquals("9999999999", IncomingCallPayload.callIdArg(9999999999L))
        assertNull(IncomingCallPayload.callIdArg(null))
        assertNull(IncomingCallPayload.callIdArg(""))
    }
}
