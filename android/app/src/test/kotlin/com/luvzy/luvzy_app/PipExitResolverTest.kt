package com.luvzy.luvzy_app

import org.junit.Assert.assertEquals
import org.junit.Test

class PipExitResolverTest {
    @Test fun exitReportedAfterStopIsADismissal() {
        assertEquals(PipExitOutcome.DISMISSED, PipExitResolver.resolve(PipExitEvent.MODE_EXITED, started = false))
    }

    @Test fun exitReportedWhileStartedWaitsForResume() {
        assertEquals(PipExitOutcome.WAIT, PipExitResolver.resolve(PipExitEvent.MODE_EXITED, started = true))
        assertEquals(PipExitOutcome.EXPANDED, PipExitResolver.resolve(PipExitEvent.RESUMED, started = true))
    }

    @Test fun stopWhileWaitingIsADismissal() {
        assertEquals(PipExitOutcome.DISMISSED, PipExitResolver.resolve(PipExitEvent.STOPPED, started = false))
    }

    @Test fun settleTimeoutDependsOnStartedState() {
        assertEquals(PipExitOutcome.EXPANDED, PipExitResolver.resolve(PipExitEvent.SETTLE_TIMEOUT, started = true))
        assertEquals(PipExitOutcome.DISMISSED, PipExitResolver.resolve(PipExitEvent.SETTLE_TIMEOUT, started = false))
    }
}
