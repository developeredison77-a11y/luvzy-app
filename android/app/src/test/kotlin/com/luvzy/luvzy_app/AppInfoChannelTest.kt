package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AppInfoChannelTest {
    private val store = "https://play.google.com/store/apps/details?id=in.luvzy.app"

    @Test fun acceptsAndRebuildsTheCanonicalLink() {
        assertEquals(store, AppInfoChannel.canonicalStoreUrl(store))
        assertEquals(store, AppInfoChannel.canonicalStoreUrl("  HTTPS://PLAY.Google.com/store/apps/details?hl=en&id=in.luvzy.app#x "))
        assertTrue(AppInfoChannel.isPlayStoreUrl(store))
    }

    @Test fun rejectsHostTricks() {
        listOf(
            "https://evil.tld\\@play.google.com/store/apps/details?id=in.luvzy.app",
            "https://play.google.com\\@evil.tld/store/apps/details?id=in.luvzy.app",
            "https://user@play.google.com/store/apps/details?id=in.luvzy.app",
            "https://evil.tld@play.google.com/store/apps/details?id=in.luvzy.app",
            "https://play.google.com:444/store/apps/details?id=in.luvzy.app",
            "https://play.google.com:443/store/apps/details?id=in.luvzy.app",
            "https://play.google.com.evil.tld/store/apps/details?id=in.luvzy.app",
            "https://evilplay.google.com/store/apps/details?id=in.luvzy.app",
        ).forEach { assertNull(it, AppInfoChannel.canonicalStoreUrl(it)) }
    }

    @Test fun rejectsOtherSchemesPathsAndIds() {
        listOf(
            "http://play.google.com/store/apps/details?id=in.luvzy.app",
            "market://details?id=in.luvzy.app",
            "intent://play.google.com/store/apps/details?id=in.luvzy.app",
            "https://play.google.com/",
            "https://play.google.com/store/apps/details",
            "https://play.google.com/store/apps/details/x?id=in.luvzy.app",
            "https://play.google.com/store/search?id=in.luvzy.app",
            "https://play.google.com/store/apps/details?id=luvzy",
            "https://play.google.com/store/apps/details?id=in.luvzy.app&id=com.other.app",
            "https://play.google.com/store/apps/details?id=1in.luvzy.app",
            "https://play.google.com/store/apps/details?id=in.luvzy.app%2F..",
            "",
            "   ",
        ).forEach { assertNull(it, AppInfoChannel.canonicalStoreUrl(it)) }
        assertFalse(AppInfoChannel.isPlayStoreUrl(null))
    }
}
