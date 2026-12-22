package com.nuvio.app.features.streams

import com.nuvio.app.core.network.createApiHttpClient
import io.ktor.client.HttpClient
import io.ktor.client.plugins.timeout
import io.ktor.client.request.header
import io.ktor.client.request.prepareGet
import io.ktor.client.statement.bodyAsChannel
import io.ktor.http.URLBuilder
import io.ktor.http.takeFrom
import io.ktor.utils.io.readAvailable
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.cancelChildren
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds

/** Checks that a direct link really delivers data, so a dead host is skipped instead of waited on. */
internal object StreamLinkProbe {
    private const val MAX_REDIRECTS = 6
    private const val DEFAULT_USER_AGENT = "Lavf/62.12.102"
    private val client by lazy { createApiHttpClient() }

    internal sealed interface Result {
        data class Live(val url: String) : Result
        data object Dead : Result
        data object Unknown : Result
    }

    // Working add-on hosts can need several seconds to answer, so the default limit is generous.
    /** The final URL after redirects when [url] sends media bytes in time, or null when it does not. */
    suspend fun resolve(
        url: String,
        headers: Map<String, String>,
        timeoutMs: Long = 8_000L,
        readBytes: Int = 16 * 1024,
        httpClient: HttpClient = client,
    ): String? = (checkLink(url, headers, timeoutMs, readBytes, httpClient) as? Result.Live)?.url

    // A slow connection or refused Range request should not interrupt a source early.
    suspend fun definitelyDead(url: String, headers: Map<String, String>, timeoutMs: Long): Boolean =
        checkLink(url, headers, timeoutMs, 16 * 1024, client) == Result.Dead

    internal suspend fun checkLink(
        url: String,
        headers: Map<String, String>,
        timeoutMs: Long,
        readBytes: Int,
        httpClient: HttpClient,
    ): Result = withTimeoutOrNull(timeoutMs) {
        try {
            var current = url
            var requestHeaders = headers
            repeat(MAX_REDIRECTS) {
                val step = request(current, requestHeaders, timeoutMs, readBytes, httpClient)
                when (step) {
                    is Step.Redirect -> {
                        val next = resolveRedirect(current, step.location)
                        requestHeaders = redirectHeaders(current, next, requestHeaders)
                        current = next
                    }
                    Step.Alive -> return@withTimeoutOrNull Result.Live(current)
                    Step.Dead -> return@withTimeoutOrNull Result.Dead
                    Step.Unknown -> return@withTimeoutOrNull Result.Unknown
                }
            }
            Result.Unknown
        } catch (error: CancellationException) {
            throw error
        } catch (_: Exception) {
            Result.Unknown
        }
    } ?: Result.Unknown

    private suspend fun request(url: String, headers: Map<String, String>, timeoutMs: Long, readBytes: Int, httpClient: HttpClient): Step =
        httpClient.prepareGet(url) {
            timeout {
                requestTimeoutMillis = timeoutMs
                connectTimeoutMillis = 4_000L
                socketTimeoutMillis = timeoutMs
            }
            header("Range", "bytes=0-${readBytes - 1}")
            headers.forEach { (key, value) -> if (!key.equals("Range", ignoreCase = true)) header(key, value) }
            if (headers.keys.none { it.equals("User-Agent", ignoreCase = true) }) header("User-Agent", DEFAULT_USER_AGENT)
        }.execute { response ->
            val location = response.headers["Location"]
            when {
                response.status.value in 300..399 && !location.isNullOrBlank() -> Step.Redirect(location)
                response.status.value == 404 || response.status.value == 410 -> Step.Dead
                response.status.value !in 200..299 -> Step.Unknown
                // Expired links often answer 200 with an error page.
                response.headers["Content-Type"]?.startsWith("text/html", ignoreCase = true) == true -> Step.Dead
                else -> {
                    val channel = response.bodyAsChannel()
                    val buffer = ByteArray(8 * 1024)
                    var read = 0
                    while (read < readBytes) {
                        val count = channel.readAvailable(buffer, 0, minOf(buffer.size, readBytes - read))
                        if (count < 0) break
                        read += count
                    }
                    if (read > 0) Step.Alive else Step.Dead
                }
            }
        }

    fun redirectHeaders(current: String, next: String, headers: Map<String, String>): Map<String, String> {
        val from = io.ktor.http.Url(current)
        val to = io.ktor.http.Url(next)
        require(to.protocol.name == "http" || to.protocol.name == "https")
        if (from.protocol == to.protocol && from.host == to.host && from.port == to.port) return headers
        return headers.filterKeys { it.lowercase() in setOf("user-agent", "accept", "accept-language") }
    }

    fun resolveRedirect(current: String, location: String): String {
        if (location.startsWith("http://", true) || location.startsWith("https://", true)) return location
        return URLBuilder(current).takeFrom(location).buildString()
    }

    private sealed interface Step {
        data class Redirect(val location: String) : Step
        data object Unknown : Step
        data object Alive : Step
        data object Dead : Step
    }
}

/**
 * Checks every candidate at once and returns the best-ranked one that answers. Once any candidate
 * answers, better-ranked ones get only [grace] longer, so one slow host cannot hold up the rest.
 */
internal suspend fun <T> firstResponding(
    candidates: List<T>,
    grace: Duration = 600.milliseconds,
    responds: suspend (T) -> Boolean,
): T? = coroutineScope {
    val results = Channel<Pair<Int, Boolean>>(Channel.UNLIMITED)
    candidates.forEachIndexed { index, candidate ->
        launch {
            val alive = try {
                responds(candidate)
            } catch (_: Exception) {
                // A host can time out independently. Propagate cancellation of the whole race.
                currentCoroutineContext().ensureActive()
                false
            }
            results.send(index to alive)
        }
    }
    val pending = candidates.indices.toMutableSet()
    var best: Int? = null

    suspend fun receiveNext() {
        val (index, alive) = results.receive()
        pending -= index
        if (alive && index < (best ?: Int.MAX_VALUE)) best = index
    }

    while (pending.isNotEmpty() && best == null) receiveNext()
    withTimeoutOrNull(grace) {
        while (pending.any { it < (best ?: -1) }) receiveNext()
    }
    coroutineContext.cancelChildren()
    best?.let(candidates::get)
}
