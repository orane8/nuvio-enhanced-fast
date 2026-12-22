package com.nuvio.app.core.poster

import coil3.intercept.Interceptor
import coil3.request.ImageResult
import coil3.request.ErrorResult
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlin.time.TimeSource
import kotlin.time.Duration.Companion.seconds

/**
 * Coil interceptor that detects failed custom poster loads and retries with the
 * original poster URL stored in [memoryCacheKeyExtras] under [FALLBACK_URL_KEY].
 */
class CustomPosterFallbackInterceptor : Interceptor {

    companion object {
        const val FALLBACK_URL_KEY = "custom_poster_fallback_url"
    }

    // Cache only a short-lived failure, never the image. Keep this bounded and in memory.
    private val misses = MutableStateFlow<Map<String, TimeSource.Monotonic.ValueTimeMark>>(emptyMap())

    override suspend fun intercept(chain: Interceptor.Chain): ImageResult {
        val extras = chain.request.memoryCacheKeyExtras
        val fallback = extras[FALLBACK_URL_KEY]?.takeIf { it.isNotBlank() } ?: return chain.proceed()
        val primary = chain.request.data as? String ?: return chain.proceed()
        if (primary == fallback) return chain.proceed()
        val recent = misses.value[primary]?.let { it.elapsedNow() < 30.seconds } == true
        val result = if (recent) null else chain.proceed()
        if (result != null && result !is ErrorResult) return result
        val request = chain.request.newBuilder()
            .data(fallback)
            .memoryCacheKeyExtras(extras - FALLBACK_URL_KEY)
            .build()
        val original = chain.withRequest(request).proceed()
        if (original is ErrorResult && recent) {
            misses.update { it - primary }
            return chain.proceed()
        }
        if (original !is ErrorResult && !recent) {
            val now = TimeSource.Monotonic.markNow()
            misses.update { old ->
                val live = old.filterValues { it.elapsedNow() < 30.seconds }
                val room = if (live.size >= 64) live - live.keys.first() else live
                room + (primary to now)
            }
        }
        return original
    }
}
