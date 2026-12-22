package com.nuvio.app.features.streams

import com.nuvio.app.core.network.createApiHttpClient
import io.ktor.client.plugins.timeout
import io.ktor.client.request.header
import io.ktor.client.request.prepareGet
import io.ktor.client.statement.bodyAsChannel
import io.ktor.http.URLBuilder
import io.ktor.http.takeFrom
import io.ktor.utils.io.readAvailable
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.cancelChildren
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

    // Working add-on hosts can need several seconds to answer, so the default limit is generous.
    /** The final URL after redirects when [url] sends media bytes in time, or null when it does not. */
    suspend fun resolve(
        url: String,
        headers: Map<String, String>,
        timeoutMs: Long = 8_000L,
        readBytes: Int = 16 * 1024,
    ): String? = withTimeoutOrNull(timeoutMs) {
        try {
            var current = url
            repeat(MAX_REDIRECTS) {
                val step = request(current, headers, timeoutMs, readBytes)
                when (step) {
                    is Step.Redirect -> current = resolveRedirect(current, step.location)
                    Step.Alive -> return@withTimeoutOrNull current
                    Step.Dead -> return@withTimeoutOrNull null
                }
            }
            null
        } catch (error: CancellationException) {
            throw error
        } catch (_: Exception) {
            null
        }
    }

    private suspend fun request(url: String, headers: Map<String, String>, timeoutMs: Long, readBytes: Int): Step =
        client.prepareGet(url) {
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
                response.status.value !in 200..299 -> Step.Dead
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

    fun resolveRedirect(current: String, location: String): String {
        if (location.startsWith("http://", true) || location.startsWith("https://", true)) return location
        return URLBuilder(current).takeFrom(location).buildString()
    }

    private sealed interface Step {
        data class Redirect(val location: String) : Step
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
    candidates.forEachIndexed { index, candidate -> launch { results.send(index to responds(candidate)) } }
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
