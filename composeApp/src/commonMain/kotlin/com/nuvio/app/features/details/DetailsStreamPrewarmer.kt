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
    private const val WARM_BYTES = 1_572_863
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
        if (videoId.isBlank() || trailerPlaying) {
            cancel()
            return
        }
        val mode = mode()
        if (mode == DetailsPrewarmMode.Off) {
            cancel()
            _ready.value = null
            return
        }
        if (mode == DetailsPrewarmMode.WifiOnly && !runCatching { DownloadNetworkGuard.isOnWifi() }.getOrDefault(true)) {
            cancel()
            return
        }
        if (activeVideoId == videoId && job?.isActive == true) return
        if (readyFor(videoId) != null) return
        cancel()
        activeVideoId = videoId
        _ready.value = null
        job = scope.launch {
            val streams = collectStreams(type, videoId, season, episode)
            if (streams.isEmpty()) return@launch
            HttpStreamSpeedProber.probeInBackground(streams)
            val ranked = HttpStreamSpeedProber.rankWithProbes(streams)
            val top = ranked.firstOrNull { !it.playableDirectUrl.isNullOrBlank() } ?: return@launch
            val original = top.playableDirectUrl ?: return@launch
            val resolved = warm(original, top.behaviorHints.proxyHeaders?.request.orEmpty()) ?: return@launch
            if (activeVideoId != videoId) return@launch
            _ready.value = DetailsPrewarmReady(
                videoId = videoId,
                stream = top.copy(url = resolved),
                resolvedUrl = resolved,
                readyAtMs = Clock.System.now().toEpochMilliseconds(),
            )
        }
    }

    private suspend fun collectStreams(
        type: String,
        videoId: String,
        season: Int?,
        episode: Int?,
    ): List<StreamItem> {
        val installedAddons = AddonRepository.uiState.value.addons.enabledAddons()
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
        if (streamAddons.isEmpty() && pluginProviderGroups.isEmpty()) return emptyList()
        val collected = mutableListOf<StreamItem>()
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
            when (completion) {
                is StreamLoadCompletion.Addon -> collected += completion.group.streams
                is StreamLoadCompletion.PluginScraper -> collected += completion.streams
            }
        }
        return collected.distinctBy { it.playableDirectUrl ?: it.url ?: it.hashCode().toString() }
    }

    private suspend fun warm(url: String, headers: Map<String, String>): String? {
        return withTimeoutOrNull(8_000L) {
            runCatching {
                val response = client.get(url) {
                    timeout {
                        requestTimeoutMillis = 8_000L
                        connectTimeoutMillis = 4_000L
                        socketTimeoutMillis = 8_000L
                    }
                    header("Range", "bytes=0-$WARM_BYTES")
                    headers.forEach { (key, value) -> header(key, value) }
                }
                val channel = response.bodyAsChannel()
                val buffer = ByteArray(16 * 1024)
                var read = 0
                while (read < WARM_BYTES && !channel.isClosedForRead) {
                    val n = channel.readAvailable(buffer, 0, minOf(buffer.size, WARM_BYTES - read))
                    if (n <= 0) break
                    read += n
                }
                response.call.request.url.toString().ifBlank { url }
            }.getOrNull()
        }
    }
}
