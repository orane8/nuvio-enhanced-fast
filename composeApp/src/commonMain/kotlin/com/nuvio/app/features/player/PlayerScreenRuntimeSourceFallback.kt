package com.nuvio.app.features.player

import com.nuvio.app.core.performance.OnyxPerformance
import com.nuvio.app.features.streams.SmartStreamRanking
import com.nuvio.app.features.streams.SmartStreamSettingsRepository
import com.nuvio.app.features.streams.currentSmartDeviceProfile
import co.touchlab.kermit.Logger
import com.nuvio.app.features.addons.AddonRepository
import com.nuvio.app.features.addons.enabledAddons
import com.nuvio.app.features.debrid.DebridSettingsRepository
import com.nuvio.app.features.debrid.DirectDebridPlayableResult
import com.nuvio.app.features.debrid.DirectDebridPlaybackResolver
import com.nuvio.app.features.streams.StreamAutoPlaySelector
import com.nuvio.app.core.ui.NuvioToastController
import com.nuvio.app.features.details.DetailsStreamPrewarmer
import com.nuvio.app.features.streams.StreamItem
import com.nuvio.app.features.streams.StreamLinkProbe
import com.nuvio.app.features.streams.firstResponding
import com.nuvio.app.features.usenet.UsenetPlayback
import com.nuvio.app.isIos
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.time.TimeSource

private const val SOURCE_FALLBACK_POLL_COUNT = 30
private const val SOURCE_FALLBACK_POLL_INTERVAL_MS = 500L

private const val BACKUP_PROBE_COUNT = 5
private const val EARLY_BACKUP_SEARCH_MS = 5_000L
private const val STALLED_SOURCE_PROBE_MS = 4_000L
private const val SOURCE_FALLBACK_SEARCH_MS = 15_000L

/** How long a source may stay silent before its link and the backups are checked. */
internal const val STALLED_SOURCE_CHECK_MS = 3_000L

private val log = Logger.withTag("PlayerSourceFallback")

/**
 * Plays [stream] at [url] in place of the current source. Before playback has started the
 * pending resume position is kept, otherwise playback continues from the current position.
 */
internal fun PlayerScreenRuntime.playReplacementSource(stream: StreamItem, url: String, videoId: String) {
    saveDirectStreamForReuse(stream, url, videoId, activeSeasonNumber, activeEpisodeNumber)
    if (activeSourceUrl == autoSelectedSourceUrl) autoSelectedSourceUrl = url
    if (!playerSettingsUiState.privateViewingEnabled) OnyxPerformance.recovery()
    if (initialLoadCompleted) {
        activeInitialPositionMs = playbackSnapshot.positionMs.coerceAtLeast(0L)
        activeInitialProgressFraction = null
    }
    flushWatchProgress()
    stopActiveP2pStream()
    // A newer engine session has already replaced it; otherwise the source it played is left.
    UsenetPlayback.release(activeSourceUrl)
    externalSubtitles = stream.externalSubtitles
    activeSourceUrl = url
    activeSourceAudioUrl = null
    activeSourceHeaders = sanitizePlaybackHeaders(stream.behaviorHints.proxyHeaders?.request)
    activeSourceResponseHeaders = sanitizePlaybackResponseHeaders(stream.behaviorHints.proxyHeaders?.response)
    activeStreamType = stream.streamType
    activeSourceIdentityKey = stream.playerSourceIdentityKey() ?: activeSourceIdentityKey
    activeSourceFilename = stream.behaviorHints.filename
    activeStreamTitle = stream.streamLabel
    activeStreamSubtitle = stream.streamSubtitle
    activeStreamFilename = streamPlaybackFilename(stream, url)
    activeProviderName = stream.addonName
    activeProviderAddonId = stream.addonId
    activeStream = stream
    currentStreamBingeGroup = stream.behaviorHints.bingeGroup
    activeSubtitleExtras = SubtitleRequestExtras.from(stream.behaviorHints, url)
    currentStreamFilename = stream.behaviorHints.filename
    currentStreamInfoHash = stream.infoHash
    showSourcesPanel = false
    controlsVisible = true
}

