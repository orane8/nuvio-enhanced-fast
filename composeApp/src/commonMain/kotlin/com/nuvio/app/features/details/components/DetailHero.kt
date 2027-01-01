package com.nuvio.app.features.details.components

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.nuvio.app.core.ui.NetflixTokens
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.VolumeOff
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.graphics.graphicsLayer
import coil3.compose.AsyncImage
import com.nuvio.app.core.ui.focusedAlignment
import com.nuvio.app.core.ui.rememberBackdropFocusState
import com.nuvio.app.core.ui.revealAlpha
import com.nuvio.app.core.ui.heroStretchHeight
import com.nuvio.app.core.ui.heroStretchZoom
import com.nuvio.app.core.ui.platformNativeBarButtonAnchor
import com.nuvio.app.core.ui.platformPhysicalTopInset
import com.nuvio.app.features.details.MetaDetails
import com.nuvio.app.features.details.formatRuntimeForDisplay
import com.nuvio.app.features.player.MiniPlayerController
import nuvio.composeapp.generated.resources.*
import org.jetbrains.compose.resources.stringResource
import com.nuvio.app.core.ui.LocalVerticalBarPadding
import com.nuvio.app.core.ui.verticalBarWidth
import com.nuvio.app.navigation.LocalUseNativeNavigation

