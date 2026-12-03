package com.fannz.zunify.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AddLink
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import com.fannz.zunify.ui.components.ImportSpotifySheet
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.brutalHardShadow

/**
 * Pixel-faithful Flutter v3.0.0 LibraryScreen:
 * - "PUSTAKA" kicker + "Koleksi" + compact Import icon button + "Baru" pill
 * - Editorial underline tabs in exact Flutter order: Playlist | Diunduh | Disukai
 * - Apple Music borderless playlist grid cards with 2x2 cover collage, Spotify/YT origin badge,
 *   Top-Right Pin badge, & themed bottom-sheet context menu
 * - Playlist Detail with BackHandler, 80x80 artwork, 4 sorts (Asli/Judul/Artis/Terbaru), in-playlist search,
 *   & bulk download with Cancel / DownloadDone state
 */
@Composable
fun LibraryScreen(
    app: ZunifyApp,
    onOpenSongActions: (Song, String?) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()

    // Exact Flutter tab order: 0 = Playlist, 1 = Diunduh, 2 = Disukai
    var activeTab by remember { mutableIntStateOf(0) }
    var openPlaylistId by remember { mutableStateOf<String?>(null) }
    var showCreateSheet by remember { mutableStateOf(false) }
    var showImportSheet by remember { mutableStateOf(false) }
    var renameTarget by remember { mutableStateOf<Playlist?>(null) }
    var menuTarget by remember { mutableStateOf<Playlist?>(null) }

    val openPlaylist = lib.playlists.firstOrNull { it.id == openPlaylistId }
    if (openPlaylist != null) {
        BackHandler { openPlaylistId = null }
        PlaylistDetailScreen(
            app = app,
            playlist = openPlaylist,
            onBack = { openPlaylistId = null },
            onOpenMenu = { menuTarget = openPlaylist },
            onOpenSongActions = { song -> onOpenSongActions(song, openPlaylist.id) }
        )
        menuTarget?.let { target ->
            PlaylistMenuBottomSheet(
                playlist = target,
                isFullyDownloaded = lib.isPlaylistFullyDownloaded(target),
                isDownloading = lib.playlistDownloadProgress.containsKey(target.id),
                onDismiss = { menuTarget = null },
                onTogglePin = { app.library.togglePinPlaylist(target.id); menuTarget = null },
                onRename = { renameTarget = target; menuTarget = null },
                onAddAllToQueue = { app.playback.addAllToQueue(target.songs); menuTarget = null },
                onDownloadOrCancel = {
                    if (lib.playlistDownloadProgress.containsKey(target.id)) app.library.cancelPlaylistDownload(target.id)
                    else app.library.downloadPlaylist(target)
                    menuTarget = null
                },
                onDelete = {
                    app.library.deletePlaylist(target.id)
                    if (openPlaylistId == target.id) openPlaylistId = null
                    menuTarget = null
                }
            )
        }
        renameTarget?.let { target ->
            RenamePlaylistDialog(target = target, onDismiss = { renameTarget = null }) { edited ->
                app.library.renamePlaylist(target.id, edited)
                renameTarget = null
            }
        }
        return
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = PaddingValues(bottom = 148.dp)
    ) {
        // 1. Header ("PUSTAKA" kicker + "Koleksi" + compact Import icon + "Baru" pill)
        item(key = "header") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "PUSTAKA",
                        color = c.uiAccentText,
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = 1.4.sp
                    )
                    Text(
                        text = "Koleksi",
                        color = c.textPrimary,
                        fontSize = 27.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = (-0.5).sp
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    ZunifyIconButton(
                        icon = Icons.Rounded.AddLink,
                        onClick = { showImportSheet = true },
                        size = 38.dp,
                        iconSize = 19.dp,
                        contentDescription = "Impor Playlist"
                    )
                    ZunifyPillButton(
                        label = "Baru",
                        icon = Icons.Rounded.Add,
                        active = true,
                        onClick = { showCreateSheet = true }
                    )
                }
            }
        }

        // 2. Clean Editorial Underline Tabs (Playlist | Diunduh | Disukai)
        item(key = "tabs") {
            val tabLabels = listOf(
                "Playlist (${lib.playlists.size})",
                "Diunduh (${lib.downloadedSongs.size})",
                "Disukai (${lib.favorites.size})"
            )
            Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(20.dp)
                ) {
                    tabLabels.forEachIndexed { idx, lbl ->
                        val selected = activeTab == idx
                        val col by animateColorAsState(if (selected) c.textPrimary else c.textMuted, tween(160), label = "tab_c")
                        val barW by animateDpAsState(if (selected) 26.dp else 0.dp, tween(200), label = "tab_w")
                        Column(
                            modifier = Modifier
                                .clip(RoundedCornerShape(6.dp))
                                .clickable { activeTab = idx }
                                .padding(vertical = 6.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(
                                text = lbl,
                                color = col,
                                fontSize = 13.5.sp,
                                fontWeight = if (selected) FontWeight.Black else FontWeight.SemiBold,
                                maxLines = 1
                            )
                            Spacer(Modifier.height(5.dp))
                            Box(
                                modifier = Modifier
                                    .width(barW)
                                    .height(2.5.dp)
                                    .clip(RoundedCornerShape(99.dp))
                                    .background(c.uiAccent)
                            )
                        }
                    }
                }
                HorizontalDivider(color = c.divider, thickness = 0.7.dp)
                Spacer(Modifier.height(10.dp))
            }
        }

        when (activeTab) {
            0 -> {
                if (lib.playlists.isEmpty()) {
                    item(key = "empty_pl") {
                        Column(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 48.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Icon(Icons.Rounded.MusicNote, null, tint = c.textMuted, modifier = Modifier.size(44.dp))
                            Spacer(Modifier.height(10.dp))
                            Text("Belum ada playlist", color = c.textPrimary, fontSize = 16.sp, fontWeight = FontWeight.ExtraBold)
                            Spacer(Modifier.height(4.dp))
                            Text(
                                "Buat playlist baru atau impor langsung dari Spotify & YouTube Music.",
                                color = c.textMuted,
                                fontSize = 12.5.sp
                            )
                            Spacer(Modifier.height(16.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                ZunifyPillButton(label = "Buat Playlist", icon = Icons.Rounded.Add, active = true, onClick = { showCreateSheet = true })
                                ZunifyPillButton(label = "Impor Link", icon = Icons.Rounded.AddLink, onClick = { showImportSheet = true })
                            }
                        }
                    }
                } else {
                    items(lib.playlists.chunked(2), key = { it.first().id }) { pair ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 20.dp, vertical = 8.dp),
                            horizontalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            pair.forEach { pl ->
                                PlaylistBorderlessGridCard(
                                    playlist = pl,
                                    downloadProgress = lib.playlistDownloadProgress[pl.id],
                                    onOpen = { openPlaylistId = pl.id },
                                    onPlay = {
                                        pl.songs.firstOrNull()?.let { first ->
                                            app.playback.playSong(first, pl.songs, pl.name)
                                        }
                                    },
                                    onOpenMenu = { menuTarget = pl },
                                    modifier = Modifier.weight(1f)
                                )
                            }
                            if (pair.size == 1) Spacer(Modifier.weight(1f))
                        }
                    }
                }
            }

            1 -> {
                if (lib.downloadedSongs.isEmpty()) {
                    item(key = "empty_dl") {
                        EmptyCollectionState(
                            icon = Icons.Rounded.Download,
                            title = "Belum ada lagu offline",
                            subtitle = "Unduh lagu dari menu titik tiga atau tombol unduh di pemutar."
                        )
                    }
                } else {
                    item(key = "dl_actions") {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 6.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            ZunifyPillButton(
                                label = "Putar Semua",
                                icon = Icons.Rounded.PlayArrow,
                                active = true,
                                onClick = { app.playback.playSong(lib.downloadedSongs.first(), lib.downloadedSongs, "Lagu Diunduh") },
                                modifier = Modifier.weight(1f)
                            )
                            ZunifyPillButton(
                                label = "Acak",
                                icon = Icons.Rounded.Shuffle,
                                onClick = {
                                    val s = lib.downloadedSongs.shuffled()
                                    app.playback.playSong(s.first(), s, "Lagu Diunduh")
                                },
                                modifier = Modifier.weight(1f)
                            )
                        }
                    }
                    items(lib.downloadedSongs, key = { "dl_${it.videoId}" }) { song ->
                        ZunifySongRow(
                            song = song,
                            isCurrent = pb.currentSong?.videoId == song.videoId,
                            isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                            isFavorite = lib.isFavorite(song.videoId),
                            isDownloaded = true,
                            onClick = { app.playback.playSong(song, lib.downloadedSongs, "Lagu Diunduh") },
                            onMoreClick = { onOpenSongActions(song, null) },
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)
                        )
                    }
                }
            }

            else -> {
                if (lib.favorites.isEmpty()) {
                    item(key = "empty_fav") {
                        EmptyCollectionState(
                            icon = Icons.Rounded.Favorite,
                            title = "Belum ada lagu disukai",
                            subtitle = "Ketuk ikon hati di lagu yang kamu suka untuk menyimpannya di sini."
                        )
                    }
                } else {
                    item(key = "fav_actions") {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 6.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            ZunifyPillButton(
                                label = "Putar Semua",
                                icon = Icons.Rounded.PlayArrow,
                                active = true,
                                onClick = { app.playback.playSong(lib.favorites.first(), lib.favorites, "Lagu Disukai") },
                                modifier = Modifier.weight(1f)
                            )
                            ZunifyPillButton(
                                label = "Acak",
                                icon = Icons.Rounded.Shuffle,
                                onClick = {
                                    val s = lib.favorites.shuffled()
                                    app.playback.playSong(s.first(), s, "Lagu Disukai")
                                },
                                modifier = Modifier.weight(1f)
                            )
                        }
                    }
                    items(lib.favorites, key = { "fav_${it.videoId}" }) { song ->
                        ZunifySongRow(
                            song = song,
                            isCurrent = pb.currentSong?.videoId == song.videoId,
                            isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                            isFavorite = true,
                            isDownloaded = lib.isDownloaded(song.videoId),
                            downloadProgress = lib.activeDownloads[song.videoId],
                            onClick = { app.playback.playSong(song, lib.favorites, "Lagu Disukai") },
                            onMoreClick = { onOpenSongActions(song, null) },
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)
                        )
                    }
                }
            }
        }
    }

    if (showCreateSheet) {
        CreatePlaylistBottomSheet(
            onDismiss = { showCreateSheet = false },
            onCreate = { name, desc ->
                app.library.createPlaylist(name, null, desc)
                showCreateSheet = false
            }
        )
    }

    menuTarget?.let { target ->
        PlaylistMenuBottomSheet(
            playlist = target,
            isFullyDownloaded = lib.isPlaylistFullyDownloaded(target),
            isDownloading = lib.playlistDownloadProgress.containsKey(target.id),
            onDismiss = { menuTarget = null },
            onTogglePin = { app.library.togglePinPlaylist(target.id); menuTarget = null },
            onRename = { renameTarget = target; menuTarget = null },
            onAddAllToQueue = { app.playback.addAllToQueue(target.songs); menuTarget = null },
            onDownloadOrCancel = {
                if (lib.playlistDownloadProgress.containsKey(target.id)) app.library.cancelPlaylistDownload(target.id)
                else app.library.downloadPlaylist(target)
                menuTarget = null
            },
            onDelete = { app.library.deletePlaylist(target.id); menuTarget = null }
        )
    }

    renameTarget?.let { target ->
        RenamePlaylistDialog(target = target, onDismiss = { renameTarget = null }) { edited ->
            app.library.renamePlaylist(target.id, edited)
            renameTarget = null
        }
    }

    if (showImportSheet) {
        ImportSpotifySheet(
            onDismiss = { showImportSheet = false },
            onImport = { u, cb -> app.library.importSpotifyPlaylist(u, cb) },
            onImportedSuccess = { imported -> openPlaylistId = imported.id }
        )
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun PlaylistBorderlessGridCard(
    playlist: Playlist,
    downloadProgress: Pair<Int, Int>?,
    onOpen: () -> Unit,
    onPlay: () -> Unit,
    onOpenMenu: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val haptic = LocalHapticFeedback.current
    val artR = if (c.isBrutal) 14.dp else if (c.isIpod) 12.dp else 18.dp
    val shape = RoundedCornerShape(artR)
    val artOuter = if (c.isBrutal) Modifier.brutalHardShadow(3.dp, artR, c.brutalShadow) else Modifier

    Column(
        modifier = modifier.combinedClickable(
            onClick = onOpen,
            onLongClick = {
                haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                onOpenMenu()
            }
        )
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(1f)
                .then(artOuter)
                .clip(shape)
                .background(Brush.linearGradient(listOf(c.uiAccent.copy(alpha = 0.28f), c.cardBg)))
                .border(
                    BorderStroke(if (c.isBrutal) 2.dp else 0.8.dp, if (c.isBrutal) c.brutalBorder else c.divider),
                    shape
                )
        ) {
            // 2x2 Cover Collage when no custom coverUrl and >= 4 songs (matching Flutter library_screen.dart:975-1028!)
            val customCover = playlist.coverUrl?.takeIf { it.isNotBlank() }
            if (customCover == null && playlist.songs.size >= 4) {
                Column(modifier = Modifier.fillMaxSize()) {
                    Row(modifier = Modifier.weight(1f)) {
                        AsyncImage(playlist.songs[0].highResArtUrl, null, contentScale = ContentScale.Crop, modifier = Modifier.weight(1f).fillMaxSize())
                        AsyncImage(playlist.songs[1].highResArtUrl, null, contentScale = ContentScale.Crop, modifier = Modifier.weight(1f).fillMaxSize())
                    }
                    Row(modifier = Modifier.weight(1f)) {
                        AsyncImage(playlist.songs[2].highResArtUrl, null, contentScale = ContentScale.Crop, modifier = Modifier.weight(1f).fillMaxSize())
                        AsyncImage(playlist.songs[3].highResArtUrl, null, contentScale = ContentScale.Crop, modifier = Modifier.weight(1f).fillMaxSize())
                    }
                }
            } else {
                val singleArt = customCover ?: playlist.songs.firstOrNull()?.highResArtUrl.orEmpty()
                if (singleArt.isNotBlank()) {
                    AsyncImage(singleArt, playlist.name, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                } else {
                    Icon(
                        Icons.Rounded.MusicNote,
                        null,
                        tint = c.uiAccentText.copy(alpha = 0.6f),
                        modifier = Modifier.align(Alignment.Center).size(42.dp)
                    )
                }
            }

            // Bottom subtle dark scrim
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(54.dp)
                    .align(Alignment.BottomCenter)
                    .background(Brush.verticalGradient(listOf(Color.Transparent, Color(0x99000000))))
            )

            // Origin Badge (Top-Left: Spotify green dot / YT Music red dot)
            if (!playlist.origin.isNullOrBlank()) {
                val isSp = playlist.origin.equals("spotify", true)
                Row(
                    modifier = Modifier
                        .align(Alignment.TopStart)
                        .padding(8.dp)
                        .clip(RoundedCornerShape(99.dp))
                        .background(Color(0xAA0A0C12))
                        .padding(horizontal = 7.dp, vertical = 3.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(6.dp)
                            .clip(CircleShape)
                            .background(if (isSp) Color(0xFF1DB954) else Color(0xFFFF3B30))
                    )
                    Spacer(Modifier.width(4.dp))
                    Text(
                        text = if (isSp) "Spotify" else "YT Music",
                        color = Color.White,
                        fontSize = 9.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
            }

            // Top-Right Pin Badge (exact Flutter position!)
            if (playlist.isPinned) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(8.dp)
                        .size(26.dp)
                        .clip(CircleShape)
                        .background(c.uiAccent),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.PushPin, null, tint = c.onAccent, modifier = Modifier.size(13.dp))
                }
            }

            // Bottom-Right Quick Play Circle
            if (playlist.songs.isNotEmpty()) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(8.dp)
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(c.uiAccent)
                        .clickable(onClick = onPlay),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.PlayArrow, null, tint = c.onAccent, modifier = Modifier.size(22.dp))
                }
            }
        }

        Spacer(Modifier.height(7.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = playlist.name,
                    color = c.textPrimary,
                    fontSize = 13.8.sp,
                    fontWeight = FontWeight.ExtraBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = if (downloadProgress != null) {
                        "Mengunduh ${downloadProgress.first}/${downloadProgress.second}..."
                    } else "${playlist.songs.size} lagu",
                    color = if (downloadProgress != null) c.uiAccentText else c.textMuted,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.Medium
                )
            }
            IconButton(onClick = onOpenMenu, modifier = Modifier.size(28.dp)) {
                Icon(Icons.Rounded.MoreVert, null, tint = c.textMuted, modifier = Modifier.size(17.dp))
            }
        }
    }
}

