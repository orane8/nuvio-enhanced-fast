package com.nuvio.app

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Apps
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import coil3.compose.AsyncImage
import com.nuvio.app.features.profiles.parseHexColor
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.nuvio.app.core.ui.NetflixTokens
import com.nuvio.app.features.library.LibraryScreen
import com.nuvio.app.features.profiles.ProfileRepository
import com.nuvio.app.features.settings.SettingsScreen

/**
 * Netflix-style "My Nuvio" hub tab combining My List / Library and Profile / Settings / Addons
 * so the bottom bar stays a clean 4-tab layout (Home, Live TV, Search, My Nuvio) while every
 * Library, Download, Profile, Addon, and Settings screen remains one tap away.
 */
@Composable
internal fun MyNuvioHubScreen(
    selectedTab: AppScreenTab,
    requests: AppTabRequests,
    state: AppTabState,
    actions: AppTabActions,
    modifier: Modifier = Modifier,
) {
    // 0 = My List, 1 = Settings, 2 = Updates
    var activeSegment by rememberSaveable { mutableIntStateOf(0) }
    val profileState by ProfileRepository.state.collectAsStateWithLifecycle()
    val activeProfile = profileState.activeProfile

    LaunchedEffect(state.requestedSettingsPageName) {
        if (!state.requestedSettingsPageName.isNullOrBlank()) {
            activeSegment = 1
        }
    }

    val topInset = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(NetflixTokens.Black),
    ) {
        // Netflix "My Netflix"-style compact header bar
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(NetflixTokens.Black)
                .padding(top = topInset + 6.dp),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Row(
                    modifier = Modifier.weight(1f),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    activeProfile?.let { profile ->
                        Box(
                            Modifier.size(36.dp).clip(CircleShape).background(parseHexColor(profile.avatarColorHex)),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (!profile.avatarUrl.isNullOrBlank()) {
                                AsyncImage(model = profile.avatarUrl, contentDescription = null,
                                    modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                            } else {
                                Text(profile.name.take(1).uppercase(), fontWeight = FontWeight.Bold, color = Color.White)
                            }
                        }
                    }
                    Column(Modifier.weight(1f)) {
                        Text(
                            text = "My Onyx",
                            color = NetflixTokens.TextPrimary,
                            fontSize = 20.sp,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        activeProfile?.name?.takeIf { it.isNotBlank() }?.let { profileName ->
                            Text(
                                text = profileName,
                                color = NetflixTokens.TextSecondary,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Medium,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                }
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    actions.onSearchClick?.let { openSearch ->
                        MyNuvioHeaderIconButton(
                            icon = Icons.Rounded.Search,
                            contentDescription = "Search",
                            onClick = openSearch,
                        )
                    }
                    MyNuvioHeaderIconButton(
                        icon = Icons.Rounded.Download,
                        contentDescription = "Downloads",
                        onClick = actions.onDownloadsClick,
                    )
                    MyNuvioHeaderIconButton(
                        icon = Icons.Rounded.Apps,
                        contentDescription = "Addons",
                        onClick = actions.onAddonsSettingsClick,
                    )
                    MyNuvioHeaderIconButton(
                        icon = Icons.Rounded.Settings,
                        contentDescription = "Settings",
                        onClick = { activeSegment = 1 },
                    )
                }
            }

            // Compact segmented navigation for the existing library, settings and updates.
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 6.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(Color(0xFF18181A))
                    .padding(4.dp),
                horizontalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                MyNuvioSegmentTab(
                    modifier = Modifier.weight(1f),
                    label = "My List",
                    selected = activeSegment == 0,
                    onClick = { activeSegment = 0 },
                )
                MyNuvioSegmentTab(
                    modifier = Modifier.weight(1f),
                    label = "Settings",
                    selected = activeSegment == 1,
                    onClick = { activeSegment = 1 },
                )
                MyNuvioSegmentTab(
                    modifier = Modifier.weight(1f),
                    label = "Updates",
                    selected = activeSegment == 2,
                    onClick = { activeSegment = 2 },
                )
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(1.dp)
                    .background(Color.White.copy(alpha = 0.08f)),
            )
        }

        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
            if (activeSegment == 0) {
                LibraryScreen(
                    modifier = Modifier.fillMaxSize(),
                    scrollToTopRequests = requests.libraryScrollToTopRequests,
                    onPosterClick = actions.onLibraryPosterClick,
                    onCalendarEpisodeClick = actions.onLibraryCalendarEpisodeClick,
                    onPosterLongClick = actions.onLibraryPosterLongClick,
                    onSectionViewAllClick = actions.onLibrarySectionViewAllClick,
                    onCloudFilePlay = actions.onCloudFilePlay,
                    onConnectCloudClick = actions.onConnectCloudClick,
                    onCatalogClick = actions.onCatalogClick,
                    onPreviewClick = actions.onPosterClick,
                    onPreviewLongClick = actions.onPosterLongClick,
                    onDownloadsClick = actions.onDownloadsClick,
                    onOpenDownload = actions.onOpenDownload,
                    disintegrationRequest = state.libraryDisintegrationRequest,
                    embeddedInHub = true,
                )
            } else if (activeSegment == 2) {
                AppUpdatesCard()
            } else {
                Box(modifier = Modifier.fillMaxSize()) {
                SettingsScreen(
                    modifier = Modifier.fillMaxSize(),
                    rootActionRequests = requests.settingsRootActionRequests,
                    requestedPageName = state.requestedSettingsPageName,
                    embeddedInHub = true,
                    onRequestedPageConsumed = actions.onRequestedSettingsPageConsumed,
                    rootActionsEnabled = state.rootActionsEnabled,
                    isSelectedTab = selectedTab == AppScreenTab.Settings,
                    onNavigatePage = actions.onSettingsPageClick,
                    onSwitchProfile = actions.onSwitchProfile,
                    onEditProfile = actions.onEditProfile,
                    onPosterClick = actions.onPosterClick,
                    onHomescreenClick = actions.onHomescreenSettingsClick,
                    onCatalogsClick = actions.onCatalogsSettingsClick,
                    onMetaScreenClick = actions.onMetaScreenSettingsClick,
                    onContinueWatchingClick = actions.onContinueWatchingSettingsClick,
                    onAddonsClick = actions.onAddonsSettingsClick,
                    onPluginsClick = actions.onPluginsSettingsClick,
                    onAccountClick = actions.onAccountSettingsClick,
                    onSupportersContributorsClick = actions.onSupportersContributorsSettingsClick,
                    onLicensesAttributionsClick = actions.onLicensesAttributionsSettingsClick,
                    onWhatsNewClick = actions.onWhatsNewSettingsClick,
                    onCheckForUpdatesClick = actions.onCheckForUpdatesClick,
                    onTestUpdateBannerClick = actions.onTestUpdateBannerClick,
                    onCollectionsClick = actions.onCollectionsSettingsClick,
                    onWatchPartyClick = actions.onWatchPartySettingsClick,
                )
                }
            }
        }
    }
}

@Composable
private fun MyNuvioHeaderIconButton(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    contentDescription: String,
    onClick: () -> Unit,
) {
    Box(
        modifier = Modifier
            .size(36.dp)
            .clip(CircleShape)
            .background(NetflixTokens.Surface)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = NetflixTokens.TextPrimary,
            modifier = Modifier.size(18.dp),
        )
    }
}

@Composable
private fun MyNuvioSegmentTab(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(20.dp))
            .background(if (selected) Color(0xFF731923) else Color.Transparent)
            .clickable(onClick = onClick)
            .padding(vertical = 9.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            text = label,
            color = if (selected) NetflixTokens.TextPrimary else NetflixTokens.TextSecondary,
            fontSize = 14.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
        )

    }
}
