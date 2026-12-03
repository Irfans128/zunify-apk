package com.fannz.zunify.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AddLink
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import com.fannz.zunify.ui.components.ImportSpotifySheet
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface

@Composable
fun LibraryScreen(
    app: ZunifyApp,
    onOpenSongActions: (Song, String?) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()

    var selectedTab by remember { mutableIntStateOf(0) } // 0=Playlist, 1=Disukai, 2=Offline
    var openPlaylistId by remember { mutableStateOf<String?>(null) }
    var showCreateDialog by remember { mutableStateOf(false) }
    var renameTarget by remember { mutableStateOf<Playlist?>(null) }
    var showImportSheet by remember { mutableStateOf(false) }

    val openedPlaylist = openPlaylistId?.let { id -> lib.playlists.firstOrNull { it.id == id } }
    if (openedPlaylist != null) {
        PlaylistDetailView(
            app = app,
            playlist = openedPlaylist,
            onBack = { openPlaylistId = null },
            onOpenSongActions = { song -> onOpenSongActions(song, openedPlaylist.id) }
        )
        return
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding()
            .padding(horizontal = 18.dp)
    ) {
        Spacer(Modifier.height(12.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "Koleksi",
                color = c.textPrimary,
                fontSize = 28.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = (-0.8).sp,
                modifier = Modifier.weight(1f)
            )
            ZunifyPillButton(
                label = "Import",
                icon = Icons.Rounded.AddLink,
                active = false,
                onClick = { showImportSheet = true }
            )
            Spacer(Modifier.width(8.dp))
            ZunifyPillButton(
                label = "Baru",
                icon = Icons.Rounded.Add,
                active = true,
                onClick = { showCreateDialog = true }
            )
        }
        Spacer(Modifier.height(14.dp))

        // Filter pills
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            ZunifyPillButton(
                label = "Playlist (${lib.playlists.size})",
                icon = Icons.Rounded.LibraryMusic,
                active = selectedTab == 0,
                onClick = { selectedTab = 0 }
            )
            ZunifyPillButton(
                label = "Disukai (${lib.favorites.size})",
                icon = Icons.Rounded.Favorite,
                active = selectedTab == 1,
                onClick = { selectedTab = 1 }
            )
            ZunifyPillButton(
                label = "Offline (${lib.downloadedSongs.size})",
                icon = Icons.Rounded.DownloadDone,
                active = selectedTab == 2,
                onClick = { selectedTab = 2 }
            )
        }
        Spacer(Modifier.height(14.dp))

        when (selectedTab) {
            0 -> {
                if (lib.playlists.isEmpty()) {
                    EmptyLibraryState(
                        title = "Belum ada playlist",
                        subtitle = "Ketuk \"Baru\" atau \"Import\" untuk membuat playlist pertamamu."
                    )
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(bottom = 176.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        items(lib.playlists.chunked(2)) { pair ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                pair.forEach { pl ->
                                    PlaylistGridCard(
                                        playlist = pl,
                                        dlProgress = lib.playlistDownloadProgress[pl.id],
                                        onOpen = { openPlaylistId = pl.id },
                                        onPlayAll = {
                                            pl.songs.firstOrNull()?.let { first ->
                                                app.playback.playSong(first, pl.songs, pl.name)
                                            }
                                        },
                                        onPin = { app.library.togglePinPlaylist(pl.id) },
                                        onRename = { renameTarget = pl },
                                        onDownloadAll = { app.library.downloadPlaylist(pl) },
                                        onDelete = { app.library.deletePlaylist(pl.id) },
                                        modifier = Modifier.weight(1f)
                                    )
                                }
                                if (pair.size == 1) Spacer(Modifier.weight(1f))
                            }
                        }
                    }
                }
            }

            1 -> {
                if (lib.favorites.isEmpty()) {
                    EmptyLibraryState("Belum ada lagu disukai", "Ketuk ikon hati di pemutar untuk menyimpan lagu favoritmu.")
                } else {
                    LazyColumn(contentPadding = PaddingValues(bottom = 176.dp)) {
                        item {
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(bottom = 12.dp)) {
                                ZunifyPillButton(
                                    label = "Putar Semua",
                                    icon = Icons.Rounded.PlayArrow,
                                    active = true,
                                    onClick = { app.playback.playSong(lib.favorites.first(), lib.favorites, "Lagu Disukai") },
                                    modifier = Modifier.weight(1f).height(40.dp)
                                )
                                ZunifyPillButton(
                                    label = "Acak",
                                    icon = Icons.Rounded.Shuffle,
                                    onClick = {
                                        val s = lib.favorites.shuffled()
                                        app.playback.playSong(s.first(), s, "Lagu Disukai")
                                    },
                                    modifier = Modifier.weight(1f).height(40.dp)
                                )
                            }
                        }
                        items(lib.favorites, key = { "fav_${it.videoId}" }) { song ->
                            ZunifySongRow(
                                song = song,
                                isCurrent = pb.currentSong?.videoId == song.videoId,
                                isFavorite = true,
                                isDownloaded = lib.isDownloaded(song.videoId),
                                downloadProgress = lib.activeDownloads[song.videoId],
                                onClick = { app.playback.playSong(song, lib.favorites, "Lagu Disukai") },
                                onMoreClick = { onOpenSongActions(song, null) }
                            )
                        }
                    }
                }
            }

            else -> {
                if (lib.downloadedSongs.isEmpty()) {
                    EmptyLibraryState("Belum ada unduhan offline", "Unduh lagu atau 1 playlist sekaligus agar bisa diputar tanpa kuota.")
                } else {
                    LazyColumn(contentPadding = PaddingValues(bottom = 176.dp)) {
                        items(lib.downloadedSongs, key = { "dl_${it.videoId}" }) { song ->
                            ZunifySongRow(
                                song = song,
                                isCurrent = pb.currentSong?.videoId == song.videoId,
                                isFavorite = lib.isFavorite(song.videoId),
                                isDownloaded = true,
                                onClick = { app.playback.playSong(song, lib.downloadedSongs, "Unduhan Offline") },
                                onMoreClick = { onOpenSongActions(song, null) }
                            )
                        }
                    }
                }
            }
        }
    }

    if (showCreateDialog) {
        var name by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showCreateDialog = false },
            containerColor = c.sheetBg,
            title = { Text("Buat Playlist Baru", color = c.textPrimary, fontWeight = FontWeight.ExtraBold) },
            text = {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    placeholder = { Text("Nama playlist...", color = c.textMuted) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    if (name.isNotBlank()) app.library.createPlaylist(name)
                    showCreateDialog = false
                }) { Text("Buat", color = c.uiAccentText, fontWeight = FontWeight.ExtraBold) }
            },
            dismissButton = {
                TextButton(onClick = { showCreateDialog = false }) { Text("Batal", color = c.textMuted) }
            }
        )
    }

    renameTarget?.let { target ->
        var edited by remember(target.id) { mutableStateOf(target.name) }
        AlertDialog(
            onDismissRequest = { renameTarget = null },
            containerColor = c.sheetBg,
            title = { Text("Ubah Nama Playlist", color = c.textPrimary, fontWeight = FontWeight.ExtraBold) },
            text = {
                OutlinedTextField(
                    value = edited,
                    onValueChange = { edited = it },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    app.library.renamePlaylist(target.id, edited)
                    renameTarget = null
                }) { Text("Simpan", color = c.uiAccentText, fontWeight = FontWeight.ExtraBold) }
            },
            dismissButton = {
                TextButton(onClick = { renameTarget = null }) { Text("Batal", color = c.textMuted) }
            }
        )
    }

    if (showImportSheet) {
        ImportSpotifySheet(
            onDismiss = { showImportSheet = false },
            onImport = { u, cb -> app.library.importSpotifyPlaylist(u, cb) }
        )
    }
}

