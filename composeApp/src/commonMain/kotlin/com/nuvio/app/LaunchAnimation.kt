package com.nuvio.app

import com.nuvio.app.core.ui.rememberOnyxDragonMarkPainter

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nuvio.app.core.ui.rememberOnyxReduceMotion
import com.nuvio.app.features.settings.AppIconOption
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import nuvio.composeapp.generated.resources.Res
import nuvio.composeapp.generated.resources.app_brand_name
import org.jetbrains.compose.resources.stringResource

internal val LocalLaunchAnimationLoading = staticCompositionLocalOf<((Boolean) -> Unit)?> { null }

internal val LocalLaunchIcon = staticCompositionLocalOf { AppIconOption.ORIGINAL }

/** Obsidian backdrop used by the Onyx launch screen. */
internal val OnyxLaunchBackground = Color(0xFF08080A)

/**
 * Onyx launch mark: the Coiled Dragon app icon with a tracked "ONYX" wordmark beneath it.
 * Replaces the old Nuvio Lottie splash so no Nuvio logo can appear on launch.
 */
@Composable
internal fun OnyxLaunchMark(
    modifier: Modifier = Modifier,
    iconSize: androidx.compose.ui.unit.Dp = 124.dp,
    alpha: Float = 1f,
    scale: Float = 1f,
) {
    Column(
        modifier = modifier.graphicsLayer {
            this.alpha = alpha
            scaleX = scale
            scaleY = scale
        },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Image(
            painter = rememberOnyxDragonMarkPainter(),
            contentDescription = stringResource(Res.string.app_brand_name),
            modifier = Modifier
                .size(iconSize)
                .clip(RoundedCornerShape(iconSize * 0.2237f)),
        )
        Spacer(modifier = Modifier.height(22.dp))
        Text(
            text = "ONYX",
            color = Color.White,
            fontSize = 26.sp,
            fontWeight = FontWeight.Bold,
            letterSpacing = 8.sp,
        )
    }
}

@Composable
internal fun LaunchAnimation(onFinished: () -> Unit) {
    val currentOnFinished by rememberUpdatedState(onFinished)
    val reduceMotion = rememberOnyxReduceMotion()
    val alpha = remember { Animatable(if (reduceMotion) 1f else 0f) }
    val scale = remember { Animatable(if (reduceMotion) 1f else 0.86f) }

    LaunchedEffect(Unit) {
        if (!reduceMotion) {
            launch { scale.animateTo(1f, tween(durationMillis = 650, easing = FastOutSlowInEasing)) }
            alpha.animateTo(1f, tween(durationMillis = 450, easing = FastOutSlowInEasing))
        }
        delay(650)
        currentOnFinished()
    }

    OnyxLaunchMark(alpha = alpha.value, scale = scale.value)
}
