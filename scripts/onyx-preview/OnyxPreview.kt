package com.nuvio.app

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.ComposeUIViewController
import coil3.compose.AsyncImage
import androidx.compose.ui.layout.ContentScale
import com.nuvio.app.core.ui.NuvioContinueWatchingActionSheet
import com.nuvio.app.core.ui.NuvioScreenHeader
import com.nuvio.app.features.home.HomeHeroStyle
import com.nuvio.app.features.home.MetaPreview
import com.nuvio.app.features.home.components.HomeHeroSection
import com.nuvio.app.features.home.components.HomeContinueWatchingSection
import com.nuvio.app.features.watchprogress.ContinueWatchingItem
import com.nuvio.app.features.watchprogress.ContinueWatchingSectionStyle
import com.nuvio.app.features.tracking.WatchProgressSource
import com.nuvio.app.features.streams.StreamCard
import com.nuvio.app.features.streams.StreamItem
import com.nuvio.app.features.streams.StreamBadgePlacement
import com.nuvio.app.features.details.components.DetailActionButtons
import com.nuvio.app.features.player.NetflixPlayerBottomActions
import com.nuvio.app.features.livetv.LiveTvEpgNowNext
import com.nuvio.app.features.livetv.LiveTvEpgProgram
import com.nuvio.app.navigation.DownloadsRoute
import nuvio.composeapp.generated.resources.Res
import org.jetbrains.compose.resources.ExperimentalResourceApi
import platform.UIKit.UIViewController

// Copied into iosMain only by the isolated simulator workflow. No user account or playback URLs.
@OptIn(ExperimentalResourceApi::class)
fun OnyxPreviewViewController(screen: String): UIViewController = ComposeUIViewController {
    val artwork = Res.getUri("files/onyx_preview_poster.jpg")
    val artwork2 = Res.getUri("files/onyx_preview_poster2.jpg")
    val artwork3 = Res.getUri("files/onyx_preview_poster3.jpg")
    if (screen in listOf("search", "downloads", "live-tv", "my-onyx", "settings")) {
        App(
            initialTab = when (screen) {
                "search" -> AppScreenTab.Search
                "live-tv" -> AppScreenTab.LiveTv
                "my-onyx" -> AppScreenTab.Library
                else -> AppScreenTab.Settings
            },
            initialRoute = if (screen == "downloads") DownloadsRoute() else com.nuvio.app.navigation.TabsRoute,
            bypassAppGate = true,
            ownsAppRuntime = false,
            appGateController = remember { AppGateController() },
        )
    } else AppEnvironment {
        val fixtures = remember(artwork) {
            listOf("The Last Signal", "Orbital", "The Harbor").mapIndexed { index, title ->
                val poster = listOf(artwork, artwork2, artwork3)[index]
                ContinueWatchingItem(
                    parentMetaId = "fixture-$index",
                    parentMetaType = if (index == 0) "series" else "movie",
                    videoId = "fixture-video-$index",
                    title = title,
                    subtitle = "",
                    imageUrl = poster,
                    poster = poster,
                    seasonNumber = if (index == 0) 1 else null,
                    episodeNumber = if (index == 0) 4 else null,
                    resumePositionMs = 18 * 60_000L,
                    durationMs = if (index == 0) 52 * 60_000L else 112 * 60_000L,
                    progressFraction = if (index == 0) 0.35f else 0.16f,
                )
            }
        }
        var items by remember { mutableStateOf(fixtures) }
        var selected by remember { mutableStateOf(if (screen == "menu") fixtures.first() else null) }
        Column(
            Modifier.fillMaxSize().background(Color.Black).statusBarsPadding()
                .verticalScroll(rememberScrollState()).padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            when (screen) {
                "home", "cards", "menu" -> {
                    NuvioScreenHeader("Onyx", includeStatusBarPadding = false, modifier = Modifier.padding(horizontal = 16.dp))
                    if (screen == "home") {
                        HomeHeroSection(
                            items = listOf(MetaPreview("fixture-title", "series", "The Last Signal",
                                poster = artwork, heroPosterUrl = artwork, description = "A distant signal brings a crew together.")),
                            heroStyle = HomeHeroStyle.CARD,
                            onItemClick = {},
                        )
                    }
                    HomeContinueWatchingSection(
                        items = items,
                        style = ContinueWatchingSectionStyle.Card,
                        dataSourceKey = WatchProgressSource.NUVIO_SYNC,
                        onItemClick = {},
                        onItemLongPress = { selected = it },
                        onItemInfo = { selected = it },
                    )
                }
                "details" -> {
                    AsyncImage(artwork, null, Modifier.fillMaxWidth().height(380.dp), contentScale = ContentScale.Fit)
                    Text("The Last Signal", Modifier.padding(horizontal = 16.dp), style = MaterialTheme.typography.headlineMedium)
                    Text("2024 · Season 1", Modifier.padding(horizontal = 16.dp), color = Color.LightGray)
                    DetailActionButtons(modifier = Modifier.padding(horizontal = 16.dp),
                        playLabel = "Resume S1 E4", onPlayClick = {}, onPlayLongClick = {}, iconActionRow = true, onDownloadClick = {})
                }
                "sources" -> {
                    NuvioScreenHeader("Select Stream", includeStatusBarPadding = false, modifier = Modifier.padding(horizontal = 16.dp))
                    Column(Modifier.padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("4K HDR", "1080p", "720p").forEachIndexed { index, quality ->
                            StreamCard(
                                StreamItem(name = quality, title = "The Last Signal S01E04 $quality", addonName = "Example provider ${index + 1}", addonId = "fixture-$index"),
                                enabled = true, appendInstantServiceToDefaultName = false, showFileSizeBadges = true,
                                showAddonLogo = false, badgePlacement = StreamBadgePlacement.BOTTOM, onClick = {}, recommended = index == 0,
                            )
                        }
                    }
                }
                "player" -> {
                    Box(Modifier.fillMaxWidth().height(420.dp)) {
                        AsyncImage(artwork, null, Modifier.fillMaxSize(), contentScale = ContentScale.Fit)
                    }
                    NetflixPlayerBottomActions(
                        playbackSpeed = 1f, onSpeedClick = {}, speedPickerVisible = false, onSpeedSelected = {},
                        onSpeedPickerDismiss = {}, onEpisodesClick = {}, onAudioSubtitlesClick = {}, onSourcesClick = {},
                        onLiveChannelsClick = null, onInteraction = {},
                        modifier = Modifier.padding(horizontal = 12.dp),
                    )
                }
                "guide" -> {
                    NuvioScreenHeader("Live TV", includeStatusBarPadding = false, modifier = Modifier.padding(horizontal = 16.dp))
                    val now = 1_800_000L
                    Column(Modifier.padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
                        listOf("Evening Report", "Movie Matinee", "Sports Desk").forEach { title ->
                            LiveTvEpgNowNext(listOf(LiveTvEpgProgram(title, 0L, 3_600_000L),
                                LiveTvEpgProgram("Up next", 3_600_000L, 7_200_000L)), now)
                        }
                    }
                }
            }
        }
        NuvioContinueWatchingActionSheet(
            item = selected, showManualPlayOption = true,
            onDismiss = { selected = null }, onOpenDetails = {},
            onStartFromBeginning = {}, onPlayManually = {}, onMarkWatched = {},
            onRemove = { items = items.filterNot { it == selected } },
        )
    }
}
