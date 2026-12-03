package com.fannz.zunify.data

import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.TasteArtistSeed
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.util.UUID

/**
 * Clean reactive Library State Repository (Profile, Onboarding, Taste Seeds,
 * Favorites, Playlists, Search History, Offline Downloads & Spotify Importer).
 */
class LibraryRepository(
    private val prefs: ZunifyPrefs,
    private val ytMusic: YtMusicClient,
    private val smartCache: SmartAudioCache,
    private val spotifyImporter: SpotifyImporter
) {
    data class LibraryUiState(
        val username: String = "Fannz",
        val hasCompletedOnboarding: Boolean = false,
        val hasCompletedTasteSetup: Boolean = false,
        val tasteVersion: Int = 0,
        val tasteSeedArtists: List<TasteArtistSeed> = emptyList(),
        val tasteSeedSongs: List<Song> = emptyList(),
        val favorites: List<Song> = emptyList(),
        val downloadedSongs: List<Song> = emptyList(),
        val playlists: List<Playlist> = emptyList(),
        val searchHistory: List<String> = emptyList(),
        val activeDownloads: Map<String, Float> = emptyMap(),
        val playlistDownloadProgress: Map<String, Pair<Int, Int>> = emptyMap()
    ) {
        val hasTasteSeeds: Boolean get() = tasteSeedArtists.isNotEmpty() || tasteSeedSongs.isNotEmpty()
        fun isFavorite(videoId: String): Boolean = favorites.any { it.videoId == videoId }
        fun isDownloaded(videoId: String): Boolean = downloadedSongs.any { it.videoId == videoId }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    private val _state = MutableStateFlow(
        LibraryUiState(
            username = prefs.username,
            hasCompletedOnboarding = prefs.hasCompletedOnboarding,
            hasCompletedTasteSetup = prefs.hasCompletedTasteSetup,
            tasteSeedArtists = prefs.loadTasteArtists(),
            tasteSeedSongs = prefs.loadTasteSongs(),
            favorites = prefs.loadFavorites(),
            downloadedSongs = prefs.loadDownloaded().filter { smartCache.getOfflineFile(it.videoId) != null },
            playlists = sortPlaylists(prefs.loadPlaylists()),
            searchHistory = prefs.loadSearchHistory()
        )
    )
    val state: StateFlow<LibraryUiState> = _state.asStateFlow()

    fun completeOnboarding(name: String) {
        val clean = name.trim().ifEmpty { "Fannz" }
        prefs.username = clean
        prefs.hasCompletedOnboarding = true
        _state.value = _state.value.copy(username = clean, hasCompletedOnboarding = true)
    }

    fun updateUsername(name: String) {
        val clean = name.trim().ifEmpty { "Fannz" }
        prefs.username = clean
        _state.value = _state.value.copy(username = clean)
    }

    fun saveTastePreferences(artists: List<TasteArtistSeed>, songs: List<Song>) {
        prefs.saveTasteArtists(artists)
        prefs.saveTasteSongs(songs)
        prefs.hasCompletedTasteSetup = true
        _state.value = _state.value.copy(
            tasteSeedArtists = artists,
            tasteSeedSongs = songs,
            hasCompletedTasteSetup = true,
            tasteVersion = _state.value.tasteVersion + 1
        )
    }

    fun skipTasteSetup() {
        prefs.hasCompletedTasteSetup = true
        _state.value = _state.value.copy(hasCompletedTasteSetup = true)
    }

    fun toggleFavorite(song: Song) {
        val cur = _state.value.favorites
        val next = if (cur.any { it.videoId == song.videoId }) {
            cur.filterNot { it.videoId == song.videoId }
        } else {
            listOf(song) + cur
        }
        prefs.saveFavorites(next)
        _state.value = _state.value.copy(favorites = next)
    }

    fun createPlaylist(name: String, initialSong: Song? = null): Playlist {
        val pl = Playlist(
            id = "pl_${UUID.randomUUID().toString().take(8)}",
            name = name.trim().ifEmpty { "Playlist Baru" },
            coverUrl = initialSong?.highResArtUrl,
            songs = if (initialSong != null) listOf(initialSong) else emptyList()
        )
        val next = sortPlaylists(listOf(pl) + _state.value.playlists)
        prefs.savePlaylists(next)
        _state.value = _state.value.copy(playlists = next)
        return pl
    }

    fun renamePlaylist(id: String, newName: String) {
        val clean = newName.trim()
        if (clean.isEmpty()) return
        val next = _state.value.playlists.map { if (it.id == id) it.copy(name = clean) else it }
        prefs.savePlaylists(next)
        _state.value = _state.value.copy(playlists = next)
    }

    fun deletePlaylist(id: String) {
        val next = _state.value.playlists.filterNot { it.id == id }
        prefs.savePlaylists(next)
        _state.value = _state.value.copy(playlists = next)
    }

    fun togglePinPlaylist(id: String) {
        val next = sortPlaylists(
            _state.value.playlists.map { if (it.id == id) it.copy(isPinned = !it.isPinned) else it }
        )
        prefs.savePlaylists(next)
        _state.value = _state.value.copy(playlists = next)
    }

    fun addSongToPlaylist(playlistId: String, song: Song) {
        val next = _state.value.playlists.map { pl ->
            if (pl.id == playlistId && pl.songs.none { it.videoId == song.videoId }) {
                pl.copy(
                    songs = pl.songs + song,
                    coverUrl = pl.coverUrl ?: song.highResArtUrl
                )
            } else pl
        }
        prefs.savePlaylists(next)
        _state.value = _state.value.copy(playlists = next)
    }

    fun removeSongFromPlaylist(playlistId: String, videoId: String) {
        val next = _state.value.playlists.map { pl ->
            if (pl.id == playlistId) pl.copy(songs = pl.songs.filterNot { it.videoId == videoId })
            else pl
        }
        prefs.savePlaylists(next)
        _state.value = _state.value.copy(playlists = next)
    }

    fun addSearchHistory(query: String) {
        val clean = query.trim()
        if (clean.isEmpty()) return
        val next = (listOf(clean) + _state.value.searchHistory.filterNot { it.equals(clean, true) }).take(20)
        prefs.saveSearchHistory(next)
        _state.value = _state.value.copy(searchHistory = next)
    }

    fun removeSearchHistory(query: String) {
        val next = _state.value.searchHistory.filterNot { it.equals(query, true) }
        prefs.saveSearchHistory(next)
        _state.value = _state.value.copy(searchHistory = next)
    }

    fun clearSearchHistory() {
        prefs.saveSearchHistory(emptyList())
        _state.value = _state.value.copy(searchHistory = emptyList())
    }

    fun downloadSong(song: Song) {
        if (_state.value.isDownloaded(song.videoId) || _state.value.activeDownloads.containsKey(song.videoId)) {
            return
        }
        _state.value = _state.value.copy(activeDownloads = _state.value.activeDownloads + (song.videoId to 0.02f))
        scope.launch {
            val stream = ytMusic.resolveStream(song.videoId, AudioQualityTier.HIGH)
            val savedFile = if (stream != null) {
                smartCache.downloadForOffline(song.videoId, stream) { p ->
                    _state.value = _state.value.copy(
                        activeDownloads = _state.value.activeDownloads + (song.videoId to p)
                    )
                }
            } else null

            val remaining = _state.value.activeDownloads - song.videoId
            if (savedFile != null) {
                val updatedSong = song.copy(localFilePath = savedFile.absolutePath)
                val nextDl = listOf(updatedSong) + _state.value.downloadedSongs.filterNot { it.videoId == song.videoId }
                prefs.saveDownloaded(nextDl)
                _state.value = _state.value.copy(downloadedSongs = nextDl, activeDownloads = remaining)
            } else {
                _state.value = _state.value.copy(activeDownloads = remaining)
            }
        }
    }

    fun downloadPlaylist(playlist: Playlist) {
        if (_state.value.playlistDownloadProgress.containsKey(playlist.id)) return
        val targets = playlist.songs.filterNot { _state.value.isDownloaded(it.videoId) }
        if (targets.isEmpty()) return

        scope.launch {
            var done = 0
            _state.value = _state.value.copy(
                playlistDownloadProgress = _state.value.playlistDownloadProgress + (playlist.id to (0 to targets.size))
            )
            for (song in targets) {
                val stream = ytMusic.resolveStream(song.videoId, AudioQualityTier.HIGH)
                val saved = if (stream != null) {
                    smartCache.downloadForOffline(song.videoId, stream) {}
                } else null
                if (saved != null) {
                    val updated = song.copy(localFilePath = saved.absolutePath)
                    val nextDl = listOf(updated) + _state.value.downloadedSongs.filterNot { it.videoId == song.videoId }
                    prefs.saveDownloaded(nextDl)
                    _state.value = _state.value.copy(downloadedSongs = nextDl)
                }
                done++
                _state.value = _state.value.copy(
                    playlistDownloadProgress = _state.value.playlistDownloadProgress + (playlist.id to (done to targets.size))
                )
            }
            _state.value = _state.value.copy(
                playlistDownloadProgress = _state.value.playlistDownloadProgress - playlist.id
            )
        }
    }

    fun deleteDownload(videoId: String) {
        smartCache.deleteOffline(videoId)
        val next = _state.value.downloadedSongs.filterNot { it.videoId == videoId }
        prefs.saveDownloaded(next)
        _state.value = _state.value.copy(downloadedSongs = next)
    }

    suspend fun importSpotifyPlaylist(
        url: String,
        onProgress: (SpotifyImporter.ImportProgress) -> Unit
    ): Playlist? {
        val imported = spotifyImporter.importFromUrl(url, onProgress) ?: return null
        val next = sortPlaylists(listOf(imported) + _state.value.playlists)
        prefs.savePlaylists(next)
        _state.value = _state.value.copy(playlists = next)
        return imported
    }

    private fun sortPlaylists(list: List<Playlist>): List<Playlist> =
        list.sortedWith(compareByDescending<Playlist> { it.isPinned }.thenByDescending { it.createdAtMs })
}
