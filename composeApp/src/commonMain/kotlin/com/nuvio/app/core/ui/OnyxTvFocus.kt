package com.nuvio.app.core.ui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Android TV-only presentation. All other platforms keep their existing layout. */
val LocalOnyxTv = staticCompositionLocalOf { false }

@Composable
internal fun Modifier.onyxTvFocusRing(radius: Dp = 10.dp): Modifier {
    if (!LocalOnyxTv.current) return this
    var focused by remember { mutableStateOf(false) }
    val scale by animateFloatAsState(if (focused) 1.035f else 1f)
    return this
        .onFocusChanged { focused = it.hasFocus }
        .scale(scale)
        .border(if (focused) 2.dp else 0.dp,
            if (focused) Color(0xfff5f5f5) else Color.Transparent,
            RoundedCornerShape(radius))
}
