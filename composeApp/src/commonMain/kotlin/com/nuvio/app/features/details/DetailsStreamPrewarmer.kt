package com.nuvio.app.features.details

import com.nuvio.app.core.build.AppFeaturePolicy
import com.nuvio.app.core.network.createApiHttpClient
import com.nuvio.app.features.addons.AddonRepository
import com.nuvio.app.features.addons.enabledAddons
import com.nuvio.app.features.downloads.DownloadNetworkGuard
import com.nuvio.app.features.player.PlayerSettingsRepository
import com.nuvio.app.features.plugins.PluginRepository
import com.nuvio.app.features.profiles.ProfileRepository
import com.nuvio.app.features.streams.HttpStreamSpeedProber
import com.nuvio.app.features.streams.InstalledStreamAddonTarget
import com.nuvio.app.features.streams.StreamItem
import com.nuvio.app.features.streams.StreamLoadCompletion
import com.nuvio.app.features.streams.StreamSearchSessions
import com.nuvio.app.features.streams.StreamSearchTargets
import com.nuvio.app.features.streams.streamAddonInstanceId
import com.nuvio.app.features.streams.supportsStream
import com.nuvio.app.features.streams.toPluginProviderGroups
import io.ktor.client.plugins.timeout
import io.ktor.client.request.get
import io.ktor.client.request.header
import io.ktor.client.statement.bodyAsChannel
import io.ktor.client.statement.bodyAsText
import io.ktor.http.URLBuilder
import io.ktor.http.encodedPath
import io.ktor.http.takeFrom
import io.ktor.utils.io.readAvailable
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.time.Clock

internal enum class DetailsPrewarmMode(val storageValue: String) {
    WifiOnly("wifi"),
    Always("always"),
    Off("off"),
    ;

    companion object {
        fun parse(raw: String?): DetailsPrewarmMode = entries.firstOrNull { it.storageValue == raw } ?: WifiOnly
    }
}

internal data class DetailsPrewarmReady(
    val videoId: String,
    val stream: StreamItem,
    val resolvedUrl: String,
    val readyAtMs: Long,
)

/**
 * Warms the resume/next-up stream while Details is open, then hands the resolved URL
 * to Instant Play when the user taps Play.
 */
internal object DetailsStreamPrewarmer {
    private const val FRESH_MS = 4 * 60 * 1000L
    private const val WARM_BYTES = 262_143
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val client by lazy { createApiHttpClient() }
    private var job: Job? = null
    private var warmJob: Job? = null
    private var activeVideoId: String? = null
    private val _ready = MutableStateFlow<DetailsPrewarmReady?>(null)
    val ready: StateFlow<DetailsPrewarmReady?> = _ready.asStateFlow()

    fun mode(): DetailsPrewarmMode {
        PlayerSettingsRepository.ensureLoaded()
        return DetailsPrewarmMode.parse(PlayerSettingsRepository.uiState.value.detailsPrewarmMode)
    }

    fun readyFor(videoId: String): DetailsPrewarmReady? {
        val current = _ready.value ?: return null
        if (current.videoId != videoId) return null
        if (Clock.System.now().toEpochMilliseconds() - current.readyAtMs > FRESH_MS) return null
        return current
    }

    fun cancel() {
        job?.cancel()
        job = null
        // Keep the redirect/HLS warmup running so Play can still receive the final URL
        // after Details leaves the screen.
        activeVideoId = null
    }

    /** Latest resolved URL for a ready title, waiting briefly if redirect warmup is still running. */
    suspend fun resolvedReady(videoId: String, waitMs: Long = 700L): DetailsPrewarmReady? {
        val current = readyFor(videoId) ?: return null
        val warming = warmJob
        if (warming != null && warming.isActive) {
            withTimeoutOrNull(waitMs) { warming.join() }
        }
        return readyFor(videoId) ?: current
    }

