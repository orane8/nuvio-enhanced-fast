package com.nuvio.app.core.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * Exact Netflix iOS dark-mode palette & layout constants used across the
 * Netflix-inspired UI redesign.
 */
object NetflixTokens {
    val Red = Color(0xFFE50914)
    val RedDark = Color(0xFFB20710)
    val Black = Color(0xFF000000)
    val Charcoal = Color(0xFF141414)
    val Surface = Color(0xFF1F1F1F)
    val ButtonDark = Color(0xFF262626)
    val StreamCard = Color(0xFF1A1A1D)
    val TextPrimary = Color(0xFFFFFFFF)
    val TextSecondary = Color(0xFFC9C9CF)
    /** Brighter secondary text for metadata / genre lines on obsidian black. */
    val TextSecondaryBright = Color(0xFFD6D6DB)
    /** Cast / Director credit lines (lifted from the old dim #8C8C8C). */
    val TextCredits = Color(0xFFB4B4BB)
    /** Subtle inner hairline that separates dark artwork and glass from obsidian black. */
    val Hairline = Color.White.copy(alpha = 0.12f)
    val HairlineWidth = 0.75.dp
    /** Optical tracking for display titles ("Onyx") and section headers. */
    val DisplayTracking = (-0.4).sp
    val HeaderTracking = (-0.3).sp
    val SubtleBorder = Color.White.copy(alpha = 0.14f)
    val PillBorder = Color.White.copy(alpha = 0.35f)
    val PillFill = Color.Black.copy(alpha = 0.38f)

    val PosterCornerRadius = 6.dp
    val HeroCardCornerRadius = 12.dp
    val ActionButtonCornerRadius = 6.dp
    val StreamCardCornerRadius = 8.dp
}
