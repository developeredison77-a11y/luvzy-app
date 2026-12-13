package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ImageSampleSizeTest {
    @Test fun smallImageNotScaled() {
        assertEquals(1, GeneralNotificationPoster.sampleSizeFor(800, 600))
    }

    @Test fun tallImageIsScaledByHeight() {
        val sample = GeneralNotificationPoster.sampleSizeFor(1000, 40_000)
        assertTrue(sample >= 32)
        assertTrue((1000L / sample) * (40_000L / sample) <= 1_500_000L)
    }

    @Test fun wideImageIsScaledByWidth() {
        assertEquals(4, GeneralNotificationPoster.sampleSizeFor(4000, 300))
    }

    @Test fun pixelCapAppliesBelowMaxSide() {
        val sample = GeneralNotificationPoster.sampleSizeFor(1280, 1280)
        assertTrue((1280L / sample) * (1280L / sample) <= 1_500_000L)
    }
}
