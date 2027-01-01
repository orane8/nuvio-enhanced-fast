package com.nuvio.app.core.ui

import androidx.compose.foundation.Indication
import androidx.compose.foundation.IndicationNodeFactory
import androidx.compose.foundation.interaction.FocusInteraction
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.PressInteraction
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.node.DelegatableNode
import androidx.compose.ui.node.DrawModifierNode
import androidx.compose.ui.node.invalidateDraw
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import kotlinx.coroutines.flow.collect

/** Android TV-only presentation. All other platforms keep their existing layout. */
val LocalOnyxTv = staticCompositionLocalOf { false }
internal val OnyxTvFocusColor = Color(0xFF56DFFF)

/** Paint after the content: an inset dark keyline and bright cyan ring stay readable
 * on white buttons, dark menus and artwork. No scale or animation that clips in lists. */
private fun DrawScope.drawTvFocus(radius: Dp) {
    val inset = 2.5.dp.toPx()
    if (size.width <= inset * 2 || size.height <= inset * 2) return
    val bounds = Size(size.width - inset * 2, size.height - inset * 2)
    val corner = CornerRadius(radius.toPx())
    drawRoundRect(Color.Black.copy(alpha = .90f), Offset(inset, inset), bounds,
        cornerRadius = corner, style = Stroke(5.dp.toPx()))
    drawRoundRect(OnyxTvFocusColor, Offset(inset, inset), bounds,
        cornerRadius = corner, style = Stroke(3.dp.toPx()))
}

/** Explicit focus ring for text fields and Material components with their own indications. */
@Composable
internal fun Modifier.onyxTvFocusRing(radius: Dp = 10.dp): Modifier {
    if (!LocalOnyxTv.current) return this
    var focused by remember { mutableStateOf(false) }
    return this
        .onFocusChanged { focused = it.hasFocus }
        .drawWithContent {
            drawContent()
            if (focused) drawTvFocus(radius)
        }
}

/** Covers default clickable, combinedClickable and selectable controls throughout TV. */
internal object OnyxTvIndication : IndicationNodeFactory {
    override fun create(interactionSource: InteractionSource): DelegatableNode =
        OnyxTvIndicationNode(interactionSource)
    override fun equals(other: Any?): Boolean = other === this
    override fun hashCode(): Int = 87603
}

private class OnyxTvIndicationNode(private val interactionSource: InteractionSource) :
    Modifier.Node(), DrawModifierNode {
    private var focused = false
    private var pressed = false

    override fun onAttach() {
        coroutineScope.launch {
            interactionSource.interactions.collect { interaction ->
                when (interaction) {
                    is FocusInteraction.Focus -> focused = true
                    is FocusInteraction.Unfocus -> focused = false
                    is PressInteraction.Press -> pressed = true
                    is PressInteraction.Release, is PressInteraction.Cancel -> pressed = false
                    else -> return@collect
                }
                invalidateDraw()
            }
        }
    }

    override fun ContentDrawScope.draw() {
        drawContent()
        if (pressed) drawRect(OnyxTvFocusColor.copy(alpha = .18f))
        if (focused) drawTvFocus(8.dp)
    }
}

@Composable
internal fun tvFocusIndicationOrNull(): Indication? =
    if (LocalOnyxTv.current) OnyxTvIndication else null
