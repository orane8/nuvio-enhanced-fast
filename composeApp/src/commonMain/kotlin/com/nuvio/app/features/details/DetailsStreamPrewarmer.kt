package com.nuvio.app.features.details

import com.nuvio.app.core.build.AppFeaturePolicy
import com.nuvio.app.core.network.createApiHttpClient
import com.nuvio.app.features.addons.AddonRepository
import com.nuvio.app.features.addons.enabledAddons
import com.nuvio.app.features.downloads.DownloadNetworkGuard
import com.nuvio.app.features.debrid.DebridSettingsRepository
import com.nuvio.app.features.player.PlayerSettingsRepository
import com.nuvio.app.features.player.rankedSourceFallbackCandidates
import com.nuvio.app.features.plugins.PluginRepository
import com.nuvio.app.features.profiles.ProfileRepository
import com.nuvio.app.features.streams.InstalledStreamAddonTarget
import com.nuvio.app.features.streams.SmartStreamRanking
import com.nuvio.app.features.streams.SmartStreamSettingsRepository
import com.nuvio.app.features.streams.StreamAutoPlayMode
import com.nuvio.app.features.streams.StreamItem
import com.nuvio.app.features.streams.StreamLinkProbe
import com.nuvio.app.features.streams.currentSmartDeviceProfile
import com.nuvio.app.features.streams.StreamLoadCompletion
import com.nuvio.app.features.streams.StreamSearchSessions
import com.nuvio.app.features.streams.StreamSearchTargets
import com.nuvio.app.features.streams.streamAddonInstanceId
import com.nuvio.app.features.streams.supportsStream
import com.nuvio.app.features.streams.toPluginProviderGroups
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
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
    val originalUrl: String,
    val readyAtMs: Long,
    val verified: Boolean,
    val profileId: Int,
)

internal data class DetailsPrewarmTarget(
    val type: String,
    val videoId: String,
    val season: Int?,
    val episode: Int?,
)

/**
 * Finds a stream for titles the user is likely to play next, then hands its URL to Instant Play.
 * Ready appears with the first direct stream; a better one replaces it once its link is confirmed.
 */
