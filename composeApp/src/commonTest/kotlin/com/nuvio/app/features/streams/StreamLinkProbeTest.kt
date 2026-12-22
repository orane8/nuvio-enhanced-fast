package com.nuvio.app.features.streams

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

@OptIn(ExperimentalCoroutinesApi::class)
class StreamLinkProbeTest {
    @Test
    fun `best ranked answer wins over a faster one`() = runTest {
        val picked = firstResponding(listOf("best" to 300L, "fast" to 50L)) { delay(it.second); true }
        assertEquals("best", picked?.first)
    }

    @Test
    fun `a slow host does not hold up a live one`() = runTest {
        val picked = firstResponding(listOf("slow" to 2_500L, "live" to 100L)) { delay(it.second); true }
        assertEquals("live", picked?.first)
        assertEquals(700L, currentTime)
    }

    @Test
    fun `dead hosts are skipped without waiting for the rest`() = runTest {
        val picked = firstResponding(listOf("dead" to 10L, "live" to 200L, "slow" to 2_000L)) {
            delay(it.second)
            it.first != "dead"
        }
        assertEquals("live", picked?.first)
        assertEquals(200L, currentTime)
    }

    @Test
    fun `nothing is picked when every host is dead`() = runTest {
        assertNull(firstResponding(listOf(1, 2, 3)) { false })
        assertNull(firstResponding(emptyList<Int>()) { true })
    }

    @Test
    fun `redirects resolve against the current link`() {
        assertEquals("https://b.test/x", StreamLinkProbe.resolveRedirect("https://a.test/v/1", "https://b.test/x"))
        assertEquals("https://a.test/x.mkv", StreamLinkProbe.resolveRedirect("https://a.test/v/1", "/x.mkv"))
    }
}
