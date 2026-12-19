package com.nuvio.app.features.home.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.LiveTv
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.nuvio.app.core.ui.NetflixTokens
import com.nuvio.app.core.ui.platformPhysicalTopInset
import com.nuvio.app.features.home.HomeCatalogSection
import com.nuvio.app.features.home.MetaPreview
import com.nuvio.app.features.home.stableKey
import com.nuvio.app.features.watching.application.WatchingState

internal enum class NetflixHomeFilter {
    ALL,
    TV_SHOWS,
    MOVIES,
}

internal val NETFLIX_CATEGORIES = listOf(
    "Action",
    "Adventure",
    "Animation",
    "Comedy",
    "Crime",
    "Documentary",
    "Drama",
    "Family",
    "Fantasy",
    "Horror",
    "Mystery",
    "Romance",
    "Sci-Fi",
    "Thriller",
)

internal fun netflixTypeMatchesFilter(type: String, filter: NetflixHomeFilter): Boolean {
    val t = type.trim().lowercase()
    return when (filter) {
        NetflixHomeFilter.ALL -> true
        NetflixHomeFilter.TV_SHOWS -> t == "series" || t == "tv" || t == "show" || t == "shows" ||
            t == "tvshow" || t == "anime" || t == "other"
        NetflixHomeFilter.MOVIES -> t == "movie" || t == "movies" || t == "film"
    }
}

internal fun MetaPreview.matchesNetflixFilter(
    filter: NetflixHomeFilter,
    selectedCategory: String?,
): Boolean {
    val typeMatch = netflixTypeMatchesFilter(type, filter)
    if (!typeMatch) return false
    if (selectedCategory.isNullOrBlank()) return true
    return genres.any { it.contains(selectedCategory, ignoreCase = true) }
}

/**
 * Exact Netflix iOS top bar with NUVIO red wordmark + translucent pill filters:
 * TV Shows | Movies | Live TV | Categories
 */
@Composable
internal fun NetflixHomeTopBar(
    activeFilter: NetflixHomeFilter,
    selectedCategory: String?,
    profileName: String?,
    onFilterSelected: (NetflixHomeFilter) -> Unit,
    onClearFilters: () -> Unit,
    onLiveTvClick: (() -> Unit)?,
    onDownloadsClick: (() -> Unit)?,
    onSearchClick: (() -> Unit)?,
    onCategoriesClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val statusBarInset = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val physicalTopInset = platformPhysicalTopInset()
    val topInset = if (physicalTopInset > statusBarInset) physicalTopInset else statusBarInset
    val hasActiveFilter = activeFilter != NetflixHomeFilter.ALL || !selectedCategory.isNullOrBlank()

    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(top = topInset + 6.dp, bottom = 8.dp),
    ) {
        // Netflix iOS header row: bold "For <Profile>" on the left, Downloads + Search on the right
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                Text(
                    text = netflixForProfileTitle(profileName),
                    color = NetflixTokens.TextPrimary,
                    fontSize = 24.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                if (onDownloadsClick != null) {
                    NetflixHeaderIconButton(
                        icon = Icons.Rounded.Download,
                        contentDescription = "Downloads",
                        onClick = onDownloadsClick,
                    )
                }
                if (onSearchClick != null) {
                    NetflixHeaderIconButton(
                        icon = Icons.Rounded.Search,
                        contentDescription = "Search",
                        onClick = onSearchClick,
                    )
                }
            }
        }

        Spacer(modifier = Modifier.height(6.dp))

        // Translucent Netflix iOS filter pills
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState())
                .padding(horizontal = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (hasActiveFilter) {
                Box(
                    modifier = Modifier
                        .size(32.dp)
                        .clip(CircleShape)
                        .background(NetflixTokens.PillFill)
                        .border(1.dp, NetflixTokens.PillBorder, CircleShape)
                        .clickable(onClick = onClearFilters),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Filled.Close,
                        contentDescription = "Clear filter",
                        tint = NetflixTokens.TextPrimary,
                        modifier = Modifier.size(16.dp),
                    )
                }
            }

            NetflixFilterPill(
                label = "Shows",
                selected = activeFilter == NetflixHomeFilter.TV_SHOWS,
                onClick = {
                    onFilterSelected(
                        if (activeFilter == NetflixHomeFilter.TV_SHOWS) NetflixHomeFilter.ALL else NetflixHomeFilter.TV_SHOWS,
                    )
                },
            )

            NetflixFilterPill(
                label = "Movies",
                selected = activeFilter == NetflixHomeFilter.MOVIES,
                onClick = {
                    onFilterSelected(
                        if (activeFilter == NetflixHomeFilter.MOVIES) NetflixHomeFilter.ALL else NetflixHomeFilter.MOVIES,
                    )
                },
            )

            NetflixFilterPill(
                label = selectedCategory ?: "Categories",
                selected = !selectedCategory.isNullOrBlank(),
                trailingDropdown = true,
                onClick = onCategoriesClick,
            )
        }
    }
}

