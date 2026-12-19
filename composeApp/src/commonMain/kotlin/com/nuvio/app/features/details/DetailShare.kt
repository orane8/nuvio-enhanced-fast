package com.nuvio.app.features.details

/** Opens the platform share sheet with [text] (iOS share sheet on iPhone; copies on other platforms). */
internal expect fun shareTitleText(text: String)

internal fun shareTextForMeta(meta: MetaDetails): String {
    val imdb = meta.imdbId?.takeIf { it.startsWith("tt") } ?: meta.id.takeIf { it.startsWith("tt") }
    return if (imdb != null) {
        meta.name + "\nhttps://www.imdb.com/title/" + imdb + "/"
    } else {
        meta.name
    }
}