@Composable
fun DetailHero(
    meta: MetaDetails,
    isTablet: Boolean = false,
    scrollOffset: () -> Int = { 0 },
    stretchPx: () -> Float = { 0f },
    contentMaxWidth: Dp = 560.dp,
    onHeightChanged: (Int) -> Unit = {},
    heroTrailerSourceUrl: String? = null,
    heroTrailerSourceAudioUrl: String? = null,
    heroTrailerReady: Boolean = false,
    heroTrailerPlayWhenReady: () -> Boolean = { false },
    heroTrailerMuted: Boolean = true,
    heroGradientColor: Color? = null,
    cinematicBackground: Boolean = false,
    onBackdropLoaded: (Painter, ImageBitmap?) -> Unit = { _, _ -> },
    onHeroTrailerMuteToggle: () -> Unit = {},
    onHeroTrailerReady: () -> Unit = {},
    onHeroTrailerEnded: () -> Unit = {},
    onHeroTrailerError: () -> Unit = {},
    modifier: Modifier = Modifier,
) {
    BoxWithConstraints(
        modifier = modifier.fillMaxWidth(),
    ) {
        val statusBarInset = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
        val physicalTopInset = platformPhysicalTopInset()
        val heroTopInset = if (physicalTopInset > statusBarInset) physicalTopInset else statusBarInset
        val heroHeight = detailHeroHeight(maxWidth - verticalBarWidth(), isTablet, heroTopInset)
        val trailerAlpha by animateFloatAsState(
            targetValue = if (heroTrailerReady) 1f else 0f,
            animationSpec = tween(durationMillis = 300),
            label = "detail_hero_trailer_alpha",
        )
        val muteIconSize = if (isTablet) 20.dp else 22.dp
        val nativeBarAnchor = if (LocalUseNativeNavigation.current) platformNativeBarButtonAnchor() else null
        val heroChromeTopPadding = when {
            nativeBarAnchor != null -> nativeBarAnchor.centerY - muteIconSize / 2
            LocalUseNativeNavigation.current -> platformPhysicalTopInset() + 8.dp
            else -> WindowInsets.statusBars.asPaddingValues().calculateTopPadding() +
                8.dp +
                ((40.dp - muteIconSize) / 2)
        }
        val heroChromeEndPadding = nativeBarAnchor?.let { it.trailingCenterX - muteIconSize / 2 }
            ?: (12.dp + (40.dp - muteIconSize) / 2)
        val bottomGradientColor = if (isTablet) {
            heroGradientColor ?: MaterialTheme.colorScheme.background
        } else {
            Color.Black
        }
        var logoLoadError by remember(meta.id, meta.logo) {
            mutableStateOf(false)
        }
        val logoUrl = meta.logo?.takeIf { it.isNotBlank() }

        val heroBaseHeightPx = with(LocalDensity.current) { heroHeight.roundToPx() }
        LaunchedEffect(heroBaseHeightPx) { onHeightChanged(heroBaseHeightPx) }

        Box(
            modifier = Modifier
                .fillMaxWidth()
                .heroStretchHeight(heroHeight, stretchPx)
                .graphicsLayer {
                    clip = true
                },
        ) {
            Box(
                modifier = Modifier
                    .fillMaxSize(),
                contentAlignment = Alignment.BottomCenter,
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                ) {
                    val imageUrl = meta.background ?: meta.poster
                    if (imageUrl != null) {
                        val backdropFocus = rememberBackdropFocusState(imageUrl)
                        AsyncImage(
                            model = imageUrl,
                            contentDescription = meta.name,
                            modifier = Modifier
                                .align(Alignment.TopCenter)
                                .fillMaxWidth()
                                .height(heroHeight)
                                .heroStretchZoom(stretchPx)
                                .graphicsLayer {
                                    alpha = backdropFocus.revealAlpha
                                    translationY = scrollOffset() * 0.5f
                                    scaleX = 1.08f
                                    scaleY = 1.08f
                                },
                            alignment = backdropFocus.focusedAlignment(
                                if (isTablet) Alignment.TopCenter else Alignment.Center,
                            ),
                            contentScale = ContentScale.Crop,
                            onSuccess = { state ->
                                backdropFocus.onImageLoaded(state.result.image)
                                onBackdropLoaded(
                                    state.painter,
                                    loadedBackdropImageBitmap(state.result),
                                )
                            },
                            onError = { backdropFocus.onImageFailed() },
                        )
                    } else {
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .background(MaterialTheme.colorScheme.surface),
                        )
                    }
                    if (heroTrailerSourceUrl != null && !MiniPlayerController.isActive) {
                        HeroTrailerPlayerSurface(
                            sourceUrl = heroTrailerSourceUrl,
                            sourceAudioUrl = heroTrailerSourceAudioUrl,
                            playWhenReady = heroTrailerPlayWhenReady(),
                            muted = heroTrailerMuted,
                            modifier = Modifier
                                .align(Alignment.TopCenter)
                                .fillMaxWidth()
                                .height(heroHeight)
                                .heroStretchZoom(stretchPx)
                                .graphicsLayer {
                                    alpha = trailerAlpha
                                    translationY = scrollOffset() * 0.5f
                                    scaleX = 1.08f
                                    scaleY = 1.08f
                                },
                            onReady = onHeroTrailerReady,
                            onEnded = onHeroTrailerEnded,
                            onError = onHeroTrailerError,
                        )
                    }
                }
                if (heroTrailerSourceUrl != null) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .clickable(
                                enabled = heroTrailerReady,
                                interactionSource = remember { MutableInteractionSource() },
                                indication = com.nuvio.app.core.ui.tvFocusIndicationOrNull(),
                                onClick = onHeroTrailerMuteToggle,
                            ),
                    )
                    AnimatedContent(
                        targetState = heroTrailerMuted,
                        modifier = Modifier
                            .align(Alignment.TopEnd)
                            .padding(LocalVerticalBarPadding.current)
                            .padding(
                                top = heroChromeTopPadding,
                                end = heroChromeEndPadding,
                            )
                            .graphicsLayer {
                                alpha = trailerAlpha * 0.72f
                            },
                        transitionSpec = {
                            (fadeIn(animationSpec = tween(120)) + scaleIn(
                                initialScale = 0.82f,
                                animationSpec = tween(160),
                            )) togetherWith (fadeOut(animationSpec = tween(90)) + scaleOut(
                                targetScale = 1.12f,
                                animationSpec = tween(100),
                            ))
                        },
                        label = "detail_hero_trailer_mute_icon",
                    ) { muted ->
                        Icon(
                            imageVector = if (muted) Icons.AutoMirrored.Rounded.VolumeOff else Icons.AutoMirrored.Rounded.VolumeUp,
                            contentDescription = null,
                            tint = Color.White,
                            modifier = Modifier.size(muteIconSize),
                        )
                    }
                }

                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(if (isTablet) 360.dp else 330.dp)
                        .align(Alignment.BottomCenter)
                        .background(
                            Brush.verticalGradient(
                                colorStops = arrayOf(
                                    // Onyx eased scrim: smoothstep-like multi-stop ramp (no visible band).
                                    0.00f to Color.Transparent,
                                    0.12f to bottomGradientColor.copy(alpha = 0.02f),
                                    0.24f to bottomGradientColor.copy(alpha = 0.07f),
                                    0.36f to bottomGradientColor.copy(alpha = 0.17f),
                                    0.48f to bottomGradientColor.copy(alpha = 0.31f),
                                    0.60f to bottomGradientColor.copy(alpha = 0.48f),
                                    0.72f to bottomGradientColor.copy(alpha = 0.66f),
                                    0.84f to bottomGradientColor.copy(alpha = 0.83f),
                                    0.93f to bottomGradientColor.copy(alpha = 0.94f),
                                    1.00f to bottomGradientColor,
                                ),
                            ),
                        ),
                )

                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = if (isTablet) 32.dp else 16.dp)
                        .padding(bottom = 10.dp),
                    horizontalAlignment = if (isTablet) Alignment.Start else Alignment.CenterHorizontally,
                ) {
                    if (logoUrl != null && !logoLoadError) {
                        AsyncImage(
                            model = logoUrl,
                            contentDescription = stringResource(Res.string.detail_logo_content_description, meta.name),
                            modifier = Modifier
                                .fillMaxWidth(if (isTablet) 0.52f else 0.62f)
                                .widthIn(max = contentMaxWidth)
                                .height(if (isTablet) 68.dp else 56.dp),
                            alignment = if (isTablet) Alignment.CenterStart else Alignment.Center,
                            contentScale = ContentScale.Fit,
                            onError = { logoLoadError = true },
                        )
                    } else {
                        Text(
                            text = meta.name,
                            modifier = Modifier.fillMaxWidth(),
                            style = if (isTablet) MaterialTheme.typography.displaySmall else MaterialTheme.typography.headlineLarge,
                            fontWeight = FontWeight.Black,
                            color = NetflixTokens.TextPrimary,
                            textAlign = if (isTablet) TextAlign.Start else TextAlign.Center,
                        )
                    }

                    if (!isTablet) {
                        // Onyx / Netflix iOS phone hero: centered title logo and one clean metadata line.
                        Spacer(modifier = Modifier.height(14.dp))
                        val metaParts = buildList {
                            meta.releaseInfo?.take(4)?.takeIf { it.isNotBlank() }?.let { add(it) }
                            meta.ageRating?.takeIf { it.isNotBlank() }?.let { add(it) }
                            formatRuntimeForDisplay(meta.runtime)?.takeIf { it.isNotBlank() }?.let { add(it) }
                        }
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            if (metaParts.isNotEmpty()) {
                                Text(
                                    text = metaParts.joinToString(" \u00b7 "),
                                    color = NetflixTokens.TextSecondaryBright,
                                    fontSize = 13.5.sp,
                                    fontWeight = FontWeight.Medium,
                                    maxLines = 1,
                                )
                            }
                            listOf("4K").forEach { tag ->
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(3.dp))
                                        .border(1.dp, Color.White.copy(alpha = 0.35f), RoundedCornerShape(3.dp))
                                        .padding(horizontal = 4.dp, vertical = 0.5.dp),
                                ) {
                                    Text(
                                        text = tag,
                                        color = Color(0xFFD2D2D2),
                                        fontSize = 10.5.sp,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                }
                            }
                        }
                    } else {
                    Spacer(modifier = Modifier.height(6.dp))
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            meta.releaseInfo?.take(4)?.takeIf { it.isNotBlank() }?.let { year ->
                                Text(
                                    text = year,
                                    color = NetflixTokens.TextSecondary,
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Medium,
                                )
                            }
                            meta.ageRating?.takeIf { it.isNotBlank() }?.let { rating ->
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(3.dp))
                                        .background(NetflixTokens.ButtonDark)
                                        .border(1.dp, Color.White.copy(alpha = 0.25f), RoundedCornerShape(3.dp))
                                        .padding(horizontal = 5.dp, vertical = 1.dp),
                                ) {
                                    Text(
                                        text = rating,
                                        color = NetflixTokens.TextPrimary,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                }
                            }
                            formatRuntimeForDisplay(meta.runtime)?.takeIf { it.isNotBlank() }?.let { runtime ->
                                Text(
                                    text = runtime,
                                    color = NetflixTokens.TextSecondary,
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Medium,
                                )
                            }
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(3.dp))
                                    .border(1.dp, NetflixTokens.TextSecondary.copy(alpha = 0.6f), RoundedCornerShape(3.dp))
                                    .padding(horizontal = 4.dp, vertical = 1.dp),
                            ) {
                                Text(
                                    text = "4K",
                                    color = NetflixTokens.TextSecondary,
                                    fontSize = 10.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                            meta.imdbRating?.toDoubleOrNull()?.takeIf { it > 0.0 }?.let { imdb ->
                                Row(
                                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(3.dp))
                                            .background(Color(0xFFF5C518))
                                            .padding(horizontal = 4.dp, vertical = 1.dp),
                                    ) {
                                        Text(
                                            text = "IMDb",
                                            color = Color.Black,
                                            fontSize = 10.sp,
                                            fontWeight = FontWeight.Black,
                                        )
                                    }
                                    Text(
                                        text = formatOneDecimal(imdb),
                                        color = NetflixTokens.TextPrimary,
                                        fontSize = 13.sp,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                }
                            }
                        }
    
                        if (meta.genres.isNotEmpty()) {
                            Spacer(modifier = Modifier.height(4.dp))
                            Text(
                                text = meta.genres.take(3).joinToString(" \u2022 "),
                                style = MaterialTheme.typography.bodySmall,
                                color = NetflixTokens.TextSecondary,
                                textAlign = TextAlign.Start,
                            )
                        }
                    }
                }
            }
        }
    }
}

// Phone hero: Netflix iOS proportions, a ~16:9 (280dp) artwork area BELOW the status bar /
// Dynamic Island, so the title logo sits lower over the bottom fade instead of crowding the top.
private fun detailHeroHeight(maxWidth: Dp, isTablet: Boolean, topInset: Dp = 0.dp): Dp =
    if (!isTablet) {
        topInset + (maxWidth * (9f / 16f)).coerceIn(280.dp, 320.dp)
    } else {
        (maxWidth * 0.42f).coerceIn(300.dp, 420.dp)
    }
