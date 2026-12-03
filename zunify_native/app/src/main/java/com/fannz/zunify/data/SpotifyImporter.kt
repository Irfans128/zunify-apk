package com.fannz.zunify.data

import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import java.util.concurrent.atomic.AtomicInteger

/**
 * Serverless Public Playlist Importer supporting BOTH:
 * - Spotify public playlists (reads Spotify Embed JSON cleanly without OAuth/login, no 80-track cap, parallel batch resolution)
 * - YouTube / YouTube Music public playlists (direct InnerTube browse `VL<listId>`)
 */
class SpotifyImporter(private val ytMusic: YtMusicClient) {

    data class ImportProgress(val playlistName: String, val done: Int, val total: Int)

    suspend fun importFromUrl(
        rawUrl: String,
        onProgress: (ImportProgress) -> Unit = {}
    ): Playlist? = withContext(Dispatchers.IO) {
        val url = rawUrl.trim()
        if (url.isEmpty()) return@withContext null

        // 1. YouTube / YouTube Music Playlist URL
        val ytListId = YT_LIST_RE.find(url)?.groupValues?.getOrNull(1)
        if (!ytListId.isNullOrBlank()) {
            withContext(Dispatchers.Main) { onProgress(ImportProgress("Memuat playlist YouTube...", 0, 1)) }
            val result = ytMusic.getYoutubePlaylist(ytListId) ?: return@withContext null
            withContext(Dispatchers.Main) { onProgress(ImportProgress(result.name, result.songs.size, result.songs.size.coerceAtLeast(1))) }
            return@withContext result
        }

        // 2. Spotify Public Playlist URL
        val playlistId = SPOTIFY_ID_RE.find(url)?.groupValues?.getOrNull(1)
            ?: return@withContext null

        val embedHtml = fetchUrl("https://open.spotify.com/embed/playlist/$playlistId")
            ?: return@withContext null

        val nextDataMatch = NEXT_DATA_RE.find(embedHtml) ?: return@withContext null
        val json = runCatching { JSONObject(nextDataMatch.groupValues[1]) }.getOrNull()
            ?: return@withContext null

        val stateObj = json.optJSONObject("props")
            ?.optJSONObject("pageProps")
            ?.optJSONObject("state") ?: return@withContext null
        val accessToken = stateObj.optJSONObject("settings")
            ?.optJSONObject("session")
            ?.optString("accessToken", "")
            ?.ifBlank { null }
        val entity = stateObj.optJSONObject("data")
            ?.optJSONObject("entity") ?: return@withContext null

        val name = entity.optString("name", "").ifBlank { entity.optString("title", "Spotify Playlist") }.ifBlank { "Spotify Playlist" }
        val coverUrl = entity.optJSONObject("visualIdentity")
            ?.optJSONArray("image")?.optJSONObject(0)?.optString("url", "")
            ?.ifBlank { null }
            ?: entity.optJSONObject("coverArt")
                ?.optJSONArray("sources")?.optJSONObject(0)?.optString("url", "")
                ?.ifBlank { null }

        val trackList = entity.optJSONArray("trackList") ?: return@withContext null
        val rawItems = ArrayList<Pair<String, String>>(trackList.length())
        for (i in 0 until trackList.length()) {
            val item = trackList.optJSONObject(i) ?: continue
            val title = item.optString("title", "").replace('\u00A0', ' ').trim()
            val subtitle = item.optString("subtitle", "").replace('\u00A0', ' ').trim()
            if (title.isNotEmpty()) rawItems.add(title to subtitle)
        }

        // Unlimited Spotify Pathfinder GraphQL pagination for public playlists with > 100 tracks (up to 2000!)
        if (rawItems.size >= 100 && !accessToken.isNullOrBlank()) {
            var offset = rawItems.size
            val pageSize = 100
            while (offset < 2000) {
                withContext(Dispatchers.Main) {
                    onProgress(ImportProgress("Memuat daftar Spotify (${rawItems.size}+ lagu)...", 0, rawItems.size))
                }
                val pageJson = fetchSpotifyPathfinderPage(playlistId, accessToken, offset, pageSize) ?: break
                val content = pageJson.optJSONObject("data")
                    ?.optJSONObject("playlistV2")
                    ?.optJSONObject("content") ?: break
                val totalCount = content.optInt("totalCount", 0)
                val items = content.optJSONArray("items") ?: break
                if (items.length() == 0) break

                var addedInPage = 0
                for (i in 0 until items.length()) {
                    val trackData = items.optJSONObject(i)
                        ?.optJSONObject("itemV2")
                        ?.optJSONObject("data") ?: continue
                    val title = trackData.optString("name", "").replace('\u00A0', ' ').trim()
                    if (title.isEmpty()) continue
                    val artistArr = trackData.optJSONObject("artists")?.optJSONArray("items")
                    val artists = ArrayList<String>()
                    if (artistArr != null) {
                        for (a in 0 until artistArr.length()) {
                            val an = artistArr.optJSONObject(a)
                                ?.optJSONObject("profile")
                                ?.optString("name", "")?.trim().orEmpty()
                            if (an.isNotEmpty()) artists.add(an)
                        }
                    }
                    rawItems.add(title to artists.joinToString(", "))
                    addedInPage++
                }
                offset += items.length()
                if (addedInPage == 0 || items.length() < pageSize || (totalCount > 0 && offset >= totalCount)) {
                    break
                }
            }
        }
        if (rawItems.isEmpty()) return@withContext null

        val total = rawItems.size
        val doneCounter = AtomicInteger(0)
        withContext(Dispatchers.Main) { onProgress(ImportProgress(name, 0, total)) }

        // Resolve in parallel batches of 8 while strictly preserving playlist track order
        val resolvedSongs = ArrayList<Song>(total)
        val seenIds = HashSet<String>()
        for (chunk in rawItems.chunked(8)) {
            val batchResults = coroutineScope {
                chunk.map { (title, subtitle) ->
                    async(Dispatchers.IO) {
                        val match = ytMusic.searchSongs("$title $subtitle", 3).firstOrNull()
                        val d = doneCounter.incrementAndGet()
                        withContext(Dispatchers.Main) { onProgress(ImportProgress(name, d, total)) }
                        match
                    }
                }.awaitAll()
            }
            for (s in batchResults) {
                if (s != null && seenIds.add(s.videoId)) resolvedSongs.add(s)
            }
        }

        if (resolvedSongs.isEmpty()) return@withContext null
        Playlist(
            id = "sp_${UUID.randomUUID().toString().take(8)}",
            name = name,
            description = "Diimpor dari Spotify (${resolvedSongs.size} lagu)",
            coverUrl = coverUrl ?: resolvedSongs.firstOrNull()?.highResArtUrl,
            origin = "spotify",
            songs = resolvedSongs
        )
    }

