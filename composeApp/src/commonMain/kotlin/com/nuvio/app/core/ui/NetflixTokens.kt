package com.nuvio.app.core.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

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
    val TextSecondary = Color(0xFFB3B3B3)
    val SubtleBorder = Color.White.copy(alpha = 0.14f)
    val PillBorder = Color.White.copy(alpha = 0.35f)
    val PillFill = Color.Black.copy(alpha = 0.38f)

    val PosterCornerRadius = 6.dp
    val HeroCardCornerRadius = 12.dp
    val ActionButtonCornerRadius = 6.dp
    val StreamCardCornerRadius = 8.dp
}