internal object DetailsStreamPrewarmer {
    private const val FRESH_MS = 4 * 60 * 1000L
    private const val STAGGER_MS = 1_200L
    private const val MAX_VERIFY = 4
    // One thread, so results of several titles never touch the slots at the same time.
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default.limitedParallelism(1))
    private val client by lazy { createApiHttpClient() }
    private val slots = MutableStateFlow<Map<String, Slot>>(emptyMap())
    private val _ready = MutableStateFlow<Map<String, DetailsPrewarmReady>>(emptyMap())
    val ready: StateFlow<Map<String, DetailsPrewarmReady>> = _ready.asStateFlow()

    private class Slot(val target: DetailsPrewarmTarget, val profileId: Int) {
        var search: Job? = null
        var verify: Job? = null
        val found = mutableListOf<StreamItem>()
        val dead = mutableSetOf<String>()
        var chosenUrl: String? = null
        var searchDone = false
    }

    fun mode(): DetailsPrewarmMode {
        PlayerSettingsRepository.ensureLoaded()
        return DetailsPrewarmMode.parse(PlayerSettingsRepository.uiState.value.detailsPrewarmMode)
    }

    fun readyFor(videoId: String): DetailsPrewarmReady? =
        _ready.value[videoId]?.takeIf { it.profileId == ProfileRepository.activeProfileId && nowMs() - it.readyAtMs <= FRESH_MS }

    /** Stops searching for [videoId]. A link check already running still finishes, so Play can use it. */
    fun cancel(videoId: String) {
        slots.value[videoId]?.search?.cancel()
    }

    /** Drops a stream that turned out not to play, so the next tap looks for another one. */
    fun forget(videoId: String) {
        slots.value[videoId]?.let { it.search?.cancel(); it.verify?.cancel() }
        slots.update { it - videoId }
        _ready.update { it - videoId }
    }

    /** Latest resolved URL for a ready title, waiting briefly if its link is still being checked. */
    suspend fun resolvedReady(videoId: String, waitMs: Long = 700L): DetailsPrewarmReady? {
        val current = readyFor(videoId) ?: return null
        if (current.verified) return current
        val checking = slots.value[videoId]?.verify
        if (checking != null && checking.isActive) {
            withTimeoutOrNull(waitMs) { checking.join() }
        }
        return readyFor(videoId)
    }

    /** Warms the title that is open, ahead of any others still searching. */
    fun start(
        type: String,
        videoId: String,
        season: Int?,
        episode: Int?,
        trailerPlaying: Boolean,
    ) {
        // A hero trailer must not cancel stream pre-warm. Amanda taps Play
        // immediately, and Ready has to appear while the trailer is starting.
        startAll(listOf(DetailsPrewarmTarget(type, videoId, season, episode)))
    }

    /** Warms [targets] in order, a moment apart so the first one gets the connection to itself. */
    fun startAll(targets: List<DetailsPrewarmTarget>) {
        val wanted = targets.filter { it.videoId.isNotBlank() }.distinctBy { it.videoId }
        val mode = mode()
        if (mode == DetailsPrewarmMode.Off) {
            slots.value.keys.forEach(::forget)
            _ready.value = emptyMap()
            return
        }
        if (mode == DetailsPrewarmMode.WifiOnly && !runCatching { DownloadNetworkGuard.isOnWifi() }.getOrDefault(false)) {
            // The iOS path monitor reports false until its first callback. The screens
            // retry when transportState changes, so do not treat this as final.
            return
        }
        val profileId = ProfileRepository.activeProfileId
        slots.value.filterValues { it.profileId != profileId }.keys.forEach(::forget)
        val wantedIds = wanted.mapTo(mutableSetOf()) { it.videoId }
        slots.value.keys.filterNot { it in wantedIds }.forEach(::cancel)
        _ready.update { ready -> ready.filterValues { nowMs() - it.readyAtMs <= FRESH_MS } }
        slots.update { all -> all.filterKeys { it in wantedIds || it in _ready.value } }

        var queued = 0
        wanted.forEach { target ->
            val existing = slots.value[target.videoId]
            if (existing?.search?.isActive == true || existing?.verify?.isActive == true) return@forEach
            if (readyFor(target.videoId) != null) return@forEach
            forget(target.videoId)
            val slot = Slot(target, profileId)
            val waitMs = STAGGER_MS * queued++
            slots.update { it + (target.videoId to slot) }
            slot.search = scope.launch {
                delay(waitMs)
                collectStreams(target.type, target.videoId, target.season, target.episode) { streams ->
                    slot.found += streams.filter { directUrl(it) != null }
                    improve(slot)
                }
                slot.searchDone = true
                improve(slot)
            }
        }
    }

    private fun improve(slot: Slot) {
        val best = ranked(slot).firstOrNull() ?: return
        val bestUrl = directUrl(best) ?: return
        if (bestUrl == slot.chosenUrl) return
        slot.chosenUrl = bestUrl
        if (readyFor(slot.target.videoId) == null) publish(slot, best, bestUrl, verified = false)
        slot.verify?.cancel()
        slot.verify = scope.launch {
            repeat(MAX_VERIFY) {
                val candidate = ranked(slot).firstOrNull() ?: return@launch
                val url = directUrl(candidate) ?: return@launch
                slot.chosenUrl = url
                val headers = candidate.behaviorHints.proxyHeaders?.request.orEmpty()
                val probe = StreamLinkProbe.checkLink(url, headers, 6_000L, 16 * 1024, client)
                if (probe is StreamLinkProbe.Result.Live) {
                    val resolved = probe.url
                    publish(slot, candidate, resolved, verified = true)
                    if (resolved.contains(".m3u8", ignoreCase = true)) {
                        warmHls(client, resolved, StreamLinkProbe.redirectHeaders(url, resolved, headers))
                    }
                    return@launch
                }
                if (slots.value[slot.target.videoId] !== slot) return@launch
                slot.dead += url
                // Don't discard a usable optimistic URL just because a server refused a range.
                if (probe == StreamLinkProbe.Result.Dead) {
                    _ready.update { ready ->
                        if (ready[slot.target.videoId]?.originalUrl == url) ready - slot.target.videoId else ready
                    }
                }
            }
        }
    }

    private fun publish(slot: Slot, stream: StreamItem, url: String, verified: Boolean) {
        // A newer search for the same title owns the entry now.
        if (slots.value[slot.target.videoId] !== slot || slot.profileId != ProfileRepository.activeProfileId) return
        val original = directUrl(stream) ?: url
        val proxy = stream.behaviorHints.proxyHeaders
        val playbackStream = if (original == url || proxy?.request == null) stream.copy(url = url) else {
            val safe = StreamLinkProbe.redirectHeaders(original, url, proxy.request.orEmpty())
            stream.copy(url = url, behaviorHints = stream.behaviorHints.copy(proxyHeaders = proxy.copy(request = safe)))
        }
        _ready.update {
            it + (
                slot.target.videoId to DetailsPrewarmReady(
                    videoId = slot.target.videoId,
                    stream = playbackStream,
                    resolvedUrl = url,
                    originalUrl = original,
                    readyAtMs = nowMs(),
                    verified = verified,
                    profileId = slot.profileId,
                )
            )
        }
    }

    private fun ranked(slot: Slot): List<StreamItem> {
        val live = slot.found.filterNot { directUrl(it) in slot.dead }
        val isEpisode = slot.target.season != null
        val settings = PlayerSettingsRepository.uiState.value
        val smartSettings = SmartStreamSettingsRepository.state.value
        val debridEnabled = DebridSettingsRepository.snapshot().canResolvePlayableLinks
        val ranked = if (!smartSettings.autoPlay && settings.streamAutoPlayMode != StreamAutoPlayMode.MANUAL) {
            rankedSourceFallbackCandidates(
                streams = live,
                settings = settings,
                triedKeys = emptySet(),
                failedAddonId = null,
                failedInfoHash = null,
                isEpisode = isEpisode,
            )
        } else {
            SmartStreamRanking.rankForAutoPlay(
                streams = live,
                settings = smartSettings,
                device = currentSmartDeviceProfile(),
                debridEnabled = debridEnabled,
                isEpisode = isEpisode,
            ).ranked.map { it.stream }
        }
        // Low-quality leftovers are used only when the whole search found nothing better.
        return if (ranked.isEmpty() && slot.searchDone) live else ranked
    }

    private fun nowMs(): Long = Clock.System.now().toEpochMilliseconds()

    private fun directUrl(stream: StreamItem): String? {
        val url = stream.playableDirectUrl ?: stream.url?.trim()?.takeIf { it.isNotEmpty() }
        return url?.takeIf { it.startsWith("http://", true) || it.startsWith("https://", true) }
    }

    private suspend fun collectStreams(
        type: String,
        videoId: String,
        season: Int?,
        episode: Int?,
        onStreams: (List<StreamItem>) -> Unit,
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
            onStreams(streams)
        }
    }

}