@Composable
private fun PlaylistDetailScreen(
    app: ZunifyApp,
    playlist: Playlist,
    onBack: () -> Unit,
    onOpenMenu: () -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    // 0 = Urutan Asli, 1 = Judul A-Z, 2 = Artis A-Z, 3 = Terbaru
    var sortMode by remember { mutableIntStateOf(0) }
    var filterQuery by remember { mutableStateOf("") }

    val sortedSongs = remember(playlist.songs, sortMode, filterQuery) {
        val base = when (sortMode) {
            1 -> playlist.songs.sortedBy { it.title.lowercase() }
            2 -> playlist.songs.sortedBy { it.artist.lowercase() }
            3 -> playlist.songs.reversed()
            else -> playlist.songs
        }
        val q = filterQuery.trim().lowercase()
        if (q.isEmpty()) base else base.filter { it.title.lowercase().contains(q) || it.artist.lowercase().contains(q) }
    }

    val dlProg = lib.playlistDownloadProgress[playlist.id]
    val fullyDl = lib.isPlaylistFullyDownloaded(playlist)

    LazyColumn(
        modifier = Modifier.fillMaxSize().statusBarsPadding(),
        contentPadding = PaddingValues(bottom = 148.dp)
    ) {
        item(key = "pl_header") {
            Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    ZunifyIconButton(icon = Icons.AutoMirrored.Rounded.ArrowBack, onClick = onBack, size = 38.dp)
                    Spacer(Modifier.weight(1f))
                    ZunifyIconButton(
                        icon = if (fullyDl) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                        active = dlProg != null || fullyDl,
                        onClick = {
                            if (dlProg != null) app.library.cancelPlaylistDownload(playlist.id)
                            else app.library.downloadPlaylist(playlist)
                        },
                        size = 38.dp
                    )
                    Spacer(Modifier.width(8.dp))
                    ZunifyIconButton(icon = Icons.Rounded.MoreVert, onClick = onOpenMenu, size = 38.dp)
                }

                Spacer(Modifier.height(14.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    ZunifyArtwork(
                        url = playlist.coverUrl ?: playlist.songs.firstOrNull()?.highResArtUrl.orEmpty(),
                        size = 80.dp,
                        cornerRadius = 16.dp
                    )
                    Spacer(Modifier.width(14.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        if (!playlist.origin.isNullOrBlank()) {
                            Text(
                                text = if (playlist.origin.equals("spotify", true)) "SPOTIFY IMPORT" else "YT MUSIC IMPORT",
                                color = if (playlist.origin.equals("spotify", true)) Color(0xFF1DB954) else Color(0xFFFF3B30),
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Black,
                                letterSpacing = 1.sp
                            )
                        }
                        Text(
                            text = playlist.name,
                            color = c.textPrimary,
                            fontSize = 21.sp,
                            fontWeight = FontWeight.Black,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            text = "${playlist.songs.size} lagu" + if (playlist.description.isNotBlank()) " • ${playlist.description}" else "",
                            color = c.textMuted,
                            fontSize = 12.sp,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }

                if (dlProg != null) {
                    Spacer(Modifier.height(12.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = "Mengunduh offline ${dlProg.first}/${dlProg.second} lagu...",
                            color = c.uiAccentText,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier.weight(1f)
                        )
                        Text(
                            text = "Batal",
                            color = Color(0xFFFF5C77),
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .clickable { app.library.cancelPlaylistDownload(playlist.id) }
                                .padding(horizontal = 8.dp, vertical = 3.dp)
                        )
                    }
                    Spacer(Modifier.height(5.dp))
                    LinearProgressIndicator(
                        progress = { if (dlProg.second > 0) dlProg.first.toFloat() / dlProg.second else 0f },
                        color = c.uiAccent,
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(99.dp))
                    )
                }

                Spacer(Modifier.height(14.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    ZunifyPillButton(
                        label = "Putar Semua",
                        icon = Icons.Rounded.PlayArrow,
                        active = true,
                        onClick = { sortedSongs.firstOrNull()?.let { app.playback.playSong(it, sortedSongs, playlist.name) } },
                        modifier = Modifier.weight(1f).height(42.dp)
                    )
                    ZunifyPillButton(
                        label = "Putar Acak",
                        icon = Icons.Rounded.Shuffle,
                        onClick = {
                            val s = sortedSongs.shuffled()
                            s.firstOrNull()?.let { app.playback.playSong(it, s, playlist.name) }
                        },
                        modifier = Modifier.weight(1f).height(42.dp)
                    )
                }

                // In-playlist search bar when > 4 songs (matching Flutter library_screen.dart)
                if (playlist.songs.size > 4) {
                    Spacer(Modifier.height(10.dp))
                    OutlinedTextField(
                        value = filterQuery,
                        onValueChange = { filterQuery = it },
                        placeholder = { Text("Cari lagu di playlist ini...", fontSize = 13.sp) },
                        leadingIcon = { Icon(Icons.Rounded.Search, null, modifier = Modifier.size(18.dp)) },
                        trailingIcon = if (filterQuery.isNotEmpty()) {
                            { IconButton(onClick = { filterQuery = "" }) { Icon(Icons.Rounded.Close, null, modifier = Modifier.size(16.dp)) } }
                        } else null,
                        singleLine = true,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth()
                    )
                }

                Spacer(Modifier.height(10.dp))
                LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    val labels = listOf("Urutan Asli", "Judul A–Z", "Artis A–Z", "Terbaru")
                    items(labels.indices.toList()) { idx ->
                        ZunifyPillButton(label = labels[idx], active = sortMode == idx, onClick = { sortMode = idx })
                    }
                }
            }
        }

        items(sortedSongs, key = { "${playlist.id}_${it.videoId}" }) { song ->
            ZunifySongRow(
                song = song,
                isCurrent = pb.currentSong?.videoId == song.videoId,
                isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                isFavorite = lib.isFavorite(song.videoId),
                isDownloaded = lib.isDownloaded(song.videoId),
                downloadProgress = lib.activeDownloads[song.videoId],
                onClick = { app.playback.playSong(song, sortedSongs, playlist.name) },
                onMoreClick = { onOpenSongActions(song) },
                modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun CreatePlaylistBottomSheet(
    onDismiss: () -> Unit,
    onCreate: (String, String) -> Unit
) {
    val c = LocalZunifyColors.current
    var name by remember { mutableStateOf("") }
    var desc by remember { mutableStateOf("") }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Buat Playlist Baru", color = c.textPrimary, fontSize = 19.sp, fontWeight = FontWeight.Black)
            OutlinedTextField(
                value = name,
                onValueChange = { name = it },
                label = { Text("Nama playlist") },
                placeholder = { Text("Contoh: Senja Santai") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            OutlinedTextField(
                value = desc,
                onValueChange = { desc = it },
                label = { Text("Catatan singkat (opsional)") },
                placeholder = { Text("Vibe atau momen untuk playlist ini...") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            ZunifyPillButton(
                label = "Simpan Playlist",
                icon = Icons.Rounded.Add,
                active = true,
                onClick = { if (name.isNotBlank()) onCreate(name.trim(), desc.trim()) },
                modifier = Modifier.fillMaxWidth().height(44.dp)
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlaylistMenuBottomSheet(
    playlist: Playlist,
    isFullyDownloaded: Boolean,
    isDownloading: Boolean,
    onDismiss: () -> Unit,
    onTogglePin: () -> Unit,
    onRename: () -> Unit,
    onAddAllToQueue: () -> Unit,
    onDownloadOrCancel: () -> Unit,
    onDelete: () -> Unit
) {
    val c = LocalZunifyColors.current
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 26.dp)) {
            Text(playlist.name, color = c.textPrimary, fontSize = 17.sp, fontWeight = FontWeight.Black)
            Text("${playlist.songs.size} lagu", color = c.textMuted, fontSize = 12.sp)
            Spacer(Modifier.height(12.dp))
            HorizontalDivider(color = c.divider)
            Spacer(Modifier.height(6.dp))
            PlMenuItem(Icons.Rounded.PushPin, if (playlist.isPinned) "Lepas Sematan" else "Sematkan ke Atas", onClick = onTogglePin)
            PlMenuItem(Icons.Rounded.Edit, "Ubah Nama Playlist", onClick = onRename)
            PlMenuItem(Icons.AutoMirrored.Rounded.QueueMusic, "Tambah Semua ke Antrean", onClick = onAddAllToQueue)
            PlMenuItem(
                icon = if (isFullyDownloaded) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                label = when {
                    isDownloading -> "Batalkan Unduhan Playlist"
                    isFullyDownloaded -> "Sudah Tersimpan Offline"
                    else -> "Unduh Semua Lagu Offline"
                },
                onClick = onDownloadOrCancel
            )
            PlMenuItem(Icons.Rounded.DeleteOutline, "Hapus Playlist", tint = Color(0xFFFF5C77), onClick = onDelete)
        }
    }
}

@Composable
private fun PlMenuItem(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    tint: Color? = null,
    onClick: () -> Unit
) {
    val c = LocalZunifyColors.current
    val fg = tint ?: c.textPrimary
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, null, tint = fg, modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(12.dp))
        Text(label, color = fg, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun RenamePlaylistDialog(
    target: Playlist,
    onDismiss: () -> Unit,
    onSave: (String) -> Unit
) {
    val c = LocalZunifyColors.current
    var edited by remember(target.id) { mutableStateOf(target.name) }
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = c.sheetBg,
        title = { Text("Ubah Nama Playlist", color = c.textPrimary, fontWeight = FontWeight.ExtraBold) },
        text = {
            OutlinedTextField(value = edited, onValueChange = { edited = it }, singleLine = true, modifier = Modifier.fillMaxWidth())
        },
        confirmButton = {
            ZunifyPillButton(label = "Simpan", active = true, onClick = { if (edited.isNotBlank()) onSave(edited.trim()) })
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Batal") } }
    )
}

@Composable
private fun EmptyCollectionState(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    subtitle: String
) {
    val c = LocalZunifyColors.current
    Column(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 56.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Icon(icon, null, tint = c.textMuted, modifier = Modifier.size(44.dp))
        Spacer(Modifier.height(10.dp))
        Text(title, color = c.textPrimary, fontSize = 16.sp, fontWeight = FontWeight.ExtraBold)
        Spacer(Modifier.height(4.dp))
        Text(subtitle, color = c.textMuted, fontSize = 12.5.sp)
    }
}
