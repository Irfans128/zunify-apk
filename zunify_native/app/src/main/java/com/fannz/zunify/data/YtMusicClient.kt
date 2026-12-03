package com.fannz.zunify.data

import com.fannz.zunify.model.ArtistProfile
import com.fannz.zunify.model.ArtistSummary
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.ResolvedAudioStream
import com.fannz.zunify.model.Song
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.LinkedHashMap
import java.util.Random

/**
 * Full-featured Zero-Dependency YouTube Music InnerTube + Deezer + LRCLIB Engine.
 * Supports:
 * - Song search with Deezer catalog rescue (ensures tricky tracks like "One Dance - Drake" always appear)
 * - Artist search & full Artist Profile browse (banner, avatar, top songs, related artists)
 * - Live search suggestions
 * - Search Songs by Lyrics snippet (LRCLIB -> matched quote + verified YT Music song)
 * - Spotify-style Radio / Automix (`RDAMVM` + `RD`)
 * - Multi-client Direct Audio Stream resolver (`VISIONOS` + `IOS` + HLS fallback)
 */
class YtMusicClient {

    private data class CachedStream(val stream: ResolvedAudioStream, val expiresAtMs: Long) {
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

    private val streamCache = object : LinkedHashMap<String, CachedStream>(48, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, CachedStream>?): Boolean =
            size > 36
    }
    private val searchCache = object : LinkedHashMap<String, List<Song>>(32, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, List<Song>>?): Boolean =
            size > 24
    }

    fun invalidateStream(videoId: String) {
        synchronized(streamCache) {
            val it = streamCache.keys.iterator()
            while (it.hasNext()) {
                if (it.next().startsWith("${videoId}_")) it.remove()
            }
        }
    }

    private fun randToken(len: Int): String = buildString(len) {
        repeat(len) { append(CHARS[rng.nextInt(CHARS.length)]) }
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
        ) return cur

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
                    val token = JSONArray(raw)
                        .optJSONArray(0)?.optJSONArray(2)?.optJSONArray(0)?.optJSONArray(0)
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
        headers: Map<String, String> = WEB_REMIX_HEADERS,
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
        } catch (_: Exception) {
            null
        } finally {
            conn.disconnect()
        }
    }

    private fun httpGetText(url: String, timeoutMs: Int = 7_000): String? {
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = timeoutMs
            readTimeout = timeoutMs
            setRequestProperty("User-Agent", DESKTOP_UA)
        }
        return try {
            if (conn.responseCode != 200) return null
            conn.inputStream.bufferedReader(Charsets.UTF_8).use(BufferedReader::readText)
        } catch (_: Exception) {
            null
        } finally {
            conn.disconnect()
        }
    }

    private fun webRemixContext(): JSONObject = JSONObject().apply {
        put("client", JSONObject().apply {
            put("clientName", "WEB_REMIX")
            put("clientVersion", WEB_REMIX_VERSION)
            put("hl", "id")
            put("gl", "ID")
            visitorData?.takeIf { it.isNotEmpty() }?.let { put("visitorData", it) }
        })
    }

    private fun parseDuration(text: String): Int {
        val parts = text.trim().replace('.', ':').split(':')
        if (parts.size == 2) return (parts[0].toIntOrNull() ?: 3) * 60 + (parts[1].toIntOrNull() ?: 30)
        if (parts.size == 3) {
            return (parts[0].toIntOrNull() ?: 0) * 3600 +
                (parts[1].toIntOrNull() ?: 0) * 60 +
                (parts[2].toIntOrNull() ?: 0)
        }
        return 200
    }

    private fun isJunk(
        title: String,
        subtitle: String,
        mvType: String?,
        durationSec: Int,
        rawQuery: String = "",
        strictAtv: Boolean = true
    ): Boolean {
        if (strictAtv && !mvType.isNullOrEmpty() &&
            mvType != "MUSIC_VIDEO_TYPE_ATV" &&
            mvType != "MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC" &&
            mvType != "MUSIC_VIDEO_TYPE_OMV"
        ) {
            return true
        }
        val sub = subtitle.lowercase()
        if (sub.contains("podcast") || sub.contains("episode")) return true
        if (strictAtv && (sub.contains("ditonton") || sub.contains("tayangan") || sub.contains("views"))) {
            return true
        }
        if (durationSec < 45 || durationSec > 620) return true
        val t = title.lowercase()
        val q = rawQuery.lowercase()
        for (j in JUNK_KEYWORDS) {
            if (t.contains(j) && !q.contains(j)) return true
        }
        return false
    }

    private fun parseShelfSongs(
        data: JSONObject,
        rawQuery: String,
        limit: Int,
        strictAtv: Boolean
    ): List<Song> {
        val songs = ArrayList<Song>(limit)
        val fallback = ArrayList<Song>(limit)
        val seen = HashSet<String>()

        val tabs = data.optJSONObject("contents")
            ?.optJSONObject("tabbedSearchResultsRenderer")
            ?.optJSONArray("tabs") ?: return emptyList()
        if (tabs.length() == 0) return emptyList()

        val sections = tabs.optJSONObject(0)
            ?.optJSONObject("tabRenderer")
            ?.optJSONObject("content")
            ?.optJSONObject("sectionListRenderer")
            ?.optJSONArray("contents") ?: return emptyList()

        for (sIdx in 0 until sections.length()) {
            val sec = sections.optJSONObject(sIdx) ?: continue
            // Top card renderer (musicCardShelfRenderer) often holds exact popular studio matches (e.g. One Dance - Drake)
            sec.optJSONObject("musicCardShelfRenderer")?.let { card ->
                val titleObj = card.optJSONObject("title")?.optJSONArray("runs")?.optJSONObject(0)
                val vid = titleObj?.optJSONObject("navigationEndpoint")
                    ?.optJSONObject("watchEndpoint")?.optString("videoId", "")
                    ?: card.optJSONObject("onTap")?.optJSONObject("watchEndpoint")?.optString("videoId", "")
                if (!vid.isNullOrEmpty() && seen.add(vid)) {
                    val title = titleObj?.optString("text", "")?.trim().orEmpty()
                    val subRuns = card.optJSONObject("subtitle")?.optJSONArray("runs")
                    var artist = "Unknown Artist"
                    var durSec = 200
                    if (subRuns != null) {
                        val parts = (0 until subRuns.length())
                            .mapNotNull { subRuns.optJSONObject(it)?.optString("text", "")?.trim() }
                            .filter { it.isNotEmpty() && it != "•" && !it.equals("lagu", true) && !it.equals("song", true) && !it.equals("video", true) }
                        if (parts.isNotEmpty()) artist = parts.first()
                        parts.lastOrNull { DURATION_TOKEN_RE.matches(it) }?.let { durSec = parseDuration(it) }
                    }
                    val thumb = card.optJSONObject("thumbnail")
                        ?.optJSONObject("musicThumbnailRenderer")
                        ?.optJSONObject("thumbnail")
                        ?.optJSONArray("thumbnails")
                        ?.let { it.optJSONObject(it.length() - 1)?.optString("url", "") }
                        ?.takeIf { it.isNotBlank() }
                        ?: "https://i.ytimg.com/vi/$vid/hqdefault.jpg"
                    if (title.isNotEmpty() && durSec in 45..620) {
                        songs.add(Song(vid, title, artist, "", durSec, thumb))
                    }
                }
            }

            val shelf = sec.optJSONObject("musicShelfRenderer") ?: continue
            val contents = shelf.optJSONArray("contents") ?: continue
            for (i in 0 until contents.length()) {
                val item = contents.optJSONObject(i)
                    ?.optJSONObject("musicResponsiveListItemRenderer") ?: continue
                val vid = item.optJSONObject("playlistItemData")?.optString("videoId", "")
                    ?.takeIf { it.isNotEmpty() }
                    ?: item.optJSONObject("overlay")
                        ?.optJSONObject("musicItemThumbnailOverlayRenderer")
                        ?.optJSONObject("content")
                        ?.optJSONObject("musicPlayButtonRenderer")
                        ?.optJSONObject("playNavigationEndpoint")
                        ?.optJSONObject("watchEndpoint")
                        ?.optString("videoId", "")
                if (vid.isNullOrEmpty() || !seen.add(vid)) continue

                val cols = item.optJSONArray("flexColumns") ?: continue
                if (cols.length() == 0) continue
                val col0Runs = cols.optJSONObject(0)
                    ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                    ?.optJSONObject("text")
                    ?.optJSONArray("runs")
                val firstRun = col0Runs?.optJSONObject(0)
                val title = firstRun?.optString("text", "Unknown")?.trim() ?: "Unknown"
                val mvType = firstRun?.optJSONObject("navigationEndpoint")
                    ?.optJSONObject("watchEndpoint")
                    ?.optJSONObject("watchEndpointMusicSupportedConfigs")
                    ?.optJSONObject("watchEndpointMusicConfig")
                    ?.optString("musicVideoType", "")

                var artist = "Unknown Artist"
                var artistBrowseId: String? = null
                var album = ""
                var durSec = 200
                val subSb = StringBuilder()

                if (cols.length() > 1) {
                    val col1Runs = cols.optJSONObject(1)
                        ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                        ?.optJSONObject("text")
                        ?.optJSONArray("runs")
                    if (col1Runs != null) {
                        val parts = ArrayList<String>()
                        for (r in 0 until col1Runs.length()) {
                            val runObj = col1Runs.optJSONObject(r) ?: continue
                            val txt = runObj.optString("text", "")
                            subSb.append(txt).append(' ')
                            val tr = txt.trim()
                            val bId = runObj.optJSONObject("navigationEndpoint")
                                ?.optJSONObject("browseEndpoint")?.optString("browseId", "")
                            if (!bId.isNullOrEmpty() && bId.startsWith("UC") && artistBrowseId == null) {
                                artistBrowseId = bId
                            }
                            if (tr.isNotEmpty() && tr != "•" &&
                                !tr.equals("lagu", true) && !tr.equals("song", true) && !tr.equals("video", true)
                            ) {
                                parts.add(tr)
                            }
                        }
                        if (parts.isNotEmpty()) artist = parts.first()
                        if (parts.size >= 3 && !DURATION_TOKEN_RE.matches(parts[1])) album = parts[1]
                        parts.lastOrNull { DURATION_TOKEN_RE.matches(it) }?.let { durSec = parseDuration(it) }
                    }
                }

                val thumbs = item.optJSONObject("thumbnail")
                    ?.optJSONObject("musicThumbnailRenderer")
                    ?.optJSONObject("thumbnail")
                    ?.optJSONArray("thumbnails")
                val thumb = thumbs?.optJSONObject(thumbs.length() - 1)?.optString("url", "")
                    ?.takeIf { it.isNotBlank() }
                    ?: "https://i.ytimg.com/vi/$vid/hqdefault.jpg"

                val song = Song(
                    videoId = vid,
                    title = title,
                    artist = artist,
                    album = album,
                    durationSeconds = durSec,
                    thumbnailUrl = thumb,
                    browseId = artistBrowseId
                )
                if (isJunk(title, subSb.toString(), mvType, durSec, rawQuery, strictAtv)) {
                    if (durSec in 45..620) fallback.add(song)
                    continue
                }
                songs.add(song)
                if (songs.size >= limit) break
            }
            if (songs.size >= limit) break
        }
        return if (songs.isNotEmpty()) songs.take(limit) else fallback.take(limit)
    }

    /**
     * Full-coverage song search:
     * 1. Official Songs tab (`EgWKAQIIAWoKEAkQChAFEAMQBA==`)
     * 2. Unfiltered YT Music search (rescues tracks classified as Top Result / Video / Topic Audio, e.g. Drake - One Dance)
     * 3. Deezer catalog rescue if still sparse
     */
    suspend fun searchSongs(query: String, limit: Int = 20): List<Song> = withContext(Dispatchers.IO) {
        val trimmed = query.trim()
        if (trimmed.isEmpty()) return@withContext emptyList()
        val key = "${trimmed.lowercase()}_$limit"
        synchronized(searchCache) { searchCache[key]?.let { return@withContext it } }

        val merged = LinkedHashMap<String, Song>()

        // Pass 1: Official Songs filter
        val p1 = JSONObject().apply {
            put("query", trimmed)
            put("params", "EgWKAQIIAWoKEAkQChAFEAMQBA==")
            put("context", webRemixContext())
        }
        httpPostJson(SEARCH_URL, p1)?.let { data ->
            captureVisitor(data)
            parseShelfSongs(data, trimmed, limit, strictAtv = true).forEach { merged.putIfAbsent(it.videoId, it) }
        }

        // Pass 2: Unfiltered search if few exact matches or top result missing
        if (merged.size < 6 || !hasGoodQueryMatch(merged.values, trimmed)) {
            val p2 = JSONObject().apply {
                put("query", trimmed)
                put("context", webRemixContext())
            }
            httpPostJson(SEARCH_URL, p2)?.let { data ->
                captureVisitor(data)
                parseShelfSongs(data, trimmed, limit, strictAtv = false).forEach {
                    merged.putIfAbsent(it.videoId, it)
                }
            }
        }

        // Pass 3: Deezer metadata rescue -> resolves official YT Music audio for missing studio hits
        if (!hasGoodQueryMatch(merged.values, trimmed)) {
            val deezerQuery = lookupDeezerCanonicalQuery(trimmed)
            if (deezerQuery != null && !deezerQuery.equals(trimmed, ignoreCase = true)) {
                val p3 = JSONObject().apply {
                    put("query", "$deezerQuery audio")
                    put("context", webRemixContext())
                }
                httpPostJson(SEARCH_URL, p3)?.let { data ->
                    parseShelfSongs(data, deezerQuery, 8, strictAtv = false).forEach {
                        merged.putIfAbsent(it.videoId, it)
                    }
                }
            }
        }

        val result = merged.values.take(limit)
        if (result.isNotEmpty()) {
            synchronized(searchCache) { searchCache[key] = result }
        }
        result
    }

    private fun hasGoodQueryMatch(songs: Collection<Song>, query: String): Boolean {
        val tokens = query.lowercase().split(Regex("\\s+")).filter { it.length >= 2 }
        if (tokens.isEmpty()) return songs.isNotEmpty()
        return songs.take(5).any { s ->
            val hay = "${s.title} ${s.artist}".lowercase()
            tokens.count { hay.contains(it) } >= (tokens.size * 0.6).coerceAtLeast(1.0)
        }
    }

    private fun lookupDeezerCanonicalQuery(query: String): String? = runCatching {
        val enc = URLEncoder.encode(query, "UTF-8")
        val raw = httpGetText("https://api.deezer.com/search?q=$enc&limit=3", 3_500) ?: return null
        val first = JSONObject(raw).optJSONArray("data")?.optJSONObject(0) ?: return null
        val title = first.optString("title_short", first.optString("title", "")).trim()
        val artist = first.optJSONObject("artist")?.optString("name", "")?.trim().orEmpty()
        if (title.isNotEmpty()) "$artist $title".trim() else null
    }.getOrNull()

    suspend fun searchArtists(query: String, limit: Int = 8): List<ArtistSummary> =
        withContext(Dispatchers.IO) {
            val trimmed = query.trim()
            if (trimmed.isEmpty()) return@withContext emptyList()
            val payload = JSONObject().apply {
                put("query", trimmed)
                put("params", "EgWKAQIgAWoKEAkQChAFEAMQBA==")
                put("context", webRemixContext())
            }
            val data = httpPostJson(SEARCH_URL, payload) ?: return@withContext emptyList()
            captureVisitor(data)

            val out = ArrayList<ArtistSummary>()
            val seen = HashSet<String>()
            val tabs = data.optJSONObject("contents")
                ?.optJSONObject("tabbedSearchResultsRenderer")?.optJSONArray("tabs") ?: return@withContext out
            val sections = tabs.optJSONObject(0)?.optJSONObject("tabRenderer")
                ?.optJSONObject("content")?.optJSONObject("sectionListRenderer")
                ?.optJSONArray("contents") ?: return@withContext out

            for (s in 0 until sections.length()) {
                val items = sections.optJSONObject(s)?.optJSONObject("musicShelfRenderer")
                    ?.optJSONArray("contents") ?: continue
                for (i in 0 until items.length()) {
                    val renderer = items.optJSONObject(i)
                        ?.optJSONObject("musicResponsiveListItemRenderer") ?: continue
                    val browseId = renderer.optJSONObject("navigationEndpoint")
                        ?.optJSONObject("browseEndpoint")?.optString("browseId", "")
                    val cols = renderer.optJSONArray("flexColumns") ?: continue
                    val name = cols.optJSONObject(0)
                        ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                        ?.optJSONObject("text")?.optJSONArray("runs")?.optJSONObject(0)
                        ?.optString("text", "")?.trim().orEmpty()
                    if (name.isEmpty() || !seen.add(name.lowercase())) continue
                    val subRuns = cols.optJSONObject(1)
                        ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                        ?.optJSONObject("text")?.optJSONArray("runs")
                    val subtitle = buildString {
                        if (subRuns != null) {
                            for (r in 0 until subRuns.length()) {
                                append(subRuns.optJSONObject(r)?.optString("text", "") ?: "")
                            }
                        }
                    }.ifBlank { "Artis" }
                    val thumbs = renderer.optJSONObject("thumbnail")
                        ?.optJSONObject("musicThumbnailRenderer")?.optJSONObject("thumbnail")
                        ?.optJSONArray("thumbnails")
                    val avatar = thumbs?.optJSONObject(thumbs.length() - 1)?.optString("url", "").orEmpty()
                    out.add(ArtistSummary(name, browseId?.ifBlank { null }, avatar, subtitle))
                    if (out.size >= limit) return@withContext out
                }
            }
            out
        }

    suspend fun getArtistProfile(artistName: String, browseId: String? = null): ArtistProfile =
        withContext(Dispatchers.IO) {
            var resolvedId = browseId
            var fallbackAvatar = ""
            if (resolvedId.isNullOrBlank()) {
                val match = searchArtists(artistName, 3).firstOrNull()
                resolvedId = match?.browseId
                fallbackAvatar = match?.avatarUrl.orEmpty()
            }

            var avatar = fallbackAvatar
            var banner = fallbackAvatar
            var listeners = ""
            var desc = ""
            val songs = ArrayList<Song>()

            if (!resolvedId.isNullOrBlank()) {
                val payload = JSONObject().apply {
                    put("browseId", resolvedId)
                    put("context", webRemixContext())
                }
                httpPostJson(BROWSE_URL, payload)?.let { data ->
                    val header = data.optJSONObject("header")
                        ?.optJSONObject("musicImmersiveHeaderRenderer")
                        ?: data.optJSONObject("header")?.optJSONObject("musicVisualHeaderRenderer")
                    header?.let { h ->
                        val thumbs = h.optJSONObject("thumbnail")
                            ?.optJSONObject("musicThumbnailRenderer")
                            ?.optJSONObject("thumbnail")?.optJSONArray("thumbnails")
                        if (thumbs != null && thumbs.length() > 0) {
                            banner = thumbs.optJSONObject(thumbs.length() - 1)?.optString("url", "").orEmpty()
                            if (avatar.isBlank()) avatar = banner
                        }
                        desc = h.optJSONObject("description")?.optJSONArray("runs")
                            ?.optJSONObject(0)?.optString("text", "").orEmpty()
                        listeners = h.optJSONObject("monthlyListenerCount")?.optJSONArray("runs")
                            ?.optJSONObject(0)?.optString("text", "").orEmpty()
                    }
                    // Extract top songs from browse sections
                    val sections = data.optJSONObject("contents")
                        ?.optJSONObject("singleColumnBrowseResultsRenderer")
                        ?.optJSONArray("tabs")?.optJSONObject(0)
                        ?.optJSONObject("tabRenderer")?.optJSONObject("content")
                        ?.optJSONObject("sectionListRenderer")?.optJSONArray("contents")
                    if (sections != null) {
                        for (s in 0 until sections.length()) {
                            val shelf = sections.optJSONObject(s)?.optJSONObject("musicShelfRenderer")
                                ?: continue
                            val contents = shelf.optJSONArray("contents") ?: continue
                            for (i in 0 until contents.length()) {
                                val item = contents.optJSONObject(i)
                                    ?.optJSONObject("musicResponsiveListItemRenderer") ?: continue
                                val vid = item.optJSONObject("playlistItemData")?.optString("videoId", "")
                                    ?: continue
                                if (vid.isEmpty()) continue
                                val cols = item.optJSONArray("flexColumns") ?: continue
                                val title = cols.optJSONObject(0)
                                    ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                                    ?.optJSONObject("text")?.optJSONArray("runs")?.optJSONObject(0)
                                    ?.optString("text", "")?.trim().orEmpty()
                                if (title.isEmpty()) continue
                                val thumbs = item.optJSONObject("thumbnail")
                                    ?.optJSONObject("musicThumbnailRenderer")?.optJSONObject("thumbnail")
                                    ?.optJSONArray("thumbnails")
                                val thumb = thumbs?.optJSONObject(thumbs.length() - 1)?.optString("url", "")
                                    ?.takeIf { it.isNotBlank() }
                                    ?: "https://i.ytimg.com/vi/$vid/hqdefault.jpg"
                                songs.add(Song(vid, title, artistName, "", 200, thumb, browseId = resolvedId))
                                if (songs.size >= 20) break
                            }
                            if (songs.isNotEmpty()) break
                        }
                    }
                }
            }

            if (songs.isEmpty()) {
                songs.addAll(searchSongs(artistName, 18))
            }
            if (avatar.isBlank() && songs.isNotEmpty()) avatar = songs.first().highResArtUrl
            if (banner.isBlank()) banner = avatar

            ArtistProfile(
                name = artistName,
                browseId = resolvedId,
                avatarUrl = avatar,
                bannerUrl = banner,
                monthlyListeners = listeners,
                description = desc,
                topSongs = songs
            )
        }

    /**
     * Search songs by lyric snippet using LRCLIB + verified YouTube Music track resolution.
     * Returns List of Pair(Song, matchedLyricSnippet).
     */
    suspend fun searchSongsByLyrics(snippet: String): List<Pair<Song, String>> =
        withContext(Dispatchers.IO) {
            val q = snippet.trim()
            if (q.length < 3) return@withContext emptyList()
            val enc = URLEncoder.encode(q, "UTF-8")
            val raw = httpGetText("https://lrclib.net/api/search?q=$enc", 6_500)
                ?: return@withContext emptyList()

            val arr = runCatching { JSONArray(raw) }.getOrNull() ?: return@withContext emptyList()
            val normWords = q.lowercase().split(Regex("\\s+")).filter { it.length >= 2 }

            data class Candidate(val track: String, val artist: String, val quote: String, val score: Int)
            val candidates = ArrayList<Candidate>()
            val seenKey = HashSet<String>()

            for (i in 0 until minOf(arr.length(), 18)) {
                val obj = arr.optJSONObject(i) ?: continue
                val track = obj.optString("trackName", "").trim()
                val artist = obj.optString("artistName", "").trim()
                if (track.isEmpty() || artist.isEmpty()) continue
                val key = "${track.lowercase()}|${artist.lowercase()}"
                if (!seenKey.add(key)) continue

                val plain = obj.optString("plainLyrics", "")
                    .ifBlank { obj.optString("syncedLyrics", "").replace(LRC_TS_RE, "") }
                if (plain.isBlank()) continue

                val lines = plain.lines().map { it.trim() }.filter { it.length >= 4 }
                var bestLine = ""
                var bestHits = 0
                val lowQ = q.lowercase()
                for (line in lines) {
                    val lowL = line.lowercase()
                    if (lowL.contains(lowQ)) {
                        bestLine = line
                        bestHits = normWords.size + 4
                        break
                    }
                    val hits = normWords.count { lowL.contains(it) }
                    if (hits > bestHits) {
                        bestHits = hits
                        bestLine = line
                    }
                }
                if (bestHits > 0 && bestLine.isNotEmpty()) {
                    candidates.add(Candidate(track, artist, bestLine, bestHits))
                }
            }

            val top = candidates.sortedByDescending { it.score }.take(6)
            coroutineScope {
                top.map { cand ->
                    async(Dispatchers.IO) {
                        val hit = searchSongs("${cand.track} ${cand.artist}", 3).firstOrNull()
                        if (hit != null) hit to cand.quote else null
                    }
                }.awaitAll().filterNotNull()
            }
        }

    suspend fun getSuggestions(query: String): List<String> = withContext(Dispatchers.IO) {
        val trimmed = query.trim()
        if (trimmed.isEmpty()) return@withContext emptyList()
        val payload = JSONObject().apply {
            put("input", trimmed)
            put("context", webRemixContext())
        }
        val data = httpPostJson(SUGGEST_URL, payload, timeoutMs = 4_000) ?: return@withContext emptyList()
        val contents = data.optJSONArray("contents") ?: return@withContext emptyList()
        val out = ArrayList<String>(7)
        val seen = HashSet<String>()
        for (i in 0 until contents.length()) {
            val items = contents.optJSONObject(i)
                ?.optJSONObject("searchSuggestionsSectionRenderer")?.optJSONArray("contents") ?: continue
            for (j in 0 until items.length()) {
                val runs = items.optJSONObject(j)
                    ?.optJSONObject("searchSuggestionRenderer")?.optJSONObject("suggestion")
                    ?.optJSONArray("runs") ?: continue
                val txt = buildString {
                    for (r in 0 until runs.length()) append(runs.optJSONObject(r)?.optString("text", "") ?: "")
                }.trim()
                if (txt.isNotEmpty() && seen.add(txt.lowercase())) {
                    out.add(txt)
                    if (out.size >= 7) return@withContext out
                }
            }
        }
        out
    }

    private fun extractPanelVideos(node: Any?, out: MutableList<JSONObject>) {
        when (node) {
            is JSONObject -> {
                node.optJSONObject("playlistPanelVideoWrapperRenderer")?.let { w ->
                    extractPanelVideos(w.opt("primaryRenderer"), out)
                    return
                }
                node.optJSONObject("playlistPanelVideoRenderer")?.let { vr ->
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
                    val child = node.opt(i)
                    if (child is JSONObject || child is JSONArray) extractPanelVideos(child, out)
                }
            }
        }
    }

    suspend fun getRadioRecommendations(seed: Song, excludeIds: Set<String> = emptySet()): List<Song> =
        withContext(Dispatchers.IO) {
            val seen = HashSet<String>(excludeIds.size + 40).apply {
                add(seed.videoId)
                addAll(excludeIds)
            }
            val out = ArrayList<Song>(30)

            fun fetchBatch(playlistId: String) {
                if (out.size >= 28) return
                val payload = JSONObject().apply {
                    put("videoId", seed.videoId)
                    put("playlistId", playlistId)
                    put("params", "wAEB")
                    put("isAudioOnly", true)
                    put("enablePersistentPlaylistPanel", true)
                    put("tunerSettingValue", "AUTOMIX_SETTING_NORMAL")
                    put("context", webRemixContext())
                }
                val data = httpPostJson(NEXT_URL, payload) ?: return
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
                    val title = buildString {
                        if (titleRuns != null) {
                            for (i in 0 until titleRuns.length()) {
                                append(titleRuns.optJSONObject(i)?.optString("text", "") ?: "")
                            }
                        }
                    }.trim()
                    if (title.isEmpty()) continue
                    val mvType = r.optJSONObject("navigationEndpoint")
                        ?.optJSONObject("watchEndpoint")
                        ?.optJSONObject("watchEndpointMusicSupportedConfigs")
                        ?.optJSONObject("watchEndpointMusicConfig")
                        ?.optString("musicVideoType", "")
                    val byline = r.optJSONObject("longBylineText")?.optJSONArray("runs")
                        ?: r.optJSONObject("shortBylineText")?.optJSONArray("runs")
                    val artist = byline?.optJSONObject(0)?.optString("text", "")?.trim()
                        ?.takeIf { it.isNotEmpty() && it != "•" } ?: seed.artist
                    val durText = r.optJSONObject("lengthText")?.optJSONArray("runs")
                        ?.optJSONObject(0)?.optString("text", "3:20") ?: "3:20"
                    val durSec = parseDuration(durText)
                    if (isJunk(title, artist, mvType, durSec, strictAtv = false)) continue
                    val thumbs = r.optJSONObject("thumbnail")?.optJSONArray("thumbnails")
                    val thumb = thumbs?.optJSONObject(thumbs.length() - 1)?.optString("url", "")
                        ?.takeIf { it.isNotBlank() }
                        ?: "https://i.ytimg.com/vi/$vid/hqdefault.jpg"
                    out.add(Song(vid, title, artist, "", durSec, thumb))
                    if (out.size >= 28) break
                }
            }

            fetchBatch("RDAMVM${seed.videoId}")
            if (out.size < 8) fetchBatch("RD${seed.videoId}")
            out
        }

    suspend fun resolveStream(
        videoId: String,
        qualityTier: AudioQualityTier = AudioQualityTier.HIGH,
        forceRefresh: Boolean = false
    ): ResolvedAudioStream? = withContext(Dispatchers.IO) {
        val effective = if (qualityTier == AudioQualityTier.AUTO || qualityTier == AudioQualityTier.LOSSLESS) {
            AudioQualityTier.HIGH
        } else qualityTier

        val key = "${videoId}_${effective.key}"
        synchronized(streamCache) {
            if (forceRefresh) streamCache.remove(key)
            else streamCache[key]?.takeIf { it.isValid }?.let { return@withContext it.stream }
        }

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
                val hlsUrl = sd.optString("hlsManifestUrl", "").ifBlank { null }
                val formats = ArrayList<JSONObject>()
                fun collect(arr: JSONArray?) {
                    if (arr == null) return
                    for (i in 0 until arr.length()) {
                        val m = arr.optJSONObject(i) ?: continue
                        val mime = m.optString("mimeType", "")
                        val u = m.optString("url", "")
                        if (mime.startsWith("audio/") && u.isNotEmpty()) formats.add(m)
                    }
                }
                collect(sd.optJSONArray("adaptiveFormats"))
                collect(sd.optJSONArray("formats"))

                if (formats.isNotEmpty()) {
                    formats.sortBy { it.optInt("bitrate", 0) }
                    val chosen = when (effective) {
                        AudioQualityTier.LOW -> formats.first()
                        AudioQualityTier.STANDARD -> formats.firstOrNull {
                            val k = it.optInt("bitrate", 0) / 1000
                            k in 68..140
                        } ?: formats[formats.size / 2]
                        else -> formats.last()
                    }
                    var url = chosen.optString("url", "")
                    if (!url.contains("&cpn=")) url = "$url&cpn=$cpn"
                    val kbps = (chosen.optInt("bitrate", 128_000) / 1000).coerceAtLeast(32)
                    val mime = chosen.optString("mimeType", "audio/mp4").substringBefore(";")
                    val isOpus = mime.contains("webm", true) || mime.contains("opus", true)
                    val resolved = ResolvedAudioStream(
                        url = url,
                        hlsFallbackUrl = hlsUrl,
                        headers = mapOf("User-Agent" to profile.userAgent),
                        bitrateKbps = kbps,
                        mimeType = mime,
                        isLossless = false,
                        formatLabel = if (isOpus) "OPUS • ${kbps}k" else "AAC • ${kbps}k",
                        fileExtension = if (isOpus) "webm" else "m4a"
                    )
                    synchronized(streamCache) {
                        streamCache[key] = CachedStream(resolved, System.currentTimeMillis() + 2 * 60 * 60_000L)
                    }
                    return@withContext resolved
                } else if (hlsUrl != null) {
                    val resolved = ResolvedAudioStream(
                        url = hlsUrl,
                        hlsFallbackUrl = hlsUrl,
                        headers = mapOf("User-Agent" to profile.userAgent),
                        bitrateKbps = 128,
                        mimeType = "application/x-mpegURL",
                        formatLabel = "HLS AAC"
                    )
                    synchronized(streamCache) {
                        streamCache[key] = CachedStream(resolved, System.currentTimeMillis() + 60 * 60_000L)
                    }
                    return@withContext resolved
                }
            }
        }
        null
    }

    companion object {
        private const val SEARCH_URL = "https://music.youtube.com/youtubei/v1/search?prettyPrint=false"
        private const val BROWSE_URL = "https://music.youtube.com/youtubei/v1/browse?prettyPrint=false"
        private const val NEXT_URL = "https://music.youtube.com/youtubei/v1/next?prettyPrint=false"
        private const val SUGGEST_URL = "https://music.youtube.com/youtubei/v1/music/get_search_suggestions?prettyPrint=false"
        private const val PLAYER_BASE_URL = "https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false"
        private const val SW_JS_DATA_URL = "https://www.youtube.com/sw.js_data"
        private const val WEB_REMIX_VERSION = "1.20250501.03.00"
        private const val DESKTOP_UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
        private const val CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

        private val WEB_REMIX_HEADERS = mapOf(
            "User-Agent" to DESKTOP_UA,
            "Origin" to "https://music.youtube.com",
            "Referer" to "https://music.youtube.com/"
        )

        private val DURATION_TOKEN_RE = Regex("^\\d{1,2}:\\d{2}(?::\\d{2})?$")
        private val LRC_TS_RE = Regex("\\[\\d{1,2}:\\d{2}(?:\\.\\d{1,3})?\\]")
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
