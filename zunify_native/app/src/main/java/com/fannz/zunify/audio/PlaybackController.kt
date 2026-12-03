package com.fannz.zunify.audio

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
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
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.dash.DashMediaSource
import androidx.media3.exoplayer.hls.HlsMediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import com.fannz.zunify.data.LosslessAudioClient
import com.fannz.zunify.data.NetworkMonitor
import com.fannz.zunify.data.RapotDatabase
import com.fannz.zunify.data.SmartAudioCache
import com.fannz.zunify.data.YtMusicClient
import com.fannz.zunify.data.ZunifyPrefs
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.RepeatMode
import com.fannz.zunify.model.ResolvedAudioStream
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.SongBookmark
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.UUID

/**
 * Modular Media3 ExoPlayer Controller:
 * - Separate `positionMs` StateFlow so non-player screens NEVER recompose on playback ticks
 * - Native `AudioAttributes(USAGE_MEDIA, CONTENT_TYPE_MUSIC)` + `handleAudioFocus = true`
 *   (100% eliminates silent background audio bug)
 * - Smooth fade transitions on track switches + optional crossfade
 * - Lossless FLAC / 24-bit DASH with instant YT Music fallback + Auto Adaptive Quality
 * - Offline-first + Smart Audio Cache instant 0s playback
 * - A-B Loop, Favorite Moment Bookmarks, Sleep Timer, Autoplay Radio, & Spotify-style Resume
 */
