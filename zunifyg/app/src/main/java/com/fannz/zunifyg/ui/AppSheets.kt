package com.fannz.zunifyg.ui

import android.content.Context
import android.content.res.ColorStateList
import android.view.LayoutInflater
import android.view.View
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.widget.SwitchCompat
import androidx.core.content.ContextCompat
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.fannz.zunifyg.R
import com.fannz.zunifyg.model.LiteSong
import com.fannz.zunifyg.model.QualityTier
import com.fannz.zunifyg.player.MusicEngine
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

object AppSheets {

    fun showAudioSettings(context: Context) {
        val dialog = BottomSheetDialog(context, R.style.Theme_ZunifyG_BottomSheet)
        val view = LayoutInflater.from(context).inflate(R.layout.sheet_audio_settings, null)
        dialog.setContentView(view)
        dialog.behavior.state = BottomSheetBehavior.STATE_EXPANDED
        dialog.behavior.skipCollapsed = true

        val optLow: View = view.findViewById(R.id.optQualityLow)
        val optStd: View = view.findViewById(R.id.optQualityStd)
        val optHigh: View = view.findViewById(R.id.optQualityHigh)
        val ckLow: ImageView = view.findViewById(R.id.ivCheckLow)
        val ckStd: ImageView = view.findViewById(R.id.ivCheckStd)
        val ckHigh: ImageView = view.findViewById(R.id.ivCheckHigh)
        val swGameMix: SwitchCompat = view.findViewById(R.id.swGameMix)
        val swAutoRadio: SwitchCompat = view.findViewById(R.id.swAutoRadio)

        styleSwitch(context, swGameMix)
        styleSwitch(context, swAutoRadio)

        optLow.setOnClickListener {
            MusicEngine.setQualityTier(QualityTier.LOW)
            dialog.dismiss()
        }
        optStd.setOnClickListener {
            MusicEngine.setQualityTier(QualityTier.STANDARD)
            dialog.dismiss()
        }
        optHigh.setOnClickListener {
            MusicEngine.setQualityTier(QualityTier.HIGH)
            dialog.dismiss()
        }

        var updating = false
        swGameMix.setOnCheckedChangeListener { _, _ ->
            if (!updating) MusicEngine.toggleGameMixMode()
        }
        swAutoRadio.setOnCheckedChangeListener { _, _ ->
            if (!updating) MusicEngine.toggleAutoRadio()
        }

        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        scope.launch {
            MusicEngine.state.collect { snap ->
                updating = true
                optLow.setBackgroundResource(
                    if (snap.qualityTier == QualityTier.LOW) R.drawable.bg_surface_raised_12 else 0
                )
                optStd.setBackgroundResource(
                    if (snap.qualityTier == QualityTier.STANDARD) R.drawable.bg_surface_raised_12 else 0
                )
                optHigh.setBackgroundResource(
                    if (snap.qualityTier == QualityTier.HIGH) R.drawable.bg_surface_raised_12 else 0
                )
                ckLow.visibility = if (snap.qualityTier == QualityTier.LOW) View.VISIBLE else View.INVISIBLE
                ckStd.visibility = if (snap.qualityTier == QualityTier.STANDARD) View.VISIBLE else View.INVISIBLE
                ckHigh.visibility = if (snap.qualityTier == QualityTier.HIGH) View.VISIBLE else View.INVISIBLE
                if (swGameMix.isChecked != snap.gameMixMode) swGameMix.isChecked = snap.gameMixMode
                if (swAutoRadio.isChecked != snap.autoRadioEnabled) swAutoRadio.isChecked = snap.autoRadioEnabled
                updating = false
            }
        }
        dialog.setOnDismissListener { scope.cancel() }
        dialog.show()
    }

    private fun styleSwitch(context: Context, sw: SwitchCompat) {
        val accent = ContextCompat.getColor(context, R.color.accent)
        val raised = ContextCompat.getColor(context, R.color.surface_raised)
        val black = ContextCompat.getColor(context, R.color.black)
        val sub = ContextCompat.getColor(context, R.color.text_sub)
        val states = arrayOf(intArrayOf(android.R.attr.state_checked), intArrayOf())
        sw.trackTintList = ColorStateList(states, intArrayOf(accent, raised))
        sw.thumbTintList = ColorStateList(states, intArrayOf(black, sub))
    }

