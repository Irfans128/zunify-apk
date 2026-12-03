package com.fannz.zunify.data

import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID

/**
 * Serverless Spotify Public Playlist Importer (reads Spotify Embed JSON without OAuth/login)
 * and resolves every track cleanly onto YouTube Music.
 */
class SpotifyImporter(private val ytMusic: YtMusicClient) {

    data class ImportProgress(val playlistName: String, val done: Int, val total: Int)

    suspend fun importFromUrl(
        rawUrl: String,
        onProgress: (ImportProgress) -> Unit = {}
    ): Playlist? = withContext(Dispatchers.IO) {
        val playlistId = PLAYLIST_ID_RE.find(rawUrl.trim())?.groupValues?.getOrNull(1)
            ?: return@withContext null

        val embedHtml = fetchUrl("https://open.spotify.com/embed/playlist/$playlistId")
            ?: return@withContext null

        val nextDataMatch = NEXT_DATA_RE.find(embedHtml) ?: return@withContext null
        val json = runCatching { JSONObject(nextDataMatch.groupValues[1]) }.getOrNull()
            ?: return@withContext null

        val entity = json.optJSONObject("props")
            ?.optJSONObject("pageProps")
            ?.optJSONObject("state")
            ?.optJSONObject("data")
            ?.optJSONObject("entity") ?: return@withContext null

        val name = entity.optString("name", "Spotify Playlist").ifBlank { "Spotify Playlist" }
        val coverUrl = entity.optJSONObject("visualIdentity")
            ?.optJSONArray("image")?.optJSONObject(0)?.optString("url", "")
            ?.ifBlank { null }
            ?: entity.optString("coverArt", "").ifBlank { null }

        val trackList = entity.optJSONArray("trackList") ?: return@withContext null
        val total = minOf(trackList.length(), 80)
        val resolvedSongs = ArrayList<Song>(total)

        for (i in 0 until total) {
            val item = trackList.optJSONObject(i) ?: continue
            val title = item.optString("title", "").trim()
            val subtitle = item.optString("subtitle", "").trim()
            if (title.isEmpty()) continue

            onProgress(ImportProgress(name, i + 1, total))
            val match = ytMusic.searchSongs("$title $subtitle", 2).firstOrNull()
            if (match != null) resolvedSongs.add(match)
        }

        if (resolvedSongs.isEmpty()) return@withContext null
        Playlist(
            id = "sp_${UUID.randomUUID().toString().take(8)}",
            name = name,
            description = "Diimpor dari Spotify (${resolvedSongs.size} lagu)",
            coverUrl = coverUrl ?: resolvedSongs.firstOrNull()?.highResArtUrl,
            songs = resolvedSongs
        )
    }

    private fun fetchUrl(url: String): String? = runCatching {
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 10_000
            readTimeout = 10_000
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
        private val PLAYLIST_ID_RE = Regex("spotify\\.com/(?:embed/)?playlist/([A-Za-z0-9]+)")
        private val NEXT_DATA_RE = Regex(
            "<script[^>]+id=\"__NEXT_DATA__\"[^>]*>(.*?)</script>",
            setOf(RegexOption.DOT_MATCHES_ALL, RegexOption.IGNORE_CASE)
        )
    }
}
