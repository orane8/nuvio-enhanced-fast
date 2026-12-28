package com.nuvio.app.features.streams

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandHorizontally
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.nuvio.app.core.ui.NetflixTokens
import com.nuvio.app.core.ui.SkeletonBlock
import com.nuvio.app.features.debrid.DebridProviders
import androidx.compose.ui.graphics.compositeOver
import com.nuvio.app.core.ui.glass.ambientLiquidGlass
import com.nuvio.app.core.ui.glass.isAmbientLiquidGlassActive
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Shadow
import com.nuvio.app.features.usenet.isLabelBadge
import nuvio.composeapp.generated.resources.Res
import nuvio.composeapp.generated.resources.streams_last_used
import nuvio.composeapp.generated.resources.onyx_stream_recommended
import org.jetbrains.compose.resources.stringResource

internal val LocalStreamHighlight = staticCompositionLocalOf<(StreamItem) -> String?> { { null } }

/** Stream that gets the Netflix Red recommended border (best match, else the top stream). */
internal val LocalRecommendedStream = staticCompositionLocalOf<StreamItem?> { null }

internal val LocalLastUsedStream = staticCompositionLocalOf<(StreamItem) -> Boolean> { { false } }

internal data class SharedStream(
    val label: String,
    val stream: StreamItem,
)

internal val LocalSharedStream = staticCompositionLocalOf<SharedStream?> { null }

