package com.fannz.zunifyg.player

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.ForwardingPlayer
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.hls.HlsMediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import com.fannz.zunifyg.data.LiteDownloadService
import com.fannz.zunifyg.data.LiteYtmService
import com.fannz.zunifyg.data.PrefsStore
import com.fannz.zunifyg.model.LiteAudioStream
import com.fannz.zunifyg.model.LitePlaylist
import com.fannz.zunifyg.model.LiteSong
import com.fannz.zunifyg.model.PlaybackSnapshot
import com.fannz.zunifyg.model.QualityTier
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.Random
import java.util.concurrent.ConcurrentHashMap

/**
 * Application-scoped Native Media3 Audio Engine for ZunifyG.
 * Survives MainActivity destruction when heavy games reclaim UI memory.
 */
@OptIn(UnstableApi::class)
object MusicEngine {

    private lateinit var appContext: Context
    lateinit var prefs: PrefsStore
        private set
    val ytm: LiteYtmService = LiteYtmService()
    lateinit var downloader: LiteDownloadService
        private set

    private val mainHandler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    private var _exoPlayer: ExoPlayer? = null
    private var _forwardingPlayer: ForwardingPlayer? = null

    val exoPlayer: ExoPlayer
        get() = _exoPlayer ?: buildExoPlayer().also { _exoPlayer = it }

    val forwardingPlayer: Player
        get() = _forwardingPlayer ?: createForwardingPlayer(exoPlayer).also { _forwardingPlayer = it }

    private val _state = MutableStateFlow(PlaybackSnapshot())
    val state: StateFlow<PlaybackSnapshot> = _state.asStateFlow()

    private val _downloadProgress = MutableStateFlow<Map<String, Float>>(emptyMap())
    val downloadProgress: StateFlow<Map<String, Float>> = _downloadProgress.asStateFlow()

    private val _musicVolume = MutableStateFlow(1.0f)
    val musicVolume: StateFlow<Float> = _musicVolume.asStateFlow()

    private val _toastEvents = MutableSharedFlow<String>(extraBufferCapacity = 4)
    val toastEvents: SharedFlow<String> = _toastEvents.asSharedFlow()

    // Internal mutable playback state (accessed on Main thread)
    private var initialized = false
    private var queue = mutableListOf<LiteSong>()
    private var currentIndex = -1
    private var isLoading = false
    private var isFetchingRadio = false
    private var needsInitialLoadForResume = false
    private var savedResumePosMs = 0L
    private var playToken = 0
    private var consecutiveErrors = 0
    private var activeBitrateKbps = 64

    private var activeStream: LiteAudioStream? = null
    private var activeSongForError: LiteSong? = null
    private var triedHlsForCurrent = false
    private var triedRefreshForCurrent = false
    private var allowAutoSkipForCurrent = false

    private val recentHistoryIds = ArrayDeque<String>(48)
    private val artistSkipPenalty = HashMap<String, Int>()
    private val rng = Random()

    private var qualityTier = QualityTier.LOW
    private var repeatMode = 0
    private var autoRadioEnabled = true
    private var gameMixMode = true

    private var playlists = mutableListOf<LitePlaylist>()
    private var downloadedSongs = mutableListOf<LiteSong>()
    private val activeDownloadProgress = LinkedHashMap<String, Float>()
    private val userCancelledDownloads = ConcurrentHashMap.newKeySet<String>()
    private var searchHistory = mutableListOf<String>()

    private var posSaveJob: Job? = null

    private val musicAudioAttributes = AudioAttributes.Builder()
        .setUsage(C.USAGE_MEDIA)
        .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
        .build()