/** Shows [message] as the playback error unless the next matching source is tried instead. */
internal fun PlayerScreenRuntime.showErrorUnlessSourceFallback(message: String?) {
    if (tryNextUsenetReleaseAfterError(message)) return
    if (tryFallbackToNextSourceAfterError(message)) return
    errorMessage = message
    controlsVisible = !playerControlsLocked
}

/**
 * When the engine gave up on the Usenet release playing now, plays the next release of its
 * automatic Usenet fallback, from the current position. It applies to releases the user picked
 * too, and only while Automatic Usenet fallback is on.
 *
 * Returns `true` when a fallback was started and the error must not be shown yet.
 */
internal fun PlayerScreenRuntime.tryNextUsenetReleaseAfterError(message: String?): Boolean {
    if (usenetFallbackJob?.isActive == true) return true
    val failedUrl = activeSourceUrl
    if (!UsenetPlayback.failedForGood(failedUrl)) return false
    val session = usenetFallbackSession?.takeIf { it.ownsPlayback(failedUrl) }
        ?: UsenetPlayback.takeFallback(failedUrl)?.also { usenetFallbackSession = it }
        ?: return false
    if (!session.canFallbackFrom(failedUrl)) return false
    val videoId = activeVideoId ?: return false
    val season = activeSeasonNumber
    val episode = activeEpisodeNumber
    session.playbackFailed()
    errorMessage = null

    usenetFallbackJob = scope.launch {
        val next = session.resolveNext { candidate, attempt ->
            NuvioToastController.show(UsenetPlayback.nextReleaseMessage(attempt, session.lastFailureReason))
            UsenetPlayback.prepare(candidate, season, episode)
        }
        // The user switched source or left meanwhile; that choice wins.
        if (activeSourceUrl != failedUrl || usenetFallbackSession !== session) return@launch
        val url = next?.playableDirectUrl
        if (next == null || url.isNullOrBlank()) {
            errorMessage = UsenetPlayback.exhaustedMessage(session, otherwise = message)
            controlsVisible = !playerControlsLocked
            return@launch
        }
        log.i { "Usenet release failed, falling back to the next release from ${next.addonName}" }
        playReplacementSource(next, url, videoId)
    }
    return true
}

/** A link that can be checked over HTTP before it is played. Others are tried the usual way. */
private fun StreamItem.probeableUrl(): String? = playableDirectUrl?.takeIf { url ->
    isRemoteHttpUrl(url) &&
        !needsUsenetPreparation &&
        serverTarget == null &&
        !DirectDebridPlaybackResolver.shouldResolveToPlayableStream(this)
}

internal fun isRemoteHttpUrl(url: String): Boolean {
    if (!url.startsWith("http://", ignoreCase = true) && !url.startsWith("https://", ignoreCase = true)) return false
    val host = url.substringAfter("://").substringBefore('/').substringAfterLast('@').lowercase()
    return !host.startsWith("127.") && !host.startsWith("localhost") && !host.startsWith("[::1]")
}

/**
 * Remembers links that did not answer, so polling for more sources never checks one twice.
 * [failedUrl] is refused as well: another entry can redirect to the very link that just failed.
 */
private class BackupProber(private val failedUrl: String) {
    private val checked = MutableStateFlow<Set<String>>(emptySet())

    suspend fun firstLive(ranked: List<StreamItem>): StreamItem? {
        val fresh = ranked.filter { stream ->
            stream.probeableUrl().let { it != null && it != failedUrl && it !in checked.value }
        }.distinctBy { it.probeableUrl() }.take(BACKUP_PROBE_COUNT)
        return firstResponding(fresh) { stream ->
            val url = stream.probeableUrl().orEmpty()
            val resolved = StreamLinkProbe.resolve(url, sanitizePlaybackHeaders(stream.behaviorHints.proxyHeaders?.request))
            val answers = resolved != null && resolved != failedUrl
            if (!answers) checked.update { it + url }
            answers
        }
    }
}

