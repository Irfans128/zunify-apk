package com.fannz.zunify.data

import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.TasteArtistSeed
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

/**
 * Thread-safe reactive Library Repository (Profile, Onboarding, Taste Seeds,
 * Favorites, Playlists, Search History, Offline Downloads with Lossless FLAC & Lyrics caching,
 * & Spotify/YouTube Playlist Importer).
 */
class LibraryRepository(
    private val prefs: ZunifyPrefs,
    private val ytMusic: YtMusicClient,
    private val lossless: LosslessAudioClient,
    private val smartCache: SmartAudioCache,
    private val spotifyImporter: SpotifyImporter,
    private val lyricsEngine: LyricsEngine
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
        fun isPlaylistFullyDownloaded(playlist: Playlist): Boolean =
            playlist.songs.isNotEmpty() && playlist.songs.all { isDownloaded(it.videoId) }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val playlistDownloadJobs = ConcurrentHashMap<String, Job>()

    private val _state = MutableStateFlow(
        LibraryUiState(
            username = prefs.username,
            hasCompletedOnboarding = prefs.hasCompletedOnboarding,
            hasCompletedTasteSetup = prefs.hasCompletedTasteSetup,
            tasteSeedArtists = prefs.loadTasteArtists(),
            tasteSeedSongs = prefs.loadTasteSongs(),
            favorites = prefs.loadFavorites(),
            downloadedSongs = prefs.loadDownloaded().mapNotNull { song ->
                val f = smartCache.getOfflineFile(song.videoId, song.localFilePath)
                if (f != null) song.copy(localFilePath = f.absolutePath) else null
            },
            playlists = sortPlaylists(prefs.loadPlaylists()),
            searchHistory = prefs.loadSearchHistory()
        )
    )
    val state: StateFlow<LibraryUiState> = _state.asStateFlow()

    fun completeOnboarding(name: String) {
        val clean = name.trim().ifEmpty { "Fannz" }
        prefs.username = clean
        prefs.hasCompletedOnboarding = true
        _state.update { it.copy(username = clean, hasCompletedOnboarding = true) }
    }

    fun updateUsername(name: String) {
        val clean = name.trim().ifEmpty { "Fannz" }
        prefs.username = clean
        _state.update { it.copy(username = clean) }
    }

    fun saveTastePreferences(artists: List<TasteArtistSeed>, songs: List<Song>) {
        prefs.saveTasteArtists(artists)
        prefs.saveTasteSongs(songs)
        prefs.hasCompletedTasteSetup = true
        _state.update {
            it.copy(
                tasteSeedArtists = artists,
                tasteSeedSongs = songs,
                hasCompletedTasteSetup = true,
                tasteVersion = it.tasteVersion + 1
            )
        }
    }

    fun skipTasteSetup() {
        prefs.hasCompletedTasteSetup = true
        _state.update { it.copy(hasCompletedTasteSetup = true) }
    }

    fun toggleFavorite(song: Song) {
        val cur = _state.value.favorites
        val next = if (cur.any { it.videoId == song.videoId }) {
            cur.filterNot { it.videoId == song.videoId }
        } else {
            listOf(song) + cur
        }
        prefs.saveFavorites(next)
        _state.update { it.copy(favorites = next) }
    }

    fun createPlaylist(
        name: String,
        initialSong: Song? = null,
        description: String = ""
    ): Playlist {
        val pl = Playlist(
            id = "pl_${UUID.randomUUID().toString().take(8)}",
            name = name.trim().ifEmpty { "Playlist Baru" },
            description = description.trim(),
            coverUrl = initialSong?.highResArtUrl,
            songs = if (initialSong != null) listOf(initialSong) else emptyList()
        )
        val next = sortPlaylists(listOf(pl) + _state.value.playlists)
        prefs.savePlaylists(next)
        _state.update { it.copy(playlists = next) }
        return pl
    }

    fun renamePlaylist(id: String, newName: String) {
        val clean = newName.trim()
        if (clean.isEmpty()) return
        val next = _state.value.playlists.map { if (it.id == id) it.copy(name = clean) else it }
        prefs.savePlaylists(next)
        _state.update { it.copy(playlists = next) }
    }

    fun deletePlaylist(id: String) {
        cancelPlaylistDownload(id)
        val next = _state.value.playlists.filterNot { it.id == id }
        prefs.savePlaylists(next)
        _state.update { it.copy(playlists = next) }
    }

    fun togglePinPlaylist(id: String) {
        val next = sortPlaylists(
            _state.value.playlists.map { if (it.id == id) it.copy(isPinned = !it.isPinned) else it }
        )
        prefs.savePlaylists(next)
        _state.update { it.copy(playlists = next) }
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
        _state.update { it.copy(playlists = next) }
    }

    fun removeSongFromPlaylist(playlistId: String, videoId: String) {
        val next = _state.value.playlists.map { pl ->
            if (pl.id == playlistId) pl.copy(songs = pl.songs.filterNot { it.videoId == videoId })
            else pl
        }
        prefs.savePlaylists(next)
        _state.update { it.copy(playlists = next) }
    }

    fun addSearchHistory(query: String) {
        val clean = query.trim()
        if (clean.isEmpty()) return
        val next = (listOf(clean) + _state.value.searchHistory.filterNot { it.equals(clean, true) }).take(20)
        prefs.saveSearchHistory(next)
        _state.update { it.copy(searchHistory = next) }
    }

    fun removeSearchHistory(query: String) {
        val next = _state.value.searchHistory.filterNot { it.equals(query, true) }
        prefs.saveSearchHistory(next)
        _state.update { it.copy(searchHistory = next) }
    }

    fun clearSearchHistory() {
        prefs.saveSearchHistory(emptyList())
        _state.update { it.copy(searchHistory = emptyList()) }
    }

    private suspend fun resolveBestDownloadStream(song: Song) =
        if (prefs.audioQualityTier == AudioQualityTier.LOSSLESS) {
            // Download 16-bit FLAC file (never DASH XML!) with instant fallback to YT Music HIGH
            lossless.resolveLossless(song, preferHiRes = false)?.takeIf { !it.isDashManifest }
                ?: ytMusic.resolveStream(song.videoId, AudioQualityTier.HIGH)
        } else {
            ytMusic.resolveStream(song.videoId, AudioQualityTier.HIGH)
        }

    fun downloadSong(song: Song) {
        if (_state.value.isDownloaded(song.videoId) || _state.value.activeDownloads.containsKey(song.videoId)) {
            return
        }
        _state.update { it.copy(activeDownloads = it.activeDownloads + (song.videoId to 0.02f)) }
        scope.launch {
            val stream = resolveBestDownloadStream(song)
            val savedFile = if (stream != null) {
                smartCache.downloadForOffline(song.videoId, stream) { p ->
                    _state.update { it.copy(activeDownloads = it.activeDownloads + (song.videoId to p)) }
                }
            } else null

            if (savedFile != null) {
                val updatedSong = song.copy(localFilePath = savedFile.absolutePath)
                _state.update { st ->
                    val nextDl = listOf(updatedSong) + st.downloadedSongs.filterNot { it.videoId == song.videoId }
                    prefs.saveDownloaded(nextDl)
                    st.copy(downloadedSongs = nextDl, activeDownloads = st.activeDownloads - song.videoId)
                }
                // Cache synced lyrics for offline reading in background
                scope.launch(Dispatchers.IO) { lyricsEngine.prefetchForOffline(song) }
            } else {
                _state.update { it.copy(activeDownloads = it.activeDownloads - song.videoId) }
            }
        }
    }

    fun downloadPlaylist(playlist: Playlist) {
        if (playlistDownloadJobs.containsKey(playlist.id)) return
        val targets = playlist.songs.filterNot { _state.value.isDownloaded(it.videoId) }
        if (targets.isEmpty()) return

        val job = scope.launch {
            try {
                var done = 0
                _state.update {
                    it.copy(playlistDownloadProgress = it.playlistDownloadProgress + (playlist.id to (0 to targets.size)))
                }
                for (song in targets) {
                    val stream = resolveBestDownloadStream(song)
                    val saved = if (stream != null) {
                        smartCache.downloadForOffline(song.videoId, stream) {}
                    } else null
                    if (saved != null) {
                        val updated = song.copy(localFilePath = saved.absolutePath)
                        _state.update { st ->
                            val nextDl = listOf(updated) + st.downloadedSongs.filterNot { it.videoId == song.videoId }
                            prefs.saveDownloaded(nextDl)
                            st.copy(downloadedSongs = nextDl)
                        }
                        scope.launch(Dispatchers.IO) { lyricsEngine.prefetchForOffline(song) }
                    }
                    done++
                    _state.update {
                        it.copy(playlistDownloadProgress = it.playlistDownloadProgress + (playlist.id to (done to targets.size)))
                    }
                }
            } finally {
                playlistDownloadJobs.remove(playlist.id)
                _state.update {
                    it.copy(playlistDownloadProgress = it.playlistDownloadProgress - playlist.id)
                }
            }
        }
        playlistDownloadJobs[playlist.id] = job
    }

    fun cancelPlaylistDownload(playlistId: String) {
        playlistDownloadJobs.remove(playlistId)?.cancel()
        _state.update { it.copy(playlistDownloadProgress = it.playlistDownloadProgress - playlistId) }
    }

    fun deleteDownload(videoId: String) {
        val existing = _state.value.downloadedSongs.firstOrNull { it.videoId == videoId }
        smartCache.deleteOffline(videoId, existing?.localFilePath)
        _state.update { st ->
            val next = st.downloadedSongs.filterNot { it.videoId == videoId }
            prefs.saveDownloaded(next)
            st.copy(downloadedSongs = next)
        }
    }

    suspend fun importSpotifyPlaylist(
        url: String,
        onProgress: (SpotifyImporter.ImportProgress) -> Unit
    ): Playlist? {
        val imported = spotifyImporter.importFromUrl(url, onProgress) ?: return null
        _state.update { st ->
            val next = sortPlaylists(listOf(imported) + st.playlists)
            prefs.savePlaylists(next)
            st.copy(playlists = next)
        }
        return imported
    }

    private fun sortPlaylists(list: List<Playlist>): List<Playlist> =
        list.sortedWith(compareByDescending<Playlist> { it.isPinned }.thenByDescending { it.createdAtMs })
}
