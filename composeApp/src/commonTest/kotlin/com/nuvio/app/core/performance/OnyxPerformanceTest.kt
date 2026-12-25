package com.nuvio.app.core.performance

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class OnyxPerformanceTest {
    @Test fun unfamiliarSourceDoesNotChangeRanking() {
        assertEquals(0.0, SourceStats(successes = 1, startMs = 100).adjustment())
    }
    @Test fun reliableSourceRanksAboveRepeatedFailures() {
        assertTrue(SourceStats(successes = 8, startMs = 500).adjustment() >
            SourceStats(failures = 8).adjustment())
    }
    @Test fun adjustmentIsBounded() {
        assertTrue(SourceStats(successes = 100, startMs = 1).adjustment() <= 6)
        assertTrue(SourceStats(failures = 100).adjustment() >= -6)
    }
    @Test fun lowMemoryPrefetchLimit() {
        assertEquals(2, OnyxPerformance.prefetchCount(fast = true, lowMemory = true))
    }
}