    fun start(
        type: String,
        videoId: String,
        season: Int?,
        episode: Int?,
        trailerPlaying: Boolean,
    ) {
        if (videoId.isBlank()) {
            cancel()
            return
        }
        // A hero trailer must not cancel stream pre-warm. Amanda taps Play
        // immediately, and Ready has to appear while the trailer is starting.
        val mode = mode()
        if (mode == DetailsPrewarmMode.Off) {
            cancel()
            _ready.value = null
            return
        }
        if (mode == DetailsPrewarmMode.WifiOnly && !runCatching { DownloadNetworkGuard.isOnWifi() }.getOrDefault(false)) {
            // The iOS path monitor reports false until its first callback. The Details
            // screen retries when transportState changes, so do not treat this as final.
            return
        }
        if (activeVideoId == videoId && job?.isActive == true) return
        if (readyFor(videoId) != null) return
        cancel()
        warmJob?.cancel()
        warmJob = null
        activeVideoId = videoId
        _ready.value = null
        job = scope.launch {
            collectStreams(type, videoId, season, episode) { stream ->
                val original = directUrl(stream) ?: return@collectStreams
                if (activeVideoId != videoId || _ready.value?.videoId == videoId) return@collectStreams
                // Show Ready as soon as the first direct stream arrives. The small
                // range warm-up continues in the background and must not delay the pill.
                _ready.value = DetailsPrewarmReady(
                    videoId = videoId,
                    stream = stream.copy(url = original),
                    resolvedUrl = original,
                    readyAtMs = Clock.System.now().toEpochMilliseconds(),
                )
                warmJob?.cancel()
                warmJob = scope.launch {
                    val headers = stream.behaviorHints.proxyHeaders?.request.orEmpty()
                    val resolved = warm(original, headers) ?: original
                    val current = _ready.value
                    if (current?.videoId == videoId) {
                        _ready.value = current.copy(
                            stream = stream.copy(url = resolved),
                            resolvedUrl = resolved,
                        )
                    }
                    warmHls(resolved, headers)
                }
            }
        }
    }

    private fun directUrl(stream: StreamItem): String? {
        val url = stream.playableDirectUrl ?: stream.url?.trim()?.takeIf { it.isNotEmpty() }
        return url?.takeIf { it.startsWith("http://", true) || it.startsWith("https://", true) }
    }

    private suspend fun collectStreams(
        type: String,
        videoId: String,
        season: Int?,
        episode: Int?,
        onFirstDirect: (StreamItem) -> Unit,
    ) {
        AddonRepository.initialize()
        var installedAddons = AddonRepository.uiState.value.addons.enabledAddons()
        var waited = 0
        while (installedAddons.none { it.manifest != null } && waited < 12) {
            kotlinx.coroutines.delay(250L)
            installedAddons = AddonRepository.uiState.value.addons.enabledAddons()
            waited++
        }
        val streamAddons = installedAddons.mapNotNull { addon ->
            val manifest = addon.manifest ?: return@mapNotNull null
            if (!manifest.supportsStream(type, videoId)) return@mapNotNull null
            InstalledStreamAddonTarget(
                addonName = addon.displayTitle.ifBlank { manifest.name },
                addonId = addon.streamAddonInstanceId(manifest.id),
                manifest = manifest,
                manifestUrl = addon.manifestUrl,
            )
        }
        val pluginUiState = PluginRepository.uiState.value
        val pluginScrapers = if (AppFeaturePolicy.pluginsEnabled) {
            PluginRepository.getEnabledScrapersForType(type)
        } else {
            emptyList()
        }
        val pluginProviderGroups = pluginScrapers.toPluginProviderGroups(
            repositories = pluginUiState.repositories,
            groupByRepository = pluginUiState.groupStreamsByRepository,
        )
        if (streamAddons.isEmpty() && pluginProviderGroups.isEmpty()) return
        StreamSearchSessions.search(
            profileId = ProfileRepository.activeProfileId,
            targets = StreamSearchTargets(
                type = type,
                videoId = videoId,
                season = season,
                episode = episode,
                streamAddons = streamAddons,
                serverSources = emptyList(),
                pluginProviderGroups = pluginProviderGroups,
                usenetSource = null,
            ),
            forceRefresh = false,
        ).collect { completion ->
            val streams = when (completion) {
                is StreamLoadCompletion.Addon -> completion.group.streams
                is StreamLoadCompletion.PluginScraper -> completion.streams
            }
            val first = streams.firstOrNull { directUrl(it) != null } ?: return@collect
            onFirstDirect(first)
        }
    }