    fun showOfflineSheet(context: Context, onToast: (String) -> Unit) {
        val dialog = BottomSheetDialog(context, R.style.Theme_ZunifyG_BottomSheet)
        val view = LayoutInflater.from(context).inflate(R.layout.sheet_list, null)
        dialog.setContentView(view)
        dialog.behavior.state = BottomSheetBehavior.STATE_EXPANDED
        dialog.behavior.skipCollapsed = true

        val tvTitle: TextView = view.findViewById(R.id.tvListSheetTitle)
        val tvSub: TextView = view.findViewById(R.id.tvListSheetSub)
        val btnPlay: View = view.findViewById(R.id.btnListSheetPlay)
        val tvEmpty: TextView = view.findViewById(R.id.tvListSheetEmpty)
        val rv: RecyclerView = view.findViewById(R.id.rvListSheet)

        tvTitle.text = "Lagu Offline"
        tvEmpty.text = "Belum ada lagu tersimpan.\nUnduh lagu lewat ikon panah di daftar pencarian."

        val adapter = SongAdapter(
            showAddToPlaylist = false,
            trailingIconRes = R.drawable.ic_delete,
            onSongClick = { song ->
                val list = MusicEngine.state.value.downloadedSongs
                MusicEngine.playSong(song, queueList = list)
            },
            onDownloadClick = {},
            onCancelDownloadClick = {},
            onTrailingClick = { song ->
                showConfirmDelete(
                    context = context,
                    title = "Hapus lagu offline?",
                    message = "\"${song.title}\" akan dihapus dari penyimpanan HP."
                ) {
                    MusicEngine.deleteDownload(song.videoId)
                    onToast("Lagu offline dihapus")
                }
            }
        )
        rv.layoutManager = LinearLayoutManager(context)
        rv.adapter = adapter

        btnPlay.setOnClickListener {
            val list = MusicEngine.state.value.downloadedSongs
            if (list.isNotEmpty()) {
                MusicEngine.playSong(list.first(), queueList = list)
                dialog.dismiss()
            }
        }

        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        scope.launch {
            MusicEngine.state.collect { snap ->
                val songs = snap.downloadedSongs
                tvSub.text = "${songs.size} lagu · putar tanpa kuota"
                btnPlay.visibility = if (songs.isNotEmpty()) View.VISIBLE else View.GONE
                tvEmpty.visibility = if (songs.isEmpty()) View.VISIBLE else View.GONE
                rv.visibility = if (songs.isEmpty()) View.GONE else View.VISIBLE
                adapter.submitSongs(songs)
                adapter.updatePlaybackMeta(snap.currentSong?.videoId, snap.downloadedIds)
            }
        }
        dialog.setOnDismissListener { scope.cancel() }
        dialog.show()
    }

    fun showPlaylistDetailSheet(context: Context, playlistId: String) {
        val dialog = BottomSheetDialog(context, R.style.Theme_ZunifyG_BottomSheet)
        val view = LayoutInflater.from(context).inflate(R.layout.sheet_list, null)
        dialog.setContentView(view)
        dialog.behavior.state = BottomSheetBehavior.STATE_EXPANDED
        dialog.behavior.skipCollapsed = true

        val tvTitle: TextView = view.findViewById(R.id.tvListSheetTitle)
        val tvSub: TextView = view.findViewById(R.id.tvListSheetSub)
        val btnPlay: View = view.findViewById(R.id.btnListSheetPlay)
        val tvEmpty: TextView = view.findViewById(R.id.tvListSheetEmpty)
        val rv: RecyclerView = view.findViewById(R.id.rvListSheet)

        tvEmpty.text = "Playlist masih kosong.\nCari lagu lalu tap ikon \"+\" untuk menambahkan."

        val adapter = SongAdapter(
            showAddToPlaylist = false,
            trailingIconRes = R.drawable.ic_remove,
            onSongClick = { song ->
                val pl = MusicEngine.state.value.playlists.firstOrNull { it.id == playlistId }
                if (pl != null) MusicEngine.playSong(song, queueList = pl.songs)
            },
            onDownloadClick = {},
            onCancelDownloadClick = {},
            onTrailingClick = { song ->
                MusicEngine.removeSongFromPlaylist(playlistId, song.videoId)
            }
        )
        rv.layoutManager = LinearLayoutManager(context)
        rv.adapter = adapter

        btnPlay.setOnClickListener {
            val pl = MusicEngine.state.value.playlists.firstOrNull { it.id == playlistId }
            if (pl != null && pl.songs.isNotEmpty()) {
                MusicEngine.playSong(pl.songs.first(), queueList = pl.songs)
                dialog.dismiss()
            }
        }

        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        scope.launch {
            MusicEngine.state.collect { snap ->
                val pl = snap.playlists.firstOrNull { it.id == playlistId }
                if (pl == null) {
                    dialog.dismiss()
                    return@collect
                }
                tvTitle.text = pl.name
                tvSub.text = "${pl.songs.size} lagu"
                btnPlay.visibility = if (pl.songs.isNotEmpty()) View.VISIBLE else View.GONE
                tvEmpty.visibility = if (pl.songs.isEmpty()) View.VISIBLE else View.GONE
                rv.visibility = if (pl.songs.isEmpty()) View.GONE else View.VISIBLE
                adapter.submitSongs(pl.songs)
                adapter.updatePlaybackMeta(snap.currentSong?.videoId, snap.downloadedIds)
            }
        }
        dialog.setOnDismissListener { scope.cancel() }
        dialog.show()
    }

