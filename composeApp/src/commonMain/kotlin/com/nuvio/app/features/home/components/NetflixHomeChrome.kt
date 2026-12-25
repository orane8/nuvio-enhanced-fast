package com.nuvio.app.features.home.components

import androidx.compose.foundation.Canvas
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Size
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
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import com.nuvio.app.core.ui.rememberPosterCardStyleUiState
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.nuvio.app.core.ui.NetflixTokens
import com.nuvio.app.core.ui.onyxPressScale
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
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                OraneFlixMonogram(modifier = Modifier.size(width = 20.dp, height = 26.dp))
                Text(
                    text = ORANEFLIX_HEADER_TITLE,
                    color = NetflixTokens.TextPrimary,
                    fontSize = 24.sp,
                    fontWeight = FontWeight.Bold,
                    letterSpacing = NetflixTokens.DisplayTracking,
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
                        .onyxPressScale(targetScale = 0.94f)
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
            .onyxPressScale()
            .clip(RoundedCornerShape(999.dp))
            .background(bgColor)
            .border(if (selected) 1.dp else NetflixTokens.HairlineWidth, borderColor, RoundedCornerShape(999.dp))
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
 * Authentic Netflix iOS mobile Top 10 row: tall, condensed outlined rank numbers (1-10)
 * drawn BEHIND each poster, bottom-aligned, with the poster overlapping the right edge
 * of its number.
 *
 * Sizing: poster is 2:3, so height = 1.5 x width. JetBrains Sans Bold digits have a
 * cap height of 0.7em, so 148.sp on the default 126dp-wide (189dp-tall) poster gives
 * a glyph height of ~104dp = ~55% of the poster height. Digits are condensed
 * horizontally (scaleX 0.72 for 1-9, 0.50 for "10"). Other poster sizes scale
 * proportionally.
 */
private const val Top10RankFontSp = 148f
private const val Top10RankStrokeDp = 1.65f
private const val Top10PosterOverlapFraction = 0.27f
private const val Top10SingleDigitScaleX = 0.72f
private const val Top10TwoDigitScaleX = 0.50f
private const val Top10TwoDigitLetterSpacingSp = -10f
private val Top10ItemSpacing = 10.dp

/** Glyph ink bounds of JetBrains Sans Bold digits, in em units (xMin, xMax). */
private fun top10DigitInkEm(digit: Char): Pair<Float, Float> = when (digit) {
    '0' -> 89f / 2000f to 1257f / 2000f
    '1' -> 51f / 2000f to 675f / 2000f
    '2' -> 58f / 2000f to 1131f / 2000f
    '3' -> 40f / 2000f to 1113f / 2000f
    '4' -> 18f / 2000f to 1189f / 2000f
    '5' -> 98f / 2000f to 1164f / 2000f
    '6' -> 89f / 2000f to 1201f / 2000f
    '7' -> 15f / 2000f to 1003f / 2000f
    '8' -> 98f / 2000f to 1205f / 2000f
    else -> 85f / 2000f to 1197f / 2000f
}

private const val Top10DigitOneAdvanceEm = 856f / 2000f

/**
 * Horizontal offset (dp) of the poster from the item's left edge, computed from the
 * condensed (scaled) digit ink so the poster covers the right ~27% of the number.
 * Rank 1 uses a fixed 28dp so ~28dp of the "1" shows left of the poster; "10" uses a
 * fixed 60dp so ~60dp shows, the "1" is fully visible and the poster overlaps only the
 * right edge of the "0".
 */
private fun top10PosterStartDp(rank: Int, fontSp: Float): Float {
    val sizeScale = fontSp / Top10RankFontSp
    if (rank <= 1) return 28f * sizeScale
    if (rank >= 10) return 60f * sizeScale
    val ink = top10DigitInkEm('0' + rank)
    val right = ink.second * fontSp * Top10SingleDigitScaleX
    val width = (ink.second - ink.first) * fontSp * Top10SingleDigitScaleX
    return right - Top10PosterOverlapFraction * width
}

/** Condensed Netflix-style rank number: pure-black fill with a subtle dark-gray outline. */
@Composable
private fun NetflixTop10RankNumber(
    rank: String,
    fontSp: Float,
    modifier: Modifier = Modifier,
) {
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    val fontFamily = LocalTextStyle.current.fontFamily
    val twoDigit = rank.length > 1
    val scaleX = if (twoDigit) Top10TwoDigitScaleX else Top10SingleDigitScaleX
    val strokePx = with(density) { Top10RankStrokeDp.dp.toPx() }
    val fillStyle = TextStyle(
        color = Color(0xFF000000),
        fontSize = fontSp.sp,
        fontWeight = FontWeight.Black,
        fontFamily = fontFamily,
        letterSpacing = if (twoDigit) Top10TwoDigitLetterSpacingSp.sp else 0.sp,
    )
    val strokeStyle = fillStyle.copy(
        color = Color(0xFF606060),
        // Compensate for the horizontal squeeze so the outline keeps its dp width on the sides.
        drawStyle = Stroke(width = strokePx / scaleX, join = StrokeJoin.Round),
    )
    val fillLayout = measurer.measure(text = rank, style = fillStyle, softWrap = false, maxLines = 1)
    val strokeLayout = measurer.measure(text = rank, style = strokeStyle, softWrap = false, maxLines = 1)
    Canvas(modifier = modifier) {
        // Baseline sits just above the canvas (poster) bottom so the outline's bottom edge
        // lands on the poster bottom; +1dp leaves room for digits that dip below the baseline.
        val baselineY = size.height - strokePx * 0.5f - 1.dp.toPx()
        val origin = Offset(0f, baselineY - fillLayout.firstBaseline)
        withTransform({
            scale(scaleX = scaleX, scaleY = 1f, pivot = Offset.Zero)
        }) {
            drawText(textLayoutResult = fillLayout, topLeft = origin)
            drawText(textLayoutResult = strokeLayout, topLeft = origin)
        }
    }
}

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
    val posterWidthDp = rememberPosterCardStyleUiState().widthDp.toFloat()
    // Scale the rank glyphs with the user's poster size (default poster: 126dp wide).
    val rankFontSp = Top10RankFontSp * (posterWidthDp / 126f)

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
                letterSpacing = NetflixTokens.HeaderTracking,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }

        LazyRow(
            contentPadding = PaddingValues(horizontal = sectionPadding),
            horizontalArrangement = Arrangement.spacedBy(Top10ItemSpacing),
        ) {
            itemsIndexed(
                items = topEntries,
                key = { idx, item -> "top10_${idx}_${item.stableKey()}" },
            ) { index, item ->
                val rankNumber = index + 1
                val posterStart = top10PosterStartDp(rankNumber, rankFontSp).dp
                Box(contentAlignment = Alignment.BottomStart) {
                    // Rank number first so it is drawn BEHIND the poster; it fills the item
                    // and is bottom-aligned with the poster bottom.
                    NetflixTop10RankNumber(
                        rank = rankNumber.toString(),
                        fontSp = rankFontSp,
                        modifier = Modifier.matchParentSize(),
                    )
                    Box(modifier = Modifier.padding(start = posterStart)) {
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

internal const val ORANEFLIX_HEADER_TITLE = "Onyx"

/**
 * OraneFlix mark: a bold geometric "O" in Netflix red (#E50914) with a deeper crimson (#B20710)
 * ribbon fold on the right side for two-tone depth, drawn crisply with Canvas.
 */
@Composable
internal fun OraneFlixMonogram(modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        val stroke = w * 0.30f
        val inset = stroke / 2f
        // Deep crimson base ring (shows as the ribbon shadow along the edges).
        drawOval(
            color = Color(0xFFB20710),
            topLeft = Offset(inset * 0.6f, inset * 0.6f),
            size = Size(w - inset * 1.2f, h - inset * 1.2f),
            style = Stroke(width = stroke * 1.12f),
        )
        // Bright red ring.
        drawOval(
            color = Color(0xFFE50914),
            topLeft = Offset(inset, inset),
            size = Size(w - stroke, h - stroke),
            style = Stroke(width = stroke),
        )
        // Right-side ribbon fold: a darker crimson band overlapping the right stroke.
        val foldWidth = stroke * 0.9f
        drawRoundRect(
            brush = Brush.verticalGradient(
                colors = listOf(Color(0xFFB20710), Color(0xFF7A0509), Color(0xFFB20710)),
            ),
            topLeft = Offset(w - foldWidth - w * 0.02f, h * 0.20f),
            size = Size(foldWidth, h * 0.60f),
            cornerRadius = CornerRadius(foldWidth / 2f, foldWidth / 2f),
        )
        // Small bright highlight on the upper-left of the ring.
        drawArc(
            color = Color(0xFFFF3B45),
            startAngle = 190f,
            sweepAngle = 50f,
            useCenter = false,
            topLeft = Offset(inset, inset),
            size = Size(w - stroke, h - stroke),
            style = Stroke(width = stroke * 0.45f),
        )
    }
}
