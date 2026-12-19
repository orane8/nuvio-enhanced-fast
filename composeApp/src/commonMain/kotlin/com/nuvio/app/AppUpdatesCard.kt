package com.nuvio.app

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nuvio.app.core.build.AppVersionConfig
import com.nuvio.app.core.network.createApiHttpClient
import com.nuvio.app.core.ui.NetflixTokens
import io.ktor.client.request.get
import io.ktor.client.statement.bodyAsText
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

private const val UPDATE_SOURCE_URL = "https://raw.githubusercontent.com/orane8/nuvio-enhanced-fast/main/source.json"

private data class RemoteUpdateInfo(
    val version: String,
    val build: Int?,
    val downloadUrl: String,
    val notes: String?,
)

private sealed interface UpdateCheckState {
    data object Idle : UpdateCheckState
    data object Checking : UpdateCheckState
    data object UpToDate : UpdateCheckState
    data class Available(val info: RemoteUpdateInfo) : UpdateCheckState
    data class Failed(val message: String) : UpdateCheckState
}

private suspend fun fetchLatestUpdate(): RemoteUpdateInfo {
    val client = createApiHttpClient()
    try {
        val body = client.get(UPDATE_SOURCE_URL).bodyAsText()
        val root = Json { ignoreUnknownKeys = true }.parseToJsonElement(body).jsonObject
        val app = root["apps"]!!.jsonArray[0].jsonObject
        val latest = app["versions"]?.jsonArray?.firstOrNull()?.jsonObject ?: app
        fun str(key: String): String? = latest[key]?.jsonPrimitive?.contentOrNull
        return RemoteUpdateInfo(
            version = str("version").orEmpty(),
            build = str("buildVersion")?.trim()?.toIntOrNull(),
            downloadUrl = str("downloadURL") ?: app["downloadURL"]?.jsonPrimitive?.contentOrNull.orEmpty(),
            notes = str("localizedDescription"),
        )
    } finally {
        client.close()
    }
}

/** Netflix-styled "App Updates" content for the My Nuvio hub's Updates tab. */
@Composable
internal fun AppUpdatesCard(modifier: Modifier = Modifier) {
    val uriHandler = LocalUriHandler.current
    val clipboard = LocalClipboardManager.current
    val scope = rememberCoroutineScope()
    var state by remember { mutableStateOf<UpdateCheckState>(UpdateCheckState.Idle) }
    var copied by remember { mutableStateOf(false) }
    val currentBuild = AppVersionConfig.VERSION_CODE
    val currentVersion = AppVersionConfig.VERSION_NAME

    LaunchedEffect(copied) {
        if (copied) {
            delay(1600)
            copied = false
        }
    }

    val cardShape = RoundedCornerShape(12.dp)
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(cardShape)
                .background(Color(0xFF181818))
                .border(1.dp, Color(0xFF2A2A2A), cardShape)
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Column {
                Text(
                    text = "App Updates",
                    color = NetflixTokens.TextPrimary,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                )
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = "v" + currentVersion + " \u2022 Build " + currentBuild,
                    color = NetflixTokens.TextSecondary,
                    fontSize = 13.sp,
                )
            }

            when (val s = state) {
                UpdateCheckState.Idle, UpdateCheckState.Checking -> Unit
                UpdateCheckState.UpToDate -> Text(
                    text = "Up to date",
                    color = Color(0xFF4ADE80),
                    fontSize = 14.sp,
                    fontWeight = FontWeight.SemiBold,
                )
                is UpdateCheckState.Failed -> Text(
                    text = s.message,
                    color = NetflixTokens.Red,
                    fontSize = 14.sp,
                )
                is UpdateCheckState.Available -> Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(Color(0xFF222222))
                        .padding(12.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text(
                        text = "Update available: v" + s.info.version + " (Build " + (s.info.build ?: "?") + ")",
                        color = NetflixTokens.TextPrimary,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold,
                    )
                    s.info.notes?.takeIf { it.isNotBlank() }?.let { notes ->
                        Text(
                            text = notes,
                            color = NetflixTokens.TextSecondary,
                            fontSize = 13.sp,
                            maxLines = 6,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                    UpdatesButton(
                        label = "Download IPA",
                        accent = true,
                        modifier = Modifier.fillMaxWidth(),
                        onClick = { if (s.info.downloadUrl.isNotBlank()) uriHandler.openUri(s.info.downloadUrl) },
                    )
                }
            }

            UpdatesButton(
                label = if (state == UpdateCheckState.Checking) "Checking..." else "Check for Updates",
                primary = true,
                modifier = Modifier.fillMaxWidth(),
                onClick = {
                    if (state != UpdateCheckState.Checking) {
                        state = UpdateCheckState.Checking
                        scope.launch {
                            state = try {
                                val info = fetchLatestUpdate()
                                val remoteBuild = info.build
                                if (remoteBuild != null && remoteBuild > currentBuild) {
                                    UpdateCheckState.Available(info)
                                } else {
                                    UpdateCheckState.UpToDate
                                }
                            } catch (e: Exception) {
                                UpdateCheckState.Failed("Couldn't check for updates")
                            }
                        }
                    }
                },
            )
        }

        // Subtle full-width row for copying the update source URL.
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(cardShape)
                .background(Color(0xFF141414))
                .border(1.dp, Color(0xFF242424), cardShape)
                .clickable {
                    clipboard.setText(AnnotatedString(UPDATE_SOURCE_URL))
                    copied = true
                }
                .padding(horizontal = 16.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = if (copied) "Source URL copied" else "Copy Source URL",
                color = if (copied) Color(0xFF4ADE80) else NetflixTokens.TextSecondary,
                fontSize = 14.sp,
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
            )
        }
    }
}

@Composable
private fun UpdatesButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    primary: Boolean = false,
    accent: Boolean = false,
) {
    val shape = RoundedCornerShape(8.dp)
    val bg = when {
        accent -> NetflixTokens.Red
        primary -> NetflixTokens.TextPrimary
        else -> Color(0xFF2A2A2A)
    }
    val fg = when {
        accent -> NetflixTokens.TextPrimary
        primary -> NetflixTokens.Black
        else -> NetflixTokens.TextPrimary
    }
    Box(
        modifier = modifier
            .height(44.dp)
            .clip(shape)
            .background(bg)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = label,
            color = fg,
            fontSize = 15.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
        )
    }
}
