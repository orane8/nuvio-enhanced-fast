package com.nuvio.app.features.streams

import com.nuvio.app.core.logging.InAppLogger
import com.nuvio.app.core.network.createApiHttpClient
import io.ktor.client.plugins.timeout
import io.ktor.client.request.get
import io.ktor.client.request.header
import io.ktor.client.statement.bodyAsChannel
import io.ktor.utils.io.readAvailable
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.time.Clock
import kotlin.time.TimeSource

internal data class HttpStreamProbeResult(
    val originalUrl: String,
    val resolvedUrl: String,
    val ttfbMs: Long,
    val bytesPerSecond: Long,
    val isReachable: Boolean,
    val probedAtMs: Long,
)

/**
 * Quietly speed-tests the top direct HTTP(S) stream candidates in the background with a tiny
 * range GET (first 64 KB, 2.5s timeout) so Instant Play can prefer the fastest live host and
 * pass the already-resolved final redirect URL to mpv. Never blocks Play.
 */
internal object HttpStreamSpeedProber {
    private const val PROBE_TTL_MS = 5 * 60 * 1_000L
    private const val MAX_CACHE_ENTRIES = 64
    private const val MAX_CANDIDATES_TO_PROBE = 5
    private const val PROBE_TIMEOUT_MS = 2_500L
    private const val PROBE_RANGE_BYTES = 65_535
    private const val DEFAULT_USER_AGENT = "Lavf/62.12.102"

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val client by lazy { createApiHttpClient() }
    private val permits = Semaphore(4)
    private val mutex = Mutex()
    private val cache = LinkedHashMap<String, HttpStreamProbeResult>()
    private val inFlight = mutableSetOf<String>()

    fun isEligibleDirectHttpStream(stream: StreamItem): Boolean {
        val url = stream.directPlaybackUrl ?: return false
        if (!url.startsWith("http://", ignoreCase = true) && !url.startsWith("https://", ignoreCase = true)) {
            return false
        }
        if (!stream.infoHash.isNullOrBlank()) return false
        if (!stream.nzbUrl.isNullOrBlank()) return false
        if (stream.debridResolved) return false
        if (stream.serverTarget != null) return false
        if (stream.addonId == DOWNLOADED_ADDON_ID) return false
        return true
    }

    fun probeInBackground(streams: List<StreamItem>) {
        val candidates = streams
            .asSequence()
            .filter(::isEligibleDirectHttpStream)
            .distinctBy { it.directPlaybackUrl }
            .take(MAX_CANDIDATES_TO_PROBE)
            .toList()
        if (candidates.isEmpty()) return

        val nowMs = Clock.System.now().toEpochMilliseconds()
        candidates.forEach { stream ->
            val url = stream.directPlaybackUrl ?: return@forEach
            scope.launch {
                val shouldProbe = mutex.withLock {
                    val existing = cache[url]
                    if (existing != null && nowMs - existing.probedAtMs < PROBE_TTL_MS) {
                        false
                    } else if (url in inFlight) {
                        false
                    } else {
                        inFlight += url
                        true
                    }
                }
                if (!shouldProbe) return@launch

                try {
                    val result = permits.withPermit {
                        probeSingle(url, stream.behaviorHints.proxyHeaders?.request.orEmpty())
                    }
                    mutex.withLock {
                        cache[url] = result
                        while (cache.size > MAX_CACHE_ENTRIES) {
                            cache.remove(cache.keys.first())
                        }
                    }
                    InAppLogger.debug(
                        "Streams/SpeedProbe",
                        "probed reachable=${result.isReachable} ttfb=${result.ttfbMs}ms " +
                            "bps=${result.bytesPerSecond} redirected=${result.resolvedUrl != url} " +
                            "url=${InAppLogger.redactUrl(url)}",
                    )
                } finally {
                    mutex.withLock { inFlight -= url }
                }
            }
        }
    }

    /**
     * Non-blocking: uses any already-completed probe results to prefer faster reachable hosts
     * among the top candidates and substitutes resolved redirect URLs so mpv skips redirect hops.
     */
    fun reachableResolvedUrl(stream: StreamItem): String? {
        val original = stream.directPlaybackUrl ?: return null
        val probe = synchronizedSnapshot(Clock.System.now().toEpochMilliseconds())[original] ?: return null
        if (!probe.isReachable) return null
        return probe.resolvedUrl.ifBlank { original }
    }

