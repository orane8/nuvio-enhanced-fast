package com.nuvio.app.features.downloads

import com.nuvio.app.core.logging.InAppLogger
import com.nuvio.app.features.debrid.DirectDebridPlayableResult
import com.nuvio.app.features.debrid.DirectDebridPlaybackResolver
import com.nuvio.app.features.streams.StreamItem
import com.nuvio.app.features.streams.StreamSourceLoader
import com.nuvio.app.features.streams.StreamSourcePrefillSelector
import com.nuvio.app.features.streams.isResolverDependent

/**
 * Finds another downloadable source for a download whose link was refused by the server
 * (HTTP 401 / 403 / 404 / 410), similar to the player's automatic source fallback.
 */
internal object DownloadSourceFallback {
    const val MAX_FALLBACK_ATTEMPTS = 4
    private const val SOURCE_LOAD_TIMEOUT_MS = 30_000L
    private val fallbackStatusCodes = setOf(401, 403, 404, 410)
    private val httpStatusPattern = Regex("HTTP\\D*(\\d{3})")

    /** True when [message] is the localized "Request failed with HTTP <code>" of a refused link. */
    fun isRefusedSourceFailure(message: String): Boolean {
        val code = httpStatusPattern.find(message)?.groupValues?.getOrNull(1)?.toIntOrNull() ?: return false
        return code in fallbackStatusCodes
    }

    private fun keyOf(url: String?): String? = url?.trim()?.takeIf { it.isNotEmpty() }

    /**
     * Reloads the streams for [item]'s title/episode and returns the next downloadable stream whose
     * resolved link is not in [triedUrls], or null when there is none.
     */
    suspend fun findNextStream(item: DownloadItem, triedUrls: Set<String>): StreamItem? {
        if (item.torrentSource != null) return null
        val streams = runCatching {
            StreamSourceLoader.loadStreams(
                type = item.contentType,
                videoId = item.videoId,
                season = item.seasonNumber,
                episode = item.episodeNumber,
                embeddedStreams = emptyList(),
                timeoutMs = SOURCE_LOAD_TIMEOUT_MS,
            )
        }.getOrElse { error ->
            InAppLogger.warn("Downloads/Fallback", "Could not reload streams: ${error.message}")
            emptyList()
        }
        if (streams.isEmpty()) return null

        val preferred = DownloadsSettingsRepository.preferredResolution.value
        val remaining = streams.toMutableList()
        while (remaining.isNotEmpty()) {
            val candidate = StreamSourcePrefillSelector.selectForBatch(remaining, preferred)?.stream ?: break
            remaining.removeAll { it === candidate }
            val resolved = resolveDownloadable(candidate, item) ?: continue
            val url = keyOf(resolved.playableDirectUrl) ?: continue
            if (url in triedUrls || url == item.sourceUrl.trim()) continue
            return resolved
        }
        return null
    }

    private suspend fun resolveDownloadable(candidate: StreamItem, item: DownloadItem): StreamItem? {
        if (isDownloadableDirectUrl(candidate.playableDirectUrl)) return candidate
        if (!candidate.isResolverDependent()) return null
        if (!DirectDebridPlaybackResolver.shouldResolveToPlayableStream(candidate)) return null
        val resolved = runCatching {
            DirectDebridPlaybackResolver.resolveToPlayableStream(candidate, item.seasonNumber, item.episodeNumber)
        }.getOrNull()
        val stream = (resolved as? DirectDebridPlayableResult.Success)?.stream ?: return null
        return stream.takeIf { isDownloadableDirectUrl(it.playableDirectUrl) }
    }
}