    fun init(context: Context) {
        if (initialized) return
        initialized = true
        appContext = context.applicationContext
        prefs = PrefsStore(appContext)
        downloader = LiteDownloadService(appContext, ytm)

        qualityTier = prefs.qualityTier
        repeatMode = prefs.repeatMode
        autoRadioEnabled = prefs.autoRadioEnabled
        gameMixMode = prefs.gameMixMode
        val vol = prefs.musicVolume
        _musicVolume.value = vol

        playlists = prefs.loadPlaylists().toMutableList()
        searchHistory = prefs.loadSearchHistory().toMutableList()

        // Seed last playback synchronously so cold-start TWS/notification Play works immediately
        prefs.loadLastPlayback()?.let { last ->
            if (queue.isEmpty()) {
                queue = mutableListOf(last.first)
                currentIndex = 0
                savedResumePosMs = last.second
                needsInitialLoadForResume = true
            }
        }
        publishState()

        // Verify downloaded files exist and are non-corrupt on IO thread
        scope.launch {
            downloader.cleanOrphanPartFiles()
            val rawDownloads = withContext(Dispatchers.IO) { prefs.loadDownloads() }
            val verified = ArrayList<LiteSong>(rawDownloads.size)
            var pruned = false
            withContext(Dispatchers.IO) {
                for (song in rawDownloads) {
                    val lp = song.localPath
                    if (!lp.isNullOrEmpty()) {
                        val f = File(lp)
                        if (f.exists() && f.length() >= 4096L) {
                            verified.add(song.copy(isDownloaded = true))
                            continue
                        }
                    }
                    pruned = true
                }
            }
            downloadedSongs = verified
            if (pruned) prefs.saveDownloads(downloadedSongs)

            // Upgrade restored song with verified localPath if downloaded
            if (needsInitialLoadForResume && queue.size == 1) {
                findDownloaded(queue[0].videoId)?.let { queue[0] = it }
            }

            // Ensure ExoPlayer applies saved Game Mix & independent music volume immediately
            val player = exoPlayer
            player.setAudioAttributes(musicAudioAttributes, !gameMixMode)
            player.volume = vol
            publishState()
            startPositionSaver()
        }
    }

    private fun buildExoPlayer(): ExoPlayer {
        val loadControl = DefaultLoadControl.Builder()
            .setBufferDurationsMs(
                12_000, // minBufferMs (lean for low-RAM devices)
                25_000, // maxBufferMs
                1_200,  // bufferForPlaybackMs (fast start)
                2_500   // bufferForPlaybackAfterRebufferMs
            )
            .setTargetBufferBytes(2 * 1024 * 1024) // 2 MB audio RAM cap
            .setPrioritizeTimeOverSizeThresholds(false)
            .build()

        return ExoPlayer.Builder(appContext)
            .setLoadControl(loadControl)
            .setHandleAudioBecomingNoisy(true) // Always pause if TWS/headset unplugs
            .build()
            .apply {
                setAudioAttributes(musicAudioAttributes, !gameMixMode)
                volume = _musicVolume.value
                addListener(playerListener)
            }
    }

    private fun createForwardingPlayer(player: ExoPlayer): ForwardingPlayer {
        return object : ForwardingPlayer(player) {
            override fun getAvailableCommands(): Player.Commands {
                return super.getAvailableCommands().buildUpon()
                    .addAll(
                        Player.COMMAND_PLAY_PAUSE,
                        Player.COMMAND_SEEK_TO_NEXT,
                        Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM,
                        Player.COMMAND_SEEK_TO_PREVIOUS,
                        Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM,
                        Player.COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM,
                        Player.COMMAND_GET_CURRENT_MEDIA_ITEM,
                        Player.COMMAND_GET_METADATA,
                        Player.COMMAND_STOP
                    )
                    .build()
            }

            override fun isCommandAvailable(command: Int): Boolean = when (command) {
                Player.COMMAND_PLAY_PAUSE,
                Player.COMMAND_SEEK_TO_NEXT,
                Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM,
                Player.COMMAND_SEEK_TO_PREVIOUS,
                Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM,
                Player.COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM -> queue.isNotEmpty()
                else -> super.isCommandAvailable(command)
            }

            override fun play() {
                handleRemotePlay()
            }

            override fun pause() {
                handleRemotePause()
            }

            override fun seekToNext() {
                playNext(userInitiated = true)
            }

            override fun seekToNextMediaItem() {
                playNext(userInitiated = true)
            }

            override fun seekToPrevious() {
                playPrevious()
            }

            override fun seekToPreviousMediaItem() {
                playPrevious()
            }

            override fun seekTo(positionMs: Long) {
                seek(positionMs)
            }
        }
    }

    private val playerListener = object : Player.Listener {
        override fun onIsPlayingChanged(isPlaying: Boolean) {
            publishState()
            if (!isPlaying) persistLastPlayback()
        }

        override fun onPlaybackStateChanged(playbackState: Int) {
            if (playbackState == Player.STATE_READY) {
                consecutiveErrors = 0
                isLoading = false
            } else if (playbackState == Player.STATE_ENDED) {
                onTrackCompleted()
            }
            publishState()
        }

        override fun onPlayerError(error: PlaybackException) {
            handlePlaybackError()
        }
    }

