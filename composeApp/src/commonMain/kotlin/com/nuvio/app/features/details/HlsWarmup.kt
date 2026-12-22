package com.nuvio.app.features.details

import com.nuvio.app.core.network.readBoundedResponseBody
import com.nuvio.app.features.streams.StreamLinkProbe
import io.ktor.client.HttpClient
import io.ktor.client.plugins.timeout
import io.ktor.client.request.header
import io.ktor.client.request.prepareGet
import io.ktor.client.statement.bodyAsChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.withTimeoutOrNull

private const val PLAYLIST_LIMIT = 512 * 1024
private data class Playlist(val url: String, val headers: Map<String, String>, val text: String)

// Match the iOS player's initial low-bandwidth variant. A media playlist is already
// playable, so never issue a second playlist GET for its first segment.
internal fun startupVariant(text: String): String? {
    val bandwidth = Regex("""(?:^|,)BANDWIDTH=(\d+)""")
    val lines = text.lineSequence().map { it.trim() }.filter { it.isNotEmpty() }
    return lines.zipWithNext()
        .filter { (tag, next) -> tag.startsWith("#EXT-X-STREAM-INF:") && !next.startsWith("#") }
        .minByOrNull { (tag, _) ->
            bandwidth.find(tag.substringAfter(':'))?.groupValues?.get(1)?.toLongOrNull() ?: Long.MAX_VALUE
        }?.second
}

private suspend fun HttpClient.playlist(url: String, headers: Map<String, String>, hops: Int = 0): Playlist? {
    if (hops >= 6) return null
    var redirect: String? = null
    val parsed = prepareGet(url) {
        timeout { requestTimeoutMillis = 3_000L }
        headers.forEach { (name, value) -> if (!name.equals("Range", true)) header(name, value) }
    }.execute { response ->
        if (response.status.value in 300..399) redirect = response.headers["Location"]
        if (response.status.value !in 200..299) return@execute null
        val text = readBoundedResponseBody(
            response.bodyAsChannel(), response.headers["Content-Length"]?.toLongOrNull(), PLAYLIST_LIMIT,
        ).trimStart('\uFEFF', ' ', '\r', '\n')
        if (text.startsWith("#EXTM3U")) Playlist(url, headers, text) else null
    }
    val next = redirect?.let { StreamLinkProbe.resolveRedirect(url, it) } ?: return parsed
    return playlist(next, StreamLinkProbe.redirectHeaders(url, next, headers), hops + 1)
}

internal suspend fun warmHls(client: HttpClient, url: String, headers: Map<String, String>) {
    withTimeoutOrNull(6_000L) {
        try {
            val master = client.playlist(url, headers) ?: return@withTimeoutOrNull
            val variant = startupVariant(master.text)
            val media = if (variant == null) master else {
                val next = StreamLinkProbe.resolveRedirect(master.url, variant)
                client.playlist(next, StreamLinkProbe.redirectHeaders(master.url, next, master.headers))
                    ?: return@withTimeoutOrNull
            }
            val uri = media.text.lineSequence().map { it.trim() }
                .firstOrNull { it.isNotEmpty() && !it.startsWith("#") } ?: return@withTimeoutOrNull
            val segment = StreamLinkProbe.resolveRedirect(media.url, uri)
            StreamLinkProbe.resolve(segment, StreamLinkProbe.redirectHeaders(media.url, segment, media.headers),
                timeoutMs = 3_000L, readBytes = 64 * 1024, httpClient = client)
        } catch (error: CancellationException) {
            throw error
        } catch (_: Exception) {
            // Warming is optional. The player still owns the real request.
        }
    }
}