/** Marks the source playing now as tried, also under the link it had before its redirect was followed. */
private fun PlayerScreenRuntime.markActiveSourceTried(videoId: String) {
    activeStream?.playerSourceIdentityKey()?.let(sourceFallbackTriedKeys::add)
    DetailsStreamPrewarmer.readyFor(videoId)
        ?.takeIf { it.resolvedUrl == activeSourceUrl }
        ?.let { it.stream.copy(url = it.originalUrl).playerSourceIdentityKey() }
        ?.let(sourceFallbackTriedKeys::add)
}

/**
 * Called while the auto-selected source is still silent. Checks its link and the best backups at
 * the same time and switches only when the link is dead and a backup answers, so a source that is
 * merely slow keeps its full startup time.
 */
internal suspend fun PlayerScreenRuntime.switchToBackupIfSourceIsDead() {
    val settings = playerSettingsUiState
    if (!settings.streamAutoPlayFallbackActive) return
    val stalledUrl = activeSourceUrl
    val videoId = activeVideoId ?: return
    val hopLimit = minOf(3, settings.streamAutoPlayFallbackMaxSources.coerceAtLeast(1))
    fun stillStalled() = !initialLoadCompleted && errorMessage == null && activeVideoId == videoId && activeSourceUrl == stalledUrl &&
        autoSelectedSourceUrl == stalledUrl && playerSettingsUiState.streamAutoPlayFallbackActive &&
        sourceFallbackJob?.isActive != true && usenetFallbackJob?.isActive != true
    if (!stillStalled() || stalledUrl != autoSelectedSourceUrl || !isRemoteHttpUrl(stalledUrl)) return
    if (isLiveTvPlayback || activeTorrentInfoHash != null || sourceFallbackAttempts >= hopLimit) return
    if (!isIos && settings.autoSwitchPlaybackEngineOnError) return

    val season = activeSeasonNumber
    markActiveSourceTried(videoId)
    val prober = BackupProber(stalledUrl)
    val backup = coroutineScope {
        val sourceDead = async { StreamLinkProbe.definitelyDead(stalledUrl, activeSourceHeaders, STALLED_SOURCE_PROBE_MS) }
        val liveBackup = async {
            PlayerStreamsRepository.loadSources(
                type = contentType ?: parentMetaType,
                parentMetaId = parentMetaId,
                videoId = videoId,
                season = season,
                episode = activeEpisodeNumber,
            )
            withTimeoutOrNull(EARLY_BACKUP_SEARCH_MS) {
                while (true) {
                    val state = PlayerStreamsRepository.sourceState.value
                    val candidates = rankedSourceFallbackCandidates(
                        streams = state.groups.flatMap { it.streams },
                        settings = playerSettingsUiState,
                        triedKeys = sourceFallbackTriedKeys,
                        failedAddonId = activeProviderAddonId,
                        failedInfoHash = null,
                        isEpisode = season != null,
                    )
                    prober.firstLive(candidates)?.let { return@withTimeoutOrNull it }
                    if (!state.isAnyLoading && state.groups.isNotEmpty()) return@withTimeoutOrNull null
                    delay(SOURCE_FALLBACK_POLL_INTERVAL_MS)
                }
                @Suppress("UNREACHABLE_CODE")
                null
            }
        }
        if (!sourceDead.await()) {
            liveBackup.cancel()
            null
        } else {
            liveBackup.await()
        }
    }
    val url = backup?.probeableUrl()
    if (backup == null || url == null || !stillStalled()) return
    log.i { "Source link is dead, switching early to a backup from ${backup.addonName}" }
    DetailsStreamPrewarmer.forget(videoId)
    backup.playerSourceIdentityKey()?.let(sourceFallbackTriedKeys::add)
    sourceFallbackAttempts++
    PlayerStreamsRepository.stopSourcesLoading()
    playReplacementSource(backup, url, videoId)
}

/**
 * When the auto-selected source fails, quietly plays the next source that
 * auto source selection would pick, up to the configured number of further sources. It never
 * applies to a source the user picked, and it excludes the engine switch on error.
 *
 * Returns `true` when a fallback was started and the error must not be shown yet.
 */
