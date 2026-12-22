package com.nuvio.app.features.player

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlin.time.TimeMark
import kotlin.time.TimeSource
import kotlinx.coroutines.delay

internal val StartupSpinnerDelay = 3.seconds

/**
 * Times one wait across both black startup surfaces. Finding a source and opening the player are
 * separate screens, and restarting the delay on each would leave a slow start black for twice as long.
 */
internal class StartupWaitClock(private val timeSource: TimeSource = TimeSource.Monotonic) {
    private var visibleSurfaces = 0
    private var startedAt: TimeMark? = null
    private var lastLeftAt: TimeMark? = null

    fun enter() {
        val continuing = visibleSurfaces > 0 ||
            lastLeftAt?.let { it.elapsedNow() < HandoffGrace } == true
        if (!continuing) startedAt = timeSource.markNow()
        visibleSurfaces++
    }

    fun leave() {
        visibleSurfaces = (visibleSurfaces - 1).coerceAtLeast(0)
        lastLeftAt = timeSource.markNow()
    }

    fun remaining(delay: Duration): Duration =
        (delay - (startedAt?.elapsedNow() ?: Duration.ZERO)).coerceAtLeast(Duration.ZERO)

    private companion object {
        val HandoffGrace = 700.milliseconds
    }
}

private val sharedStartupWait = StartupWaitClock()

/** Stays hidden on a normal start; appears only once the wait is long enough to look frozen. */
@Composable
internal fun DelayedStartupSpinner(modifier: Modifier = Modifier) {
    var visible by remember { mutableStateOf(false) }
    DisposableEffect(Unit) {
        sharedStartupWait.enter()
        onDispose { sharedStartupWait.leave() }
    }
    LaunchedEffect(Unit) {
        delay(sharedStartupWait.remaining(StartupSpinnerDelay))
        visible = true
    }
    AnimatedVisibility(visible = visible, modifier = modifier, enter = fadeIn(), exit = fadeOut()) {
        CircularProgressIndicator(
            modifier = Modifier.size(32.dp),
            color = Color.White,
            trackColor = Color.White.copy(alpha = 0.18f),
            strokeWidth = 3.dp,
        )
    }
}
