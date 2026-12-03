package com.fannz.zunify

import android.app.Application
import android.content.Context
import com.fannz.zunify.audio.AudioOutputManager
import com.fannz.zunify.audio.PlaybackController
import com.fannz.zunify.audio.ZunifyDspEngine
import com.fannz.zunify.data.LibraryRepository
import com.fannz.zunify.data.LosslessAudioClient
import com.fannz.zunify.data.LyricsEngine
import com.fannz.zunify.data.NetworkMonitor
import com.fannz.zunify.data.RapotDatabase
import com.fannz.zunify.data.SmartAudioCache
import com.fannz.zunify.data.SpotifyImporter
import com.fannz.zunify.data.YtMusicClient
import com.fannz.zunify.data.ZunifyPrefs
import com.fannz.zunify.model.Song
import com.fannz.zunify.system.ApkUpdateService
import com.fannz.zunify.system.VoiceSearchManager
import com.fannz.zunify.system.ZunifyFcmHelper
import com.fannz.zunify.ui.theme.ThemeStateController
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Clean Lightweight Application Container for Zunify v3.0.0 Native (Zero DI reflection overhead).
 */
class ZunifyApp : Application() {

    lateinit var prefs: ZunifyPrefs
        private set
    lateinit var rapotDb: RapotDatabase
        private set
    lateinit var networkMonitor: NetworkMonitor
        private set
    lateinit var ytMusic: YtMusicClient
        private set
    lateinit var lossless: LosslessAudioClient
        private set
    lateinit var smartCache: SmartAudioCache
        private set
    lateinit var spotifyImporter: SpotifyImporter
        private set
    lateinit var lyricsEngine: LyricsEngine
        private set
    lateinit var library: LibraryRepository
        private set
    lateinit var themeController: ThemeStateController
        private set
    lateinit var dspEngine: ZunifyDspEngine
        private set
    lateinit var audioOutput: AudioOutputManager
        private set
    lateinit var voiceSearch: VoiceSearchManager
        private set
    lateinit var updateService: ApkUpdateService
        private set
    lateinit var playback: PlaybackController
        private set

    private val _recentlyPlayed = MutableStateFlow<List<Song>>(emptyList())
    val recentlyPlayed: StateFlow<List<Song>> = _recentlyPlayed.asStateFlow()

    override fun onCreate() {
        super.onCreate()
        instance = this
        prefs = ZunifyPrefs(this)
        rapotDb = RapotDatabase(this)
        networkMonitor = NetworkMonitor(this)
        ytMusic = YtMusicClient()
        lossless = LosslessAudioClient(this)
        smartCache = SmartAudioCache(this, prefs)
        spotifyImporter = SpotifyImporter(ytMusic)
        lyricsEngine = LyricsEngine(prefs, ytMusic, smartCache)
        library = LibraryRepository(prefs, ytMusic, lossless, smartCache, spotifyImporter, lyricsEngine)
        themeController = ThemeStateController(this, prefs)
        dspEngine = ZunifyDspEngine(this, prefs)
        audioOutput = AudioOutputManager(this)
        voiceSearch = VoiceSearchManager(this)
        updateService = ApkUpdateService(this, prefs)

        _recentlyPlayed.value = prefs.loadRecentlyPlayed()

        playback = PlaybackController(
            context = this,
            prefs = prefs,
            ytMusic = ytMusic,
            lossless = lossless,
            cache = smartCache,
            networkMonitor = networkMonitor,
            dspEngine = dspEngine,
            rapotDb = rapotDb,
            onRecentlyPlayedRecorded = { song -> recordRecentlyPlayed(song) }
        )

        ZunifyFcmHelper.initAndSubscribe(this)
    }

    private fun recordRecentlyPlayed(song: Song) {
        val next = (listOf(song) + _recentlyPlayed.value.filterNot { it.videoId == song.videoId }).take(60)
        _recentlyPlayed.value = next
        prefs.saveRecentlyPlayed(next)
    }

    companion object {
        @Volatile
        private var instance: ZunifyApp? = null

        fun get(context: Context): ZunifyApp =
            instance ?: (context.applicationContext as ZunifyApp)
    }
}