    private fun startPositionSaver() {
        posSaveJob?.cancel()
        posSaveJob = scope.launch {
            while (isActive) {
                delay(15_000L)
                if (_exoPlayer?.isPlaying == true && currentSong() != null) {
                    persistLastPlayback()
                }
            }
        }
    }

    fun onAppBackgrounded() {
        ytm.clearSearchCache()
        if (_exoPlayer?.isPlaying == true && currentSong() != null) {
            persistLastPlayback()
        }
    }

    private fun currentSong(): LiteSong? = queue.getOrNull(currentIndex)

    private fun findDownloaded(videoId: String): LiteSong? =
        downloadedSongs.firstOrNull { it.videoId == videoId }

    fun currentPositionMs(): Long {
        if (needsInitialLoadForResume) return savedResumePosMs
        return _exoPlayer?.currentPosition?.coerceAtLeast(0L) ?: 0L
    }

    fun currentDurationMs(): Long {
        val d = _exoPlayer?.duration ?: C.TIME_UNSET
        if (d != C.TIME_UNSET && d > 0L) return d
        return (currentSong()?.durationSeconds ?: 180) * 1000L
    }

    private fun persistLastPlayback() {
        val song = currentSong() ?: return
        val pos = currentPositionMs()
        prefs.saveLastPlayback(song, pos)
    }

    private fun publishState() {
        val dlIds = HashSet<String>(downloadedSongs.size)
        for (s in downloadedSongs) dlIds.add(s.videoId)
        _state.value = PlaybackSnapshot(
            queue = queue.toList(),
            currentIndex = currentIndex,
            isPlaying = _exoPlayer?.isPlaying == true,
            isLoading = isLoading,
            isFetchingRadio = isFetchingRadio,
            isPendingResume = needsInitialLoadForResume,
            savedResumePosMs = savedResumePosMs,
            qualityTier = qualityTier,
            repeatMode = repeatMode,
            autoRadioEnabled = autoRadioEnabled,
            gameMixMode = gameMixMode,
            activeBitrateKbps = activeBitrateKbps,
            playlists = playlists.toList(),
            downloadedSongs = downloadedSongs.toList(),
            downloadedIds = dlIds,
            searchHistory = searchHistory.toList()
        )
    }

    private fun emitToast(msg: String) {
        _toastEvents.tryEmit(msg)
    }

    private fun recordTasteHistory(song: LiteSong) {
        recentHistoryIds.remove(song.videoId)
        recentHistoryIds.addLast(song.videoId)
        while (recentHistoryIds.size > 40) recentHistoryIds.removeFirst()
    }

    // -------------------------------------------------------------------------
    // 1. Gaming Audio Controls (Hot-Swappable Media3 AudioAttributes + Volume)
    // -------------------------------------------------------------------------
    fun toggleGameMixMode(): Boolean {
        gameMixMode = !gameMixMode
        prefs.gameMixMode = gameMixMode
        // Instant runtime switch in Media3 ExoPlayer!
        exoPlayer.setAudioAttributes(musicAudioAttributes, !gameMixMode)
        publishState()
        return gameMixMode
    }

    fun setMusicVolume(volume: Float, persist: Boolean = false) {
        val clamped = volume.coerceIn(0f, 1f)
        _musicVolume.value = clamped
        _exoPlayer?.volume = clamped
        if (persist) prefs.musicVolume = clamped
    }

    // -------------------------------------------------------------------------
    // 2. Playback Controls (Offline-first + Auto-retry + Safe Auto-skip)
    // -------------------------------------------------------------------------
    fun handleRemotePlay() {
        mainHandler.post {
            if (currentSong() == null) return@post
            if (needsInitialLoadForResume) {
                togglePlayPause()
            } else {
                exoPlayer.play()
            }
        }
    }

    fun handleRemotePause() {
        mainHandler.post {
            _exoPlayer?.pause()
            persistLastPlayback()
            publishState()
        }
    }

