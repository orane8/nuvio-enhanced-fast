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
        activeVideoId = null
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
                scope.launch {
                    val resolved = warm(original, stream.behaviorHints.proxyHeaders?.request.orEmpty()) ?: original
                    val current = _ready.value
                    if (activeVideoId == videoId && current?.videoId == videoId) {
                        _ready.value = current.copy(
                            stream = stream.copy(url = resolved),
                            resolvedUrl = resolved,
                        )
                    }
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
        return withTimeoutOrNull(2_000L) {
            runCatching {
                var current = url
                repeat(5) {
                    val response = client.get(current) {
                        timeout {
                            requestTimeoutMillis = 2_000L
                            connectTimeoutMillis = 1_500L
                            socketTimeoutMillis = 2_000L
                        }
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
                        val channel = response.bodyAsChannel()
                        val buffer = ByteArray(16 * 1024)
                        var read = 0
                        while (read < WARM_BYTES && !channel.isClosedForRead) {
                            val n = channel.readAvailable(buffer, 0, minOf(buffer.size, WARM_BYTES - read))
                            if (n <= 0) break
                            read += n
                        }
                        return@runCatching current
                    }
                    return@runCatching current
                }
                current
            }.getOrNull()
        }
    }

    private fun resolveRedirect(current: String, location: String): String {
        if (location.startsWith("http://", true) || location.startsWith("https://", true)) return location
        return URLBuilder(current).takeFrom(location).buildString()
    }
}