internal fun PlayerScreenRuntime.tryFallbackToNextSourceAfterError(message: String?): Boolean {
    if (sourceFallbackJob?.isActive == true) return true
    val settings = playerSettingsUiState
    if (!isIos && settings.autoSwitchPlaybackEngineOnError) return false
    val failedAfterPlayback = initialLoadCompleted
    val failedUrl = activeSourceUrl
    if (failedUrl.isBlank() || failedUrl != autoSelectedSourceUrl || !settings.streamAutoPlayFallbackActive) return false
    if (isLiveTvPlayback) return false
    val hopLimit = minOf(3, settings.streamAutoPlayFallbackMaxSources.coerceAtLeast(1))
    if (sourceFallbackAttempts >= hopLimit) return false
    val videoId = activeVideoId ?: return false

    if (!playerSettingsUiState.privateViewingEnabled && !onyxSourceStartReported && onyxSourceStartMark != null) {
        onyxSourceStartReported = true
        OnyxPerformance.sourceResult(activeProviderAddonId, null)
    }
    markActiveSourceTried(videoId)
    DetailsStreamPrewarmer.forget(videoId)
    val failedInfoHash = activeStream?.p2pInfoHash ?: currentStreamInfoHash
    val failedAddonId = activeProviderAddonId
    val season = activeSeasonNumber
    val episode = activeEpisodeNumber
    errorMessage = null

    fun stillWaiting() = activeVideoId == videoId && activeSourceUrl == failedUrl &&
        autoSelectedSourceUrl == failedUrl && (failedAfterPlayback || !initialLoadCompleted) && playerSettingsUiState.streamAutoPlayFallbackActive
    sourceFallbackJob = scope.launch {
        try {
            // Joins the shared source search, so results the stream screen already found are reused.
            PlayerStreamsRepository.loadSources(
                type = contentType ?: parentMetaType,
                parentMetaId = parentMetaId,
                videoId = videoId,
                season = season,
                episode = episode,
            )
            val searchStarted = TimeSource.Monotonic.markNow()
            val prober = BackupProber(failedUrl)
            while (sourceFallbackAttempts < hopLimit) {
                val state = PlayerStreamsRepository.sourceState.value
                val searchDone = state.emptyStateReason != null || (!state.isAnyLoading && state.groups.isNotEmpty())
                val ranked = rankedSourceFallbackCandidates(
                    streams = state.groups.flatMap { it.streams },
                    settings = playerSettingsUiState,
                    triedKeys = sourceFallbackTriedKeys,
                    failedAddonId = failedAddonId,
                    failedInfoHash = failedInfoHash,
                    isEpisode = season != null,
                )
                val top = ranked.firstOrNull()
                val remainingMs = SOURCE_FALLBACK_SEARCH_MS - searchStarted.elapsedNow().inWholeMilliseconds
                val searchOver = searchDone || remainingMs <= 0L
                val next = when {
                    top == null || top.probeableUrl() == null -> top
                    else -> withTimeoutOrNull(remainingMs) { prober.firstLive(ranked) }
                        ?: ranked.firstOrNull { it.probeableUrl() == null }
                        // Nothing answers. Some hosts refuse the check but still play, so the best
                        // one gets a single real try instead of a full wait on each dead link.
                        ?: top.takeIf { searchOver }?.also { sourceFallbackAttempts = hopLimit - 1 }
                }
                if (next == null) {
                    if (searchOver) break
                    delay(SOURCE_FALLBACK_POLL_INTERVAL_MS)
                    continue
                }
                if (!stillWaiting()) return@launch
                next.playerSourceIdentityKey()?.let(sourceFallbackTriedKeys::add)
                sourceFallbackAttempts++
                sourceFallbackStatus = "Trying next source (${sourceFallbackAttempts + 1}/${hopLimit + 1})..."

                val playable = if (next.needsUsenetPreparation) {
                    try {
                        UsenetPlayback.prepare(next, season, episode)
                    } catch (e: CancellationException) {
                        throw e
                    } catch (_: Exception) {
                        // The engine remembered a release that cannot play; the next one is tried.
                        null
                    }
                } else {
                    when (val resolved = DirectDebridPlaybackResolver.resolveToPlayableStream(next, season, episode)) {
                        is DirectDebridPlayableResult.Success -> resolved.stream
                        else -> null
                    }
                }
                if (!stillWaiting()) return@launch
                val url = playable?.playableDirectUrl
                if (playable == null || url.isNullOrBlank() || url == failedUrl) {
                    log.d { "Fallback source from ${next.addonName} has no playable link, trying the next one" }
                    continue
                }
                log.i { "Source failed to start, falling back to ${playable.streamLabel} from ${playable.addonName}" }
                playReplacementSource(playable, url, videoId)
                sourceFallbackStatus = "Trying next source (${sourceFallbackAttempts + 1}/${hopLimit + 1})..."
                return@launch
            }
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            log.w { "Fallback failed: ${error::class.simpleName}" }
        } finally {
            if (activeVideoId == videoId && !showSourcesPanel && (activeSourceUrl == failedUrl || activeSourceUrl == autoSelectedSourceUrl)) {
                PlayerStreamsRepository.stopSourcesLoading()
            }
        }
        if (!stillWaiting()) return@launch
        // The last source that failed may have been saved for reuse.
        removeFailedStreamFromCache()
        sourceFallbackStatus = null
        errorMessage = message
        controlsVisible = !playerControlsLocked
    }
    return true
}

