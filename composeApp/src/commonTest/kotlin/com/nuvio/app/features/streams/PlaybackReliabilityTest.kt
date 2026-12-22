package com.nuvio.app.features.streams

import com.nuvio.app.features.details.startupVariant
import com.nuvio.app.features.details.warmHls
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.HttpTimeout
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withTimeout
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PlaybackReliabilityTest {
    @Test
    fun providerTimeoutLeavesLongerUserWindowsAlone() = runTest {
        assertFailsWith<StreamProviderTimeout> { fetchStreamPayload(3) { delay(21_000); "late" } }
        assertEquals("ok", fetchStreamPayload(30) { delay(21_000); "ok" })
        assertEquals("ok", fetchStreamPayload(Int.MAX_VALUE) { delay(45_000); "ok" })
    }

    @Test
    fun callerCancellationPropagates() = runTest {
        assertFailsWith<CancellationException> {
            withTimeout(100) { fetchStreamPayload(3) { delay(2_000); "late" } }
        }
    }

    @Test
    fun oneBrokenProbeDoesNotCancelItsPeers() = runTest {
        assertEquals("live", firstResponding(listOf("throws", "live")) {
            if (it == "throws") error("offline")
            delay(5)
            true
        })
    }

    @Test
    fun variantsChooseLowestPeakBandwidthAndMediaHasNoVariant() {
        assertEquals("small.m3u8", startupVariant(
            "#EXTM3U\n#EXT-X-STREAM-INF:AVERAGE-BANDWIDTH=1,BANDWIDTH=8000\nlarge.m3u8\n" +
                "#EXT-X-STREAM-INF:BANDWIDTH=1000\nsmall.m3u8"
        ))
        assertNull(startupVariant("#EXTM3U\n#EXTINF:4,\npart.ts"))
    }

    @Test
    fun redirectedPlaylistUsesFinalDirectoryAndLimitsSegmentRequest() = runBlocking {
        val seen = mutableListOf<String>()
        val http = HttpClient(MockEngine { request ->
            seen += request.url.toString()
            when (request.url.encodedPath) {
                "/index.m3u8" -> respond("", HttpStatusCode.Found, headersOf("Location", "/new/master.m3u8"))
                "/new/master.m3u8" -> respond("#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=100\nlow/list.m3u8")
                "/new/low/list.m3u8" -> respond("#EXTM3U\n#EXTINF:1,\npart.ts")
                else -> {
                    assertEquals("bytes=0-65535", request.headers["Range"])
                    respond("media")
                }
            }
        }) { followRedirects = false; install(HttpTimeout) }
        try {
            warmHls(http, "https://a.test/index.m3u8", emptyMap())
            assertEquals(4, seen.size)
            assertEquals("https://a.test/new/low/part.ts", seen.last())
        } finally { http.close() }
    }

    @Test
    fun earlySwitchRequiresDefiniteFailure() = runBlocking {
        val http = HttpClient(MockEngine { request ->
            when (request.url.encodedPath) {
                "/gone" -> respond("", HttpStatusCode.Gone)
                "/range" -> respond("", HttpStatusCode.RequestedRangeNotSatisfiable)
                "/html" -> respond("expired", headers = headersOf("Content-Type", "text/html"))
                else -> respond("media")
            }
        }) { install(HttpTimeout) }
        try {
            suspend fun probe(path: String) = StreamLinkProbe.checkLink("https://a.test/$path", emptyMap(), 8000, 1024, http)
            assertEquals(StreamLinkProbe.Result.Dead, probe("gone"))
            assertEquals(StreamLinkProbe.Result.Dead, probe("html"))
            assertEquals(StreamLinkProbe.Result.Unknown, probe("range"))
            assertTrue(probe("video") is StreamLinkProbe.Result.Live)
        } finally { http.close() }
    }

    @Test
    fun onlySafeHeadersFollowCrossOriginRedirects() {
        val headers = mapOf("User-Agent" to "test", "Cookie" to "test", "Authorization" to "test")
        assertEquals(headers, StreamLinkProbe.redirectHeaders("https://a.test", "https://a.test/v", headers))
        assertEquals(mapOf("User-Agent" to "test"), StreamLinkProbe.redirectHeaders("https://a.test", "https://b.test/v", headers))
    }
}
