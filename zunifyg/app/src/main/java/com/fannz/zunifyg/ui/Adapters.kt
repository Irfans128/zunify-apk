package com.fannz.zunifyg.ui

import android.graphics.Typeface
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.ProgressBar
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.recyclerview.widget.RecyclerView
import com.fannz.zunifyg.R
import com.fannz.zunifyg.data.ImageLoader
import com.fannz.zunifyg.model.LitePlaylist
import com.fannz.zunifyg.model.LiteSong

class SongAdapter(
    private val showAddToPlaylist: Boolean = true,
    private val trailingIconRes: Int? = null,
    private val onSongClick: (LiteSong) -> Unit,
    private val onDownloadClick: (LiteSong) -> Unit,
    private val onCancelDownloadClick: (LiteSong) -> Unit,
    private val onAddPlaylistClick: ((LiteSong) -> Unit)? = null,
    private val onTrailingClick: ((LiteSong) -> Unit)? = null
) : RecyclerView.Adapter<SongAdapter.VH>() {

    private var items: List<LiteSong> = emptyList()
    private var activeVideoId: String? = null
    private var downloadedIds: Set<String> = emptySet()
    private var downloadProgress: Map<String, Float> = emptyMap()

    fun submitSongs(list: List<LiteSong>) {
        items = list
        notifyDataSetChanged()
    }

    fun updatePlaybackMeta(activeId: String?, dlIds: Set<String>) {
        if (activeVideoId == activeId && downloadedIds == dlIds) return
        val oldActive = activeVideoId
        val oldDl = downloadedIds
        activeVideoId = activeId
        downloadedIds = dlIds
        for (i in items.indices) {
            val vid = items[i].videoId
            if (vid == oldActive || vid == activeId || (vid in oldDl) != (vid in dlIds)) {
                notifyItemChanged(i, PAYLOAD_STATE)
            }
        }
    }

    fun updateDownloadProgress(prog: Map<String, Float>) {
        val old = downloadProgress
        if (old == prog) return
        downloadProgress = prog
        for (i in items.indices) {
            val vid = items[i].videoId
            if (old[vid] != prog[vid]) {
                notifyItemChanged(i, PAYLOAD_STATE)
            }
        }
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val v = LayoutInflater.from(parent.context).inflate(R.layout.item_song, parent, false)
        return VH(v)
    }

    override fun getItemCount(): Int = items.size

    override fun onBindViewHolder(holder: VH, position: Int) {
        holder.bindFull(items[position])
    }

    override fun onBindViewHolder(holder: VH, position: Int, payloads: MutableList<Any>) {
        if (payloads.contains(PAYLOAD_STATE)) {
            holder.bindState(items[position])
        } else {
            holder.bindFull(items[position])
        }
    }

    inner class VH(view: View) : RecyclerView.ViewHolder(view) {
        private val ivArt: ImageView = view.findViewById(R.id.ivSongArt)
        private val tvTitle: TextView = view.findViewById(R.id.tvSongTitle)
        private val ivOffline: ImageView = view.findViewById(R.id.ivOfflineBadge)
        private val tvMeta: TextView = view.findViewById(R.id.tvSongMeta)
        private val dlContainer: View = view.findViewById(R.id.dlContainer)
        private val btnDownload: ImageButton = view.findViewById(R.id.btnSongDownload)
        private val pbDownload: ProgressBar = view.findViewById(R.id.pbSongDownload)
        private val btnAddPl: ImageButton = view.findViewById(R.id.btnSongAddPlaylist)
        private val btnTrailing: ImageButton = view.findViewById(R.id.btnSongTrailing)

        init {
            ivArt.clipToOutline = true
        }

        fun bindFull(song: LiteSong) {
            ImageLoader.load(ivArt, song.thumbnailUrl, 120)
            tvTitle.text = song.title
            tvMeta.text = "${song.artist} · ${song.formattedDuration}"
            itemView.setOnClickListener { onSongClick(song) }

            if (trailingIconRes != null && onTrailingClick != null) {
                dlContainer.visibility = View.GONE
                btnAddPl.visibility = View.GONE
                btnTrailing.visibility = View.VISIBLE
                btnTrailing.setImageResource(trailingIconRes)
                btnTrailing.setOnClickListener { onTrailingClick.invoke(song) }
            } else {
                btnTrailing.visibility = View.GONE
                dlContainer.visibility = View.VISIBLE
                btnAddPl.visibility = if (showAddToPlaylist && onAddPlaylistClick != null) View.VISIBLE else View.GONE
                btnAddPl.setOnClickListener { onAddPlaylistClick?.invoke(song) }
            }

            bindState(song)
        }

        fun bindState(song: LiteSong) {
            val ctx = itemView.context
            val isActive = song.videoId == activeVideoId
            val isDl = song.videoId in downloadedIds
            val prog = downloadProgress[song.videoId]

            tvTitle.setTextColor(
                ContextCompat.getColor(ctx, if (isActive) R.color.accent else R.color.text_primary)
            )
            ivOffline.visibility = if (isDl) View.VISIBLE else View.GONE

            if (trailingIconRes == null) {
                if (prog != null) {
                    btnDownload.visibility = View.GONE
                    pbDownload.visibility = View.VISIBLE
                    dlContainer.setOnClickListener { onCancelDownloadClick(song) }
                } else {
                    pbDownload.visibility = View.GONE
                    btnDownload.visibility = View.VISIBLE
                    dlContainer.setOnClickListener(null)
                    btnDownload.setImageResource(
                        if (isDl) R.drawable.ic_download_done else R.drawable.ic_download
                    )
                    btnDownload.setColorFilter(
                        ContextCompat.getColor(ctx, if (isDl) R.color.accent else R.color.text_sub)
                    )
                    btnDownload.setOnClickListener {
                        if (!isDl) onDownloadClick(song)
                    }
                }
            }
        }
    }

    companion object {
        private const val PAYLOAD_STATE = "state"
    }
}