@Composable
private fun PlaylistGridCard(
    playlist: Playlist,
    dlProgress: Pair<Int, Int>?,
    onOpen: () -> Unit,
    onPlayAll: () -> Unit,
    onPin: () -> Unit,
    onRename: () -> Unit,
    onDownloadAll: () -> Unit,
    onDelete: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    var menuExpanded by remember { mutableStateOf(false) }

    ZunifySurface(
        cornerRadius = 16.dp,
        paddingHorizontal = 10.dp,
        paddingVertical = 10.dp,
        onClick = onOpen,
        modifier = modifier
    ) {
        Column {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .aspectRatio(1f)
                    .clip(RoundedCornerShape(12.dp))
                    .background(c.subtleFill),
                contentAlignment = Alignment.Center
            ) {
                val art = playlist.coverUrl ?: playlist.songs.firstOrNull()?.highResArtUrl
                Icon(Icons.Rounded.LibraryMusic, null, tint = c.textMuted, modifier = Modifier.size(34.dp))
                if (!art.isNullOrBlank()) {
                    AsyncImage(
                        model = art,
                        contentDescription = playlist.name,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.matchParentSize()
                    )
                }
                if (playlist.isPinned) {
                    Box(
                        modifier = Modifier
                            .align(Alignment.TopStart)
                            .padding(6.dp)
                            .clip(CircleShape)
                            .background(c.uiAccent)
                            .padding(4.dp)
                    ) {
                        Icon(Icons.Rounded.PushPin, null, tint = c.onAccent, modifier = Modifier.size(12.dp))
                    }
                }
                if (playlist.songs.isNotEmpty()) {
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomEnd)
                            .padding(7.dp)
                            .size(34.dp)
                            .clip(CircleShape)
                            .background(c.uiAccent)
                            .clickable(onClick = onPlayAll),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.PlayArrow, null, tint = c.onAccent, modifier = Modifier.size(20.dp))
                    }
                }
            }
            Spacer(Modifier.height(8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = playlist.name,
                        color = c.textPrimary,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = dlProgress?.let { "Mengunduh ${it.first}/${it.second}" }
                            ?: "${playlist.songs.size} lagu",
                        color = if (dlProgress != null) c.uiAccentText else c.textMuted,
                        fontSize = 11.2.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                Box {
                    IconButton(onClick = { menuExpanded = true }, modifier = Modifier.size(28.dp)) {
                        Icon(Icons.Rounded.MoreVert, null, tint = c.textMuted, modifier = Modifier.size(18.dp))
                    }
                    DropdownMenu(expanded = menuExpanded, onDismissRequest = { menuExpanded = false }) {
                        DropdownMenuItem(
                            text = { Text(if (playlist.isPinned) "Lepas Sematan" else "Sematkan") },
                            leadingIcon = { Icon(Icons.Rounded.PushPin, null) },
                            onClick = { menuExpanded = false; onPin() }
                        )
                        DropdownMenuItem(
                            text = { Text("Ubah Nama") },
                            leadingIcon = { Icon(Icons.Rounded.Edit, null) },
                            onClick = { menuExpanded = false; onRename() }
                        )
                        DropdownMenuItem(
                            text = { Text("Unduh Semua Lagu") },
                            leadingIcon = { Icon(Icons.Rounded.Download, null) },
                            onClick = { menuExpanded = false; onDownloadAll() }
                        )
                        DropdownMenuItem(
                            text = { Text("Hapus Playlist", color = Color(0xFFEF4444)) },
                            leadingIcon = { Icon(Icons.Rounded.DeleteOutline, null, tint = Color(0xFFEF4444)) },
                            onClick = { menuExpanded = false; onDelete() }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun PlaylistDetailView(
    app: ZunifyApp,
    playlist: Playlist,
    onBack: () -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    var sortMode by remember { mutableStateOf("asli") } // asli | title | artist

    val sortedSongs = remember(playlist.songs, sortMode) {
        when (sortMode) {
            "title" -> playlist.songs.sortedBy { it.title.lowercase() }
            "artist" -> playlist.songs.sortedBy { it.artist.lowercase() }
            else -> playlist.songs
        }
    }
    val dlProg = lib.playlistDownloadProgress[playlist.id]

    ZunifyBackdrop {
        LazyColumn(
            modifier = Modifier.fillMaxSize().statusBarsPadding(),
            contentPadding = PaddingValues(horizontal = 18.dp, vertical = 10.dp).let {
                PaddingValues(start = 18.dp, end = 18.dp, top = 10.dp, bottom = 176.dp)
            }
        ) {
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    ZunifyIconButton(icon = Icons.AutoMirrored.Rounded.ArrowBack, onClick = onBack)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(playlist.name, color = c.textPrimary, fontSize = 20.sp, fontWeight = FontWeight.Black, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text("${playlist.songs.size} lagu", color = c.textMuted, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                    }
                    ZunifyIconButton(
                        icon = Icons.Rounded.Download,
                        active = dlProg != null,
                        onClick = { app.library.downloadPlaylist(playlist) }
                    )
                }
                if (dlProg != null) {
                    Spacer(Modifier.height(10.dp))
                    LinearProgressIndicator(
                        progress = { if (dlProg.second > 0) dlProg.first.toFloat() / dlProg.second.toFloat() else 0f },
                        color = c.uiAccent,
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(99.dp))
                    )
                    Text("Mengunduh ${dlProg.first}/${dlProg.second} lagu...", color = c.uiAccentText, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                }
                Spacer(Modifier.height(14.dp))
                if (sortedSongs.isNotEmpty()) {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        ZunifyPillButton(
                            label = "Putar",
                            icon = Icons.Rounded.PlayArrow,
                            active = true,
                            onClick = { app.playback.playSong(sortedSongs.first(), sortedSongs, playlist.name) },
                            modifier = Modifier.weight(1f).height(42.dp)
                        )
                        ZunifyPillButton(
                            label = "Acak",
                            icon = Icons.Rounded.Shuffle,
                            onClick = {
                                val s = sortedSongs.shuffled()
                                app.playback.playSong(s.first(), s, playlist.name)
                            },
                            modifier = Modifier.weight(1f).height(42.dp)
                        )
                    }
                    Spacer(Modifier.height(12.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("asli" to "Asli", "title" to "Judul A-Z", "artist" to "Artis A-Z").forEach { (k, lbl) ->
                            ZunifyPillButton(label = lbl, active = sortMode == k, onClick = { sortMode = k })
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                }
            }

            if (sortedSongs.isEmpty()) {
                item {
                    EmptyLibraryState("Playlist masih kosong", "Tambahkan lagu lewat tombol titik tiga (⋮) di lagu mana saja.")
                }
            } else {
                items(sortedSongs, key = { "pl_${it.videoId}" }) { song ->
                    ZunifySongRow(
                        song = song,
                        isCurrent = pb.currentSong?.videoId == song.videoId,
                        isFavorite = lib.isFavorite(song.videoId),
                        isDownloaded = lib.isDownloaded(song.videoId),
                        downloadProgress = lib.activeDownloads[song.videoId],
                        onClick = { app.playback.playSong(song, sortedSongs, playlist.name) },
                        onMoreClick = { onOpenSongActions(song) }
                    )
                }
            }
        }
    }
}

@Composable
private fun EmptyLibraryState(title: String, subtitle: String) {
    val c = LocalZunifyColors.current
    Column(
        modifier = Modifier.fillMaxWidth().padding(vertical = 64.dp, horizontal = 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Icon(Icons.Rounded.LibraryMusic, null, tint = c.textMuted.copy(alpha = 0.55f), modifier = Modifier.size(44.dp))
        Spacer(Modifier.height(10.dp))
        Text(title, color = c.textPrimary, fontSize = 15.5.sp, fontWeight = FontWeight.ExtraBold)
        Spacer(Modifier.height(4.dp))
        Text(subtitle, color = c.textMuted, fontSize = 12.5.sp)
    }
}