    private suspend fun warm(url: String, headers: Map<String, String>): String? {
        return withTimeoutOrNull(4_000L) {
            runCatching {
                var current = url
                repeat(6) {
                    val response = client.get(current) {
                        timeout {
                            requestTimeoutMillis = 3_000L
                            connectTimeoutMillis = 1_500L
                            socketTimeoutMillis = 3_000L
                        }
                        // Follow the redirect chain ourselves. The shared client keeps
                        // followRedirects off, and the final CDN URL is what mpv should open.
                        header("Range", "bytes=0-$WARM_BYTES")
                        headers.forEach { (key, value) ->
                            if (!key.equals("Range", ignoreCase = true)) header(key, value)
                        }
                    }
                    val status = response.status.value
                    val location = response.headers["Location"]
                    if (status in 300..399 && !location.isNullOrBlank()) {
                        current = resolveRedirect(current, location)
                        return@repeat
                    }
                    if (status == 200 || status == 206 || status in 300..399) {
                        if (!looksLikeHls(current, response.headers["Content-Type"])) {
                            readPrefix(response.bodyAsChannel(), WARM_BYTES)
                        }
                        return@runCatching current
                    }
                    return@runCatching current
                }
                current
            }.getOrNull()
        }
    }

    private suspend fun warmHls(url: String, headers: Map<String, String>) {
        if (!looksLikeHls(url, null)) return
        withTimeoutOrNull(6_000L) {
            runCatching {
                val master = fetchPlaylist(url, headers) ?: return@runCatching
                val variant = firstPlaylistUri(master, preferVariant = true)?.let { resolveRedirect(url, it) } ?: url
                val mediaPlaylist = if (variant != url) fetchPlaylist(variant, headers) ?: master else master
                val segment = firstPlaylistUri(mediaPlaylist, preferVariant = false)?.let { resolveRedirect(variant, it) }
                    ?: return@runCatching
                warmBytes(segment, headers)
            }
        }
    }

    private suspend fun fetchPlaylist(url: String, headers: Map<String, String>): String? {
        val response = client.get(url) {
            timeout {
                requestTimeoutMillis = 3_000L
                connectTimeoutMillis = 1_500L
                socketTimeoutMillis = 3_000L
            }
            headers.forEach { (key, value) ->
                if (!key.equals("Range", ignoreCase = true)) header(key, value)
            }
        }
        val status = response.status.value
        val location = response.headers["Location"]
        if (status in 300..399 && !location.isNullOrBlank()) {
            return fetchPlaylist(resolveRedirect(url, location), headers)
        }
        if (status != 200 && status != 206) return null
        val text = response.bodyAsText()
        return text.takeIf { it.contains("#EXTM3U") }
    }

    private suspend fun warmBytes(url: String, headers: Map<String, String>) {
        val response = client.get(url) {
            timeout {
                requestTimeoutMillis = 3_000L
                connectTimeoutMillis = 1_500L
                socketTimeoutMillis = 3_000L
            }
            header("Range", "bytes=0-$WARM_BYTES")
            headers.forEach { (key, value) ->
                if (!key.equals("Range", ignoreCase = true)) header(key, value)
            }
        }
        if (response.status.value == 200 || response.status.value == 206) {
            readPrefix(response.bodyAsChannel(), WARM_BYTES)
        }
    }

    private suspend fun readPrefix(channel: io.ktor.utils.io.ByteReadChannel, limit: Int) {
        val buffer = ByteArray(16 * 1024)
        var read = 0
        while (read < limit && !channel.isClosedForRead) {
            val n = channel.readAvailable(buffer, 0, minOf(buffer.size, limit - read))
            if (n <= 0) break
            read += n
        }
    }

    private fun looksLikeHls(url: String, contentType: String?): Boolean {
        val lower = url.lowercase()
        val type = contentType?.lowercase().orEmpty()
        return lower.contains(".m3u8") || type.contains("mpegurl") || type.contains("m3u8")
    }

    private fun firstPlaylistUri(playlist: String, preferVariant: Boolean): String? {
        val lines = playlist.lineSequence().map { it.trim() }.filter { it.isNotEmpty() }.toList()
        if (preferVariant) {
            var bestUri: String? = null
            var bestBandwidth = -1
            var index = 0
            while (index < lines.size) {
                val line = lines[index]
                if (line.startsWith("#EXT-X-STREAM-INF")) {
                    val bandwidth = Regex("BANDWIDTH=(\\d+)").find(line)?.groupValues?.getOrNull(1)?.toIntOrNull() ?: 0
                    val uri = lines.getOrNull(index + 1)?.takeUnless { it.startsWith("#") }
                    if (uri != null && bandwidth >= bestBandwidth) {
                        bestBandwidth = bandwidth
                        bestUri = uri
                    }
                }
                index++
            }
            if (bestUri != null) return bestUri
        }
        return lines.firstOrNull { !it.startsWith("#") }
    }

    private fun resolveRedirect(current: String, location: String): String {
        if (location.startsWith("http://", true) || location.startsWith("https://", true)) return location
        return URLBuilder(current).takeFrom(location).buildString()
    }
}
