package com.nuvio.app.core.ui

/**
 * Rewrites artwork URLs that point at a low-resolution size tier to a high-resolution one.
 * Unknown hosts and URLs are returned unchanged.
 *
 * - Metahub posters: `poster/small` is 300x450 and `poster/medium` is 500x750; `poster/original`
 *   is 2000x3000. Backdrops: `background/small` is 480x270; medium/large are 1920x1080.
 * - TMDB images: `/t/p/w185`, `w342`, `w500`, `w780`, ... -> `/t/p/original` (hero) or `w780` (rows).
 */
internal enum class ArtworkResolutionTarget { HERO, POSTER }

private val metahubPosterPattern = Regex("(images[.]metahub[.]space/poster/)(small|medium|large)/")
private val metahubBackgroundPattern = Regex("(images[.]metahub[.]space/background/)(small|medium)/")
private val tmdbSizePattern = Regex("(image[.]tmdb[.]org/t/p/)(w[0-9]+|h[0-9]+)(/)")

internal fun highResolutionArtworkUrl(url: String?, target: ArtworkResolutionTarget): String? {
    val value = url?.trim()?.takeIf { it.isNotEmpty() } ?: return url
    var result = value
    if (target == ArtworkResolutionTarget.HERO) {
        result = metahubPosterPattern.replace(result, "$1original/")
        result = metahubBackgroundPattern.replace(result, "$1large/")
        result = tmdbSizePattern.replace(result, "$1original$3")
    } else {
        result = metahubPosterPattern.replace(result, "$1large/")
        result = metahubBackgroundPattern.replace(result, "$1large/")
        result = tmdbSizePattern.replace(result) { match ->
            val size = match.groupValues[2]
            val width = size.drop(1).toIntOrNull()
            if (size.startsWith("w") && width != null && width < 780) {
                "${match.groupValues[1]}w780${match.groupValues[3]}"
            } else {
                match.value
            }
        }
    }
    return result
}