    private fun fetchSpotifyPathfinderPage(
        playlistId: String,
        accessToken: String,
        offset: Int,
        limit: Int
    ): JSONObject? = runCatching {
        val payload = JSONObject().apply {
            put("variables", JSONObject().apply {
                put("uri", "spotify:playlist:$playlistId")
                put("offset", offset)
                put("limit", limit)
            })
            put("operationName", "fetchPlaylistContents")
            put("extensions", JSONObject().apply {
                put("persistedQuery", JSONObject().apply {
                    put("version", 1)
                    put("sha256Hash", PATHFINDER_PLAYLIST_HASH)
                })
            })
        }
        val conn = (URL(SPOTIFY_PATHFINDER_URL).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = 12_000
            readTimeout = 12_000
            setRequestProperty("Authorization", "Bearer $accessToken")
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("App-Platform", "WebPlayer")
            setRequestProperty(
                "User-Agent",
                "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/126.0 Safari/537.36"
            )
        }
        try {
            conn.outputStream.use { it.write(payload.toString().toByteArray(Charsets.UTF_8)) }
            if (conn.responseCode != 200) return null
            val raw = conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
            JSONObject(raw)
        } finally {
            conn.disconnect()
        }
    }.getOrNull()

    private fun fetchUrl(url: String): String? = runCatching {
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 10_000
            readTimeout = 10_000
            instanceFollowRedirects = true
            setRequestProperty(
                "User-Agent",
                "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/126.0 Safari/537.36"
            )
        }
        try {
            if (conn.responseCode != 200) return null
            conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        } finally {
            conn.disconnect()
        }
    }.getOrNull()

    companion object {
        private const val SPOTIFY_PATHFINDER_URL =
            "https://api-partner.spotify.com/pathfinder/v1/query"
        private const val PATHFINDER_PLAYLIST_HASH =
            "cd2275433b29f7316176e7b5b5e098ae7744724e1a52d63549c76636b3257749"
        private val SPOTIFY_ID_RE = Regex("spotify\\.com/(?:intl-[a-z]{2}/)?(?:embed/)?playlist/([A-Za-z0-9]+)")
        private val YT_LIST_RE = Regex("(?:youtube\\.com|youtu\\.be).*?[?&]list=([A-Za-z0-9_-]+)")
        private val NEXT_DATA_RE = Regex(
            "<script[^>]+id=\"__NEXT_DATA__\"[^>]*>(.*?)</script>",
            setOf(RegexOption.DOT_MATCHES_ALL, RegexOption.IGNORE_CASE)
        )
    }
}