    fun playSong(
        song: LiteSong,
        queueList: List<LiteSong>? = null,
        triggerAlgorithm: Boolean = true
    ) {
        needsInitialLoadForResume = false
        savedResumePosMs = 0L
        consecutiveErrors = 0

        if (!queueList.isNullOrEmpty()) {
            queue = queueList.toMutableList()
            val idx = queue.indexOfFirst { it.videoId == song.videoId }
            if (idx >= 0) {
                currentIndex = idx
            } else {
                queue.add(0, song)
                currentIndex = 0
            }
        } else {
            queue = mutableListOf(song)
            currentIndex = 0
        }

        loadAndPlayAt(currentIndex)

        if (triggerAlgorithm && autoRadioEnabled && queue.size - currentIndex <= 3) {
            appendRadioRecommendations(song)
        }
    }

    fun playAtIndex(index: Int) {
        if (index !in queue.indices) return
        needsInitialLoadForResume = false
        savedResumePosMs = 0L
        consecutiveErrors = 0
        currentIndex = index
        loadAndPlayAt(index)

        val cur = currentSong()
        if (cur != null && autoRadioEnabled && queue.size - currentIndex <= 3) {
            appendRadioRecommendations(cur)
        }
    }

    private fun buildMediaItem(song: LiteSong, uri: Uri): MediaItem {
        val meta = MediaMetadata.Builder()
            .setTitle(song.title)
            .setArtist(song.artist)
            .apply {
                if (song.thumbnailUrl.isNotEmpty()) {
                    setArtworkUri(Uri.parse(song.thumbnailUrl))
                }
            }
            .build()
        return MediaItem.Builder()
            .setMediaId(song.videoId)
            .setUri(uri)
            .setMediaMetadata(meta)
            .build()
    }

    private fun setPlayerStreamSource(
        song: LiteSong,
        stream: LiteAudioStream,
        useHls: Boolean,
        startPositionMs: Long,
        autoPlay: Boolean
    ) {
        val targetUrl = if (useHls && stream.hlsUrl != null) stream.hlsUrl else stream.url
        val httpFactory = DefaultHttpDataSource.Factory()
            .setUserAgent(stream.userAgent)
            .setConnectTimeoutMs(10_000)
            .setReadTimeoutMs(15_000)
            .setAllowCrossProtocolRedirects(true)
        val item = buildMediaItem(song, Uri.parse(targetUrl))
        val source = if (useHls || targetUrl.contains(".m3u8")) {
            HlsMediaSource.Factory(httpFactory).createMediaSource(item)
        } else {
            ProgressiveMediaSource.Factory(httpFactory).createMediaSource(item)
        }
        val player = exoPlayer
        player.setMediaSource(source, startPositionMs.coerceAtLeast(0L))
        player.playWhenReady = autoPlay
        player.prepare()
    }

    private fun loadAndPlayAt(
        index: Int,
        startPositionMs: Long = 0L,
        allowAutoSkip: Boolean = false,
        autoPlay: Boolean = true
    ) {
        if (index !in queue.indices) return
        needsInitialLoadForResume = false
        savedResumePosMs = 0L

        val rawSong = queue[index]
        val song = findDownloaded(rawSong.videoId) ?: rawSong
        val token = ++playToken

        isLoading = true
        activeSongForError = song
        activeStream = null
        triedHlsForCurrent = false
        triedRefreshForCurrent = false
        allowAutoSkipForCurrent = allowAutoSkip
        recordTasteHistory(song)
        publishState()

        scope.launch {
            // 1) Offline-first playback (0 KB internet, 0 ping impact)
            val lp = song.localPath
            if (!lp.isNullOrEmpty()) {
                val exists = withContext(Dispatchers.IO) {
                    val f = File(lp)
                    f.exists() && f.length() >= 4096L
                }
                if (token != playToken) return@launch
                if (exists) {
                    val item = buildMediaItem(song, Uri.fromFile(File(lp)))
                    val player = exoPlayer
                    player.setMediaItem(item, startPositionMs.coerceAtLeast(0L))
                    player.playWhenReady = autoPlay
                    player.prepare()
                    consecutiveErrors = 0
                    isLoading = false
                    publishState()
                    persistLastPlayback()
                    return@launch
                }
            }

            // 2) Online stream resolution
            var stream = ytm.resolveStream(song.videoId, qualityTier = qualityTier)
            if (token != playToken) return@launch

            if (stream == null) {
                ytm.invalidateStream(song.videoId)
                triedRefreshForCurrent = true
                stream = ytm.resolveStream(
                    song.videoId,
                    qualityTier = qualityTier,
                    forceRefresh = true
                )
            }
            if (token != playToken) return@launch

            if (stream == null) {
                onLoadFailed(song, allowAutoSkip)
                return@launch
            }

            activeStream = stream
            activeBitrateKbps = stream.bitrateKbps
            setPlayerStreamSource(
                song = song,
                stream = stream,
                useHls = false,
                startPositionMs = startPositionMs,
                autoPlay = autoPlay
            )
            publishState()
            persistLastPlayback()

            // Prefetch next track URL in background
            if (currentIndex + 1 < queue.size) {
                val next = queue[currentIndex + 1]
                if (findDownloaded(next.videoId) == null) {
                    launch { ytm.prefetch(next.videoId, qualityTier) }
                }
            }
        }
    }

