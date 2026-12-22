package com.nuvio.app.features.watchprogress

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

@OptIn(ExperimentalCoroutinesApi::class)
class ContinueWatchingRemovalTest {
    private val removed = mutableListOf<String>()

    @Test
    fun `a removal is hidden at once and deleted after the undo time`() = runTest {
        val queue = ContinueWatchingRemovalQueue(backgroundScope)
        queue.remove("a", "a") { removed += "a" }
        assertEquals(setOf("a"), queue.hiddenKeys.value)
        advanceTimeBy(4_900)
        assertEquals(emptyList(), removed)
        advanceTimeBy(200)
        assertEquals(listOf("a"), removed)
        advanceTimeBy(2_100)
        assertEquals(emptySet(), queue.hiddenKeys.value)
    }

    @Test
    fun `undo and playing the title both keep it`() = runTest {
        val queue = ContinueWatchingRemovalQueue(backgroundScope)
        queue.remove("a", "a") { removed += "a" }
        queue.undo("a")
        assertEquals(emptySet(), queue.hiddenKeys.value)
        queue.remove("b", "b") { removed += "b" }
        queue.keepIfPlaying("b")
        advanceTimeBy(20_000)
        assertEquals(emptyList(), removed)
        assertEquals(emptySet(), queue.hiddenKeys.value)
    }

    @Test
    fun `a second removal finishes the first one`() = runTest {
        val queue = ContinueWatchingRemovalQueue(backgroundScope)
        queue.remove("a", "a") { removed += "a" }
        queue.remove("b", "b") { removed += "b" }
        assertEquals(listOf("a"), removed)
        queue.undo("b")
        advanceTimeBy(20_000)
        assertEquals(listOf("a"), removed)
        assertEquals(emptySet(), queue.hiddenKeys.value)
    }
}
