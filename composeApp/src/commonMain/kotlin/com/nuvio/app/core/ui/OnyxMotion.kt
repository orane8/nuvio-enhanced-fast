package com.nuvio.app.core.ui

import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput

/**
 * Onyx tactile press feedback: the element scales down to [targetScale] (0.96-0.97) the
 * instant a finger lands, then springs back on release. Presses are observed in the
 * Initial pointer pass without consuming them, so existing click / long-press / scroll
 * handling (including poster lift + zoom) keeps working unchanged.
 */
@Composable
fun Modifier.onyxPressScale(
    targetScale: Float = 0.965f,
    enabled: Boolean = true,
): Modifier {
    var pressed by remember { mutableStateOf(false) }
    val scale by animateFloatAsState(
        targetValue = if (enabled && pressed) targetScale else 1f,
        animationSpec = spring(
            dampingRatio = 0.72f,
            stiffness = Spring.StiffnessMediumLow,
        ),
        label = "onyxPressScale",
    )
    if (!enabled) return this
    return this
        .pointerInput(Unit) {
            awaitPointerEventScope {
                while (true) {
                    val event = awaitPointerEvent(PointerEventPass.Initial)
                    val anyPressed = event.changes.any { it.pressed }
                    if (anyPressed != pressed) pressed = anyPressed
                }
            }
        }
        .graphicsLayer {
            scaleX = scale
            scaleY = scale
        }
}