    private fun handlePlaybackError() {
        val song = activeSongForError ?: currentSong() ?: return
        val token = playToken
        val curPos = currentPositionMs()

        // Try HLS fallback first if available
        val curStream = activeStream
        if (!triedHlsForCurrent && curStream?.hlsUrl != null) {
            triedHlsForCurrent = true
            setPlayerStreamSource(
                song = song,
                stream = curStream,
                useHls = true,
                startPositionMs = curPos,
                autoPlay = true
            )
            return
        }

        // Try 1x force-refresh stream resolution (handles expired/403 URLs)
        if (!triedRefreshForCurrent) {
            triedRefreshForCurrent = true
            isLoading = true
            publishState()
            scope.launch {
                ytm.invalidateStream(song.videoId)
                val fresh = ytm.resolveStream(
                    song.videoId,
                    qualityTier = qualityTier,
                    forceRefresh = true
                )
                if (token != playToken) return@launch
                if (fresh != null) {
                    activeStream = fresh
                    activeBitrateKbps = fresh.bitrateKbps
                    setPlayerStreamSource(
                        song = song,
                        stream = fresh,
                        useHls = false,
                        startPositionMs = curPos,
                        autoPlay = true
                    )
                    publishState()
                } else {
                    onLoadFailed(song, allowAutoSkipForCurrent)
                }
            }
            return
        }

        onLoadFailed(song, allowAutoSkipForCurrent)
    }

    private fun onLoadFailed(song: LiteSong, allowAutoSkip: Boolean) {
        isLoading = false
        consecutiveErrors++
        publishState()
        if (allowAutoSkip && consecutiveErrors < 3 && currentIndex + 1 < queue.size) {
            currentIndex++
            loadAndPlayAt(currentIndex, allowAutoSkip = true)
        } else {
            emitToast("Gagal memutar \"${song.title}\". Cek koneksi internet.")
        }
    }

    fun togglePlayPause() {
        val song = currentSong() ?: return
        if (needsInitialLoadForResume) {
            val resumeAt = savedResumePosMs
            loadAndPlayAt(currentIndex, startPositionMs = resumeAt)
            if (autoRadioEnabled && queue.size <= 2) {
                appendRadioRecommendations(song)
            }
            return
        }
        val player = exoPlayer
        if (player.isPlaying) {
            player.pause()
            persistLastPlayback()
        } else {
            if (player.playbackState == Player.STATE_ENDED) {
                player.seekTo(0L)
            }
            player.play()
        }
        publishState()
    }

    fun seek(positionMs: Long) {
        val clamped = positionMs.coerceAtLeast(0L)
        if (needsInitialLoadForResume) {
            savedResumePosMs = clamped
            publishState()
            return
        }
        _exoPlayer?.seekTo(clamped)
    }

    fun playNext(userInitiated: Boolean = true) {
        if (queue.isEmpty()) return
        if (userInitiated) consecutiveErrors = 0

        val curSong = currentSong()
        if (userInitiated && curSong != null && currentPositionMs() < 25_000L) {
            val artKey = curSong.artist.lowercase()
            artistSkipPenalty[artKey] = (artistSkipPenalty[artKey] ?: 0) + 1
        }

        if (repeatMode == 2 && !userInitiated) {
            exoPlayer.seekTo(0L)
            exoPlayer.play()
            return
        }

        if (currentIndex + 1 < queue.size) {
            currentIndex++
            loadAndPlayAt(currentIndex, allowAutoSkip = !userInitiated)
            val nextCur = currentSong()
            if (nextCur != null && autoRadioEnabled && queue.size - currentIndex <= 3) {
                appendRadioRecommendations(nextCur)
            }
        } else if (repeatMode == 1) {
            currentIndex = 0
            loadAndPlayAt(0, allowAutoSkip = !userInitiated)
        } else if (autoRadioEnabled && curSong != null) {
            scope.launch {
                appendRadioRecommendationsSuspend(curSong)
                if (currentIndex + 1 < queue.size) {
                    currentIndex++
                    loadAndPlayAt(currentIndex, allowAutoSkip = !userInitiated)
                }
            }
        }
    }

