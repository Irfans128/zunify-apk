package com.fannz.zunifyg.data

import com.fannz.zunifyg.model.LiteAudioStream
import com.fannz.zunifyg.model.LiteSong
import com.fannz.zunifyg.model.QualityTier
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.util.LinkedHashMap
import java.util.Random

/**
 * Zero-dependency InnerTube Engine (pure HttpURLConnection + org.json).
 * Handles Search, Autocomplete Suggestions, Spotify-style Radio (RDAMVM + RD),
 * and multi-client Direct Audio Stream resolution (VISIONOS + IOS fallback).
 */
class LiteYtmService {

    private data class CachedStream(val stream: LiteAudioStream, val expiresAtMs: Long) {
        val isValid: Boolean get() = System.currentTimeMillis() < expiresAtMs
    }

    private data class ClientProfile(
        val name: String,
        val version: String,
        val model: String,
        val osName: String,
        val osVersion: String,
        val userAgent: String
    )

    private val rng = Random()
    @Volatile private var visitorData: String? = null
    @Volatile private var visitorFetchedAtMs: Long = 0L

    private val streamCache = object : LinkedHashMap<String, CachedStream>(32, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, CachedStream>?): Boolean =
            size > 24
    }
    private val searchCache = object : LinkedHashMap<String, List<LiteSong>>(24, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, List<LiteSong>>?): Boolean =
            size > 18
    }

    fun clearSearchCache() {
        synchronized(searchCache) { searchCache.clear() }
    }

    fun invalidateStream(videoId: String) {
        synchronized(streamCache) {
            val it = streamCache.keys.iterator()
            while (it.hasNext()) {
                if (it.next().startsWith("${videoId}_")) it.remove()
            }
        }
    }

    private fun randToken(len: Int): String {
        val sb = StringBuilder(len)
        for (i in 0 until len) sb.append(CHARS[rng.nextInt(CHARS.length)])
        return sb.toString()
    }

    private fun captureVisitor(data: JSONObject) {
        val v = data.optJSONObject("responseContext")?.optString("visitorData", "")
        if (!v.isNullOrEmpty()) {
            visitorData = v
            visitorFetchedAtMs = System.currentTimeMillis()
        }
    }

    private fun getVisitorDataSync(forceRefresh: Boolean = false): String? {
        val cur = visitorData
        if (!forceRefresh && cur != null &&
            System.currentTimeMillis() - visitorFetchedAtMs < 45 * 60_000L
        ) {
            return cur
        }
        runCatching {
            val conn = (URL(SW_JS_DATA_URL).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 7_000
                readTimeout = 7_000
                setRequestProperty("User-Agent", DESKTOP_UA)
            }
            try {
                if (conn.responseCode == 200) {
                    var raw = conn.inputStream.bufferedReader(Charsets.UTF_8).use(BufferedReader::readText)
                    if (raw.startsWith(")]}'")) raw = raw.substring(4)
                    val arr = JSONArray(raw)
                    val token = arr.optJSONArray(0)
                        ?.optJSONArray(2)
                        ?.optJSONArray(0)
                        ?.optJSONArray(0)
                        ?.optString(13, "")
                    if (!token.isNullOrEmpty()) {
                        visitorData = token
                        visitorFetchedAtMs = System.currentTimeMillis()
                    }
                }
            } finally {
                conn.disconnect()
            }
        }
        return visitorData
    }

    private fun httpPostJson(
        url: String,
        body: JSONObject,
        headers: Map<String, String>,
        timeoutMs: Int = 9_000
    ): JSONObject? {
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = timeoutMs
            readTimeout = timeoutMs
            setRequestProperty("Content-Type", "application/json")
            for ((k, v) in headers) setRequestProperty(k, v)
        }
        return try {
            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { it.write(body.toString()) }
            if (conn.responseCode != 200) return null
            val text = conn.inputStream.bufferedReader(Charsets.UTF_8).use(BufferedReader::readText)
            JSONObject(text)
        } finally {
            conn.disconnect()
        }
    }

    private fun compactThumb(url: String): String {
        return if (url.contains("googleusercontent.com") || url.contains("ggpht.com")) {
            url.replace(THUMB_SIZE_RE, "=w140-h140-l80-rj")
        } else {
            url
        }
    }

    private fun parseDuration(text: String): Int {
        val parts = text.trim().replace('.', ':').split(':')
        if (parts.size == 2) {
            return (parts[0].toIntOrNull() ?: 3) * 60 + (parts[1].toIntOrNull() ?: 30)
        }
        if (parts.size == 3) {
            return (parts[0].toIntOrNull() ?: 0) * 3600 +
                (parts[1].toIntOrNull() ?: 3) * 60 +
                (parts[2].toIntOrNull() ?: 0)
        }
        return 200
    }

    private fun isJunk(
        title: String,
        subtitle: String,
        mvType: String?,
        durationSec: Int,
        rawQuery: String = ""
    ): Boolean {
        if (!mvType.isNullOrEmpty() &&
            mvType != "MUSIC_VIDEO_TYPE_ATV" &&
            mvType != "MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC"
        ) {
            return true
        }
        val sub = subtitle.lowercase()
        if (sub.contains("ditonton") ||
            sub.contains("tayangan") ||
            sub.contains("views") ||
            sub.contains("jt x") ||
            sub.contains("rb x") ||
            sub.contains("podcast") ||
            sub.contains("episode")
        ) {
            return true
        }
        if (durationSec < 45 || durationSec > 570) return true
        val t = title.lowercase()
        val q = rawQuery.lowercase()
        for (j in JUNK_KEYWORDS) {
            if (t.contains(j) && !q.contains(j)) return true
        }
        return false
    }

    /** Returns Pair(songs, hadNetworkError). */
    suspend fun searchSongs(query: String, limit: Int = 20): Pair<List<LiteSong>, Boolean> =
        withContext(Dispatchers.IO) {
            val trimmed = query.trim()
            if (trimmed.isEmpty()) return@withContext emptyList<LiteSong>() to false

            val key = "${trimmed.lowercase()}_$limit"
            synchronized(searchCache) {
                searchCache[key]?.let { return@withContext it to false }
            }

            try {
                val payload = JSONObject().apply {
                    put("query", trimmed)
                    put("params", "EgWKAQIIAWoKEAkQChAFEAMQBA==")
                    put("context", JSONObject().apply {
                        put("client", JSONObject().apply {
                            put("clientName", "WEB_REMIX")
                            put("clientVersion", WEB_REMIX_VERSION)
                            put("hl", "id")
                            put("gl", "ID")
                        })
                    })
                }
                val data = httpPostJson(
                    url = SEARCH_URL,
                    body = payload,
                    headers = mapOf(
                        "User-Agent" to DESKTOP_UA,
                        "Origin" to "https://music.youtube.com",
                        "Referer" to "https://music.youtube.com/"
                    )
                ) ?: return@withContext emptyList<LiteSong>() to true

                captureVisitor(data)

                val songs = ArrayList<LiteSong>(limit)
                val fallback = ArrayList<LiteSong>(limit)

                val tabs = data.optJSONObject("contents")
                    ?.optJSONObject("tabbedSearchResultsRenderer")
                    ?.optJSONArray("tabs") ?: return@withContext emptyList<LiteSong>() to false
                if (tabs.length() == 0) return@withContext emptyList<LiteSong>() to false

                val sections = tabs.optJSONObject(0)
                    ?.optJSONObject("tabRenderer")
                    ?.optJSONObject("content")
                    ?.optJSONObject("sectionListRenderer")
                    ?.optJSONArray("contents") ?: return@withContext emptyList<LiteSong>() to false

                for (sIdx in 0 until sections.length()) {
                    val shelf = sections.optJSONObject(sIdx)?.optJSONObject("musicShelfRenderer")
                        ?: continue
                    val contents = shelf.optJSONArray("contents") ?: continue
                    for (i in 0 until contents.length()) {
                        val item = contents.optJSONObject(i)
                            ?.optJSONObject("musicResponsiveListItemRenderer") ?: continue
                        val vid = item.optJSONObject("playlistItemData")?.optString("videoId", "")
                        if (vid.isNullOrEmpty()) continue
                        val cols = item.optJSONArray("flexColumns") ?: continue
                        if (cols.length() == 0) continue

                        val col0Runs = cols.optJSONObject(0)
                            ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                            ?.optJSONObject("text")
                            ?.optJSONArray("runs")
                        val firstRun = col0Runs?.optJSONObject(0)
                        val title = firstRun?.optString("text", "Unknown") ?: "Unknown"
                        val mvType = firstRun?.optJSONObject("navigationEndpoint")
                            ?.optJSONObject("watchEndpoint")
                            ?.optJSONObject("watchEndpointMusicSupportedConfigs")
                            ?.optJSONObject("watchEndpointMusicConfig")
                            ?.optString("musicVideoType", "")

                        var artist = "Unknown Artist"
                        var durSec = 200
                        val subBuilder = StringBuilder()
                        if (cols.length() > 1) {
                            val col1Runs = cols.optJSONObject(1)
                                ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                                ?.optJSONObject("text")
                                ?.optJSONArray("runs")
                            if (col1Runs != null && col1Runs.length() > 0) {
                                val parts = ArrayList<String>(col1Runs.length())
                                for (r in 0 until col1Runs.length()) {
                                    val txt = col1Runs.optJSONObject(r)?.optString("text", "") ?: ""
                                    subBuilder.append(txt).append(' ')
                                    val tr = txt.trim()
                                    if (tr.isNotEmpty() && tr != "•" &&
                                        !tr.equals("lagu", true) &&
                                        !tr.equals("song", true)
                                    ) {
                                        parts.add(tr)
                                    }
                                }
                                if (parts.isNotEmpty()) artist = parts.first()
                                for (pi in parts.lastIndex downTo 0) {
                                    if (DURATION_TOKEN_RE.matches(parts[pi])) {
                                        durSec = parseDuration(parts[pi])
                                        break
                                    }
                                }
                            }
                        }

                        val thumbs = item.optJSONObject("thumbnail")
                            ?.optJSONObject("musicThumbnailRenderer")
                            ?.optJSONObject("thumbnail")
                            ?.optJSONArray("thumbnails")
                        var thumb = "https://i.ytimg.com/vi/$vid/mqdefault.jpg"
                        if (thumbs != null && thumbs.length() > 0) {
                            val rawUrl = thumbs.optJSONObject(0)?.optString("url", "")
                            if (!rawUrl.isNullOrEmpty()) thumb = compactThumb(rawUrl)
                        }

                        val song = LiteSong(
                            videoId = vid,
                            title = title,
                            artist = artist,
                            durationSeconds = durSec,
                            thumbnailUrl = thumb
                        )
                        if (isJunk(title, subBuilder.toString(), mvType, durSec, trimmed)) {
                            if (durSec in 45..570) fallback.add(song)
                            continue
                        }
                        songs.add(song)
                        if (songs.size >= limit) break
                    }
                    if (songs.size >= limit) break
                }

                val out = if (songs.isNotEmpty()) songs else fallback.take(limit)
                if (out.isNotEmpty()) {
                    synchronized(searchCache) { searchCache[key] = out }
                }
                out to false
            } catch (_: Exception) {
                emptyList<LiteSong>() to true
            }
        }

    suspend fun getSuggestions(query: String): List<String> = withContext(Dispatchers.IO) {
        val trimmed = query.trim()
        if (trimmed.isEmpty()) return@withContext emptyList()
        runCatching {
            val payload = JSONObject().apply {
                put("input", trimmed)
                put("context", JSONObject().apply {
                    put("client", JSONObject().apply {
                        put("clientName", "WEB_REMIX")
                        put("clientVersion", WEB_REMIX_VERSION)
                        put("hl", "id")
                        put("gl", "ID")
                    })
                })
            }
            val data = httpPostJson(
                url = SUGGEST_URL,
                body = payload,
                headers = mapOf(
                    "User-Agent" to DESKTOP_UA,
                    "Origin" to "https://music.youtube.com"
                ),
                timeoutMs = 4_000
            ) ?: return@withContext emptyList()

            val contents = data.optJSONArray("contents") ?: return@withContext emptyList()
            val out = ArrayList<String>(6)
            val seen = HashSet<String>()
            for (i in 0 until contents.length()) {
                val items = contents.optJSONObject(i)
                    ?.optJSONObject("searchSuggestionsSectionRenderer")
                    ?.optJSONArray("contents") ?: continue
                for (j in 0 until items.length()) {
                    val runs = items.optJSONObject(j)
                        ?.optJSONObject("searchSuggestionRenderer")
                        ?.optJSONObject("suggestion")
                        ?.optJSONArray("runs") ?: continue
                    val sb = StringBuilder()
                    for (r in 0 until runs.length()) {
                        sb.append(runs.optJSONObject(r)?.optString("text", "") ?: "")
                    }
                    val txt = sb.toString().trim()
                    if (txt.isNotEmpty() && seen.add(txt.lowercase())) {
                        out.add(txt)
                        if (out.size >= 6) return@withContext out
                    }
                }
            }
            out
        }.getOrDefault(emptyList())
    }

    private fun extractPanelVideos(node: Any?, out: MutableList<JSONObject>) {
        when (node) {
            is JSONObject -> {
                val wrapper = node.optJSONObject("playlistPanelVideoWrapperRenderer")
                if (wrapper != null) {
                    extractPanelVideos(wrapper.opt("primaryRenderer"), out)
                    return
                }
                val vr = node.optJSONObject("playlistPanelVideoRenderer")
                if (vr != null) {
                    out.add(vr)
                    return
                }
                val keys = node.keys()
                while (keys.hasNext()) {
                    val child = node.opt(keys.next())
                    if (child is JSONObject || child is JSONArray) extractPanelVideos(child, out)
                }
            }
            is JSONArray -> {
                for (i in 0 until node.length()) {
                    val item = node.opt(i)
                    if (item is JSONObject || item is JSONArray) extractPanelVideos(item, out)
                }
            }
        }
    }

    private fun fetchRadioBatchSync(
        videoId: String,
        playlistId: String,
        fallbackArtist: String,
        seen: MutableSet<String>,
        results: MutableList<LiteSong>,
        maxResults: Int = 36
    ) {
        if (results.size >= maxResults) return
        runCatching {
            val client = JSONObject().apply {
                put("clientName", "WEB_REMIX")
                put("clientVersion", WEB_REMIX_VERSION)
                put("hl", "id")
                put("gl", "ID")
                visitorData?.takeIf { it.isNotEmpty() }?.let { put("visitorData", it) }
            }
            val payload = JSONObject().apply {
                put("videoId", videoId)
                put("playlistId", playlistId)
                put("params", "wAEB")
                put("isAudioOnly", true)
                put("enablePersistentPlaylistPanel", true)
                put("tunerSettingValue", "AUTOMIX_SETTING_NORMAL")
                put("context", JSONObject().put("client", client))
            }
            val data = httpPostJson(
                url = NEXT_URL,
                body = payload,
                headers = mapOf(
                    "User-Agent" to DESKTOP_UA,
                    "Origin" to "https://music.youtube.com",
                    "Referer" to "https://music.youtube.com/"
                )
            ) ?: return

            captureVisitor(data)

            val renderers = ArrayList<JSONObject>()
            val contents = data.optJSONObject("contents")
            val root = contents?.optJSONObject("singleColumnMusicWatchNextResultsRenderer")
                ?: data.opt("continuationContents")
                ?: contents
            extractPanelVideos(root, renderers)

            for (r in renderers) {
                val vid = r.optString("videoId", "")
                if (vid.isEmpty() || !seen.add(vid)) continue

                val titleRuns = r.optJSONObject("title")?.optJSONArray("runs")
                val titleSb = StringBuilder()
                if (titleRuns != null) {
                    for (i in 0 until titleRuns.length()) {
                        titleSb.append(titleRuns.optJSONObject(i)?.optString("text", "") ?: "")
                    }
                }
                val title = titleSb.toString().trim()
                if (title.isEmpty()) continue

                val mvType = r.optJSONObject("navigationEndpoint")
                    ?.optJSONObject("watchEndpoint")
                    ?.optJSONObject("watchEndpointMusicSupportedConfigs")
                    ?.optJSONObject("watchEndpointMusicConfig")
                    ?.optString("musicVideoType", "")

                val byline = r.optJSONObject("longBylineText")?.optJSONArray("runs")
                    ?: r.optJSONObject("shortBylineText")?.optJSONArray("runs")
                var artist = fallbackArtist
                val bylineSb = StringBuilder()
                if (byline != null && byline.length() > 0) {
                    for (i in 0 until byline.length()) {
                        bylineSb.append(byline.optJSONObject(i)?.optString("text", "") ?: "")
                            .append(' ')
                    }
                    val firstTxt = byline.optJSONObject(0)?.optString("text", "")?.trim()
                    if (!firstTxt.isNullOrEmpty() && firstTxt != "•") artist = firstTxt
                }

                val durText = r.optJSONObject("lengthText")
                    ?.optJSONArray("runs")
                    ?.optJSONObject(0)
                    ?.optString("text", "3:20") ?: "3:20"
                val durSec = parseDuration(durText)
                if (isJunk(title, bylineSb.toString(), mvType, durSec)) continue

                val thumbs = r.optJSONObject("thumbnail")?.optJSONArray("thumbnails")
                var thumb = "https://i.ytimg.com/vi/$vid/mqdefault.jpg"
                if (thumbs != null && thumbs.length() > 0) {
                    val rawUrl = thumbs.optJSONObject(0)?.optString("url", "")
                    if (!rawUrl.isNullOrEmpty()) thumb = compactThumb(rawUrl)
                }

                results.add(
                    LiteSong(
                        videoId = vid,
                        title = title,
                        artist = artist,
                        durationSeconds = durSec,
                        thumbnailUrl = thumb
                    )
                )
                if (results.size >= maxResults) break
            }
        }
    }

    suspend fun getRadioRecommendations(
        seed: LiteSong,
        excludeIds: Set<String>
    ): List<LiteSong> = withContext(Dispatchers.IO) {
        val seen = HashSet<String>(excludeIds.size + 40).apply {
            add(seed.videoId)
            addAll(excludeIds)
        }
        val out = ArrayList<LiteSong>(36)
        fetchRadioBatchSync(
            videoId = seed.videoId,
            playlistId = "RDAMVM${seed.videoId}",
            fallbackArtist = seed.artist,
            seen = seen,
            results = out
        )
        if (out.size < 8) {
            fetchRadioBatchSync(
                videoId = seed.videoId,
                playlistId = "RD${seed.videoId}",
                fallbackArtist = seed.artist,
                seen = seen,
                results = out
            )
        }
        out
    }

    suspend fun resolveStream(
        videoId: String,
        qualityTier: QualityTier = QualityTier.LOW,
        forceRefresh: Boolean = false
    ): LiteAudioStream? = withContext(Dispatchers.IO) {
        val key = "${videoId}_${qualityTier.key}"
        val cachedStream: LiteAudioStream? = synchronized(streamCache) {
            if (forceRefresh) {
                streamCache.remove(key)
                null
            } else {
                val cached = streamCache[key]
                if (cached != null && cached.isValid) cached.stream else null
            }
        }
        if (cachedStream != null) return@withContext cachedStream

        val visitor = getVisitorDataSync(forceRefresh = forceRefresh)
        for (profile in PLAYER_CLIENTS) {
            runCatching {
                val tParam = randToken(12)
                val cpn = randToken(16)
                val clientCtx = JSONObject().apply {
                    put("clientName", profile.name)
                    put("clientVersion", profile.version)
                    put("clientScreen", "WATCH")
                    put("platform", "MOBILE")
                    put("deviceMake", "Apple")
                    put("deviceModel", profile.model)
                    put("osName", profile.osName)
                    put("osVersion", profile.osVersion)
                    put("hl", "en-GB")
                    put("gl", "US")
                    put("utcOffsetMinutes", 0)
                    if (!visitor.isNullOrEmpty()) put("visitorData", visitor)
                }
                val headers = LinkedHashMap<String, String>().apply {
                    put("User-Agent", profile.userAgent)
                    put("X-Goog-Api-Format-Version", "2")
                    if (!visitor.isNullOrEmpty()) put("X-Goog-Visitor-Id", visitor)
                }
                val body = JSONObject().apply {
                    put("context", JSONObject().put("client", clientCtx))
                    put("videoId", videoId)
                    put("cpn", cpn)
                    put("contentCheckOk", true)
                    put("racyCheckOk", true)
                }
                val data = httpPostJson(
                    url = "$PLAYER_BASE_URL&t=$tParam&id=$videoId",
                    body = body,
                    headers = headers,
                    timeoutMs = 9_000
                ) ?: return@runCatching

                captureVisitor(data)
                val sd = data.optJSONObject("streamingData") ?: return@runCatching
                val hlsUrl = sd.optString("hlsManifestUrl", "").ifEmpty { null }
                val audioFormats = ArrayList<JSONObject>()

                fun collectFormats(arr: JSONArray?) {
                    if (arr == null) return
                    for (i in 0 until arr.length()) {
                        val m = arr.optJSONObject(i) ?: continue
                        val mime = m.optString("mimeType", "")
                        val u = m.optString("url", "")
                        if (mime.startsWith("audio/") && u.isNotEmpty()) {
                            audioFormats.add(m)
                        }
                    }
                }
                collectFormats(sd.optJSONArray("adaptiveFormats"))
                collectFormats(sd.optJSONArray("formats"))

                if (audioFormats.isNotEmpty()) {
                    audioFormats.sortBy { it.optInt("bitrate", 0) }
                    val chosen = when (qualityTier) {
                        QualityTier.LOW -> audioFormats.first()
                        QualityTier.STANDARD -> audioFormats.firstOrNull {
                            val kbps = it.optInt("bitrate", 0) / 1000
                            kbps in 68..138
                        } ?: audioFormats[audioFormats.size / 2]
                        QualityTier.HIGH -> audioFormats.last()
                    }
                    var streamUrl = chosen.optString("url", "")
                    if (!streamUrl.contains("&cpn=")) streamUrl = "$streamUrl&cpn=$cpn"
                    val kbps = (chosen.optInt("bitrate", 64_000) / 1000.0).toInt().coerceAtLeast(32)
                    val resolved = LiteAudioStream(
                        url = streamUrl,
                        hlsUrl = hlsUrl,
                        userAgent = profile.userAgent,
                        bitrateKbps = kbps
                    )
                    synchronized(streamCache) {
                        streamCache[key] = CachedStream(
                            resolved,
                            System.currentTimeMillis() + 2 * 60 * 60_000L
                        )
                    }
                    return@withContext resolved
                } else if (hlsUrl != null) {
                    val resolved = LiteAudioStream(
                        url = hlsUrl,
                        hlsUrl = hlsUrl,
                        userAgent = profile.userAgent,
                        bitrateKbps = 96
                    )
                    synchronized(streamCache) {
                        streamCache[key] = CachedStream(
                            resolved,
                            System.currentTimeMillis() + 60 * 60_000L
                        )
                    }
                    return@withContext resolved
                }
            }
        }
        null
    }

    suspend fun prefetch(videoId: String, qualityTier: QualityTier) {
        runCatching { resolveStream(videoId, qualityTier = qualityTier) }
    }

    companion object {
        private const val SEARCH_URL = "https://music.youtube.com/youtubei/v1/search?prettyPrint=false"
        private const val NEXT_URL = "https://music.youtube.com/youtubei/v1/next?prettyPrint=false"
        private const val SUGGEST_URL = "https://music.youtube.com/youtubei/v1/music/get_search_suggestions?prettyPrint=false"
        private const val PLAYER_BASE_URL = "https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false"
        private const val SW_JS_DATA_URL = "https://www.youtube.com/sw.js_data"
        private const val WEB_REMIX_VERSION = "1.20250501.03.00"
        private const val DESKTOP_UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
        private const val CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

        private val THUMB_SIZE_RE = Regex("=w\\d+-h\\d+.*")
        private val DURATION_TOKEN_RE = Regex("^\\d{1,2}:\\d{2}(?::\\d{2})?$")

        private val JUNK_KEYWORDS = arrayOf(
            "full album", "kompilasi", "compilation", "1 jam", "1 hour",
            "nonstop", "reaction", "podcast", "karaoke version"
        )

        private val PLAYER_CLIENTS = listOf(
            ClientProfile(
                name = "VISIONOS",
                version = "1.04",
                model = "RealityDevice17,1",
                osName = "visionOS",
                osVersion = "26.6.0.23O770",
                userAgent = "com.google.visionos.youtube/1.04(RealityDevice17,1; U; CPU visionOS 26_6_0 like Mac OS X; US)"
            ),
            ClientProfile(
                name = "IOS",
                version = "20.10.4",
                model = "iPhone16,2",
                osName = "iOS",
                osVersion = "18.3.2.22D82",
                userAgent = "com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)"
            ),
            ClientProfile(
                name = "VISIONOS",
                version = "1.02",
                model = "RealityDevice14,1",
                osName = "visionOS",
                osVersion = "25.6.0.23O471",
                userAgent = "com.google.visionos.youtube/1.02(RealityDevice14,1; U; CPU visionOS 25_6_0 like Mac OS X; US)"
            )
        )
    }
}