    fun rankWithProbes(candidates: List<StreamItem>): List<StreamItem> {
        if (candidates.isEmpty()) return candidates
        val nowMs = Clock.System.now().toEpochMilliseconds()
        val snapshot = synchronizedSnapshot(nowMs)
        if (snapshot.isEmpty()) return candidates

        val topCount = minOf(MAX_CANDIDATES_TO_PROBE, candidates.size)
        val head = candidates.take(topCount)
        val tail = candidates.drop(topCount)

        val anyProbedInHead = head.any { it.directPlaybackUrl?.let(snapshot::containsKey) == true }
        if (!anyProbedInHead) {
            return candidates.map { it.withResolvedUrl(snapshot) }
        }

        val rankedHead = head.withIndex()
            .sortedWith(
                compareBy<IndexedValue<StreamItem>> { (_, stream) ->
                    val probe = stream.directPlaybackUrl?.let(snapshot::get)
                    when {
                        probe == null -> 1 // unprobed stays neutral behind known fast live hosts
                        probe.isReachable -> 0
                        else -> 2 // known dead/timed-out goes last
                    }
                }.thenBy { (_, stream) ->
                    val probe = stream.directPlaybackUrl?.let(snapshot::get)
                    if (probe != null && probe.isReachable) probe.ttfbMs else Long.MAX_VALUE
                }.thenBy { it.index },
            )
            .map { it.value.withResolvedUrl(snapshot) }

        return rankedHead + tail.map { it.withResolvedUrl(snapshot) }
    }

    private fun StreamItem.withResolvedUrl(snapshot: Map<String, HttpStreamProbeResult>): StreamItem {
        val original = directPlaybackUrl ?: return this
        val probe = snapshot[original] ?: return this
        if (!probe.isReachable || probe.resolvedUrl.isBlank() || probe.resolvedUrl == original) return this
        return copy(url = probe.resolvedUrl)
    }

    private fun synchronizedSnapshot(nowMs: Long): Map<String, HttpStreamProbeResult> {
        // Best-effort non-blocking read of fresh entries
        return runCatching {
            cache.entries
                .filter { nowMs - it.value.probedAtMs < PROBE_TTL_MS }
                .associate { it.key to it.value }
        }.getOrDefault(emptyMap())
    }

    private suspend fun probeSingle(
        url: String,
        requestHeaders: Map<String, String>,
    ): HttpStreamProbeResult {
        val started = TimeSource.Monotonic.markNow()
        val nowMs = Clock.System.now().toEpochMilliseconds()
        val result = withTimeoutOrNull(PROBE_TIMEOUT_MS) {
            runCatching {
                val response = client.get(url) {
                    timeout {
                        requestTimeoutMillis = PROBE_TIMEOUT_MS
                        connectTimeoutMillis = 2_000L
                        socketTimeoutMillis = PROBE_TIMEOUT_MS
                    }
                    header("Range", "bytes=0-$PROBE_RANGE_BYTES")
                    var hasUserAgent = false
                    requestHeaders.forEach { (k, v) ->
                        if (k.equals("User-Agent", ignoreCase = true)) hasUserAgent = true
                        if (!k.equals("Range", ignoreCase = true)) {
                            header(k, v)
                        }
                    }
                    if (!hasUserAgent) {
                        header("User-Agent", DEFAULT_USER_AGENT)
                    }
                }
                val ttfbMs = started.elapsedNow().inWholeMilliseconds.coerceAtLeast(1L)
                val status = response.status.value
                val ok = status in 200..299
                val resolvedUrl = response.call.request.url.toString().ifBlank { url }
                var bytesRead = 0L
                if (ok) {
                    val channel = response.bodyAsChannel()
                    val buf = ByteArray(16_384)
                    val readStart = TimeSource.Monotonic.markNow()
                    while (bytesRead < PROBE_RANGE_BYTES && readStart.elapsedNow().inWholeMilliseconds < 800L) {
                        val n = channel.readAvailable(buf, 0, buf.size)
                        if (n <= 0) break
                        bytesRead += n
                    }
                }
                val totalMs = started.elapsedNow().inWholeMilliseconds.coerceAtLeast(1L)
                val bps = if (ok && bytesRead > 0L) (bytesRead * 1_000L) / totalMs else 0L
                HttpStreamProbeResult(
                    originalUrl = url,
                    resolvedUrl = resolvedUrl,
                    ttfbMs = ttfbMs,
                    bytesPerSecond = bps,
                    isReachable = ok,
                    probedAtMs = nowMs,
                )
            }.getOrNull()
        }
        return result ?: HttpStreamProbeResult(
            originalUrl = url,
            resolvedUrl = url,
            ttfbMs = PROBE_TIMEOUT_MS,
            bytesPerSecond = 0L,
            isReachable = false,
            probedAtMs = nowMs,
        )
    }
}