/**
 * The best stream auto source selection would pick from [streams], leaving out the sources
 * already tried and other copies of the torrent that failed.
 */
internal fun nextSourceFallbackCandidate(
    streams: List<StreamItem>,
    settings: PlayerSettingsUiState,
    triedKeys: Set<String>,
    failedAddonId: String?,
    failedInfoHash: String?,
    installedAddonNames: Set<String> = AddonRepository.uiState.value.addons.enabledAddons().map { it.displayTitle }.toSet() +
        UsenetPlayback.autoPlayAddonNames(),
    debridEnabled: Boolean = DebridSettingsRepository.snapshot().canResolvePlayableLinks,
    activeResolverProviderId: String? = DebridSettingsRepository.snapshot().activeResolverProviderId,
    isEpisode: Boolean = false,
): StreamItem? = rankedSourceFallbackCandidates(
    streams = streams,
    settings = settings,
    triedKeys = triedKeys,
    failedAddonId = failedAddonId,
    failedInfoHash = failedInfoHash,
    installedAddonNames = installedAddonNames,
    debridEnabled = debridEnabled,
    activeResolverProviderId = activeResolverProviderId,
    isEpisode = isEpisode,
).firstOrNull()

/** Every source auto source selection could pick from [streams], best first. */
internal fun rankedSourceFallbackCandidates(
    streams: List<StreamItem>,
    settings: PlayerSettingsUiState,
    triedKeys: Set<String>,
    failedAddonId: String?,
    failedInfoHash: String?,
    installedAddonNames: Set<String> = AddonRepository.uiState.value.addons.enabledAddons().map { it.displayTitle }.toSet() +
        UsenetPlayback.autoPlayAddonNames(),
    debridEnabled: Boolean = DebridSettingsRepository.snapshot().canResolvePlayableLinks,
    activeResolverProviderId: String? = DebridSettingsRepository.snapshot().activeResolverProviderId,
    isEpisode: Boolean = false,
): List<StreamItem> {
    val untried = streams.filterNot { stream ->
        val key = stream.playerSourceIdentityKey()
        (key != null && key in triedKeys) ||
            (failedInfoHash != null && stream.addonId == failedAddonId &&
                stream.p2pInfoHash.equals(failedInfoHash, ignoreCase = true))
    }
    val smartSettings = SmartStreamSettingsRepository.state.value
    if (smartSettings.autoPlay) {
        return SmartStreamRanking.rankForAutoPlay(
            streams = untried,
            settings = smartSettings,
            device = currentSmartDeviceProfile(),
            debridEnabled = debridEnabled,
            isEpisode = isEpisode,
        ).ranked.map { it.stream }
    }
    return StreamAutoPlaySelector.evaluateAutoPlayStream(
        streams = untried,
        mode = settings.streamAutoPlayMode,
        regexPattern = settings.streamAutoPlayRegex,
        source = settings.streamAutoPlaySource,
        installedAddonNames = installedAddonNames,
        selectedAddons = settings.streamAutoPlaySelectedAddons,
        selectedPlugins = settings.streamAutoPlaySelectedPlugins,
        debridEnabled = debridEnabled,
        activeResolverProviderId = activeResolverProviderId,
    ).readyStreams
}


