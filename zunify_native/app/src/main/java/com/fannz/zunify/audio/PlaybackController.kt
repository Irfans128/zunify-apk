package com.fannz.zunify.audio

import android.content.ComponentName
import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.core.content.ContextCompat
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.ForwardingPlayer
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.dash.DashMediaSource
import androidx.media3.exoplayer.hls.HlsMediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.fannz.zunify.data.LosslessAudioClient
import com.fannz.zunify.data.NetworkMonitor
import com.fannz.zunify.data.RapotDatabase
import com.fannz.zunify.data.SmartAudioCache
import com.fannz.zunify.data.YtMusicClient
import com.fannz.zunify.data.ZunifyPrefs
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.PlaybackSpeedPreset
import com.fannz.zunify.model.RepeatMode
import com.fannz.zunify.model.ResolvedAudioStream
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.SongBookmark
import com.google.common.util.concurrent.ListenableFuture
import kotlinx.coroutines.CancellationException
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
 * Production-grade Native Media3 ExoPlayer Controller:
 * - Binds MediaController to ZunifyPlaybackService so Media3's MediaNotificationManager
 *   manages foreground promotion cleanly (zero 5-second FGS timeout crashes!)
 * - ForwardingPlayer overrides isCommandAvailable / play / pause for full lockscreen & TWS control
 * - Zero-silence volume management: suspending fade-out before stop, fade-in only on STATE_READY,
 *   automatic volume=1.0f watchdog + guaranteed restore on error/pause/cancel
 * - Complete error cascade: Lossless 24-bit DASH -> Lossless 16-bit -> YT Music HIGH -> HLS fallback -> Refresh
 * - Tempo & Pitch Studio (Slowed / Daycore / Sped Up / Nightcore), Offline Mode, Prefetching,
 *   Queue management (reorder/remove/shuffle/addAll), A-B Loop, Bookmarks, Sleep Timer (+5m), & Resume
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
        val offlineMode: Boolean = false,
        val playbackSpeed: Float = 1.0f,
        val playbackPitch: Float = 1.0f,
        val speedPresetId: String = "normal",
        val loopStartMs: Long? = null,
        val loopEndMs: Long? = null,
        val bookmarks: List<SongBookmark> = emptyList(),
        val sleepTimerEndMs: Long? = null,
        val stopAfterCurrentSong: Boolean = false,
        val errorMessage: String? = null
    )

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val mainHandler = Handler(Looper.getMainLooper())

    private var controllerFuture: ListenableFuture<MediaController>? = null
    private var mediaController: MediaController? = null

    private var loadJob: Job? = null
    private var fadeJob: Job? = null
    private var radioJob: Job? = null
    private var prefetchJob: Job? = null
    private var volumeWatchdogJob: Job? = null

    private var listenStartMs: Long = 0L
    private var accumulatedListenMs: Long = 0L
    private var lastSavedResumeMs: Long = 0L
    private var pendingFadeInOnReady = false
    private var crossfadeDippedForId: String? = null
    private var isFetchingAutoplay = false
    private var tickerRunning = false

    private var activeStream: ResolvedAudioStream? = null
    private var activeWasLosslessDash = false
    private var activeWasLossless16 = false
    private var activeUsedHlsFallback = false
    private var retryCount = 0

    private val _state = MutableStateFlow(
        PlaybackUiState(
            qualityTier = prefs.audioQualityTier,
            crossfadeSeconds = prefs.crossfadeSeconds,
            skipSilence = prefs.skipSilenceEnabled,
            hiRes24Bit = prefs.hiRes24BitEnabled,
            autoplayEnabled = prefs.autoplayEnabled,
            offlineMode = prefs.offlineMode
        )
    )
    val state: StateFlow<PlaybackUiState> = _state.asStateFlow()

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
                        startTicker()
                        armVolumeWatchdog()
                    } else {
                        if (listenStartMs > 0L) {
                            accumulatedListenMs += (now - listenStartMs).coerceAtLeast(0L)
                            listenStartMs = 0L
                        }
                        if (accumulatedListenMs >= 15_000L) {
                            flushListenLog(resetRetry = false)
                        }
                        if (_state.value.sleepTimerEndMs == null) {
                            stopTicker()
                        }
                    }
                    _state.value = _state.value.copy(isPlaying = isPlaying)
                }

                override fun onPlaybackStateChanged(playbackState: Int) {
                    val realDur = duration.takeIf { it > 0L && it != C.TIME_UNSET }
                    val dur = realDur ?: ((_state.value.currentSong?.durationSeconds ?: 0) * 1000L)
                    when (playbackState) {
                        Player.STATE_BUFFERING -> {
                            _state.value = _state.value.copy(isLoading = true, durationMs = dur)
                        }
                        Player.STATE_READY -> {
                            retryCount = 0
                            _state.value = _state.value.copy(
                                isLoading = false,
                                durationMs = dur,
                                errorMessage = null
                            )
                            if (pendingFadeInOnReady && playWhenReady) {
                                pendingFadeInOnReady = false
                                runSmoothVolumeFade(from = 0.12f, to = 1.0f, durationMs = 260L)
                            } else if (volume < 0.99f && fadeJob?.isActive != true) {
                                volume = 1.0f
                            }
                            prefetchNextInBackground()
                        }
                        Player.STATE_ENDED -> {
                            pendingFadeInOnReady = false
                            volume = 1.0f
                            onTrackEnded()
                        }
                        else -> Unit
                    }
                }

                override fun onPlayerError(error: PlaybackException) {
                    pendingFadeInOnReady = false
                    volume = 1.0f
                    handlePlaybackError(error)
                }
            })
        }

    /**
     * Exposed to MediaSessionService so Lockscreen/Notification/TWS controls trigger
     * our full queue, resume-from-cold-start, smooth fade, and autoplay logic seamlessly.
     */
    val forwardingPlayer: Player = object : ForwardingPlayer(exoPlayer) {
        override fun getAvailableCommands(): Player.Commands {
            return super.getAvailableCommands().buildUpon()
                .add(COMMAND_PLAY_PAUSE)
                .add(COMMAND_SEEK_TO_NEXT)
                .add(COMMAND_SEEK_TO_NEXT_MEDIA_ITEM)
                .add(COMMAND_SEEK_TO_PREVIOUS)
                .add(COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM)
                .build()
        }

        override fun isCommandAvailable(command: Int): Boolean {
            return when (command) {
                COMMAND_PLAY_PAUSE -> _state.value.currentSong != null || super.isCommandAvailable(command)
                COMMAND_SEEK_TO_NEXT,
                COMMAND_SEEK_TO_NEXT_MEDIA_ITEM,
                COMMAND_SEEK_TO_PREVIOUS,
                COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM -> _state.value.queue.isNotEmpty() || _state.value.currentSong != null
                else -> super.isCommandAvailable(command)
            }
        }

        override fun hasNextMediaItem(): Boolean = _state.value.queue.isNotEmpty()
        override fun hasPreviousMediaItem(): Boolean = _state.value.queue.isNotEmpty()

        override fun play() {
            val st = _state.value
            if ((exoPlayer.mediaItemCount == 0 || exoPlayer.playerError != null || exoPlayer.playbackState == Player.STATE_IDLE) && st.currentSong != null) {
                loadAndPlayInternal(st.currentSong, _positionMs.value, forceRefresh = exoPlayer.playerError != null)
            } else if (exoPlayer.playbackState == Player.STATE_ENDED) {
                exoPlayer.volume = 1.0f
                exoPlayer.seekTo(0L)
                exoPlayer.play()
            } else {
                fadeJob?.cancel()
                exoPlayer.volume = 1.0f
                exoPlayer.play()
            }
        }

        override fun pause() {
            fadeJob?.cancel()
            exoPlayer.volume = 1.0f
            exoPlayer.pause()
            val st = _state.value
            st.currentSong?.let {
                prefs.saveResumeState(it, exoPlayer.currentPosition.coerceAtLeast(0L), st.queue, st.contextName)
            }
        }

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
            if (!tickerRunning) return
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

            // Sleep Timer check (wall-clock safe even after Doze wakeup!)
            val endMs = st.sleepTimerEndMs
            if (endMs != null) {
                val left = endMs - System.currentTimeMillis()
                if (left <= 0L) {
                    cancelSleepTimer()
                    exoPlayer.pause()
                    exoPlayer.volume = 1.0f
                } else if (left <= 4_000L && exoPlayer.isPlaying) {
                    exoPlayer.volume = (left.toFloat() / 4_000f).coerceIn(0.15f, 1.0f)
                }
            }

            // Gentle crossfade dip at track end (ONLY when ExoPlayer has real duration; never chops song early!)
            val realDur = exoPlayer.duration
            val cfMs = st.crossfadeSeconds * 1000L
            if (cfMs >= 2000L && exoPlayer.isPlaying && realDur > cfMs + 5000L && realDur != C.TIME_UNSET &&
                !st.stopAfterCurrentSong && st.repeatMode != RepeatMode.ONE
            ) {
                val remaining = realDur - pos
                if (remaining in 450L..cfMs) {
                    val ratio = (remaining.toFloat() / cfMs.toFloat()).coerceIn(0.15f, 1.0f)
                    exoPlayer.volume = ratio
                    crossfadeDippedForId = st.currentSong?.videoId
                } else if (remaining in 1L..449L && crossfadeDippedForId == st.currentSong?.videoId) {
                    crossfadeDippedForId = null
                    skipNext(manual = false)
                }
            }

            // Periodic resume state save every ~6 seconds while playing
            val now = System.currentTimeMillis()
            if (exoPlayer.isPlaying && st.currentSong != null && now - lastSavedResumeMs > 6_000L) {
                lastSavedResumeMs = now
                prefs.saveResumeState(st.currentSong, pos, st.queue, st.contextName)
            }

            val interval = if (exoPlayer.isPlaying) 160L else 1_000L
            mainHandler.postDelayed(this, interval)
        }
    }

    init {
        restoreSavedResumeState()
        ensureSessionBound()
    }

    private fun startTicker() {
        if (tickerRunning) return
        tickerRunning = true
        mainHandler.removeCallbacks(tickerRunnable)
        mainHandler.post(tickerRunnable)
    }

    private fun stopTicker() {
        tickerRunning = false
        mainHandler.removeCallbacks(tickerRunnable)
    }

    /**
     * Binds a MediaController to ZunifyPlaybackService so Media3's MediaNotificationManager
     * starts the foreground service automatically when playback starts — zero 5s FGS crashes!
     */
    fun ensureSessionBound() {
        if (mediaController != null || controllerFuture != null) return
        runCatching {
            val token = SessionToken(
                context.applicationContext,
                ComponentName(context.applicationContext, ZunifyPlaybackService::class.java)
            )
            val future = MediaController.Builder(context.applicationContext, token).buildAsync()
            controllerFuture = future
            future.addListener(
                {
                    runCatching {
                        mediaController = future.get()
                    }.onFailure {
                        controllerFuture = null
                    }
                },
                ContextCompat.getMainExecutor(context.applicationContext)
            )
        }.onFailure {
            controllerFuture = null
        }
    }

    fun onServiceDestroyed() {
        mediaController = null
        controllerFuture = null
    }

    private fun armVolumeWatchdog() {
        volumeWatchdogJob?.cancel()
        volumeWatchdogJob = scope.launch {
            delay(650L)
            if (exoPlayer.isPlaying && exoPlayer.volume < 0.95f && fadeJob?.isActive != true && crossfadeDippedForId == null) {
                exoPlayer.volume = 1.0f
            }
        }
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
        crossfadeDippedForId = null
        onRecentlyPlayedRecorded(song)
        prefs.saveResumeState(song, startPositionMs, effectiveQueue, contextName)

        loadAndPlayInternal(song, startPositionMs, forceRefresh = false)

        if ((queue.isEmpty() || effectiveQueue.size <= 1) && !_state.value.offlineMode) {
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
        val newCurrentIdx = cur.indexOfFirst { it.videoId == st.currentSong?.videoId }
            .let { if (it >= 0) it else st.currentIndex.coerceIn(0, (cur.size - 1).coerceAtLeast(0)) }
        val insertAt = (newCurrentIdx + 1).coerceIn(0, cur.size)
        cur.add(insertAt, song)
        _state.value = st.copy(queue = cur, currentIndex = newCurrentIdx)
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

    fun addAllToQueue(songs: List<Song>) {
        if (songs.isEmpty()) return
        val st = _state.value
        if (st.queue.isEmpty()) {
            playSong(songs.first(), songs)
            return
        }
        val existing = st.queue.map { it.videoId }.toHashSet()
        val additions = songs.filter { existing.add(it.videoId) }
        if (additions.isNotEmpty()) {
            _state.value = st.copy(queue = st.queue + additions)
        }
    }

    fun removeFromQueue(index: Int) {
        val st = _state.value
        if (index !in st.queue.indices || index == st.currentIndex) return
        val cur = st.queue.toMutableList()
        cur.removeAt(index)
        val newIdx = if (index < st.currentIndex) st.currentIndex - 1 else st.currentIndex
        _state.value = st.copy(queue = cur, currentIndex = newIdx.coerceIn(0, (cur.size - 1).coerceAtLeast(0)))
    }

    fun reorderQueue(fromIndex: Int, toIndex: Int) {
        val st = _state.value
        if (fromIndex !in st.queue.indices || toIndex !in st.queue.indices || fromIndex == toIndex) return
        val cur = st.queue.toMutableList()
        val item = cur.removeAt(fromIndex)
        cur.add(toIndex, item)
        val newCurrentIdx = cur.indexOfFirst { it.videoId == st.currentSong?.videoId }
            .let { if (it >= 0) it else st.currentIndex }
        _state.value = st.copy(queue = cur, currentIndex = newCurrentIdx)
    }

    fun shuffleUpcomingQueue() {
        val st = _state.value
        if (st.currentIndex < 0 || st.currentIndex >= st.queue.lastIndex) return
        val beforeAndCur = st.queue.take(st.currentIndex + 1)
        val upcoming = st.queue.drop(st.currentIndex + 1).shuffled()
        _state.value = st.copy(queue = beforeAndCur + upcoming)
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
        crossfadeDippedForId = null
        onRecentlyPlayedRecorded(target)
        prefs.saveResumeState(target, 0L, st.queue, st.contextName)
        loadAndPlayInternal(target, 0L, forceRefresh = false)
    }

    fun togglePlayPause() {
        val st = _state.value
        if (exoPlayer.isPlaying) {
            forwardingPlayer.pause()
        } else {
            ensureSessionBound()
            forwardingPlayer.play()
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
            exoPlayer.volume = 1.0f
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
            if (st.queue.size - nextIdx <= 3 && st.autoplayEnabled && !st.offlineMode) {
                st.queue.getOrNull(nextIdx)?.let { fetchRadioInBackground(it) }
            }
        } else if (st.autoplayEnabled && !st.offlineMode && st.currentSong != null && !isFetchingAutoplay) {
            isFetchingAutoplay = true
            val seed = st.currentSong
            scope.launch {
                try {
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
                } finally {
                    isFetchingAutoplay = false
                }
            }
        }
    }

    fun skipPrevious() {
        val st = _state.value
        val curPos = if (exoPlayer.mediaItemCount > 0) exoPlayer.currentPosition else _positionMs.value
        if (curPos > 3500L) {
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

    // --- Offline Mode & Tempo/Pitch Studio ---
    fun setOfflineMode(enabled: Boolean) {
        prefs.offlineMode = enabled
        _state.value = _state.value.copy(offlineMode = enabled)
    }

    fun setPlaybackSpeedAndPitch(speed: Float, pitch: Float, presetId: String = "custom") {
        val s = speed.coerceIn(0.5f, 2.0f)
        val p = pitch.coerceIn(0.5f, 2.0f)
        exoPlayer.playbackParameters = PlaybackParameters(s, p)
        _state.value = _state.value.copy(
            playbackSpeed = s,
            playbackPitch = p,
            speedPresetId = presetId
        )
    }

    fun applySpeedPreset(preset: PlaybackSpeedPreset) {
        setPlaybackSpeedAndPitch(preset.speed, preset.pitch, preset.id)
    }

    // --- Quality & Pro Audio Settings ---
    fun setQualityTier(tier: AudioQualityTier) {
        val prev = _state.value.qualityTier
        prefs.audioQualityTier = tier
        _state.value = _state.value.copy(qualityTier = tier)
        val song = _state.value.currentSong
        if (prev != tier && song != null && !_state.value.offlineMode && exoPlayer.isPlaying) {
            val pos = exoPlayer.currentPosition.coerceAtLeast(_positionMs.value)
            loadAndPlayInternal(song, pos, forceRefresh = false)
        }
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
        val prev = _state.value.hiRes24Bit
        prefs.hiRes24BitEnabled = enabled
        _state.value = _state.value.copy(hiRes24Bit = enabled)
        val song = _state.value.currentSong
        if (prev != enabled && _state.value.qualityTier == AudioQualityTier.LOSSLESS &&
            song != null && !_state.value.offlineMode && exoPlayer.isPlaying
        ) {
            val pos = exoPlayer.currentPosition.coerceAtLeast(_positionMs.value)
            loadAndPlayInternal(song, pos, forceRefresh = false)
        }
    }

    fun setAutoplayEnabled(enabled: Boolean) {
        prefs.autoplayEnabled = enabled
        _state.value = _state.value.copy(autoplayEnabled = enabled)
    }

    // --- A-B Loop & Bookmarks ---
    fun setLoopPointA(ms: Long = _positionMs.value) {
        _state.value = _state.value.copy(loopStartMs = ms.coerceAtLeast(0L), loopEndMs = null)
    }

    fun setLoopPointB(ms: Long = _positionMs.value) {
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
        val pos = _positionMs.value.coerceAtLeast(0L)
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
        startTicker()
    }

    fun extendSleepTimer(extraMinutes: Int = 5) {
        val base = _state.value.sleepTimerEndMs?.coerceAtLeast(System.currentTimeMillis())
            ?: System.currentTimeMillis()
        _state.value = _state.value.copy(
            sleepTimerEndMs = base + extraMinutes * 60_000L,
            stopAfterCurrentSong = false
        )
        startTicker()
    }

    fun setStopAfterCurrentSong(enabled: Boolean) {
        _state.value = _state.value.copy(
            stopAfterCurrentSong = enabled,
            sleepTimerEndMs = if (enabled) null else _state.value.sleepTimerEndMs
        )
    }

    fun cancelSleepTimer() {
        _state.value = _state.value.copy(sleepTimerEndMs = null, stopAfterCurrentSong = false)
        if (exoPlayer.isPlaying) exoPlayer.volume = 1.0f
    }

    // --- Internal Playback Pipeline ---
    private fun loadAndPlayInternal(
        song: Song,
        startPositionMs: Long,
        forceRefresh: Boolean,
        skipLossless: Boolean = false,
        force16BitLossless: Boolean = false
    ) {
        loadJob?.cancel()
        fadeJob?.cancel()
        loadJob = scope.launch {
            try {
                ensureSessionBound()
                activeStream = null
                activeWasLosslessDash = false
                activeWasLossless16 = false
                activeUsedHlsFallback = false

                // Gentle suspending fade-out THEN clean stop (zero lingering 8% old audio!)
                if (exoPlayer.isPlaying) {
                    suspendFadeOut(from = exoPlayer.volume, durationMs = 170L)
                    exoPlayer.stop()
                    exoPlayer.volume = 1.0f
                }

                val desiredTier = _state.value.qualityTier
                val effectiveTier = effectiveQualityTier()

                // 1. Check Offline Download or Quality-Matched Smart Audio Cache (0s instant playback!)
                val localFile: File? = withContext(Dispatchers.IO) {
                    song.localFilePath?.let { File(it) }?.takeIf { it.exists() && it.length() > 8192L }
                        ?: cache.getOfflineFile(song.videoId)
                        ?: cache.getCachedFile(song.videoId, minTier = effectiveTier)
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

                if (_state.value.offlineMode) {
                    exoPlayer.volume = 1.0f
                    _state.value = _state.value.copy(
                        isLoading = false,
                        errorMessage = "Mode Offline aktif. Lagu ini belum diunduh."
                    )
                    return@launch
                }

                // 2. Network resolution: Lossless FLAC -> YT Music Adaptive/Selected
                var resolved: ResolvedAudioStream? = null

                if (desiredTier == AudioQualityTier.LOSSLESS && !skipLossless) {
                    val wantHiRes = _state.value.hiRes24Bit && !force16BitLossless
                    resolved = lossless.resolveLossless(song, preferHiRes = wantHiRes)
                    if (resolved != null) {
                        activeWasLosslessDash = resolved.isDashManifest
                        activeWasLossless16 = !resolved.isDashManifest
                    }
                }

                if (resolved == null) {
                    val ytTier = if (desiredTier == AudioQualityTier.LOSSLESS) AudioQualityTier.HIGH else effectiveTier
                    resolved = ytMusic.resolveStream(
                        videoId = song.videoId,
                        qualityTier = ytTier,
                        forceRefresh = forceRefresh
                    )
                }

                if (resolved == null) {
                    exoPlayer.volume = 1.0f
                    _state.value = _state.value.copy(
                        isLoading = false,
                        errorMessage = "Gagal memuat audio lagu ini. Periksa koneksi lalu coba lagi."
                    )
                    return@launch
                }

                activeStream = resolved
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

                // Background Smart Cache for instant future replay
                if (!resolved.isDashManifest && !resolved.url.contains(".m3u8")) {
                    val streamSnap = resolved
                    val tierSnap = if (resolved.isLossless) AudioQualityTier.LOSSLESS else effectiveTier
                    scope.launch(Dispatchers.IO) {
                        cache.cacheTrackInBackground(song.videoId, streamSnap, tierSnap)
                    }
                }
            } catch (ce: CancellationException) {
                exoPlayer.volume = 1.0f
                throw ce
            } catch (_: Throwable) {
                exoPlayer.volume = 1.0f
                _state.value = _state.value.copy(
                    isLoading = false,
                    errorMessage = "Terjadi kendala saat menyiapkan audio. Ketuk putar untuk coba lagi."
                )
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

        exoPlayer.playbackParameters = PlaybackParameters(_state.value.playbackSpeed, _state.value.playbackPitch)
        exoPlayer.setMediaSource(mediaSource)
        if (startPositionMs > 0L) exoPlayer.seekTo(startPositionMs)
        pendingFadeInOnReady = true
        exoPlayer.volume = 0.12f
        exoPlayer.prepare()
        exoPlayer.playWhenReady = true
        armVolumeWatchdog()
    }

    private suspend fun suspendFadeOut(from: Float, durationMs: Long) {
        val startVol = from.coerceIn(0.05f, 1.0f)
        val steps = 6
        val stepDelay = (durationMs / steps).coerceAtLeast(16L)
        for (i in 1..steps) {
            val t = i.toFloat() / steps.toFloat()
            exoPlayer.volume = (startVol * (1f - t)).coerceIn(0.02f, 1f)
            delay(stepDelay)
        }
    }

    private fun runSmoothVolumeFade(from: Float, to: Float, durationMs: Long) {
        fadeJob?.cancel()
        fadeJob = scope.launch {
            try {
                val steps = 8
                val stepDelay = (durationMs / steps).coerceAtLeast(16L)
                for (i in 1..steps) {
                    val t = i.toFloat() / steps.toFloat()
                    val eased = t * t * (3f - 2f * t)
                    exoPlayer.volume = (from + (to - from) * eased).coerceIn(0f, 1f)
                    delay(stepDelay)
                }
                exoPlayer.volume = to.coerceIn(0f, 1f)
            } catch (ce: CancellationException) {
                exoPlayer.volume = 1.0f
                throw ce
            }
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

    private fun handlePlaybackError(error: PlaybackException) {
        val song = _state.value.currentSong ?: return
        val resumePos = exoPlayer.currentPosition.coerceAtLeast(_positionMs.value)

        // Cascade 1: 24-bit Lossless DASH failed -> evict & retry 16-bit FLAC
        if (activeWasLosslessDash) {
            activeWasLosslessDash = false
            lossless.invalidateTrack(song.videoId)
            loadAndPlayInternal(song, resumePos, forceRefresh = true, skipLossless = false, force16BitLossless = true)
            return
        }

        // Cascade 2: 16-bit Lossless failed -> fall back cleanly to YT Music HIGH
        if (activeWasLossless16) {
            activeWasLossless16 = false
            lossless.invalidateTrack(song.videoId)
            loadAndPlayInternal(song, resumePos, forceRefresh = true, skipLossless = true)
            return
        }

        // Cascade 3: Direct YT googlevideo stream failed -> use HLS fallback URL if present
        val hls = activeStream?.hlsFallbackUrl
        if (!activeUsedHlsFallback && !hls.isNullOrBlank()) {
            activeUsedHlsFallback = true
            startExoWithMediaItem(
                song = song,
                uri = Uri.parse(hls),
                headers = activeStream?.headers ?: emptyMap(),
                isDash = false,
                isHls = true,
                startPositionMs = resumePos,
                formatLabel = "HLS • STABIL",
                isLossless = false
            )
            return
        }

        // Cascade 4: Refresh YT stream once
        if (retryCount < 1) {
            retryCount++
            ytMusic.invalidateStream(song.videoId)
            loadAndPlayInternal(song, resumePos, forceRefresh = true, skipLossless = true)
        } else {
            retryCount = 0
            exoPlayer.volume = 1.0f
            _state.value = _state.value.copy(
                isLoading = false,
                errorMessage = "Pemutaran gagal (${error.errorCodeName}). Ketuk putar untuk coba lagi."
            )
        }
    }

    private fun prefetchNextInBackground() {
        val st = _state.value
        if (st.offlineMode) return
        val nextSong = st.queue.getOrNull(st.currentIndex + 1) ?: return
        prefetchJob?.cancel()
        prefetchJob = scope.launch(Dispatchers.IO) {
            delay(2500L)
            if (cache.getOfflineFile(nextSong.videoId) != null) return@launch
            val tier = effectiveQualityTier()
            if (st.qualityTier == AudioQualityTier.LOSSLESS) {
                lossless.resolveLossless(nextSong, preferHiRes = st.hiRes24Bit)
                    ?: ytMusic.resolveStream(nextSong.videoId, qualityTier = AudioQualityTier.HIGH, forceRefresh = false)
            } else {
                ytMusic.resolveStream(nextSong.videoId, qualityTier = tier, forceRefresh = false)
            }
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

    private fun flushListenLog(resetRetry: Boolean = true) {
        val now = System.currentTimeMillis()
        if (listenStartMs > 0L) {
            accumulatedListenMs += (now - listenStartMs).coerceAtLeast(0L)
            listenStartMs = 0L
        }
        val listenedSec = (accumulatedListenMs / 1000L).toInt()
        accumulatedListenMs = 0L
        if (resetRetry) retryCount = 0
        val song = _state.value.currentSong ?: return
        if (listenedSec >= 15) {
            scope.launch { rapotDb.logListen(song, listenedSec) }
        }
    }
}
