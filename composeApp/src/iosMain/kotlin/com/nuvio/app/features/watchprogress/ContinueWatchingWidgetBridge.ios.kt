package com.nuvio.app.features.watchprogress

import com.nuvio.app.core.deeplink.buildContinueWatchingDeepLinkUrl
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import platform.Foundation.NSNotificationCenter
import platform.Foundation.NSUserDefaults

private const val APP_GROUP = "group.com.nuvio.media"
private const val PAYLOAD_KEY = "onyx.continueWatching.widget"
private val json = Json { encodeDefaults = true }

@Serializable
private data class WidgetItem(
    val title: String,
    val subtitle: String,
    val progress: Float,
    val poster: String,
    val deepLink: String,
)

internal actual fun publishContinueWatchingWidget(items: List<WatchProgressEntry>) {
    val payload = items.take(6).map { entry ->
        val progress = when {
            entry.progressPercent != null -> (entry.progressPercent / 100f).coerceIn(0f, 1f)
            entry.durationMs > 0L -> (entry.lastPositionMs.toFloat() / entry.durationMs.toFloat()).coerceIn(0f, 1f)
            else -> 0f
        }
        val subtitle = listOfNotNull(
            entry.seasonNumber?.let { season -> entry.episodeNumber?.let { episode -> "S${season}E${episode}" } },
            entry.episodeTitle?.takeIf { it.isNotBlank() },
        ).joinToString(" · ")
        WidgetItem(
            title = entry.title,
            subtitle = subtitle,
            progress = progress,
            poster = entry.poster ?: entry.episodeThumbnail ?: entry.background.orEmpty(),
            deepLink = buildContinueWatchingDeepLinkUrl(entry.videoId, entry.parentMetaId),
        )
    }
    val defaults = NSUserDefaults(suiteName = APP_GROUP) ?: NSUserDefaults.standardUserDefaults
    defaults.setObject(json.encodeToString(payload), forKey = PAYLOAD_KEY)
    defaults.synchronize()
    NSNotificationCenter.defaultCenter.postNotificationName("OnyxContinueWatchingDidChange", `object` = null)
}