private const val MANUAL_NEXT_SOURCE_MAX_ATTEMPTS = 6

/**
 * "Try Next Source" from the playback error overlay: plays the next available source in place,
 * whether or not automatic source fallback is enabled and whether or not playback had started.
 * Opens the sources panel when no other playable source can be found.
 */
internal fun PlayerScreenRuntime.tryNextSourceManually(openSourcesPanelOnFailure: () -> Unit) {
    if (sourceFallbackJob?.isActive == true) return
    val videoId = activeVideoId
    if (videoId == null || isLiveTvPlayback) {
        openSourcesPanelOnFailure()
        return
    }
    val failedUrl = activeSourceUrl
    val message = errorMessage
    activeStream?.playerSourceIdentityKey()?.let(sourceFallbackTriedKeys::add)
    val failedAddonId = activeProviderAddonId
    val failedInfoHash = activeStream?.p2pInfoHash ?: currentStreamInfoHash
    val season = activeSeasonNumber
    val episode = activeEpisodeNumber
    errorMessage = null

    sourceFallbackJob = scope.launch {
        var switched = false
        try {
            PlayerStreamsRepository.loadSources(
                type = contentType ?: parentMetaType,
                parentMetaId = parentMetaId,
                videoId = videoId,
                season = season,
                episode = episode,
            )
            var polls = 0
            var attempts = 0
            while (attempts < MANUAL_NEXT_SOURCE_MAX_ATTEMPTS) {
                val state = PlayerStreamsRepository.sourceState.value
                val all = state.groups.flatMap { it.streams }
                val next = nextSourceFallbackCandidate(
                    streams = all,
                    settings = playerSettingsUiState,
                    triedKeys = sourceFallbackTriedKeys,
                    failedAddonId = failedAddonId,
                    failedInfoHash = failedInfoHash,
                    isEpisode = season != null,
                ) ?: all.firstOrNull { stream ->
                    val key = stream.playerSourceIdentityKey()
                    (key == null || key !in sourceFallbackTriedKeys) &&
                        !stream.playableDirectUrl.isNullOrBlank() &&
                        stream.playableDirectUrl != failedUrl
                }
                if (next == null) {
                    val searchDone = state.emptyStateReason != null || (!state.isAnyLoading && state.groups.isNotEmpty())
                    if (searchDone || polls >= SOURCE_FALLBACK_POLL_COUNT) break
                    delay(SOURCE_FALLBACK_POLL_INTERVAL_MS)
                    polls++
                    continue
                }
                next.playerSourceIdentityKey()?.let(sourceFallbackTriedKeys::add)
                attempts++
                val playable = if (next.needsUsenetPreparation) {
                    try {
                        UsenetPlayback.prepare(next, season, episode)
                    } catch (e: CancellationException) {
                        throw e
                    } catch (_: Exception) {
                        null
                    }
                } else {
                    when (val resolved = DirectDebridPlaybackResolver.resolveToPlayableStream(next, season, episode)) {
                        is DirectDebridPlayableResult.Success -> resolved.stream
                        else -> null
                    }
                }
                val url = playable?.playableDirectUrl
                if (playable == null || url.isNullOrBlank() || url == failedUrl) continue
                log.i { "Try Next Source: switching to " + playable.streamLabel + " from " + playable.addonName }
                playReplacementSource(playable, url, videoId)
                switched = true
                return@launch
            }
        } finally {
            PlayerStreamsRepository.stopSourcesLoading()
            if (!switched && activeSourceUrl == failedUrl) {
                errorMessage = message
                openSourcesPanelOnFailure()
            }
        }
    }
}