@OptIn(UnstableApi::class)
class PlaybackController(
    private val context: Context,
    private val prefs: ZunifyPrefs,
    private val ytMusic: YtMusicClient,
    private val lossless: LosslessAudioClient,
    private val cache: SmartAudioCache,
    private val networkMonitor: NetworkMonitor,
    private val dspEngine: ZunifyDspEngine,
    private val rapotDb: RapotDatabase,
    private val onRecentlyPlayedRecorded: (Song) -> Unit
) {
    data class PlaybackUiState(
        val currentSong: Song? = null,
        val queue: List<Song> = emptyList(),
        val currentIndex: Int = -1,
        val contextName: String? = null,
        val isPlaying: Boolean = false,
        val isLoading: Boolean = false,
        val durationMs: Long = 0L,
        val formatLabel: String = "",
        val isLosslessActive: Boolean = false,
        val isShuffle: Boolean = false,
        val repeatMode: RepeatMode = RepeatMode.OFF,
        val qualityTier: AudioQualityTier = AudioQualityTier.AUTO,
        val crossfadeSeconds: Int = 0,
        val skipSilence: Boolean = false,
        val hiRes24Bit: Boolean = true,
        val autoplayEnabled: Boolean = true,
        val loopStartMs: Long? = null,
        val loopEndMs: Long? = null,
        val bookmarks: List<SongBookmark> = emptyList(),
        val sleepTimerEndMs: Long? = null,
        val stopAfterCurrentSong: Boolean = false,
        val errorMessage: String? = null
    )

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val mainHandler = Handler(Looper.getMainLooper())

    private var loadJob: Job? = null
    private var fadeJob: Job? = null
    private var radioJob: Job? = null
    private var listenStartMs: Long = 0L
    private var accumulatedListenMs: Long = 0L
    private var lastSavedResumeMs: Long = 0L
    private var serviceStarted = false
    private var crossfadeTriggeredForId: String? = null

    private val _state = MutableStateFlow(
        PlaybackUiState(
            qualityTier = prefs.audioQualityTier,
            crossfadeSeconds = prefs.crossfadeSeconds,
            skipSilence = prefs.skipSilenceEnabled,
            hiRes24Bit = prefs.hiRes24BitEnabled,
            autoplayEnabled = prefs.autoplayEnabled
        )
    )
    val state: StateFlow<PlaybackUiState> = _state.asStateFlow()

    // Dedicated high-frequency position flow (200ms while playing) isolated from PlaybackUiState
    private val _positionMs = MutableStateFlow(0L)
    val positionMs: StateFlow<Long> = _positionMs.asStateFlow()

    private val _bufferedMs = MutableStateFlow(0L)
    val bufferedMs: StateFlow<Long> = _bufferedMs.asStateFlow()

    val exoPlayer: ExoPlayer = ExoPlayer.Builder(context.applicationContext)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(C.USAGE_MEDIA)
                .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
                .build(),
            true // handleAudioFocus natively!
        )
        .setHandleAudioBecomingNoisy(true)
        .setWakeMode(C.WAKE_MODE_NETWORK)
        .setLoadControl(
            DefaultLoadControl.Builder()
                .setBufferDurationsMs(15_000, 50_000, 1_500, 3_000)
                .build()
        )
        .build().apply {
            skipSilenceEnabled = prefs.skipSilenceEnabled
            addListener(object : Player.Listener {
                override fun onAudioSessionIdChanged(audioSessionId: Int) {
                    if (audioSessionId != C.AUDIO_SESSION_ID_UNSET && audioSessionId > 0) {
                        dspEngine.bindToSession(audioSessionId)
                    }
                }

                override fun onIsPlayingChanged(isPlaying: Boolean) {
                    val now = System.currentTimeMillis()
                    if (isPlaying) {
                        listenStartMs = now
                        val sid = audioSessionId
                        if (sid != C.AUDIO_SESSION_ID_UNSET && sid > 0) {
                            dspEngine.bindToSession(sid)
                        }
                    } else if (listenStartMs > 0L) {
                        accumulatedListenMs += (now - listenStartMs).coerceAtLeast(0L)
                        listenStartMs = 0L
                    }
                    _state.value = _state.value.copy(isPlaying = isPlaying)
                }

                override fun onPlaybackStateChanged(playbackState: Int) {
                    val dur = duration.takeIf { it > 0L && it != C.TIME_UNSET }
                        ?: ((_state.value.currentSong?.durationSeconds ?: 0) * 1000L)
                    when (playbackState) {
                        Player.STATE_BUFFERING -> {
                            _state.value = _state.value.copy(isLoading = true, durationMs = dur)
                        }
                        Player.STATE_READY -> {
                            _state.value = _state.value.copy(
                                isLoading = false,
                                durationMs = dur,
                                errorMessage = null
                            )
                        }
                        Player.STATE_ENDED -> {
                            onTrackEnded()
                        }
                        else -> Unit
                    }
                }

                override fun onPlayerError(error: PlaybackException) {
                    handlePlaybackError(error)
                }
            })
        }

    /**
     * Exposed to MediaSessionService so Lockscreen/Notification Next & Prev buttons
     * trigger our queue, smooth fade, and autoplay logic seamlessly.
     */
    val forwardingPlayer: Player = object : ForwardingPlayer(exoPlayer) {
        override fun getAvailableCommands(): Player.Commands {
            return super.getAvailableCommands().buildUpon()
                .add(COMMAND_SEEK_TO_NEXT)
                .add(COMMAND_SEEK_TO_NEXT_MEDIA_ITEM)
                .add(COMMAND_SEEK_TO_PREVIOUS)
                .add(COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM)
                .build()
        }

        override fun hasNextMediaItem(): Boolean = true
        override fun hasPreviousMediaItem(): Boolean = true

        override fun seekToNext() {
            skipNext(manual = true)
        }

        override fun seekToNextMediaItem() {
            skipNext(manual = true)
        }

        override fun seekToPrevious() {
            skipPrevious()
        }

        override fun seekToPreviousMediaItem() {
            skipPrevious()
        }
    }

    private val tickerRunnable = object : Runnable {
        override fun run() {
            val pos = exoPlayer.currentPosition.coerceAtLeast(0L)
            val buf = exoPlayer.bufferedPosition.coerceAtLeast(0L)
            if (pos != _positionMs.value) _positionMs.value = pos
            if (buf != _bufferedMs.value) _bufferedMs.value = buf

            val st = _state.value
            // A-B Loop enforcement
            if (exoPlayer.isPlaying && st.loopStartMs != null && st.loopEndMs != null &&
                st.loopEndMs > st.loopStartMs + 500L && pos >= st.loopEndMs
            ) {
                exoPlayer.seekTo(st.loopStartMs)
            }

            // Sleep Timer check
            if (st.sleepTimerEndMs != null && System.currentTimeMillis() >= st.sleepTimerEndMs) {
                cancelSleepTimer()
                exoPlayer.pause()
            }

            // Smooth crossfade trigger before end of song
            val cfMs = st.crossfadeSeconds * 1000L
            if (cfMs >= 2000L && exoPlayer.isPlaying && st.durationMs > cfMs + 4000L &&
                pos >= st.durationMs - cfMs &&
                crossfadeTriggeredForId != st.currentSong?.videoId &&
                !st.stopAfterCurrentSong &&
                st.repeatMode != RepeatMode.ONE
            ) {
                crossfadeTriggeredForId = st.currentSong?.videoId
                skipNext(manual = false)
            }

            // Periodic resume state save every ~6 seconds while playing
            val now = System.currentTimeMillis()
            if (exoPlayer.isPlaying && st.currentSong != null && now - lastSavedResumeMs > 6_000L) {
                lastSavedResumeMs = now
                prefs.saveResumeState(st.currentSong, pos, st.queue, st.contextName)
            }

            mainHandler.postDelayed(this, if (exoPlayer.isPlaying) 160L else 500L)
        }
    }

    init {
        mainHandler.post(tickerRunnable)
        restoreSavedResumeState()
    }

    private fun restoreSavedResumeState() {
        val snap = prefs.loadResumeState() ?: return
        val q = if (snap.queue.isNotEmpty()) snap.queue else listOf(snap.song)
        val idx = q.indexOfFirst { it.videoId == snap.song.videoId }.let { if (it >= 0) it else 0 }
        _state.value = _state.value.copy(
            currentSong = snap.song,
            queue = q,
            currentIndex = idx,
            contextName = snap.contextName,
            durationMs = snap.song.durationSeconds * 1000L,
            bookmarks = prefs.loadBookmarks(snap.song.videoId)
        )
        _positionMs.value = snap.positionMs
    }

    private fun ensureServiceStarted() {
        if (serviceStarted) return
        serviceStarted = true
        runCatching {
            val intent = Intent(context.applicationContext, ZunifyPlaybackService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.applicationContext.startForegroundService(intent)
            } else {
                context.applicationContext.startService(intent)
            }
        }
    }

    fun effectiveQualityTier(): AudioQualityTier {
        return when (val t = _state.value.qualityTier) {
            AudioQualityTier.AUTO -> networkMonitor.info.value.recommendedTier
            else -> t
        }
    }

    fun playSong(
        song: Song,
        queue: List<Song> = emptyList(),
        contextName: String? = null,
        startPositionMs: Long = 0L
    ) {
        flushListenLog()
        val effectiveQueue = when {
            queue.isNotEmpty() -> {
                if (queue.any { it.videoId == song.videoId }) queue else listOf(song) + queue
            }
            else -> listOf(song)
        }
        val idx = effectiveQueue.indexOfFirst { it.videoId == song.videoId }.coerceAtLeast(0)

        _state.value = _state.value.copy(
            currentSong = song,
            queue = effectiveQueue,
            currentIndex = idx,
            contextName = contextName ?: "Radio ${song.title}",
            isLoading = true,
            durationMs = song.durationSeconds * 1000L,
            loopStartMs = null,
            loopEndMs = null,
            bookmarks = prefs.loadBookmarks(song.videoId),
            errorMessage = null
        )
        _positionMs.value = startPositionMs
        crossfadeTriggeredForId = null
        onRecentlyPlayedRecorded(song)
        prefs.saveResumeState(song, startPositionMs, effectiveQueue, contextName)

        loadAndPlayInternal(song, startPositionMs, forceRefresh = false)

        // If user tapped a single song, auto-populate Spotify-style radio queue in background
        if (queue.isEmpty() || effectiveQueue.size <= 1) {
            fetchRadioInBackground(song)
        }
    }

    fun playNextInQueue(song: Song) {
        val st = _state.value
        val cur = st.queue.toMutableList()
        if (cur.isEmpty()) {
            playSong(song)
            return
        }
        cur.removeAll { it.videoId == song.videoId && st.currentSong?.videoId != song.videoId }
        val insertAt = (st.currentIndex + 1).coerceIn(0, cur.size)
        cur.add(insertAt, song)
        _state.value = st.copy(queue = cur)
    }

    fun addToQueue(song: Song) {
        val st = _state.value
        if (st.queue.isEmpty()) {
            playSong(song)
            return
        }
        if (st.queue.any { it.videoId == song.videoId }) return
        _state.value = st.copy(queue = st.queue + song)
    }

    fun playQueueIndex(index: Int) {
        val st = _state.value
        val target = st.queue.getOrNull(index) ?: return
        flushListenLog()
        _state.value = st.copy(
            currentSong = target,
            currentIndex = index,
            isLoading = true,
            durationMs = target.durationSeconds * 1000L,
            loopStartMs = null,
            loopEndMs = null,
            bookmarks = prefs.loadBookmarks(target.videoId),
            errorMessage = null
        )
        _positionMs.value = 0L
        crossfadeTriggeredForId = null
        onRecentlyPlayedRecorded(target)
        loadAndPlayInternal(target, 0L, forceRefresh = false)
    }

    fun togglePlayPause() {
        val st = _state.value
        if (exoPlayer.isPlaying) {
            exoPlayer.pause()
            st.currentSong?.let { prefs.saveResumeState(it, exoPlayer.currentPosition, st.queue, st.contextName) }
        } else {
            if (exoPlayer.mediaItemCount == 0 && st.currentSong != null) {
                loadAndPlayInternal(st.currentSong, _positionMs.value, forceRefresh = false)
            } else {
                ensureServiceStarted()
                exoPlayer.play()
            }
        }
    }

    fun seekTo(ms: Long) {
        val clamped = ms.coerceAtLeast(0L)
        _positionMs.value = clamped
        exoPlayer.seekTo(clamped)
    }

    fun skipNext(manual: Boolean = true) {
        val st = _state.value
        if (st.queue.isEmpty()) return
        if (!manual && st.repeatMode == RepeatMode.ONE) {
            seekTo(0L)
            exoPlayer.play()
            return
        }

        val nextIdx = when {
            st.isShuffle && st.queue.size > 1 -> {
                var pick = (st.queue.indices).random()
                if (pick == st.currentIndex) pick = (pick + 1) % st.queue.size
                pick
            }
            st.currentIndex + 1 < st.queue.size -> st.currentIndex + 1
            st.repeatMode == RepeatMode.ALL -> 0
            else -> -1
        }

        if (nextIdx >= 0) {
            playQueueIndex(nextIdx)
            if (st.queue.size - nextIdx <= 3 && st.autoplayEnabled) {
                st.queue.getOrNull(nextIdx)?.let { fetchRadioInBackground(it) }
            }
        } else if (st.autoplayEnabled && st.currentSong != null) {
            val seed = st.currentSong
            scope.launch {
                val more = ytMusic.getRadioRecommendations(
                    seed = seed,
                    excludeIds = st.queue.map { it.videoId }.toSet()
                )
                if (more.isNotEmpty()) {
                    val cur = _state.value
                    val newQueue = cur.queue + more
                    _state.value = cur.copy(queue = newQueue)
                    playQueueIndex(cur.queue.size)
                }
            }
        }
    }

    fun skipPrevious() {
        val st = _state.value
        if (exoPlayer.currentPosition > 3500L) {
            seekTo(0L)
            return
        }
        if (st.queue.isEmpty()) return
        val prevIdx = when {
            st.currentIndex - 1 >= 0 -> st.currentIndex - 1
            st.repeatMode == RepeatMode.ALL -> st.queue.lastIndex
            else -> 0
        }
        playQueueIndex(prevIdx)
    }

    fun toggleShuffle() {
        _state.value = _state.value.copy(isShuffle = !_state.value.isShuffle)
    }

    fun cycleRepeatMode() {
        val next = when (_state.value.repeatMode) {
            RepeatMode.OFF -> RepeatMode.ALL
            RepeatMode.ALL -> RepeatMode.ONE
            RepeatMode.ONE -> RepeatMode.OFF
        }
        _state.value = _state.value.copy(repeatMode = next)
    }

    // --- Quality & Pro Audio Settings ---
    fun setQualityTier(tier: AudioQualityTier) {
        prefs.audioQualityTier = tier
        _state.value = _state.value.copy(qualityTier = tier)
    }

    fun setCrossfadeSeconds(sec: Int) {
        prefs.crossfadeSeconds = sec
        _state.value = _state.value.copy(crossfadeSeconds = sec.coerceIn(0, 12))
    }

    fun setSkipSilence(enabled: Boolean) {
        prefs.skipSilenceEnabled = enabled
        exoPlayer.skipSilenceEnabled = enabled
        _state.value = _state.value.copy(skipSilence = enabled)
    }

    fun setHiRes24Bit(enabled: Boolean) {
        prefs.hiRes24BitEnabled = enabled
        _state.value = _state.value.copy(hiRes24Bit = enabled)
    }

    fun setAutoplayEnabled(enabled: Boolean) {
        prefs.autoplayEnabled = enabled
        _state.value = _state.value.copy(autoplayEnabled = enabled)
    }

    // --- A-B Loop & Bookmarks ---
    fun setLoopPointA(ms: Long = exoPlayer.currentPosition) {
        _state.value = _state.value.copy(loopStartMs = ms.coerceAtLeast(0L), loopEndMs = null)
    }

    fun setLoopPointB(ms: Long = exoPlayer.currentPosition) {
        val start = _state.value.loopStartMs ?: return
        if (ms > start + 1000L) {
            _state.value = _state.value.copy(loopEndMs = ms)
        }
    }

    fun clearAbLoop() {
        _state.value = _state.value.copy(loopStartMs = null, loopEndMs = null)
    }

    fun addBookmark(label: String = "Momen Favorit") {
        val song = _state.value.currentSong ?: return
        val pos = exoPlayer.currentPosition.coerceAtLeast(0L)
        val next = _state.value.bookmarks + SongBookmark(UUID.randomUUID().toString(), pos, label)
        prefs.saveBookmarks(song.videoId, next)
        _state.value = _state.value.copy(bookmarks = next)
    }

    fun removeBookmark(id: String) {
        val song = _state.value.currentSong ?: return
        val next = _state.value.bookmarks.filterNot { it.id == id }
        prefs.saveBookmarks(song.videoId, next)
        _state.value = _state.value.copy(bookmarks = next)
    }

    // --- Sleep Timer ---
    fun setSleepTimerMinutes(minutes: Int) {
        val end = System.currentTimeMillis() + minutes * 60_000L
        _state.value = _state.value.copy(sleepTimerEndMs = end, stopAfterCurrentSong = false)
    }

    fun setStopAfterCurrentSong(enabled: Boolean) {
        _state.value = _state.value.copy(
            stopAfterCurrentSong = enabled,
            sleepTimerEndMs = if (enabled) null else _state.value.sleepTimerEndMs
        )
    }

    fun cancelSleepTimer() {
        _state.value = _state.value.copy(sleepTimerEndMs = null, stopAfterCurrentSong = false)
    }

    // --- Internal Playback Pipeline ---
    private fun loadAndPlayInternal(song: Song, startPositionMs: Long, forceRefresh: Boolean) {
        loadJob?.cancel()
        loadJob = scope.launch {
            ensureServiceStarted()

            // Smooth gentle fade-out of previous track (no abrupt cut!)
            if (exoPlayer.isPlaying) {
                runSmoothVolumeFade(from = exoPlayer.volume, to = 0.08f, durationMs = 220L)
            }

            // 1. Check Offline Download or Smart Audio Cache first (0-second instant start!)
            val localFile: File? = withContext(Dispatchers.IO) {
                song.localFilePath?.let { File(it) }?.takeIf { it.exists() && it.length() > 8192L }
                    ?: cache.getOfflineFile(song.videoId)
                    ?: cache.getCachedFile(song.videoId)
            }

            if (localFile != null) {
                val isFlac = localFile.extension.equals("flac", true)
                startExoWithMediaItem(
                    song = song,
                    uri = Uri.fromFile(localFile),
                    headers = emptyMap(),
                    isDash = false,
                    isHls = false,
                    startPositionMs = startPositionMs,
                    formatLabel = if (isFlac) "OFFLINE FLAC" else "OFFLINE • INSTAN",
                    isLossless = isFlac
                )
                return@launch
            }

            // 2. Network resolution: Try Lossless FLAC if user selected LOSSLESS, else Adaptive/Selected YT Music
            val desiredTier = _state.value.qualityTier
            var resolved: ResolvedAudioStream? = null

            if (desiredTier == AudioQualityTier.LOSSLESS) {
                resolved = lossless.resolveLossless(song, preferHiRes = _state.value.hiRes24Bit)
            }

            if (resolved == null) {
                val ytTier = effectiveQualityTier()
                resolved = ytMusic.resolveStream(
                    videoId = song.videoId,
                    qualityTier = ytTier,
                    forceRefresh = forceRefresh
                )
            }

            if (resolved == null) {
                exoPlayer.volume = 1f
                _state.value = _state.value.copy(
                    isLoading = false,
                    errorMessage = "Gagal memuat audio lagu ini. Periksa koneksi lalu coba lagi."
                )
                return@launch
            }

            startExoWithMediaItem(
                song = song,
                uri = Uri.parse(resolved.url),
                headers = resolved.headers,
                isDash = resolved.isDashManifest,
                isHls = resolved.mimeType.contains("mpegURL", true) || resolved.url.contains(".m3u8"),
                startPositionMs = startPositionMs,
                formatLabel = resolved.formatLabel,
                isLossless = resolved.isLossless
            )

            // Cache track in background for instant future replay
            if (!resolved.isDashManifest && !resolved.url.contains(".m3u8")) {
                val streamSnap = resolved
                scope.launch(Dispatchers.IO) {
                    cache.cacheTrackInBackground(song.videoId, streamSnap)
                }
            }
        }
    }

    private fun startExoWithMediaItem(
        song: Song,
        uri: Uri,
        headers: Map<String, String>,
        isDash: Boolean,
        isHls: Boolean,
        startPositionMs: Long,
        formatLabel: String,
        isLossless: Boolean
    ) {
        val metadata = MediaMetadata.Builder()
            .setTitle(song.title)
            .setArtist(song.artist)
            .setAlbumTitle(song.album)
            .setArtworkUri(Uri.parse(song.highResArtUrl))
            .build()

        val mediaItem = MediaItem.Builder()
            .setMediaId(song.videoId)
            .setUri(uri)
            .setMediaMetadata(metadata)
            .build()

        val httpFactory = DefaultHttpDataSource.Factory()
            .setAllowCrossProtocolRedirects(true)
            .setConnectTimeoutMs(12_000)
            .setReadTimeoutMs(15_000)
            .apply {
                if (headers.isNotEmpty()) setDefaultRequestProperties(headers)
            }
        val dataFactory = DefaultDataSource.Factory(context.applicationContext, httpFactory)

        val mediaSource = when {
            isDash -> DashMediaSource.Factory(dataFactory).createMediaSource(mediaItem)
            isHls -> HlsMediaSource.Factory(dataFactory).createMediaSource(mediaItem)
            else -> ProgressiveMediaSource.Factory(dataFactory).createMediaSource(mediaItem)
        }

        _state.value = _state.value.copy(
            formatLabel = formatLabel,
            isLosslessActive = isLossless,
            errorMessage = null
        )

        exoPlayer.setMediaSource(mediaSource)
        if (startPositionMs > 0L) exoPlayer.seekTo(startPositionMs)
        exoPlayer.volume = 0.08f
        exoPlayer.prepare()
        exoPlayer.playWhenReady = true
        runSmoothVolumeFade(from = 0.08f, to = 1.0f, durationMs = 280L)
    }

    private fun runSmoothVolumeFade(from: Float, to: Float, durationMs: Long) {
        fadeJob?.cancel()
        fadeJob = scope.launch {
            val steps = 8
            val stepDelay = (durationMs / steps).coerceAtLeast(16L)
            for (i in 1..steps) {
                val t = i.toFloat() / steps.toFloat()
                // Smooth ease-out curve
                val eased = t * t * (3f - 2f * t)
                exoPlayer.volume = (from + (to - from) * eased).coerceIn(0f, 1f)
                delay(stepDelay)
            }
            exoPlayer.volume = to.coerceIn(0f, 1f)
        }
    }

    private fun onTrackEnded() {
        flushListenLog()
        val st = _state.value
        if (st.stopAfterCurrentSong) {
            cancelSleepTimer()
            exoPlayer.pause()
            return
        }
        skipNext(manual = false)
    }

    private var retryCount = 0
    private fun handlePlaybackError(error: PlaybackException) {
        val song = _state.value.currentSong ?: return
        if (retryCount < 1) {
            retryCount++
            ytMusic.invalidateStream(song.videoId)
            loadAndPlayInternal(song, exoPlayer.currentPosition.coerceAtLeast(0L), forceRefresh = true)
        } else {
            retryCount = 0
            _state.value = _state.value.copy(
                isLoading = false,
                errorMessage = "Pemutaran gagal (${error.errorCodeName}). Ketuk putar untuk coba lagi."
            )
        }
    }

    private fun fetchRadioInBackground(seed: Song) {
        radioJob?.cancel()
        radioJob = scope.launch {
            val existingIds = _state.value.queue.map { it.videoId }.toSet()
            val recs = ytMusic.getRadioRecommendations(seed, existingIds)
            if (recs.isNotEmpty()) {
                val cur = _state.value
                val curIds = cur.queue.map { it.videoId }.toHashSet()
                val fresh = recs.filter { curIds.add(it.videoId) }
                if (fresh.isNotEmpty()) {
                    _state.value = cur.copy(queue = cur.queue + fresh)
                }
            }
        }
    }

    private fun flushListenLog() {
        val now = System.currentTimeMillis()
        if (listenStartMs > 0L) {
            accumulatedListenMs += (now - listenStartMs).coerceAtLeast(0L)
            listenStartMs = 0L
        }
        val listenedSec = (accumulatedListenMs / 1000L).toInt()
        accumulatedListenMs = 0L
        retryCount = 0
        val song = _state.value.currentSong ?: return
        if (listenedSec >= 15) {
            scope.launch { rapotDb.logListen(song, listenedSec) }
        }
    }
}