@Composable
private fun NetflixFilterPill(
    label: String,
    selected: Boolean,
    leadingDot: Boolean = false,
    trailingDropdown: Boolean = false,
    onClick: () -> Unit,
) {
    val bgColor = if (selected) Color.White else NetflixTokens.PillFill
    val textColor = if (selected) NetflixTokens.Black else NetflixTokens.TextPrimary
    val borderColor = if (selected) Color.White else NetflixTokens.PillBorder

    Row(
        modifier = Modifier
            .height(32.dp)
            .clip(RoundedCornerShape(999.dp))
            .background(bgColor)
            .border(1.dp, borderColor, RoundedCornerShape(999.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        if (leadingDot) {
            Icon(
                imageVector = Icons.Rounded.LiveTv,
                contentDescription = null,
                tint = NetflixTokens.Red,
                modifier = Modifier.size(14.dp),
            )
        }
        Text(
            text = label,
            color = textColor,
            fontSize = 13.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            maxLines = 1,
        )
        if (trailingDropdown) {
            Icon(
                imageVector = Icons.Rounded.KeyboardArrowDown,
                contentDescription = null,
                tint = textColor,
                modifier = Modifier.size(16.dp),
            )
        }
    }
}

/**
 * Full-screen Netflix iOS translucent dark Categories picker modal.
 */
internal data class NetflixCategoryEntry(
    val label: String,
    val collectionId: String? = null,
    val folderId: String? = null,
)

@Composable
internal fun NetflixCategoriesModal(
    selectedCategory: String?,
    entries: List<NetflixCategoryEntry>,
    onCategorySelected: (String?) -> Unit,
    onFolderSelected: (collectionId: String, folderId: String) -> Unit,
    onDismiss: () -> Unit,
) {
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color.Black.copy(alpha = 0.90f)),
        ) {
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(top = 72.dp, bottom = 96.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(22.dp),
                contentPadding = PaddingValues(vertical = 24.dp),
            ) {
                item {
                    Text(
                        text = "All Categories",
                        color = if (selectedCategory == null) NetflixTokens.TextPrimary else NetflixTokens.TextSecondary,
                        fontSize = if (selectedCategory == null) 22.sp else 18.sp,
                        fontWeight = if (selectedCategory == null) FontWeight.Bold else FontWeight.Medium,
                        modifier = Modifier
                            .clickable {
                                onCategorySelected(null)
                                onDismiss()
                            }
                            .padding(horizontal = 24.dp, vertical = 4.dp),
                    )
                }
                items(entries) { entry ->
                    val category = entry.label
                    val isFolder = entry.collectionId != null && entry.folderId != null
                    val isSelected = !isFolder && selectedCategory.equals(category, ignoreCase = true)
                    Text(
                        text = category,
                        color = if (isSelected) NetflixTokens.TextPrimary else NetflixTokens.TextSecondary,
                        fontSize = if (isSelected) 22.sp else 18.sp,
                        fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                        modifier = Modifier
                            .clickable {
                                if (isFolder) {
                                    onFolderSelected(entry.collectionId!!, entry.folderId!!)
                                } else {
                                    onCategorySelected(category)
                                }
                                onDismiss()
                            }
                            .padding(horizontal = 24.dp, vertical = 4.dp),
                    )
                }
            }

            // Bottom circular white X close button (exact Netflix iOS pattern)
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 36.dp)
                    .size(52.dp)
                    .clip(CircleShape)
                    .background(Color.White)
                    .clickable(onClick = onDismiss),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = Icons.Filled.Close,
                    contentDescription = "Close categories",
                    tint = NetflixTokens.Black,
                    modifier = Modifier.size(26.dp),
                )
            }
        }
    }
}

