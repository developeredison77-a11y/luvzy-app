package com.luvzy.luvzy_app

import android.app.AppOpsManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PipPolicyTest {
    private fun snap(
        phase: CallPhase = CallPhase.ONGOING,
        video: Boolean = false,
        muted: Boolean = false,
        cameraOff: Boolean = false,
    ) = CallUiSnapshot(phase, video, muted, cameraOff, "Asha", null)

    @Test fun autoEnterOnlyWhenRingingOrOngoing() {
        assertTrue(PipPolicy.shouldAutoEnter(true, true, CallPhase.RINGING))
        assertTrue(PipPolicy.shouldAutoEnter(true, true, CallPhase.ONGOING))
        assertFalse(PipPolicy.shouldAutoEnter(true, true, CallPhase.ENDING))
        assertFalse(PipPolicy.shouldAutoEnter(true, true, CallPhase.NONE))
    }

    @Test fun autoEnterNeedsSupportAndPermissionFromDart() {
        assertFalse(PipPolicy.shouldAutoEnter(false, true, CallPhase.ONGOING))
        assertFalse(PipPolicy.shouldAutoEnter(true, false, CallPhase.ONGOING))
    }

    @Test fun appOpsIgnoredOrErroredMeansPipIsOff() {
        assertTrue(PipPolicy.allowedByAppOps(AppOpsManager.MODE_ALLOWED))
        assertFalse(PipPolicy.allowedByAppOps(AppOpsManager.MODE_IGNORED))
        assertFalse(PipPolicy.allowedByAppOps(AppOpsManager.MODE_ERRORED))
    }

    @Test fun videoActionsAreMicCameraHangUp() {
        assertEquals(
            listOf(PipControl.MIC, PipControl.CAMERA, PipControl.HANG_UP),
            PipPolicy.actions(snap(video = true), 3),
        )
    }

    @Test fun audioActionsAreMicHangUp() {
        assertEquals(listOf(PipControl.MIC, PipControl.HANG_UP), PipPolicy.actions(snap(), 3))
    }

    @Test fun noActionsWhenEndingOrNone() {
        assertTrue(PipPolicy.actions(snap(phase = CallPhase.ENDING, video = true), 3).isEmpty())
        assertTrue(PipPolicy.actions(CallUiSnapshot.NONE, 3).isEmpty())
    }

    @Test fun truncationKeepsHangUp() {
        assertEquals(
            listOf(PipControl.MIC, PipControl.HANG_UP),
            PipPolicy.actions(snap(video = true), 2),
        )
        assertEquals(listOf(PipControl.HANG_UP), PipPolicy.actions(snap(video = true), 1))
        assertTrue(PipPolicy.actions(snap(video = true), 0).isEmpty())
    }

    @Test fun controlActionsAreIdempotentTargets() {
        assertEquals(CallActions.MUTE, PipPolicy.controlAction(PipControl.MIC, snap(muted = false)))
        assertEquals(CallActions.UNMUTE, PipPolicy.controlAction(PipControl.MIC, snap(muted = true)))
        assertEquals(CallActions.CAMERA_OFF, PipPolicy.controlAction(PipControl.CAMERA, snap(video = true)))
        assertEquals(
            CallActions.CAMERA_ON,
            PipPolicy.controlAction(PipControl.CAMERA, snap(video = true, cameraOff = true)),
        )
        assertEquals(CallActions.HANG_UP, PipPolicy.controlAction(PipControl.HANG_UP, snap()))
    }

    @Test fun everyTargetActionHasItsOwnRequestCode() {
        val codes = CallActions.all.map { PipPolicy.requestCode(5100, it) }
        assertEquals(CallActions.all.size, codes.toSet().size)
        assertTrue(codes.none { it == 5100 })
        assertTrue(CallActions.all.map { PipPolicy.requestCode(5110, it) }.intersect(codes.toSet()).isEmpty())
    }

    @Test fun onlyReEnablingMicAndCameraNeedsAuthentication() {
        assertTrue(PipPolicy.requiresAuthentication(CallActions.UNMUTE))
        assertTrue(PipPolicy.requiresAuthentication(CallActions.CAMERA_ON))
        assertFalse(PipPolicy.requiresAuthentication(CallActions.MUTE))
        assertFalse(PipPolicy.requiresAuthentication(CallActions.CAMERA_OFF))
        assertFalse(PipPolicy.requiresAuthentication(CallActions.HANG_UP))
    }

    @Test fun aspectIsPortraitForVideoAndSquareForAudio() {
        assertEquals(9 to 16, PipPolicy.aspect(true))
        assertEquals(1 to 1, PipPolicy.aspect(false))
    }

    @Test fun dismissingPipKeepsTheCallRunning() {
        assertFalse(PipPolicy.END_CALL_ON_DISMISS)
    }
}