@Composable
internal fun StreamCard(
    stream: StreamItem,
    enabled: Boolean,
    appendInstantServiceToDefaultName: Boolean,
    showFileSizeBadges: Boolean,
    showAddonLogo: Boolean,
    badgePlacement: StreamBadgePlacement,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
    isCurrent: Boolean = false,
    currentLabel: String? = null,
    outlined: Boolean = false,
    recommended: Boolean = false,
    showLastUsedWhenCurrent: Boolean = false,
) {
    val partyLabel = if (isCurrent) null else LocalStreamHighlight.current(stream)
    val lastUsed = (!isCurrent || showLastUsedWhenCurrent) && LocalLastUsedStream.current(stream)
    val isRecommended = recommended || LocalRecommendedStream.current === stream
    val cardShape = RoundedCornerShape(10.dp)
    val badgeImages = stream.badges.filter { it.imageURL.isNotBlank() }
    val labelBadges = stream.badges.filter { it.isLabelBadge() }
    val hasBadges = badgeImages.isNotEmpty() || labelBadges.isNotEmpty() ||
        (showFileSizeBadges && stream.behaviorHints.videoSize != null)
    Row(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = 68.dp)
            .clip(cardShape)
            .background(when {
                isCurrent -> Color(0xFF222222)
                isRecommended -> Color(0xFF2A1519)
                else -> Color(0xFF1A1A1A)
            })
            .then(
                if (isCurrent || outlined || isRecommended) {
                    Modifier.border(
                        width = 1.dp,
                        color = NetflixTokens.Red,
                        shape = cardShape,
                    )
                } else {
                    Modifier.border(
                        width = 1.dp,
                        color = Color(0xFF2A2A2A),
                        shape = cardShape,
                    )
                },
            )
            .combinedClickable(
                enabled = enabled,
                onClick = onClick,
                onLongClick = onLongClick,
            )
            .padding(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val info = remember(stream) { SmartStreamQuality.read(stream) }
        Column(modifier = Modifier.weight(1f)) {
            if (isRecommended && !isCurrent) {
                Text(
                    text = stringResource(Res.string.onyx_stream_recommended),
                    color = Color(0xFFFF8790),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                )
                Spacer(Modifier.height(4.dp))
            }
            // Row 1: provider / addon title (left) and file size (right)
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                val debridName = stream.debridCacheStatus?.let { status ->
                    DebridProviders.shortName(status.providerId).ifBlank { status.providerName.trim() }
                }?.takeIf { it.isNotBlank() }
                val providerTitle = listOfNotNull(
                    stream.addonName.takeIf { it.isNotBlank() },
                    debridName?.takeIf { !stream.addonName.contains(it, ignoreCase = true) },
                ).joinToString(" · ").ifBlank { stream.streamLabel }
                Text(
                    text = providerTitle,
                    modifier = Modifier.weight(1f),
                    color = NetflixTokens.TextPrimary,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                if (isCurrent && !currentLabel.isNullOrBlank()) {
                    Spacer(modifier = Modifier.width(8.dp))
                    CurrentStreamBadge(label = currentLabel)
                }
                if (lastUsed) {
                    Spacer(modifier = Modifier.width(8.dp))
                    LastUsedStreamBadge()
                }
                if (partyLabel != null) {
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = partyLabel,
                        color = NetflixTokens.Red,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                info.sizeBytes?.let { bytes ->
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = formatSmartSize(bytes),
                        color = Color(0xFFE5E5E5),
                        fontSize = 12.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                    )
                }
            }

            // Row 2: one-line stream filename / description
            val detail = stream.streamSubtitle?.takeIf { it.isNotBlank() } ?: stream.streamLabel
            if (detail.isNotBlank()) {
                Spacer(modifier = Modifier.height(3.dp))
                Text(
                    text = detail.replace('\n', ' ').replace('\r', ' '),
                    color = Color(0xFF999999),
                    fontSize = 12.sp,
                    lineHeight = 16.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }

            // Row 3: color-coded quality badges
            NetflixStreamQualityBadges(stream = stream, info = info)

            if (hasBadges && badgePlacement == StreamBadgePlacement.BOTTOM && (badgeImages.isNotEmpty() || labelBadges.isNotEmpty())) {
                Spacer(modifier = Modifier.height(5.dp))
                StreamCardBadgeRow(
                    badgeImages = badgeImages,
                    labelBadges = labelBadges,
                    stream = stream,
                    showFileSizeBadges = false,
                )
            }
        }

        if (showAddonLogo) {
            Spacer(modifier = Modifier.width(12.dp))
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                if (!stream.addonLogo.isNullOrBlank()) {
                    AsyncImage(
                        model = stream.addonLogo,
                        contentDescription = stream.displayAddonName(),
                        modifier = Modifier
                            .size(28.dp)
                            .clip(RoundedCornerShape(6.dp)),
                        contentScale = ContentScale.Fit,
                    )
                }
                Spacer(modifier = Modifier.height(2.dp))
                Text(
                    text = stream.displayAddonName(),
                    style = MaterialTheme.typography.labelSmall.copy(fontSize = 10.sp, shadow = streamGlassTextShadow()),
                    color = Color.White,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}

private enum class SheetBadgeTone { RED, NEUTRAL, PURPLE, GOLD, BLUE, GREEN }

/** Color-coded quality / source badges matching the Select Stream sheet design. */
@Composable
private fun NetflixStreamQualityBadges(stream: StreamItem, info: SmartStreamInfo) {
    val badges = buildList<Pair<String, SheetBadgeTone>> {
        info.resolution?.let { res ->
            add(res.label to if (res == SmartResolution.UHD4K) SheetBadgeTone.RED else SheetBadgeTone.NEUTRAL)
        }
        info.hdr?.let { hdr ->
            if (hdr == SmartHdr.DOLBY_VISION) add("DV" to SheetBadgeTone.PURPLE) else add(hdr.label to SheetBadgeTone.GOLD)
        }
        if (SmartAudio.ATMOS in info.audio) add("ATMOS" to SheetBadgeTone.BLUE)
        else if (SmartAudio.DTS_TRUEHD in info.audio) add("DTS" to SheetBadgeTone.BLUE)
        else if (SmartAudio.DOLBY_DIGITAL in info.audio) add("5.1" to SheetBadgeTone.BLUE)
        info.source?.let { add(it.label to SheetBadgeTone.NEUTRAL) }
        info.codec?.takeIf { it != SmartCodec.OTHER }?.let { add(it.label to SheetBadgeTone.NEUTRAL) }
        if (info.instant == SmartInstant.YES) {
            val short = stream.debridCacheStatus?.let { DebridProviders.shortName(it.providerId) }.orEmpty().trim()
            add((if (short.isNotBlank()) short.uppercase() + "+" else "Cached") to SheetBadgeTone.GREEN)
        }
    }
    Spacer(modifier = Modifier.height(7.dp))
    Row(
        modifier = Modifier.horizontalScroll(rememberScrollState()),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        if (badges.none { it.second == SheetBadgeTone.RED || it.second == SheetBadgeTone.NEUTRAL && it.first.endsWith("p") } && info.resolution == null) {
            NetflixQualityPill(text = "HD", tone = SheetBadgeTone.NEUTRAL)
        }
        badges.forEach { (label, tone) -> NetflixQualityPill(text = label, tone = tone) }
    }
}

@Composable
private fun NetflixQualityPill(text: String, tone: SheetBadgeTone) {
    if (text.isBlank()) return
    val fill = when (tone) {
        SheetBadgeTone.RED -> Color(0xFFE50914).copy(alpha = 0.22f)
        SheetBadgeTone.NEUTRAL -> Color(0xFF2C2C2C)
        SheetBadgeTone.PURPLE -> Color(0xFF7B2CBF).copy(alpha = 0.28f)
        SheetBadgeTone.GOLD -> Color(0xFFB47B00).copy(alpha = 0.28f)
        SheetBadgeTone.BLUE -> Color(0xFF1D4ED8).copy(alpha = 0.28f)
        SheetBadgeTone.GREEN -> Color(0xFF15803D).copy(alpha = 0.30f)
    }
    val textColor = when (tone) {
        SheetBadgeTone.RED -> Color(0xFFFF4D57)
        SheetBadgeTone.NEUTRAL -> Color.White
        SheetBadgeTone.PURPLE -> Color(0xFFC77DFF)
        SheetBadgeTone.GOLD -> Color(0xFFFFD166)
        SheetBadgeTone.BLUE -> Color(0xFF60A5FA)
        SheetBadgeTone.GREEN -> Color(0xFF4ADE80)
    }
    val shape = RoundedCornerShape(4.dp)
    Box(
        modifier = Modifier
            .clip(shape)
            .background(fill)
            .padding(horizontal = 6.dp, vertical = 2.dp),
    ) {
        Text(
            text = text,
            color = textColor,
            fontSize = 10.sp,
            fontWeight = FontWeight.Bold,
            letterSpacing = 0.3.sp,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
internal fun StreamCardSkeleton(modifier: Modifier = Modifier) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = 68.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(Color.White.copy(alpha = 0.05f))
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
    ) {
        SkeletonBlock(modifier = Modifier.fillMaxWidth(0.55f), height = 14.dp, cornerRadius = 4.dp)
        SkeletonBlock(modifier = Modifier.fillMaxWidth(0.85f), height = 10.dp, cornerRadius = 4.dp)
    }
}

@Composable
private fun StreamCardBadgeRow(
    badgeImages: List<StreamBadge>,
    labelBadges: List<StreamBadge>,
    stream: StreamItem,
    showFileSizeBadges: Boolean,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier.horizontalScroll(rememberScrollState()),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        labelBadges.forEach { badge ->
            StreamLabelBadge(badge = badge)
        }
        badgeImages.forEach { badge ->
            StreamBadgeImage(badge = badge)
        }
        if (showFileSizeBadges) {
            StreamFileSizeBadge(stream = stream)
        }
    }
}

@Composable
private fun StreamNameWithInstantService(
    stream: StreamItem,
    appendInstantServiceToDefaultName: Boolean,
    trailingContent: @Composable RowScope.() -> Unit = {},
) {
    val nameStyle = MaterialTheme.typography.bodyMedium.copy(
        fontSize = 14.sp,
        fontWeight = FontWeight.Bold,
        lineHeight = 20.sp,
        letterSpacing = 0.sp,
        shadow = streamGlassTextShadow(),
    )
    val instantLabel = if (appendInstantServiceToDefaultName) {
        stream.instantServiceLabel()
    } else {
        null
    }
    val showInstantLabel = instantLabel != null
    val visibleState = remember(stream.streamLabel) {
        MutableTransitionState(showInstantLabel)
    }
    visibleState.targetState = showInstantLabel

    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = stream.streamLabel,
            modifier = Modifier.weight(1f, fill = false),
            style = nameStyle,
            color = Color.White,
        )
        AnimatedVisibility(
            visibleState = visibleState,
            enter = fadeIn(animationSpec = tween(durationMillis = 260)) +
                expandHorizontally(
                    animationSpec = tween(durationMillis = 260),
                    expandFrom = Alignment.Start,
                ),
            exit = fadeOut(animationSpec = tween(durationMillis = 120)) +
                shrinkHorizontally(
                    animationSpec = tween(durationMillis = 120),
                    shrinkTowards = Alignment.Start,
                ),
            label = "streamNameInstantService",
        ) {
            Text(
                text = " ${instantLabel.orEmpty()}",
                style = nameStyle,
                color = Color.White,
            )
        }
        trailingContent()
    }
}

@Composable
private fun CurrentStreamBadge(label: String) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(999.dp))
            .background(MaterialTheme.colorScheme.primary)
            .padding(horizontal = 8.dp, vertical = 3.dp),
    ) {
        Text(
            text = label,
            color = MaterialTheme.colorScheme.onPrimary,
            fontSize = 11.sp,
            fontWeight = FontWeight.SemiBold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun LastUsedStreamBadge() {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(6.dp))
            .background(LastUsedBadgeColor)
            .padding(horizontal = 6.dp, vertical = 2.dp),
    ) {
        Text(
            text = stringResource(Res.string.streams_last_used).uppercase(),
            color = Color.Black,
            fontSize = 10.sp,
            fontWeight = FontWeight.Bold,
            letterSpacing = 0.4.sp,
            maxLines = 1,
        )
    }
}

private val LastUsedBadgeColor = Color(0xFFF5C84C)

internal const val StreamGlassTintAlpha = 0.45f

internal val StreamGlassTint: Color = Color.White.copy(alpha = 0.05f)
    .compositeOver(Color.Black.copy(alpha = StreamGlassTintAlpha))

private val StreamGlassTextShadow = Shadow(
    color = Color.Black.copy(alpha = 0.6f),
    offset = Offset(0f, 1f),
    blurRadius = 4f,
)

@Composable
internal fun streamGlassTextShadow(): Shadow? =
    if (isAmbientLiquidGlassActive()) StreamGlassTextShadow else null

private fun StreamItem.instantServiceLabel(): String? {
    val status = debridCacheStatus ?: return null
    if (status.state != StreamDebridCacheState.CACHED) return null
    val providerLabel = DebridProviders.shortName(status.providerId)
        .ifBlank { status.providerName.trim() }
        .ifBlank { DebridProviders.displayName(status.providerId) }
    return "- $providerLabel Instant"
}