class SimpleTextAdapter(
    private val iconRes: Int,
    private val showRemove: Boolean,
    private val onClick: (String) -> Unit,
    private val onRemove: ((String) -> Unit)? = null
) : RecyclerView.Adapter<SimpleTextAdapter.VH>() {

    private var items: List<String> = emptyList()

    fun submit(list: List<String>) {
        items = list
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val v = LayoutInflater.from(parent.context).inflate(R.layout.item_text_row, parent, false)
        return VH(v)
    }

    override fun getItemCount(): Int = items.size

    override fun onBindViewHolder(holder: VH, position: Int) {
        val text = items[position]
        holder.ivIcon.setImageResource(iconRes)
        holder.tvText.text = text
        holder.itemView.setOnClickListener { onClick(text) }
        holder.btnRemove.visibility = if (showRemove && onRemove != null) View.VISIBLE else View.GONE
        holder.btnRemove.setOnClickListener { onRemove?.invoke(text) }
    }

    class VH(v: View) : RecyclerView.ViewHolder(v) {
        val ivIcon: ImageView = v.findViewById(R.id.ivRowIcon)
        val tvText: TextView = v.findViewById(R.id.tvRowText)
        val btnRemove: ImageButton = v.findViewById(R.id.btnRowRemove)
    }
}

class PlaylistAdapter(
    private val onOpen: (LitePlaylist) -> Unit,
    private val onPlay: (LitePlaylist) -> Unit,
    private val onDelete: (LitePlaylist) -> Unit
) : RecyclerView.Adapter<PlaylistAdapter.VH>() {

    private var items: List<LitePlaylist> = emptyList()

    fun submit(list: List<LitePlaylist>) {
        items = list
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val v = LayoutInflater.from(parent.context).inflate(R.layout.item_playlist, parent, false)
        return VH(v)
    }

    override fun getItemCount(): Int = items.size

    override fun onBindViewHolder(holder: VH, position: Int) {
        val pl = items[position]
        holder.tvName.text = pl.name
        holder.tvCount.text = "${pl.songs.size} lagu"
        holder.itemView.setOnClickListener { onOpen(pl) }
        holder.btnPlay.visibility = if (pl.songs.isNotEmpty()) View.VISIBLE else View.GONE
        holder.btnPlay.setOnClickListener { onPlay(pl) }
        holder.btnDelete.setOnClickListener { onDelete(pl) }
    }

    class VH(v: View) : RecyclerView.ViewHolder(v) {
        val tvName: TextView = v.findViewById(R.id.tvPlaylistName)
        val tvCount: TextView = v.findViewById(R.id.tvPlaylistCount)
        val btnPlay: ImageButton = v.findViewById(R.id.btnPlaylistPlay)
        val btnDelete: ImageButton = v.findViewById(R.id.btnPlaylistDelete)
    }
}

