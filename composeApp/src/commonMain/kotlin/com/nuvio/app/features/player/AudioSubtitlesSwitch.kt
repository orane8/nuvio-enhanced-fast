package com.nuvio.app.features.player

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nuvio.app.core.ui.nuvioTypeScale
import nuvio.composeapp.generated.resources.*
import org.jetbrains.compose.resources.stringResource

/**
 * Small "Audio | Subtitles" switch shown at the top of the audio and subtitle panels, so the single
 * "Audio & Subtitles" player button can reach both.
 */
@Composable
internal fun AudioSubtitlesSwitch(
    audioSelected: Boolean,
    onAudioClick: () -> Unit,
    onSubtitlesClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(percent = 50))
            .background(Color.White.copy(alpha = 0.12f))
            .padding(3.dp),
        horizontalArrangement = Arrangement.spacedBy(2.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AudioSubtitlesSwitchTab(
            label = stringResource(Res.string.compose_player_audio),
            selected = audioSelected,
            onClick = onAudioClick,
        )
        AudioSubtitlesSwitchTab(
            label = stringResource(Res.string.compose_player_subtitles),
            selected = !audioSelected,
            onClick = onSubtitlesClick,
        )
    }
}

@Composable
private fun AudioSubtitlesSwitchTab(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
) {
    Text(
        text = label,
        color = if (selected) Color.Black else Color.White.copy(alpha = 0.85f),
        style = MaterialTheme.nuvioTypeScale.labelSm.copy(
            fontSize = 13.sp,
            fontWeight = FontWeight.SemiBold,
        ),
        maxLines = 1,
        modifier = Modifier
            .clip(RoundedCornerShape(percent = 50))
            .background(if (selected) Color.White else Color.Transparent)
            .clickable(role = Role.Button, enabled = !selected, onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 6.dp),
    )
}
