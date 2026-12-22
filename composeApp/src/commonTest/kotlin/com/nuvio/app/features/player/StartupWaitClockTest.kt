package com.nuvio.app.features.player

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlin.time.TestTimeSource

class StartupWaitClockTest {
    private val time = TestTimeSource()
    private val clock = StartupWaitClock(time)

    @Test
    fun `the wait carries over from finding a source to opening the player`() {
        clock.enter()
        time += 2.seconds
        clock.leave()
        time += 200.milliseconds
        clock.enter()

        assertEquals(800.milliseconds, clock.remaining(3.seconds))
    }

    @Test
    fun `overlapping screens during the transition share one wait`() {
        clock.enter()
        time += 1.seconds
        clock.enter()
        clock.leave()
        time += 1.seconds

        assertEquals(1.seconds, clock.remaining(3.seconds))
    }

    @Test
    fun `a later play starts a fresh wait`() {
        clock.enter()
        time += 5.seconds
        assertEquals(Duration.ZERO, clock.remaining(3.seconds))
        clock.leave()
        time += 10.seconds
        clock.enter()

        assertEquals(3.seconds, clock.remaining(3.seconds))
    }
}
