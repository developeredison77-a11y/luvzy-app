package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class GeneralNotificationPayloadTest {
    private fun notif(vararg extra: Pair<String, String>) = mapOf(
        "kind" to "notif",
        "nid" to "7",
        "did" to "9",
        "t" to " New message ",
        "b" to "You have a new message",
        "img" to "",
        "link" to "/chats/12",
        "ch" to "luvzy_messages",
    ) + extra

    @Test fun parsesGeneralNotification() {
        val p = GeneralNotificationPayload.parse(notif())!!
        assertEquals("7", p.inboxId)
        assertEquals("9", p.deliveryId)
        assertEquals("New message", p.title)
        assertEquals("/chats/12", p.link)
        assertEquals(GeneralChannel.MESSAGES, p.channel)
        assertNull(p.imageUrl)
    }

    @Test fun ignoresCallsAndEmptyMessages() {
        assertNull(GeneralNotificationPayload.parse(mapOf("type" to "call.incoming", "call_id" to "1")))
        assertFalse(GeneralNotificationPayload.isGeneral(mapOf("type" to "call.cancel")))
        assertNull(GeneralNotificationPayload.parse(notif("t" to " ", "b" to "")))
    }

    @Test fun onlyHttpsImagesSurvive() {
        assertEquals("https://x.test/a.jpg", GeneralNotificationPayload.parse(notif("img" to "https://x.test/a.jpg"))!!.imageUrl)
        assertNull(GeneralNotificationPayload.parse(notif("img" to "http://x.test/a.jpg"))!!.imageUrl)
        assertNull(GeneralNotificationPayload.parse(notif("img" to "file:///sdcard/a.jpg"))!!.imageUrl)
        assertFalse(GeneralNotificationPayload.isHttps("https://x.test/a b.jpg"))
    }

    @Test fun badLinksAreDropped() {
        assertEquals("", GeneralNotificationPayload.parse(notif("link" to "https://evil.test/"))!!.link)
        assertEquals("", GeneralNotificationPayload.parse(notif("link" to "luvzy://open"))!!.link)
        assertEquals("", GeneralNotificationPayload.parse(notif("link" to "/a?b=c"))!!.link)
        assertEquals("/calls", GeneralNotificationPayload.parse(notif("link" to "/calls"))!!.link)
    }

    @Test fun unknownChannelFallsBackToAccount() {
        assertEquals(GeneralChannel.ACCOUNT, GeneralChannel.fromId("nope"))
        assertEquals(GeneralChannel.ACCOUNT, GeneralChannel.fromId(null))
        assertEquals(GeneralChannel.OFFERS, GeneralChannel.fromId("luvzy_offers"))
        assertTrue(GeneralChannel.MISSED_CALLS.important)
        assertFalse(GeneralChannel.OFFERS.important)
    }

    @Test fun systemDisplayAndHostPresenceTypes() {
        val plain = GeneralNotificationPayload.parse(notif())!!
        assertFalse(plain.showsInSystemBar)
        assertEquals("", plain.type)

        val offline = GeneralNotificationPayload.parse(
            notif("type" to "host_offline_alert", "display" to "system", "ch" to "luvzy_messages"),
        )!!
        assertTrue(offline.showsInSystemBar)
        assertEquals(GeneralChannel.ACCOUNT, offline.channel)

        val online = GeneralNotificationPayload.parse(
            notif("type" to "host_online_broadcast", "display" to "system", "ch" to "luvzy_offers"),
        )!!
        assertTrue(online.showsInSystemBar)
        assertEquals(GeneralChannel.HOSTS_ONLINE, online.channel)
        assertEquals("luvzy_hosts_online", online.channel.id)
        assertFalse(online.channel.important)

        assertFalse(GeneralNotificationPayload.parse(notif("display" to "inapp"))!!.showsInSystemBar)
    }
}