class AddPlaylistAdapter(
    private val targetVideoId: String,
    private val onPick: (LitePlaylist) -> Unit
) : RecyclerView.Adapter<AddPlaylistAdapter.VH>() {

    private var items: List<LitePlaylist> = emptyList()

    fun submit(list: List<LitePlaylist>) {
        items = list
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val v = LayoutInflater.from(parent.context).inflate(R.layout.item_playlist, parent, false)
        return VH(v)
    }

    override fun getItemCount(): Int = items.size

    override fun onBindViewHolder(holder: VH, position: Int) {
        val pl = items[position]
        val exists = pl.songs.any { it.videoId == targetVideoId }
        holder.tvName.text = pl.name
        holder.tvCount.text = "${pl.songs.size} lagu"
        holder.btnPlay.visibility = View.GONE
        holder.btnDelete.visibility = if (exists) View.VISIBLE else View.GONE
        if (exists) {
            holder.btnDelete.setImageResource(R.drawable.ic_check)
            holder.btnDelete.setColorFilter(
                ContextCompat.getColor(holder.itemView.context, R.color.accent)
            )
            holder.btnDelete.isClickable = false
        }
        holder.itemView.setOnClickListener { onPick(pl) }
    }

    class VH(v: View) : RecyclerView.ViewHolder(v) {
        val tvName: TextView = v.findViewById(R.id.tvPlaylistName)
        val tvCount: TextView = v.findViewById(R.id.tvPlaylistCount)
        val btnPlay: ImageButton = v.findViewById(R.id.btnPlaylistPlay)
        val btnDelete: ImageButton = v.findViewById(R.id.btnPlaylistDelete)
    }
}

class QueueAdapter(
    private val onSelect: (Int) -> Unit,
    private val onRemove: (Int) -> Unit
) : RecyclerView.Adapter<QueueAdapter.VH>() {

    private var items: List<LiteSong> = emptyList()
    private var currentIndex: Int = -1

    fun submit(list: List<LiteSong>, curIdx: Int) {
        items = list
        currentIndex = curIdx
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val v = LayoutInflater.from(parent.context).inflate(R.layout.item_queue, parent, false)
        return VH(v)
    }

    override fun getItemCount(): Int = items.size

    override fun onBindViewHolder(holder: VH, position: Int) {
        val song = items[position]
        val isCur = position == currentIndex
        val ctx = holder.itemView.context
        val accent = ContextCompat.getColor(ctx, R.color.accent)
        val primary = ContextCompat.getColor(ctx, R.color.text_primary)
        val sub = ContextCompat.getColor(ctx, R.color.text_sub)

        holder.tvIdx.text = "${position + 1}"
        holder.tvIdx.setTextColor(if (isCur) accent else sub)
        holder.tvTitle.text = song.title
        holder.tvTitle.setTextColor(if (isCur) accent else primary)
        holder.tvTitle.setTypeface(null, if (isCur) Typeface.BOLD else Typeface.NORMAL)
        holder.tvArtist.text = song.artist

        holder.ivEq.visibility = if (isCur) View.VISIBLE else View.GONE
        holder.btnRemove.visibility = if (isCur) View.GONE else View.VISIBLE
        holder.itemView.setOnClickListener { onSelect(position) }
        holder.btnRemove.setOnClickListener { onRemove(position) }
    }

    class VH(v: View) : RecyclerView.ViewHolder(v) {
        val tvIdx: TextView = v.findViewById(R.id.tvQueueIndex)
        val tvTitle: TextView = v.findViewById(R.id.tvQueueTitle)
        val tvArtist: TextView = v.findViewById(R.id.tvQueueArtist)
        val ivEq: ImageView = v.findViewById(R.id.ivQueueEq)
        val btnRemove: ImageButton = v.findViewById(R.id.btnQueueRemove)
    }
}
