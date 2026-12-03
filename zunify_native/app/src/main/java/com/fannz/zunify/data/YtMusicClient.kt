package com.fannz.zunify.data

import com.fannz.zunify.model.AlbumItem
import com.fannz.zunify.model.ArtistAlbumDetail
import com.fannz.zunify.model.ArtistProfile
import com.fannz.zunify.model.ArtistSummary
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.ResolvedAudioStream
import com.fannz.zunify.model.Song
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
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
import java.util.UUID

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

    private val bgScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val rng = Random()
    @Volatile private var visitorData: String? = null
    @Volatile private var visitorFetchedAtMs: Long = 0L

    init {
        bgScope.launch { runCatching { getVisitorDataSync(false) } }
    }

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
            mvType != "MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC"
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

        // Pass 3: Deezer metadata rescue -> enriches restricted/video tracks with clean title/artist/HD cover
        var deezerMeta: DeezerTrackMeta? = null
        if (!hasGoodQueryMatch(merged.values, trimmed)) {
            deezerMeta = lookupDeezerMeta(trimmed)
            val deezerQuery = deezerMeta?.let { "${it.artist} ${it.title}".trim() }
            if (!deezerQuery.isNullOrBlank()) {
                val p3 = JSONObject().apply {
                    put("query", "$deezerQuery audio")
                    put("context", webRemixContext())
                }
                httpPostJson(SEARCH_URL, p3)?.let { data ->
                    parseShelfSongs(data, deezerQuery, 8, strictAtv = false).forEachIndexed { idx, s ->
                        val enriched = if (idx == 0 && deezerMeta != null && deezerMeta.coverUrl.isNotBlank()) {
                            s.copy(
                                title = deezerMeta.title.ifBlank { s.title },
                                artist = deezerMeta.artist.ifBlank { s.artist },
                                album = deezerMeta.album.ifBlank { s.album },
                                thumbnailUrl = deezerMeta.coverUrl
                            )
                        } else s
                        merged.putIfAbsent(enriched.videoId, enriched)
                    }
                }
            }
        }

        // Smart ranking so authentic studio tracks beat covers/karaoke regardless of pass order!
        val ranked = rankSearchResults(merged.values.toList(), trimmed).take(limit)
        if (ranked.isNotEmpty()) {
            synchronized(searchCache) { searchCache[key] = ranked }
        }
        ranked
    }

    private data class DeezerTrackMeta(val title: String, val artist: String, val album: String, val coverUrl: String)

    private fun rankSearchResults(songs: List<Song>, query: String): List<Song> {
        val qLow = query.lowercase().trim()
        val tokens = qLow.split(Regex("\\s+")).filter { it.length >= 2 }
        if (tokens.isEmpty() || songs.size <= 1) return songs
        return songs.sortedByDescending { s ->
            val tLow = s.title.lowercase()
            val aLow = s.artist.lowercase()
            val hay = "$tLow $aLow"
            var sc = 0
            if (tLow == qLow) sc += 60
            else if (tLow.contains(qLow)) sc += 32
            sc += tokens.count { hay.contains(it) } * 14
            if (s.thumbnailUrl.contains("googleusercontent.com") || s.thumbnailUrl.contains("dzcdn.net")) sc += 10
            if (tLow.contains("cover") && !qLow.contains("cover")) sc -= 28
            if (tLow.contains("karaoke") && !qLow.contains("karaoke")) sc -= 35
            if (tLow.contains("remix") && !qLow.contains("remix")) sc -= 18
            if (tLow.contains("slowed") && !qLow.contains("slowed")) sc -= 18
            if (tLow.contains("sped up") && !qLow.contains("sped")) sc -= 18
            sc
        }
    }

    private fun hasGoodQueryMatch(songs: Collection<Song>, query: String): Boolean {
        val tokens = query.lowercase().split(Regex("\\s+")).filter { it.length >= 2 }
        if (tokens.isEmpty()) return songs.isNotEmpty()
        return songs.take(5).any { s ->
            val hay = "${s.title} ${s.artist}".lowercase()
            tokens.count { hay.contains(it) } >= (tokens.size * 0.6).coerceAtLeast(1.0)
        }
    }

    private fun lookupDeezerMeta(query: String): DeezerTrackMeta? = runCatching {
        val enc = URLEncoder.encode(query, "UTF-8")
        val raw = httpGetText("https://api.deezer.com/search?q=$enc&limit=3", 3_500) ?: return null
        val first = JSONObject(raw).optJSONArray("data")?.optJSONObject(0) ?: return null
        val title = first.optString("title_short", first.optString("title", "")).trim()
        val artist = first.optJSONObject("artist")?.optString("name", "")?.trim().orEmpty()
        val albumObj = first.optJSONObject("album")
        val album = albumObj?.optString("title", "")?.trim().orEmpty()
        val cover = albumObj?.optString("cover_big", albumObj.optString("cover_xl", ""))?.trim().orEmpty()
        if (title.isNotEmpty()) DeezerTrackMeta(title, artist, album, cover) else null
    }.getOrNull()

    suspend fun resolveArtistForSearchQuery(query: String): ArtistSummary? {
        val qLow = query.lowercase().trim()
        if (qLow.length < 2) return null
        val genericWords = setOf("lagu", "hits", "pop", "galau", "chill", "anime", "kpop", "lofi", "indie", "terbaru", "playlist", "viral", "tiktok", "musik", "top", "trending", "slowed", "remix")
        val tokens = qLow.split(Regex("\\s+"))
        if (tokens.any { it in genericWords }) return null
        val hits = searchArtists(query, 2)
        val first = hits.firstOrNull() ?: return null
        val nLow = first.name.lowercase()
        return if (nLow.contains(qLow) || qLow.contains(nLow)) first else null
    }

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
            val albums = ArrayList<AlbumItem>()
            val related = ArrayList<ArtistSummary>()
            val seenAlbums = HashSet<String>()
            val seenRelated = HashSet<String>()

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
                    val sections = data.optJSONObject("contents")
                        ?.optJSONObject("singleColumnBrowseResultsRenderer")
                        ?.optJSONArray("tabs")?.optJSONObject(0)
                        ?.optJSONObject("tabRenderer")?.optJSONObject("content")
                        ?.optJSONObject("sectionListRenderer")?.optJSONArray("contents")
                    if (sections != null) {
                        for (s in 0 until sections.length()) {
                            val secObj = sections.optJSONObject(s) ?: continue

                            // 1. Top Songs Shelf
                            secObj.optJSONObject("musicShelfRenderer")?.let { shelf ->
                                val contents = shelf.optJSONArray("contents") ?: return@let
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
                                    // Parse real duration from fixedColumns or flexColumns
                                    var durSec = 200
                                    val fixedCols = item.optJSONArray("fixedColumns")
                                    if (fixedCols != null) {
                                        for (fc in 0 until fixedCols.length()) {
                                            val ft = fixedCols.optJSONObject(fc)
                                                ?.optJSONObject("musicResponsiveListItemFixedColumnRenderer")
                                                ?.optJSONObject("text")?.optJSONArray("runs")?.optJSONObject(0)
                                                ?.optString("text", "").orEmpty()
                                            if (ft.contains(":")) { durSec = parseDuration(ft); break }
                                        }
                                    }
                                    val thumbs = item.optJSONObject("thumbnail")
                                        ?.optJSONObject("musicThumbnailRenderer")?.optJSONObject("thumbnail")
                                        ?.optJSONArray("thumbnails")
                                    val thumb = thumbs?.optJSONObject(thumbs.length() - 1)?.optString("url", "")
                                        ?.takeIf { it.isNotBlank() }
                                        ?: "https://i.ytimg.com/vi/$vid/hqdefault.jpg"
                                    songs.add(Song(vid, title, artistName, "", durSec, thumb, browseId = resolvedId))
                                    if (songs.size >= 15) break
                                }
                            }

                            // 2. Carousels: Albums / Singles (`MPREb`) & Related Artists (`UC...`)
                            secObj.optJSONObject("musicCarouselShelfRenderer")?.let { car ->
                                val contents = car.optJSONArray("contents") ?: return@let
                                for (i in 0 until contents.length()) {
                                    val card = contents.optJSONObject(i)
                                        ?.optJSONObject("musicTwoRowItemRenderer") ?: continue
                                    val bid = card.optJSONObject("navigationEndpoint")
                                        ?.optJSONObject("browseEndpoint")?.optString("browseId", "").orEmpty()
                                    val title = card.optJSONObject("title")?.optJSONArray("runs")
                                        ?.optJSONObject(0)?.optString("text", "")?.trim().orEmpty()
                                    if (bid.isEmpty() || title.isEmpty()) continue
                                    val subRuns = card.optJSONObject("subtitle")?.optJSONArray("runs")
                                    val subText = buildString {
                                        if (subRuns != null) {
                                            for (r in 0 until subRuns.length()) {
                                                append(subRuns.optJSONObject(r)?.optString("text", "") ?: "")
                                            }
                                        }
                                    }.trim()
                                    val thumbs = card.optJSONObject("thumbnailRenderer")
                                        ?.optJSONObject("musicThumbnailRenderer")?.optJSONObject("thumbnail")
                                        ?.optJSONArray("thumbnails")
                                    val thumb = thumbs?.optJSONObject(thumbs.length() - 1)?.optString("url", "").orEmpty()

                                    if (bid.startsWith("MPREb") || bid.startsWith("OLAK5uy")) {
                                        if (seenAlbums.add(bid) && albums.size < 16) {
                                            val yr = Regex("\\b(19|20)\\d{2}\\b").find(subText)?.value.orEmpty()
                                            albums.add(AlbumItem(bid, title, subText, yr, thumb))
                                        }
                                    } else if (bid.startsWith("UC") && !title.equals(artistName, true)) {
                                        if (seenRelated.add(title.lowercase()) && related.size < 12) {
                                            related.add(ArtistSummary(title, bid, thumb, subText.ifBlank { "Artis Serupa" }))
                                        }
                                    }
                                }
                            }

                            // 3. Description shelf fallback if header lacked description
                            if (desc.isBlank()) {
                                secObj.optJSONObject("musicDescriptionShelfRenderer")?.let { ds ->
                                    desc = ds.optJSONObject("description")?.optJSONArray("runs")
                                        ?.optJSONObject(0)?.optString("text", "").orEmpty()
                                }
                            }
                        }
                    }
                }
            }

            if (songs.isEmpty()) {
                songs.addAll(searchSongs(artistName, 15))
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
                topSongs = songs,
                albums = albums,
                relatedArtists = related
            )
        }

    suspend fun getAlbumDetail(album: AlbumItem, fallbackArtist: String): ArtistAlbumDetail =
        withContext(Dispatchers.IO) {
            val songs = ArrayList<Song>()
            var resolvedArtist = fallbackArtist
            val payload = JSONObject().apply {
                put("browseId", album.browseId)
                put("context", webRemixContext())
            }
            httpPostJson(BROWSE_URL, payload)?.let { data ->
                val listItems = ArrayList<JSONObject>()
                extractListItems(data, listItems)
                for (item in listItems) {
                    val vid = item.optJSONObject("playlistItemData")?.optString("videoId", "")
                        ?.ifBlank { null }
                        ?: item.optJSONObject("overlay")
                            ?.optJSONObject("musicItemThumbnailOverlayRenderer")
                            ?.optJSONObject("content")
                            ?.optJSONObject("musicPlayButtonRenderer")
                            ?.optJSONObject("playNavigationEndpoint")
                            ?.optJSONObject("watchEndpoint")
                            ?.optString("videoId", "")?.ifBlank { null }
                        ?: continue
                    val cols = item.optJSONArray("flexColumns") ?: continue
                    val title = cols.optJSONObject(0)
                        ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                        ?.optJSONObject("text")?.optJSONArray("runs")?.optJSONObject(0)
                        ?.optString("text", "")?.trim().orEmpty()
                    if (title.isEmpty()) continue
                    var durSec = 200
                    val fixedCols = item.optJSONArray("fixedColumns")
                    if (fixedCols != null) {
                        for (fc in 0 until fixedCols.length()) {
                            val ft = fixedCols.optJSONObject(fc)
                                ?.optJSONObject("musicResponsiveListItemFixedColumnRenderer")
                                ?.optJSONObject("text")?.optJSONArray("runs")?.optJSONObject(0)
                                ?.optString("text", "").orEmpty()
                            if (ft.contains(":")) { durSec = parseDuration(ft); break }
                        }
                    }
                    songs.add(
                        Song(
                            videoId = vid,
                            title = title,
                            artist = resolvedArtist,
                            album = album.title,
                            durationSeconds = durSec,
                            thumbnailUrl = album.thumbnailUrl.ifBlank { "https://i.ytimg.com/vi/$vid/hqdefault.jpg" }
                        )
                    )
                }
            }
            if (songs.isEmpty()) {
                songs.addAll(searchSongs("${album.title} $fallbackArtist", 12))
            }
            ArtistAlbumDetail(album = album, artistName = resolvedArtist, songs = songs)
        }

    suspend fun getYoutubePlaylist(listId: String): Playlist? = withContext(Dispatchers.IO) {
        val browseId = if (listId.startsWith("VL")) listId else "VL$listId"
        val payload = JSONObject().apply {
            put("browseId", browseId)
            put("context", webRemixContext())
        }
        val data = httpPostJson(BROWSE_URL, payload) ?: return@withContext null
        val header = data.optJSONObject("header")?.optJSONObject("musicDetailHeaderRenderer")
            ?: data.optJSONObject("header")?.optJSONObject("musicEditablePlaylistDetailHeaderRenderer")
                ?.optJSONObject("header")?.optJSONObject("musicDetailHeaderRenderer")
        val title = header?.optJSONObject("title")?.optJSONArray("runs")
            ?.optJSONObject(0)?.optString("text", "")?.trim()
            ?.takeIf { it.isNotEmpty() } ?: "YouTube Playlist"
        val coverThumbs = header?.optJSONObject("thumbnail")
            ?.optJSONObject("croppedSquareThumbnailRenderer")?.optJSONObject("thumbnail")
            ?.optJSONArray("thumbnails")
        val cover = coverThumbs?.optJSONObject(coverThumbs.length() - 1)?.optString("url", "")?.ifBlank { null }

        val listItems = ArrayList<JSONObject>()
        extractListItems(data, listItems)
        val songs = ArrayList<Song>()
        val seen = HashSet<String>()
        for (item in listItems) {
            val vid = item.optJSONObject("playlistItemData")?.optString("videoId", "")
                ?.ifBlank { null } ?: continue
            if (!seen.add(vid)) continue
            val cols = item.optJSONArray("flexColumns") ?: continue
            val t = cols.optJSONObject(0)
                ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                ?.optJSONObject("text")?.optJSONArray("runs")?.optJSONObject(0)
                ?.optString("text", "")?.trim().orEmpty()
            if (t.isEmpty()) continue
            val artist = cols.optJSONObject(1)
                ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                ?.optJSONObject("text")?.optJSONArray("runs")?.optJSONObject(0)
                ?.optString("text", "")?.trim()?.ifBlank { "YouTube Music" } ?: "YouTube Music"
            val thumbs = item.optJSONObject("thumbnail")
                ?.optJSONObject("musicThumbnailRenderer")?.optJSONObject("thumbnail")
                ?.optJSONArray("thumbnails")
            val thumb = thumbs?.optJSONObject(thumbs.length() - 1)?.optString("url", "")
                ?.takeIf { it.isNotBlank() } ?: "https://i.ytimg.com/vi/$vid/hqdefault.jpg"
            songs.add(Song(vid, t, artist, "", 200, thumb))
        }
        if (songs.isEmpty()) return@withContext null
        Playlist(
            id = "yt_${UUID.randomUUID().toString().take(8)}",
            name = title,
            description = "Diimpor dari YouTube Music (${songs.size} lagu)",
            coverUrl = cover ?: songs.firstOrNull()?.highResArtUrl,
            origin = "youtube",
            songs = songs
        )
    }

    suspend fun fetchYtMusicLyrics(videoId: String): String? = withContext(Dispatchers.IO) {
        val nextPayload = JSONObject().apply {
            put("videoId", videoId)
            put("context", webRemixContext())
        }
        val nextData = httpPostJson(NEXT_URL, nextPayload, timeoutMs = 4_000) ?: return@withContext null
        val tabs = nextData.optJSONObject("contents")
            ?.optJSONObject("singleColumnMusicWatchNextResultsRenderer")
            ?.optJSONObject("tabbedRenderer")
            ?.optJSONObject("watchNextTabbedResultsRenderer")
            ?.optJSONArray("tabs") ?: return@withContext null
        var lyricsBrowseId: String? = null
        for (i in 0 until tabs.length()) {
            val bid = tabs.optJSONObject(i)?.optJSONObject("tabRenderer")
                ?.optJSONObject("endpoint")?.optJSONObject("browseEndpoint")
                ?.optString("browseId", "")
            if (!bid.isNullOrBlank() && bid.startsWith("MPLYt")) {
                lyricsBrowseId = bid
                break
            }
        }
        if (lyricsBrowseId == null) return@withContext null
        val browsePayload = JSONObject().apply {
            put("browseId", lyricsBrowseId)
            put("context", webRemixContext())
        }
        val browseData = httpPostJson(BROWSE_URL, browsePayload, timeoutMs = 4_000) ?: return@withContext null
        val sections = browseData.optJSONObject("contents")
            ?.optJSONObject("sectionListRenderer")?.optJSONArray("contents") ?: return@withContext null
        for (i in 0 until sections.length()) {
            val descRuns = sections.optJSONObject(i)
                ?.optJSONObject("musicDescriptionShelfRenderer")
                ?.optJSONObject("description")?.optJSONArray("runs") ?: continue
            val txt = buildString {
                for (r in 0 until descRuns.length()) append(descRuns.optJSONObject(r)?.optString("text", "") ?: "")
            }.trim()
            if (txt.length >= 25) return@withContext txt
        }
        null
    }

    private fun extractListItems(node: Any?, out: MutableList<JSONObject>) {
        when (node) {
            is JSONObject -> {
                node.optJSONObject("musicResponsiveListItemRenderer")?.let {
                    out.add(it)
                    return
                }
                val keys = node.keys()
                while (keys.hasNext()) {
                    val child = node.opt(keys.next())
                    if (child is JSONObject || child is JSONArray) extractListItems(child, out)
                }
            }
            is JSONArray -> {
                for (i in 0 until node.length()) {
                    val child = node.opt(i)
                    if (child is JSONObject || child is JSONArray) extractListItems(child, out)
                }
            }
        }
    }

    /**
     * 3-Way Parallel Lyric Search (matching Flutter v3.0.0):
     * 1. YouTube Music unfiltered search (Google's full-lyrics index!)
     * 2. YouTube Music Songs search (`"$snippet lyrics"`)
     * 3. LRCLIB search + per-track excerpt verification
     */
    suspend fun searchSongsByLyrics(snippet: String): List<Pair<Song, String>> =
        withContext(Dispatchers.IO) {
            val q = snippet.trim()
            if (q.length < 3) return@withContext emptyList()
            val normWords = q.lowercase().split(Regex("\\s+")).filter { it.length >= 2 }
            val lowQ = q.lowercase()

            fun bestLineFromText(plain: String): Pair<String, Int> {
                var bestLine = ""
                var bestHits = 0
                for (line in plain.lines().map { it.trim() }.filter { it.length >= 4 }) {
                    val lowL = line.lowercase()
                    if (lowL.contains(lowQ)) return line to (normWords.size + 6)
                    val hits = normWords.count { lowL.contains(it) }
                    if (hits > bestHits) {
                        bestHits = hits
                        bestLine = line
                    }
                }
                return bestLine to bestHits
            }

            coroutineScope {
                val ytmUnfilteredDeferred = async(Dispatchers.IO) {
                    val p = JSONObject().apply {
                        put("query", q)
                        put("context", webRemixContext())
                    }
                    httpPostJson(SEARCH_URL, p)?.let { parseShelfSongs(it, q, 8, strictAtv = false) }
                        ?: emptyList()
                }
                val ytmLyricsDeferred = async(Dispatchers.IO) {
                    val p = JSONObject().apply {
                        put("query", "$q lyrics")
                        put("params", "EgWKAQIIAWoKEAkQChAFEAMQBA==")
                        put("context", webRemixContext())
                    }
                    httpPostJson(SEARCH_URL, p)?.let { parseShelfSongs(it, q, 6, strictAtv = false) }
                        ?: emptyList()
                }
                val lrclibDeferred = async(Dispatchers.IO) {
                    val enc = URLEncoder.encode(q, "UTF-8")
                    val raw = httpGetText("https://lrclib.net/api/search?q=$enc", 5_500) ?: return@async emptyList()
                    val arr = runCatching { JSONArray(raw) }.getOrNull() ?: return@async emptyList()
                    val cands = ArrayList<Triple<String, String, Pair<String, Int>>>()
                    val seen = HashSet<String>()
                    for (i in 0 until minOf(arr.length(), 12)) {
                        val o = arr.optJSONObject(i) ?: continue
                        val tr = o.optString("trackName", "").trim()
                        val ar = o.optString("artistName", "").trim()
                        if (tr.isEmpty() || ar.isEmpty() || !seen.add("${tr.lowercase()}|${ar.lowercase()}")) continue
                        val plain = o.optString("plainLyrics", "")
                            .ifBlank { o.optString("syncedLyrics", "").replace(LRC_TS_RE, "") }
                        val (bl, hits) = bestLineFromText(plain)
                        if (hits > 0 && bl.isNotEmpty()) cands.add(Triple(tr, ar, bl to hits))
                    }
                    cands.sortedByDescending { it.third.second }.take(5).map { (tr, ar, pair) ->
                        async(Dispatchers.IO) {
                            val hit = searchSongs("$tr $ar", 2).firstOrNull()
                            if (hit != null) Triple(hit, pair.first, pair.second + 10) else null
                        }
                    }.awaitAll().filterNotNull()
                }

                val merged = LinkedHashMap<String, Triple<Song, String, Int>>()
                for (item in lrclibDeferred.await()) {
                    merged[item.first.videoId] = item
                }

                // Verify top YouTube Music lyric-indexed candidates against LRCLIB excerpts in parallel
                val ytmCandidates = (ytmUnfilteredDeferred.await() + ytmLyricsDeferred.await())
                    .distinctBy { it.videoId }
                    .filterNot { merged.containsKey(it.videoId) }
                    .take(6)

                val verifiedYtm = ytmCandidates.mapIndexed { idx, song ->
                    async(Dispatchers.IO) {
                        val encT = URLEncoder.encode(song.title, "UTF-8")
                        val encA = URLEncoder.encode(song.artist, "UTF-8")
                        val raw = httpGetText("https://lrclib.net/api/get?track_name=$encT&artist_name=$encA", 3_000)
                        var quote = "Cocok dengan lirik “$q”"
                        var score = (8 - idx).coerceAtLeast(1)
                        if (raw != null) {
                            val o = runCatching { JSONObject(raw) }.getOrNull()
                            val plain = o?.optString("plainLyrics", "")
                                ?.ifBlank { o.optString("syncedLyrics", "").replace(LRC_TS_RE, "") }.orEmpty()
                            val (bl, hits) = bestLineFromText(plain)
                            if (hits > 0 && bl.isNotEmpty()) {
                                quote = bl
                                score += hits * 4 + 8
                            }
                        }
                        Triple(song, quote, score)
                    }
                }.awaitAll()

                for (item in verifiedYtm) {
                    merged.putIfAbsent(item.first.videoId, item)
                }

                merged.values
                    .sortedByDescending { it.third }
                    .take(10)
                    .map { it.first to it.second }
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
                    if (isJunk(title, artist, mvType, durSec, strictAtv = out.size >= 4)) continue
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

    private fun initPlaybackTelemetry(data: JSONObject, cpn: String, visitor: String?, userAgent: String, clientName: String, itag: Int) {
        val tracking = data.optJSONObject("playbackTracking") ?: return
        val pbUrl = tracking.optJSONObject("videostatsPlaybackUrl")?.optString("baseUrl", "").orEmpty()
        val atrUrl = tracking.optJSONObject("atrUrl")?.optString("baseUrl", "").orEmpty()
        if (pbUrl.isBlank() && atrUrl.isBlank()) return
        bgScope.launch {
            fun ping(baseUrl: String) {
                if (baseUrl.isBlank()) return
                runCatching {
                    val sep = if (baseUrl.contains("?")) "&" else "?"
                    val pingUrl = "${baseUrl}${sep}cpn=$cpn&ver=2&c=$clientName&fmt=$itag"
                    val conn = (URL(pingUrl).openConnection() as HttpURLConnection).apply {
                        requestMethod = "GET"
                        connectTimeout = 4_000
                        readTimeout = 4_000
                        setRequestProperty("User-Agent", userAgent)
                        if (!visitor.isNullOrEmpty()) setRequestProperty("X-Goog-Visitor-Id", visitor)
                    }
                    try { conn.responseCode } finally { conn.disconnect() }
                }
            }
            ping(pbUrl)
            ping(atrUrl)
        }
    }

    private fun isOpusFormat(f: JSONObject): Boolean {
        val itag = f.optInt("itag", 0)
        if (itag == 249 || itag == 250 || itag == 251 || itag == 774) return true
        val mime = f.optString("mimeType", "").lowercase()
        return mime.contains("opus") || mime.contains("webm")
    }

    private fun pickOptimalAudioFormat(formats: List<JSONObject>, tier: AudioQualityTier): JSONObject {
        val sorted = formats.sortedBy { it.optInt("bitrate", 0) }
        return when (tier) {
            AudioQualityTier.LOW -> {
                // Opus itag 249 (~57kbps) is perceptually much crisper than HE-AAC 139 (~50kbps) at low bitrates
                sorted.firstOrNull { it.optInt("itag", 0) == 249 }
                    ?: sorted.firstOrNull { isOpusFormat(it) && it.optInt("bitrate", 0) <= 85_000 }
                    ?: sorted.first()
            }
            AudioQualityTier.STANDARD -> {
                // Sweet spot: Opus 250 (~75-90k) or 251 (~140k) or AAC 140 (~130k)
                sorted.firstOrNull { isOpusFormat(it) && (it.optInt("bitrate", 0) / 1000) in 70..145 }
                    ?: sorted.firstOrNull { (it.optInt("bitrate", 0) / 1000) in 68..145 }
                    ?: sorted[sorted.size / 2]
            }
            else -> {
                // HIGH: Prefer 256kbps studio (itag 774 Opus / 141 AAC), else prefer Opus 251 (~142-165k) over AAC 140 (~130k)
                val top = sorted.last()
                val topKbps = top.optInt("bitrate", 0) / 1000
                sorted.firstOrNull { it.optInt("itag", 0) == 774 }
                    ?: sorted.firstOrNull { it.optInt("itag", 0) == 141 }
                    ?: sorted.lastOrNull { isOpusFormat(it) && (it.optInt("bitrate", 0) / 1000) >= topKbps - 25 }
                    ?: top
            }
        }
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
                val playStatus = data.optJSONObject("playabilityStatus")?.optString("status", "OK") ?: "OK"
                if (playStatus != "OK" && playStatus != "CONTENT_CHECK_REQUIRED") return@runCatching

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
                    val chosen = pickOptimalAudioFormat(formats, effective)
                    var url = chosen.optString("url", "")
                    if (!url.contains("&cpn=")) url = "$url&cpn=$cpn"
                    val contentLen = chosen.optString("contentLength", "").toLongOrNull() ?: 0L
                    if (contentLen > 0L && !url.contains("&range=")) {
                        url = "$url&range=0-$contentLen"
                    }
                    val itag = chosen.optInt("itag", 140)
                    initPlaybackTelemetry(data, cpn, visitor, profile.userAgent, profile.name, itag)

                    val kbps = (chosen.optInt("bitrate", 128_000) / 1000).coerceAtLeast(32)
                    val mime = chosen.optString("mimeType", "audio/mp4").substringBefore(";")
                    val isOpus = isOpusFormat(chosen)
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
                    initPlaybackTelemetry(data, cpn, visitor, profile.userAgent, profile.name, 140)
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
