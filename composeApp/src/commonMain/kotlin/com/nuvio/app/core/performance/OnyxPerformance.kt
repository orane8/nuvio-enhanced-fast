package com.nuvio.app.core.performance

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlin.time.TimeSource

/** Local, in-memory diagnostics. Never stores playback URLs, titles, or credentials. */
internal data class OnyxSessionStats(
    val startupPreloadMs: Long? = null,
    val lastPlaybackStartMs: Long? = null,
    val successfulStarts: Int = 0,
    val failedStarts: Int = 0,
    val recoveries: Int = 0,
    val memoryWarnings: Int = 0,
)

internal data class SourceStats(val successes: Int = 0, val failures: Int = 0, val startMs: Long = 0) {
    fun adjustment(): Double {
        val count = successes + failures
        if (count < 2) return 0.0
        val reliability = (successes.toDouble() + 2) / (count + 4)
        val latency = if (successes == 0) 0.0 else (2.0 - startMs / 3000.0).coerceIn(-2.0, 2.0)
        return ((reliability - 0.5) * 12 + latency).coerceIn(-6.0, 6.0)
    }
}

internal object OnyxPerformance {
    private val session = MutableStateFlow(OnyxSessionStats())
    val stats = session.asStateFlow()
    private val sources = MutableStateFlow<Map<String, SourceStats>>(emptyMap())
    private val lastWarning = MutableStateFlow<kotlin.time.TimeMark?>(null)

    fun preload(ms: Long) = session.update { it.copy(startupPreloadMs = ms) }
    fun recovery() = session.update { it.copy(recoveries = it.recoveries + 1) }
    fun memoryWarning() {
        lastWarning.value = TimeSource.Monotonic.markNow()
        session.update { it.copy(memoryWarnings = it.memoryWarnings + 1) }
    }
    fun underMemoryPressure(): Boolean = lastWarning.value?.elapsedNow()?.inWholeMilliseconds?.let { it < 30_000 } == true

    fun sourceResult(provider: String?, startedMs: Long?) {
        session.update { old ->
            if (startedMs == null) old.copy(failedStarts = old.failedStarts + 1)
            else old.copy(lastPlaybackStartMs = startedMs, successfulStarts = old.successfulStarts + 1)
        }
        if (provider.isNullOrBlank()) return
        sources.update { old ->
            val previous = old[provider] ?: SourceStats()
            val updated = if (startedMs == null) previous.copy(failures = previous.failures + 1)
                else previous.copy(successes = previous.successes + 1,
                    startMs = if (previous.successes == 0) startedMs else (previous.startMs * 3 + startedMs) / 4)
            (old - provider + (provider to updated)).entries.toList().takeLast(64).associate { it.toPair() }
        }
    }

    fun sourceAdjustment(provider: String?): Double = provider?.let { sources.value[it]?.adjustment() } ?: 0.0

    /** Keep a small working set when scrolling fast or recovering from a memory warning. */
    fun prefetchCount(fast: Boolean, lowMemory: Boolean): Int =
        if (underMemoryPressure() || lowMemory) 2 else if (fast) 3 else 6
}