    fun playPrevious() {
        if (queue.isEmpty()) return
        consecutiveErrors = 0
        if (currentPositionMs() > 3_000L) {
            seek(0L)
            return
        }
        if (currentIndex > 0) {
            currentIndex--
            loadAndPlayAt(currentIndex)
        } else if (repeatMode == 1) {
            currentIndex = queue.lastIndex
            loadAndPlayAt(currentIndex)
        } else {
            seek(0L)
        }
    }

    private fun onTrackCompleted() {
        if (repeatMode == 2) {
            exoPlayer.seekTo(0L)
            exoPlayer.play()
            return
        }
        playNext(userInitiated = false)
    }

    // -------------------------------------------------------------------------
    // 3. Spotify-Style Radio Algorithm
    // -------------------------------------------------------------------------
    private fun appendRadioRecommendations(seed: LiteSong) {
        scope.launch { appendRadioRecommendationsSuspend(seed) }
    }

    private suspend fun appendRadioRecommendationsSuspend(seed: LiteSong) {
        if (isFetchingRadio) return
        isFetchingRadio = true
        publishState()
        try {
            val exclude = HashSet<String>(queue.size + recentHistoryIds.size).apply {
                for (q in queue) add(q.videoId)
                addAll(recentHistoryIds)
            }
            val rawRecs = ytm.getRadioRecommendations(seed, exclude)
            if (rawRecs.isEmpty()) return

            val scored = rawRecs.toMutableList()
            scored.sortWith { a, b ->
                val penA = artistSkipPenalty[a.artist.lowercase()] ?: 0
                val penB = artistSkipPenalty[b.artist.lowercase()] ?: 0
                if (penA != penB) penA.compareTo(penB) else rng.nextInt(3) - 1
            }

            val ordered = ArrayList<LiteSong>(scored.size)
            val deferred = ArrayList<LiteSong>()
            var lastArtist = currentSong()?.artist?.lowercase() ?: ""
            for (item in scored) {
                val art = item.artist.lowercase()
                if (art == lastArtist) {
                    deferred.add(item)
                } else {
                    ordered.add(item)
                    lastArtist = art
                }
            }
            ordered.addAll(deferred)

            queue.addAll(ordered.take(24))
            if (queue.size > 48 && currentIndex > 12) {
                val drop = currentIndex - 8
                queue.subList(0, drop).clear()
                currentIndex -= drop
            }

            if (currentIndex + 1 < queue.size) {
                val next = queue[currentIndex + 1]
                if (findDownloaded(next.videoId) == null) {
                    scope.launch { ytm.prefetch(next.videoId, qualityTier) }
                }
            }
        } finally {
            isFetchingRadio = false
            publishState()
        }
    }

    fun toggleAutoRadio() {
        autoRadioEnabled = !autoRadioEnabled
        prefs.autoRadioEnabled = autoRadioEnabled
        publishState()
        val cur = currentSong()
        if (autoRadioEnabled && cur != null && queue.size - currentIndex <= 2) {
            appendRadioRecommendations(cur)
        }
    }

    // -------------------------------------------------------------------------
    // 4. Repeat, Quality & Queue Controls
    // -------------------------------------------------------------------------
    fun cycleRepeatMode() {
        repeatMode = (repeatMode + 1) % 3
        prefs.repeatMode = repeatMode
        publishState()
    }

    fun setQualityTier(tier: QualityTier) {
        if (qualityTier == tier) return
        qualityTier = tier
        prefs.qualityTier = tier
        publishState()

        val cur = currentSong()
        if (cur != null && !needsInitialLoadForResume && findDownloaded(cur.videoId) == null) {
            val pos = currentPositionMs()
            val wasPlaying = _exoPlayer?.isPlaying == true
            loadAndPlayAt(currentIndex, startPositionMs = pos, autoPlay = wasPlaying)
        }
    }

    fun removeFromQueue(index: Int) {
        if (index !in queue.indices || index == currentIndex) return
        queue.removeAt(index)
        if (index < currentIndex) currentIndex--
        publishState()
    }