/**
 * Exact Netflix iOS Top 10 row with oversized outlined rank numbers (1-10)
 * overlapping the bottom-left of each poster card.
 */
@Composable
internal fun NetflixTop10RowSection(
    section: HomeCatalogSection,
    entries: List<MetaPreview>,
    sectionPadding: Dp,
    watchedKeys: Set<String>,
    fullyWatchedSeriesKeys: Set<String>,
    onPosterClick: ((MetaPreview) -> Unit)? = null,
    onPosterLongClick: ((MetaPreview) -> Unit)? = null,
    displayTitle: String? = null,
    modifier: Modifier = Modifier,
) {
    val topEntries = entries.take(10)
    if (topEntries.isEmpty()) return

    Column(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = sectionPadding, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(4.dp))
                    .background(NetflixTokens.Red)
                    .padding(horizontal = 6.dp, vertical = 2.dp),
            ) {
                Text(
                    text = "TOP 10",
                    color = Color.White,
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Black,
                    letterSpacing = 0.6.sp,
                )
            }
            Text(
                text = displayTitle ?: section.title,
                color = NetflixTokens.TextPrimary,
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }

        LazyRow(
            contentPadding = PaddingValues(horizontal = sectionPadding),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            itemsIndexed(
                items = topEntries,
                key = { idx, item -> "top10_${idx}_${item.stableKey()}" },
            ) { index, item ->
                val rank = (index + 1).toString()
                Box(
                    modifier = Modifier.padding(start = if (index == 0) 0.dp else 4.dp),
                    contentAlignment = Alignment.BottomStart,
                ) {
                    // Poster shifted right so oversized rank number peeks cleanly from bottom-left
                    // Poster shifted right so the oversized rank number sits beside the poster edge
                    // without covering the left letters of the poster title.
                    Box(modifier = Modifier.padding(start = if (index >= 9) 46.dp else 34.dp)) {
                        HomePosterCard(
                            item = item,
                            useLandscapeBackdropMode = false,
                            isWatched = WatchingState.isPosterWatched(
                                watchedKeys = watchedKeys,
                                item = item,
                                fullyWatchedSeriesKeys = fullyWatchedSeriesKeys,
                            ),
                            onClick = onPosterClick?.let { { it(item) } },
                            onLongClick = onPosterLongClick?.let { { it(item) } },
                        )
                    }

                    // Giant Netflix-style outlined rank number
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomStart)
                            .offset(x = (-2).dp, y = 6.dp),
                    ) {
                        Text(
                            text = rank,
                            style = TextStyle(
                                color = NetflixTokens.Charcoal,
                                fontSize = 78.sp,
                                fontWeight = FontWeight.Black,
                                letterSpacing = (-4).sp,
                            ),
                        )
                        Text(
                            text = rank,
                            style = TextStyle(
                                color = Color.White.copy(alpha = 0.85f),
                                fontSize = 78.sp,
                                fontWeight = FontWeight.Black,
                                letterSpacing = (-4).sp,
                                drawStyle = Stroke(width = 5f),
                            ),
                        )
                    }
                }
            }
        }
    }
}

/** Netflix-style "For <Profile>" header title; falls back to "For You" for blank/default names. */
internal fun netflixForProfileTitle(profileName: String?): String {
    val name = profileName?.trim().orEmpty()
    val isDefault = name.isBlank() ||
        name.equals("Profile", ignoreCase = true) ||
        name.equals("Default", ignoreCase = true) ||
        Regex("^Profile \\d+$", RegexOption.IGNORE_CASE).matches(name)
    return if (isDefault) "For You" else "For $name"
}

@Composable
internal fun NetflixHeaderIconButton(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    contentDescription: String,
    onClick: () -> Unit,
) {
    Box(
        modifier = Modifier
            .size(40.dp)
            .clip(CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = NetflixTokens.TextPrimary,
            modifier = Modifier.size(26.dp),
        )
    }
}
