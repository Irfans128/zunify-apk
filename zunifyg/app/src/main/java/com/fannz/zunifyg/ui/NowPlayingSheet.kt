package com.fannz.zunifyg.ui

import android.content.Context
import android.graphics.Typeface
import android.view.LayoutInflater
import android.view.View
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.ProgressBar
import android.widget.SeekBar
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.fannz.zunifyg.R
import com.fannz.zunifyg.data.ImageLoader
import com.fannz.zunifyg.model.LiteSong
import com.fannz.zunifyg.model.PlaybackSnapshot
import com.fannz.zunifyg.model.QualityTier
import com.fannz.zunifyg.player.MusicEngine
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

class NowPlayingSheet(
    private val context: Context,
    private val onAddToPlaylist: (LiteSong) -> Unit
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var showQueue = false
    private var isDraggingSeek = false
    private var holdSeekUntilMs = 0L
    private var lastArtworkUrl: String? = null

    fun show() {
        if (MusicEngine.state.value.currentSong == null) return
        val dialog = BottomSheetDialog(context, R.style.Theme_ZunifyG_BottomSheet)
        val view = LayoutInflater.from(context).inflate(R.layout.sheet_now_playing, null)
        dialog.setContentView(view)
        dialog.behavior.state = BottomSheetBehavior.STATE_EXPANDED
        dialog.behavior.skipCollapsed = true

        val ivArt: ImageView = view.findViewById(R.id.ivSheetArt)
        ivArt.clipToOutline = true
        val tvTitle: TextView = view.findViewById(R.id.tvSheetTitle)
        val tvArtist: TextView = view.findViewById(R.id.tvSheetArtist)
        val dotMix: View = view.findViewById(R.id.dotSheetMix)
        val tvMeta: TextView = view.findViewById(R.id.tvSheetMeta)
        val btnDl: ImageButton = view.findViewById(R.id.btnSheetDownload)
        val pbDl: ProgressBar = view.findViewById(R.id.pbSheetDownload)
        val btnAddPl: ImageButton = view.findViewById(R.id.btnSheetAddPlaylist)

        val seekBar: SeekBar = view.findViewById(R.id.seekBar)
        val tvPos: TextView = view.findViewById(R.id.tvPos)
        val tvDur: TextView = view.findViewById(R.id.tvDur)

        val btnRepeat: ImageButton = view.findViewById(R.id.btnRepeat)
        val btnPrev: ImageButton = view.findViewById(R.id.btnPrev)
        val btnPlayPause: ImageButton = view.findViewById(R.id.btnPlayPause)
        val pbPlay: ProgressBar = view.findViewById(R.id.pbSheetPlay)
        val btnNext: ImageButton = view.findViewById(R.id.btnNext)
        val btnAutoRadio: ImageButton = view.findViewById(R.id.btnAutoRadio)

        val ivVolIcon: ImageView = view.findViewById(R.id.ivVolIcon)
        val tvVolPercent: TextView = view.findViewById(R.id.tvVolPercent)
        val seekVolume: SeekBar = view.findViewById(R.id.seekVolume)
        val btnVol25: TextView = view.findViewById(R.id.btnVol25)
        val btnVol50: TextView = view.findViewById(R.id.btnVol50)
        val btnVol100: TextView = view.findViewById(R.id.btnVol100)

        val btnTierLow: TextView = view.findViewById(R.id.btnTierLow)
        val btnTierStd: TextView = view.findViewById(R.id.btnTierStandard)
        val btnTierHigh: TextView = view.findViewById(R.id.btnTierHigh)

        val btnToggleQueue: View = view.findViewById(R.id.btnToggleQueue)
        val tvQueueHeader: TextView = view.findViewById(R.id.tvQueueHeader)
        val ivQueueChevron: ImageView = view.findViewById(R.id.ivQueueChevron)
        val rvQueue: RecyclerView = view.findViewById(R.id.rvQueue)

        val queueAdapter = QueueAdapter(
            onSelect = { MusicEngine.playAtIndex(it) },
            onRemove = { MusicEngine.removeFromQueue(it) }
        )
        rvQueue.layoutManager = LinearLayoutManager(context)
        rvQueue.adapter = queueAdapter

        // Click listeners
        btnAddPl.setOnClickListener {
            MusicEngine.state.value.currentSong?.let { onAddToPlaylist(it) }
        }
        btnRepeat.setOnClickListener { MusicEngine.cycleRepeatMode() }
        btnPrev.setOnClickListener { MusicEngine.playPrevious() }
        btnPlayPause.setOnClickListener { MusicEngine.togglePlayPause() }
        btnNext.setOnClickListener { MusicEngine.playNext(userInitiated = true) }
        btnAutoRadio.setOnClickListener { MusicEngine.toggleAutoRadio() }

        btnTierLow.setOnClickListener { MusicEngine.setQualityTier(QualityTier.LOW) }
        btnTierStd.setOnClickListener { MusicEngine.setQualityTier(QualityTier.STANDARD) }
        btnTierHigh.setOnClickListener { MusicEngine.setQualityTier(QualityTier.HIGH) }

        btnVol25.setOnClickListener { MusicEngine.setMusicVolume(0.25f, persist = true) }
        btnVol50.setOnClickListener { MusicEngine.setMusicVolume(0.50f, persist = true) }
        btnVol100.setOnClickListener { MusicEngine.setMusicVolume(1.00f, persist = true) }

        btnToggleQueue.setOnClickListener {
            showQueue = !showQueue
            rvQueue.visibility = if (showQueue) View.VISIBLE else View.GONE
            ivQueueChevron.setImageResource(
                if (showQueue) R.drawable.ic_expand_more else R.drawable.ic_expand_less
            )
        }

        // Zero-snapback SeekBar
        seekBar.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onStartTrackingTouch(sb: SeekBar?) {
                isDraggingSeek = true
            }

            override fun onProgressChanged(sb: SeekBar?, progress: Int, fromUser: Boolean) {
                if (fromUser) {
                    val dur = MusicEngine.currentDurationMs().coerceAtLeast(1000L)
                    val target = (dur * progress) / 1000L
                    tvPos.text = formatMs(target)
                }
            }

            override fun onStopTrackingTouch(sb: SeekBar?) {
                val dur = MusicEngine.currentDurationMs().coerceAtLeast(1000L)
                val target = (dur * (sb?.progress ?: 0)) / 1000L
                MusicEngine.seek(target)
                holdSeekUntilMs = System.currentTimeMillis() + 350L
                isDraggingSeek = false
            }
        })

        // Independent Volume SeekBar
        seekVolume.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onStartTrackingTouch(sb: SeekBar?) {}
            override fun onProgressChanged(sb: SeekBar?, progress: Int, fromUser: Boolean) {
                if (fromUser) {
                    MusicEngine.setMusicVolume(progress / 100f, persist = false)
                }
            }
            override fun onStopTrackingTouch(sb: SeekBar?) {
                val v = (sb?.progress ?: 100) / 100f
                MusicEngine.setMusicVolume(v, persist = true)
            }
        })

        val accent = ContextCompat.getColor(context, R.color.accent)
        val primary = ContextCompat.getColor(context, R.color.text_primary)
        val sub = ContextCompat.getColor(context, R.color.text_sub)

        fun renderVolume(vol: Float) {
            val pct = (vol * 100f).toInt().coerceIn(0, 100)
            if (seekVolume.progress != pct) seekVolume.progress = pct
            tvVolPercent.text = "$pct%"
            ivVolIcon.setImageResource(
                when {
                    pct == 0 -> R.drawable.ic_volume_off
                    pct < 50 -> R.drawable.ic_volume_down
                    else -> R.drawable.ic_volume_up
                }
            )
            fun stylePreset(tv: TextView, target: Int) {
                val active = kotlin.math.abs(pct - target) <= 2
                tv.setBackgroundResource(
                    if (active) R.drawable.bg_surface_raised_8 else R.drawable.bg_surface_12
                )
                tv.setTextColor(if (active) accent else sub)
                tv.setTypeface(null, if (active) Typeface.BOLD else Typeface.NORMAL)
            }
            stylePreset(btnVol25, 25)
            stylePreset(btnVol50, 50)
            stylePreset(btnVol100, 100)
        }

        fun renderDownload(snap: PlaybackSnapshot, progMap: Map<String, Float>) {
            val song = snap.currentSong ?: return
            val isDl = snap.isDownloaded(song.videoId)
            val prog = progMap[song.videoId]
            if (prog != null) {
                btnDl.visibility = View.GONE
                pbDl.visibility = View.VISIBLE
                pbDl.setOnClickListener { MusicEngine.cancelDownload(song.videoId) }
            } else {
                pbDl.visibility = View.GONE
                btnDl.visibility = View.VISIBLE
                btnDl.setImageResource(
                    if (isDl) R.drawable.ic_download_done else R.drawable.ic_download
                )
                btnDl.setColorFilter(if (isDl) accent else primary)
                btnDl.setOnClickListener {
                    if (!isDl) MusicEngine.downloadSong(song)
                }
            }
        }

        fun renderState(snap: PlaybackSnapshot) {
            val song = snap.currentSong
            if (song == null) {
                dialog.dismiss()
                return
            }
            if (lastArtworkUrl != song.thumbnailUrl) {
                lastArtworkUrl = song.thumbnailUrl
                ImageLoader.load(ivArt, song.thumbnailUrl, 180)
            }
            tvTitle.text = song.title
            tvArtist.text = song.artist
            dotMix.visibility = if (snap.gameMixMode) View.VISIBLE else View.GONE
            val isDl = snap.isDownloaded(song.videoId)
            tvMeta.text = if (isDl) {
                "Offline · 0 kuota"
            } else {
                "${snap.activeBitrateKbps} kbps · ${snap.qualityTier.fullLabel}"
            }

            if (snap.isLoading) {
                btnPlayPause.visibility = View.GONE
                pbPlay.visibility = View.VISIBLE
            } else {
                pbPlay.visibility = View.GONE
                btnPlayPause.visibility = View.VISIBLE
                btnPlayPause.setImageResource(
                    if (snap.isPlaying) R.drawable.ic_pause else R.drawable.ic_play
                )
            }

            btnRepeat.setImageResource(
                if (snap.repeatMode == 2) R.drawable.ic_repeat_one else R.drawable.ic_repeat
            )
            btnRepeat.setColorFilter(if (snap.repeatMode == 0) sub else accent)
            btnAutoRadio.setColorFilter(if (snap.autoRadioEnabled) accent else sub)

            fun styleTier(tv: TextView, selected: Boolean) {
                if (selected) {
                    tv.setBackgroundResource(R.drawable.bg_surface_raised_8)
                    tv.setTextColor(primary)
                    tv.setTypeface(null, Typeface.BOLD)
                } else {
                    tv.background = null
                    tv.setTextColor(sub)
                    tv.setTypeface(null, Typeface.NORMAL)
                }
            }
            styleTier(btnTierLow, snap.qualityTier == QualityTier.LOW)
            styleTier(btnTierStd, snap.qualityTier == QualityTier.STANDARD)
            styleTier(btnTierHigh, snap.qualityTier == QualityTier.HIGH)

            tvQueueHeader.text = if (snap.isFetchingRadio) {
                "Menyiapkan antrean berikutnya..."
            } else {
                "Antrean (${snap.queue.size} lagu)"
            }
            queueAdapter.submit(snap.queue, snap.currentIndex)
            renderDownload(snap, MusicEngine.downloadProgress.value)
        }

        // Collect flows while sheet is open
        scope.launch { MusicEngine.state.collect { renderState(it) } }
        scope.launch {
            MusicEngine.downloadProgress.collect { prog ->
                renderDownload(MusicEngine.state.value, prog)
            }
        }
        scope.launch { MusicEngine.musicVolume.collect { renderVolume(it) } }
        scope.launch {
            while (isActive) {
                val dur = MusicEngine.currentDurationMs().coerceAtLeast(1000L)
                tvDur.text = formatMs(dur)
                if (!isDraggingSeek && System.currentTimeMillis() > holdSeekUntilMs) {
                    val pos = MusicEngine.currentPositionMs().coerceIn(0L, dur)
                    tvPos.text = formatMs(pos)
                    seekBar.progress = ((pos * 1000L) / dur).toInt().coerceIn(0, 1000)
                }
                delay(400L)
            }
        }

        dialog.setOnDismissListener { scope.cancel() }
        dialog.show()
    }

    private fun formatMs(ms: Long): String {
        val total = (ms / 1000L).coerceIn(0L, 86400L)
        return "${total / 60}:${(total % 60).toString().padStart(2, '0')}"
    }
}