    // -------------------------------------------------------------------------
    // 5. Offline Downloader
    // -------------------------------------------------------------------------
    private fun publishDownloadProgress() {
        _downloadProgress.value = LinkedHashMap(activeDownloadProgress)
    }

    fun downloadSong(song: LiteSong) {
        if (findDownloaded(song.videoId) != null || activeDownloadProgress.containsKey(song.videoId)) {
            return
        }
        userCancelledDownloads.remove(song.videoId)
        activeDownloadProgress[song.videoId] = 0.02f
        publishDownloadProgress()

        scope.launch {
            val saved = downloader.downloadSong(song, qualityTier) { p ->
                mainHandler.post {
                    if (activeDownloadProgress.containsKey(song.videoId)) {
                        activeDownloadProgress[song.videoId] = p
                        publishDownloadProgress()
                    }
                }
            }

            activeDownloadProgress.remove(song.videoId)
            publishDownloadProgress()

            if (userCancelledDownloads.remove(song.videoId)) return@launch

            if (saved != null) {
                downloadedSongs.removeAll { it.videoId == saved.videoId }
                downloadedSongs.add(0, saved)
                publishState()
                prefs.saveDownloads(downloadedSongs)
            } else {
                emitToast("Download \"${song.title}\" gagal. Coba lagi.")
            }
        }
    }

    fun cancelDownload(videoId: String) {
        if (!activeDownloadProgress.containsKey(videoId)) return
        userCancelledDownloads.add(videoId)
        downloader.cancelDownload(videoId)
        activeDownloadProgress.remove(videoId)
        publishDownloadProgress()
    }

    fun deleteDownload(videoId: String) {
        downloadedSongs.removeAll { it.videoId == videoId }
        for (i in queue.indices) {
            if (queue[i].videoId == videoId && queue[i].localPath != null) {
                queue[i] = queue[i].copy(localPath = null, isDownloaded = false)
            }
        }
        publishState()
        prefs.saveDownloads(downloadedSongs)
        scope.launch { downloader.deleteSong(videoId) }
    }

    // -------------------------------------------------------------------------
    // 6. Playlists & Search History
    // -------------------------------------------------------------------------
    fun createPlaylist(name: String): LitePlaylist? {
        val trimmed = name.trim()
        if (trimmed.isEmpty()) return null
        val pl = LitePlaylist(
            id = "pl_${System.currentTimeMillis()}",
            name = trimmed,
            songs = emptyList()
        )
        playlists.add(0, pl)
        publishState()
        prefs.savePlaylists(playlists)
        return pl
    }

    fun deletePlaylist(playlistId: String) {
        playlists.removeAll { it.id == playlistId }
        publishState()
        prefs.savePlaylists(playlists)
    }

    fun addSongToPlaylist(playlistId: String, song: LiteSong): Boolean {
        val idx = playlists.indexOfFirst { it.id == playlistId }
        if (idx < 0) return false
        val pl = playlists[idx]
        if (pl.songs.any { it.videoId == song.videoId }) return false
        playlists[idx] = pl.copy(songs = pl.songs + song)
        publishState()
        prefs.savePlaylists(playlists)
        return true
    }

    fun removeSongFromPlaylist(playlistId: String, videoId: String) {
        val idx = playlists.indexOfFirst { it.id == playlistId }
        if (idx < 0) return
        val pl = playlists[idx]
        playlists[idx] = pl.copy(songs = pl.songs.filterNot { it.videoId == videoId })
        publishState()
        prefs.savePlaylists(playlists)
    }

    fun addSearchHistory(query: String) {
        val q = query.trim()
        if (q.isEmpty()) return
        searchHistory.removeAll { it.equals(q, ignoreCase = true) }
        searchHistory.add(0, q)
        while (searchHistory.size > 8) searchHistory.removeAt(searchHistory.lastIndex)
        publishState()
        prefs.saveSearchHistory(searchHistory)
    }

    fun removeSearchHistory(query: String) {
        searchHistory.removeAll { it.equals(query, ignoreCase = true) }
        publishState()
        prefs.saveSearchHistory(searchHistory)
    }

    fun clearSearchHistory() {
        searchHistory.clear()
        publishState()
        prefs.saveSearchHistory(searchHistory)
    }

    fun releaseOnIdleStop() {
        persistLastPlayback()
        _exoPlayer?.pause()
    }
}
