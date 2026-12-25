package com.nuvio.app.core.ui

import androidx.compose.animation.core.Spring
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.snap
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.changedToUpIgnoreConsumed
import androidx.compose.ui.input.pointer.pointerInput
import kotlin.math.abs

/**
 * Onyx tactile press feedback: the element scales down to [targetScale] (0.96-0.97) the
 * instant a finger lands, then springs back on release. Presses are observed in the
 * Initial pointer pass without consuming them, so existing click / long-press / scroll
 * handling (including poster lift + zoom) keeps working unchanged.
 *
 * A horizontal or vertical drag cancels the press so a swipe cannot leave the card stuck
 * shrunk. Reduce Motion skips the scale animation entirely.
 */
@Composable
fun Modifier.onyxPressScale(
    targetScale: Float = 0.965f,
    enabled: Boolean = true,
): Modifier {
    var pressed by remember { mutableStateOf(false) }
    val reduceMotion = rememberOnyxReduceMotion()
    val dragSlop = with(LocalDensity.current) { 8f * density }
    val scale by animateFloatAsState(
        targetValue = if (enabled && pressed && !reduceMotion) targetScale else 1f,
        animationSpec = if (reduceMotion) {
            snap()
        } else {
            spring(
                dampingRatio = 0.83f,
                stiffness = Spring.StiffnessMedium,
            )
        },
        label = "onyxPressScale",
    )
    if (!enabled || reduceMotion) return this
    return this
        .pointerInput(dragSlop) {
            awaitPointerEventScope {
                while (true) {
                    val down = awaitPointerEvent(PointerEventPass.Initial)
                    val downChange = down.changes.firstOrNull { it.pressed } ?: continue
                    val origin = downChange.position
                    pressed = true
                    var cancelled = false
                    while (true) {
                        val event = awaitPointerEvent(PointerEventPass.Initial)
                        val change = event.changes.firstOrNull()
                        if (change == null) {
                            cancelled = true
                            break
                        }
                        val delta = change.position - origin
                        if (abs(delta.x) > dragSlop || abs(delta.y) > dragSlop) {
                            cancelled = true
                            break
                        }
                        if (!change.pressed || change.changedToUpIgnoreConsumed()) {
                            break
                        }
                    }
                    pressed = false
                    if (cancelled) {
                        // Drain the rest of the gesture so the next press starts clean.
                        while (true) {
                            val event = awaitPointerEvent(PointerEventPass.Initial)
                            if (event.changes.none { it.pressed }) break
                        }
                    }
                }
            }
        }
        .graphicsLayer {
            scaleX = scale
            scaleY = scale
        }
}

@Composable
internal expect fun rememberOnyxReduceMotion(): Boolean
