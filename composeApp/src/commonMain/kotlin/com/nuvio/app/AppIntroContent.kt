package com.nuvio.app

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.dp
import com.nuvio.app.core.ui.rememberOnyxReduceMotion
import kotlinx.coroutines.launch

internal const val AppIntroMinDurationMs = 1300L
internal const val AppLaunchIntroMaxDurationMs = 5000L

@Composable
internal fun AppIntroContent(
    modifier: Modifier = Modifier,
    playIntro: Boolean = false,
    onIntroFinished: () -> Unit = {},
) {
    if (playIntro) {
        LaunchIntroContent(modifier = modifier, onIntroFinished = onIntroFinished)
        return
    }
    val reduceMotion = rememberOnyxReduceMotion()
    val wordmarkAlpha = remember { Animatable(if (reduceMotion) 1f else 0f) }
    val wordmarkScale = remember { Animatable(if (reduceMotion) 1f else 0.86f) }
    val glowAlpha = remember { Animatable(if (reduceMotion) 1f else 0f) }

    LaunchedEffect(Unit) {
        if (reduceMotion) return@LaunchedEffect
        launch {
            glowAlpha.animateTo(1f, tween(durationMillis = 600, easing = FastOutSlowInEasing))
        }
        launch {
            wordmarkAlpha.animateTo(1f, tween(durationMillis = 450, easing = FastOutSlowInEasing))
        }
        wordmarkScale.animateTo(
            targetValue = 1f,
            animationSpec = tween(durationMillis = 650, easing = FastOutSlowInEasing),
        )
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(OnyxLaunchBackground),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(260.dp)
                .graphicsLayer { alpha = glowAlpha.value }
                .background(
                    brush = Brush.radialGradient(
                        colorStops = arrayOf(
                            0.0f to Color(0xFFE50914).copy(alpha = 0.22f),
                            0.45f to Color(0xFFE50914).copy(alpha = 0.08f),
                            1.0f to Color.Transparent,
                        ),
                    ),
                ),
        )
        OnyxLaunchMark(alpha = wordmarkAlpha.value, scale = wordmarkScale.value)
    }
}

@Composable
private fun LaunchIntroContent(modifier: Modifier, onIntroFinished: () -> Unit) {
    Box(
        modifier = modifier
            .fillMaxSize()
            .background(OnyxLaunchBackground),
        contentAlignment = Alignment.Center,
    ) {
        LaunchAnimation(onFinished = onIntroFinished)
    }
}
