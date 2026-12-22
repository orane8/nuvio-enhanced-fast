package com.nuvio.app.features.streams

import kotlinx.coroutines.withTimeoutOrNull

internal const val STREAM_TIMEOUT_ERROR = "Stream add-on timed out"
internal class StreamProviderTimeout : Exception(STREAM_TIMEOUT_ERROR)

// This bounds one add-on request, independently of how quickly autoplay picks a winner.
// Preserve the user's longer or unlimited selection window and the platform transport limit.
internal suspend fun fetchStreamPayload(selectionSeconds: Int, fetch: suspend () -> String): String {
    if (selectionSeconds == Int.MAX_VALUE) return fetch()
    val budgetMs = maxOf(20, selectionSeconds) * 1_000L
    return withTimeoutOrNull(budgetMs) { fetch() } ?: throw StreamProviderTimeout()
}