    fun showAddToPlaylistSheet(context: Context, song: LiteSong, onToast: (String) -> Unit) {
        val dialog = BottomSheetDialog(context, R.style.Theme_ZunifyG_BottomSheet)
        val view = LayoutInflater.from(context).inflate(R.layout.sheet_add_playlist, null)
        dialog.setContentView(view)

        val btnNew: View = view.findViewById(R.id.btnAddNewPlaylist)
        val tvEmpty: View = view.findViewById(R.id.tvAddPlaylistEmpty)
        val rv: RecyclerView = view.findViewById(R.id.rvAddPlaylists)

        val adapter = AddPlaylistAdapter(song.videoId) { pl ->
            val ok = MusicEngine.addSongToPlaylist(pl.id, song)
            dialog.dismiss()
            onToast(if (ok) "Ditambahkan ke \"${pl.name}\"" else "Sudah ada di \"${pl.name}\"")
        }
        rv.layoutManager = LinearLayoutManager(context)
        rv.adapter = adapter

        btnNew.setOnClickListener {
            dialog.dismiss()
            showCreatePlaylistDialog(context, songToAdd = song, onToast = onToast)
        }

        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        scope.launch {
            MusicEngine.state.collect { snap ->
                val list = snap.playlists
                tvEmpty.visibility = if (list.isEmpty()) View.VISIBLE else View.GONE
                rv.visibility = if (list.isEmpty()) View.GONE else View.VISIBLE
                adapter.submit(list)
            }
        }
        dialog.setOnDismissListener { scope.cancel() }
        dialog.show()
    }

    fun showCreatePlaylistDialog(
        context: Context,
        songToAdd: LiteSong? = null,
        onToast: ((String) -> Unit)? = null
    ) {
        val pad = (16 * context.resources.displayMetrics.density).toInt()
        val container = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(pad, pad / 2, pad, 0)
        }
        val input = EditText(context).apply {
            hint = "Contoh: Push Rank"
            setTextColor(ContextCompat.getColor(context, R.color.text_primary))
            setHintTextColor(ContextCompat.getColor(context, R.color.text_sub))
            setBackgroundResource(R.drawable.bg_surface_raised_10)
            setPadding(pad, (pad * 0.75).toInt(), pad, (pad * 0.75).toInt())
            isSingleLine = true
            imeOptions = EditorInfo.IME_ACTION_DONE
        }
        container.addView(input)

        val dlg = AlertDialog.Builder(context)
            .setTitle("Playlist Baru")
            .setView(container)
            .setNegativeButton("Batal", null)
            .setPositiveButton("Buat", null)
            .create()

        dlg.setOnShowListener {
            dlg.window?.setBackgroundDrawableResource(R.drawable.bg_surface_14)
            dlg.getButton(AlertDialog.BUTTON_NEGATIVE)
                ?.setTextColor(ContextCompat.getColor(context, R.color.text_sub))
            val okBtn = dlg.getButton(AlertDialog.BUTTON_POSITIVE)
            okBtn?.setTextColor(ContextCompat.getColor(context, R.color.accent))
            fun submit() {
                val name = input.text.toString().trim()
                if (name.isEmpty()) return
                val created = MusicEngine.createPlaylist(name)
                if (created != null && songToAdd != null) {
                    MusicEngine.addSongToPlaylist(created.id, songToAdd)
                    onToast?.invoke("Disimpan ke \"$name\"")
                }
                dlg.dismiss()
            }
            okBtn?.setOnClickListener { submit() }
            input.setOnEditorActionListener { _, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_DONE) {
                    submit()
                    true
                } else false
            }
            input.requestFocus()
        }
        dlg.show()
    }

    fun showConfirmDelete(
        context: Context,
        title: String,
        message: String,
        onConfirm: () -> Unit
    ) {
        val dlg = AlertDialog.Builder(context)
            .setTitle(title)
            .setMessage(message)
            .setNegativeButton("Batal", null)
            .setPositiveButton("Hapus") { _, _ -> onConfirm() }
            .create()
        dlg.setOnShowListener {
            dlg.window?.setBackgroundDrawableResource(R.drawable.bg_surface_14)
            dlg.getButton(AlertDialog.BUTTON_NEGATIVE)
                ?.setTextColor(ContextCompat.getColor(context, R.color.text_sub))
            dlg.getButton(AlertDialog.BUTTON_POSITIVE)
                ?.setTextColor(ContextCompat.getColor(context, R.color.danger))
        }
        dlg.show()
    }
}
