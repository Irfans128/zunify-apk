package com.fannz.zunify.ui.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.PlaylistAdd
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.QueuePlayNext
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.data.SpotifyImporter
import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.ui.theme.LocalZunifyColors
import kotlinx.coroutines.launch

@Composable
fun ZunifyArtwork(
    url: String,
    size: Dp,
    cornerRadius: Dp = 10.dp,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val shape = RoundedCornerShape(if (c.isIpod) cornerRadius.coerceAtMost(8.dp) else cornerRadius)
    Box(
        modifier = modifier
            .size(size)
            .clip(shape)
            .background(c.subtleFill),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            imageVector = Icons.Rounded.MusicNote,
            contentDescription = null,
            tint = c.textMuted,
            modifier = Modifier.size(size * 0.44f)
        )
        if (url.isNotBlank()) {
            AsyncImage(
                model = url,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.matchParentSize()
            )
        }
    }
}

@Composable
fun ZunifyPillButton(
    label: String,
    icon: ImageVector? = null,
    active: Boolean = false,
    activeColor: Color? = null,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val haptic = LocalHapticFeedback.current
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.95f else 1f, tween(90), label = "pill_scale")

    val tint = activeColor ?: c.uiAccent
    val onTint = if (tint.luminance() > 0.45f) Color(0xFF111111) else Color.White
    val shape = RoundedCornerShape(if (c.isBrutal) 11.dp else 99.dp)

    val bg = when {
        active -> tint
        c.isBrutal -> c.cardBg
        c.isIpod -> c.cardBg
        else -> c.subtleFill
    }
    val fg = when {
        active -> onTint
        else -> c.textPrimary
    }
    val borderColor = when {
        c.isBrutal -> c.brutalBorder
        active -> tint
        c.isIpod -> c.ipodWheelBorder
        else -> c.divider
    }

    Row(
        modifier = modifier
            .scale(scale)
            .clip(shape)
            .background(bg)
            .border(BorderStroke(if (c.isBrutal) 1.6.dp else 1.dp, borderColor), shape)
            .clickable(interactionSource = interaction, indication = null) {
                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onClick()
            }
            .padding(horizontal = 13.dp, vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center
    ) {
        if (icon != null) {
            Icon(icon, contentDescription = null, tint = fg, modifier = Modifier.size(15.dp))
            Spacer(Modifier.width(5.dp))
        }
        Text(
            text = label,
            color = fg,
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Composable
fun ZunifyIconButton(
    icon: ImageVector,
    onClick: () -> Unit,
    size: Dp = 40.dp,
    iconSize: Dp = 20.dp,
    active: Boolean = false,
    activeColor: Color? = null,
    contentDescription: String? = null,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val tint = activeColor ?: c.uiAccent
    val onTint = if (tint.luminance() > 0.45f) Color(0xFF111111) else Color.White
    val shape = if (c.isBrutal) RoundedCornerShape(12.dp) else CircleShape
    val bg = when {
        active -> tint
        c.isBrutal -> c.cardBg
        c.isIpod -> c.ipodWheelBg
        else -> c.subtleFill
    }
    val fg = if (active) onTint else c.textPrimary
    val borderCol = when {
        c.isBrutal -> c.brutalBorder
        active -> tint
        c.isIpod -> c.ipodWheelBorder
        else -> c.divider
    }

    Box(
        modifier = modifier
            .size(size)
            .clip(shape)
            .background(bg)
            .border(BorderStroke(if (c.isBrutal) 1.6.dp else 1.dp, borderCol), shape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(icon, contentDescription = contentDescription, tint = fg, modifier = Modifier.size(iconSize))
    }
}

@Composable
fun ZunifySectionHeader(
    title: String,
    actionLabel: String? = null,
    onAction: (() -> Unit)? = null,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = title,
            color = c.textPrimary,
            fontSize = 18.sp,
            fontWeight = FontWeight.ExtraBold,
            letterSpacing = (-0.3).sp,
            modifier = Modifier.weight(1f)
        )
        if (actionLabel != null && onAction != null) {
            Text(
                text = actionLabel,
                color = c.uiAccentText,
                fontSize = 12.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClick = onAction)
                    .padding(horizontal = 6.dp, vertical = 4.dp)
            )
        }
    }
}

@Composable
fun ZunifySongRow(
    song: Song,
    isCurrent: Boolean,
    isFavorite: Boolean,
    isDownloaded: Boolean,
    downloadProgress: Float? = null,
    rank: Int? = null,
    onClick: () -> Unit,
    onMoreClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val ipodActiveBg = Color(0xFF2563EB)
    val onIpodActive = Color.White
    val shape = RoundedCornerShape(
        when (c.themeMode) {
            UiThemeMode.CLASSIC_IPOD -> 10.dp
            UiThemeMode.NEO_BRUTALISM -> 13.dp
            UiThemeMode.LIQUID_GLASS -> 14.dp
        }
    )

    val rowBg = when {
        !isCurrent -> Color.Transparent
        c.isIpod -> ipodActiveBg
        c.isBrutal -> c.accent.copy(alpha = 0.28f)
        else -> c.accent.copy(alpha = 0.14f)
    }

    val titleCol = when {
        c.isIpod && isCurrent -> onIpodActive
        c.isBrutal && isCurrent -> c.textPrimary
        isCurrent -> c.accentText
        else -> c.textPrimary
    }
    val subCol = when {
        c.isIpod && isCurrent -> onIpodActive.copy(alpha = 0.80f)
        else -> c.textMuted
    }
    val iconCol = when {
        c.isIpod && isCurrent -> onIpodActive
        else -> c.textMuted
    }

    Column(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(shape)
                .background(rowBg)
                .then(
                    if (c.isBrutal && isCurrent) Modifier.border(1.6.dp, c.brutalBorder, shape)
                    else Modifier
                )
                .clickable(onClick = onClick)
                .padding(horizontal = if (isCurrent) 10.dp else 4.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            if (rank != null) {
                Text(
                    text = "$rank",
                    color = if (c.isIpod && isCurrent) onIpodActive else if (rank <= 3) c.uiAccentText else c.textMuted,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.ExtraBold,
                    modifier = Modifier.width(26.dp)
                )
            }
            ZunifyArtwork(url = song.compactThumbUrl, size = 48.dp, cornerRadius = 10.dp)
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (isCurrent) {
                        Icon(
                            imageVector = Icons.Rounded.GraphicEq,
                            contentDescription = null,
                            tint = titleCol,
                            modifier = Modifier.size(14.dp)
                        )
                        Spacer(Modifier.width(5.dp))
                    }
                    Text(
                        text = song.title,
                        color = titleCol,
                        fontSize = 14.5.sp,
                        fontWeight = if (isCurrent) FontWeight.ExtraBold else FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Spacer(Modifier.height(2.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (isDownloaded) {
                        Icon(
                            imageVector = Icons.Rounded.DownloadDone,
                            contentDescription = null,
                            tint = if (c.isIpod && isCurrent) onIpodActive else c.uiAccentText,
                            modifier = Modifier.size(13.dp)
                        )
                        Spacer(Modifier.width(4.dp))
                    } else if (downloadProgress != null) {
                        CircularProgressIndicator(
                            progress = { downloadProgress.coerceIn(0.05f, 1f) },
                            strokeWidth = 1.8.dp,
                            color = c.uiAccentText,
                            modifier = Modifier.size(12.dp)
                        )
                        Spacer(Modifier.width(5.dp))
                    }
                    if (isFavorite) {
                        Icon(
                            imageVector = Icons.Rounded.Favorite,
                            contentDescription = null,
                            tint = if (c.isIpod && isCurrent) onIpodActive else Color(0xFFFF4D6D),
                            modifier = Modifier.size(12.dp)
                        )
                        Spacer(Modifier.width(4.dp))
                    }
                    val sub = if (song.durationSeconds > 0) "${song.artist} • ${song.formattedDuration}" else song.artist
                    Text(
                        text = sub,
                        color = subCol,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
            IconButton(onClick = onMoreClick) {
                Icon(Icons.Rounded.MoreVert, contentDescription = "Opsi", tint = iconCol, modifier = Modifier.size(20.dp))
            }
        }
        if (!isCurrent && (c.isIpod || c.isBrutal)) {
            HorizontalDivider(
                color = c.divider.copy(alpha = 0.55f),
                thickness = 0.7.dp,
                modifier = Modifier.padding(start = 60.dp)
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SongActionBottomSheet(
    song: Song,
    isFavorite: Boolean,
    isDownloaded: Boolean,
    playlists: List<Playlist>,
    canRemoveFromPlaylist: Boolean = false,
    onDismiss: () -> Unit,
    onPlayNext: () -> Unit,
    onAddToQueue: () -> Unit,
    onToggleFavorite: () -> Unit,
    onDownloadToggle: () -> Unit,
    onAddToPlaylist: (String) -> Unit,
    onCreatePlaylistWithSong: (String) -> Unit,
    onOpenArtist: () -> Unit,
    onRemoveFromPlaylist: (() -> Unit)? = null
) {
    val c = LocalZunifyColors.current
    var showPlaylistPicker by remember { mutableStateOf(false) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = c.sheetBg
    ) {
        Column(modifier = Modifier.padding(horizontal = 20.dp, vertical = 4.dp).padding(bottom = 28.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                ZunifyArtwork(url = song.compactThumbUrl, size = 50.dp, cornerRadius = 11.dp)
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(song.title, color = c.textPrimary, fontSize = 15.5.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(song.artist, color = c.textMuted, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
            Spacer(Modifier.height(14.dp))
            HorizontalDivider(color = c.divider)
            Spacer(Modifier.height(6.dp))

            SheetActionItem(Icons.Rounded.QueuePlayNext, "Putar Berikutnya") { onPlayNext(); onDismiss() }
            SheetActionItem(Icons.AutoMirrored.Rounded.QueueMusic, "Tambah ke Antrean") { onAddToQueue(); onDismiss() }
            SheetActionItem(
                icon = if (isFavorite) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                label = if (isFavorite) "Hapus dari Disukai" else "Sukai Lagu Ini",
                tint = if (isFavorite) Color(0xFFFF4D6D) else c.textPrimary
            ) { onToggleFavorite(); onDismiss() }
            SheetActionItem(Icons.AutoMirrored.Rounded.PlaylistAdd, "Tambahkan ke Playlist") { showPlaylistPicker = true }
            SheetActionItem(
                icon = if (isDownloaded) Icons.Rounded.DeleteOutline else Icons.Rounded.Download,
                label = if (isDownloaded) "Hapus Unduhan Offline" else "Unduh untuk Offline"
            ) { onDownloadToggle(); onDismiss() }
            SheetActionItem(Icons.Rounded.Person, "Lihat Profil Artis") { onOpenArtist(); onDismiss() }
            if (canRemoveFromPlaylist && onRemoveFromPlaylist != null) {
                SheetActionItem(Icons.Rounded.DeleteOutline, "Hapus dari Playlist Ini", tint = Color(0xFFEF4444)) {
                    onRemoveFromPlaylist()
                    onDismiss()
                }
            }
        }
    }

    if (showPlaylistPicker) {
        AddToPlaylistDialog(
            playlists = playlists,
            onDismiss = { showPlaylistPicker = false },
            onSelectPlaylist = { pid ->
                onAddToPlaylist(pid)
                showPlaylistPicker = false
                onDismiss()
            },
            onCreateNew = { name ->
                onCreatePlaylistWithSong(name)
                showPlaylistPicker = false
                onDismiss()
            }
        )
    }
}

@Composable
private fun SheetActionItem(
    icon: ImageVector,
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
            .padding(horizontal = 8.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, contentDescription = null, tint = fg, modifier = Modifier.size(21.dp))
        Spacer(Modifier.width(14.dp))
        Text(label, color = fg, fontSize = 14.5.sp, fontWeight = FontWeight.Bold)
    }
}

@Composable
fun AddToPlaylistDialog(
    playlists: List<Playlist>,
    onDismiss: () -> Unit,
    onSelectPlaylist: (String) -> Unit,
    onCreateNew: (String) -> Unit
) {
    val c = LocalZunifyColors.current
    var newName by remember { mutableStateOf("") }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = c.sheetBg,
        title = { Text("Simpan ke Playlist", color = c.textPrimary, fontWeight = FontWeight.ExtraBold) },
        text = {
            Column {
                OutlinedTextField(
                    value = newName,
                    onValueChange = { newName = it },
                    placeholder = { Text("Buat playlist baru...", color = c.textMuted) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                if (newName.trim().isNotEmpty()) {
                    Spacer(Modifier.height(8.dp))
                    ZunifyPillButton(
                        label = "Buat \"${newName.trim()}\"",
                        icon = Icons.Rounded.Add,
                        active = true,
                        onClick = { onCreateNew(newName.trim()) },
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                if (playlists.isNotEmpty()) {
                    Spacer(Modifier.height(12.dp))
                    playlists.take(8).forEach { pl ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .clickable { onSelectPlaylist(pl.id) }
                                .padding(vertical = 10.dp, horizontal = 6.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.AutoMirrored.Rounded.QueueMusic, null, tint = c.uiAccentText, modifier = Modifier.size(20.dp))
                            Spacer(Modifier.width(10.dp))
                            Text(pl.name, color = c.textPrimary, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                            Text("${pl.songs.size}", color = c.textMuted, fontSize = 12.sp)
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) {
                Text("Tutup", color = c.textMuted, fontWeight = FontWeight.Bold)
            }
        }
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ImportSpotifySheet(
    onDismiss: () -> Unit,
    onImport: suspend (String, (SpotifyImporter.ImportProgress) -> Unit) -> Playlist?
) {
    val c = LocalZunifyColors.current
    val scope = rememberCoroutineScope()
    var url by remember { mutableStateOf("") }
    var isLoading by remember { mutableStateOf(false) }
    var statusText by remember { mutableStateOf("") }
    var progress by remember { mutableStateOf(0f) }
    var importedOk by remember { mutableStateOf(false) }

    ModalBottomSheet(onDismissRequest = { if (!isLoading) onDismiss() }, containerColor = c.sheetBg) {
        Column(modifier = Modifier.padding(horizontal = 20.dp, vertical = 4.dp).padding(bottom = 28.dp)) {
            Text("Impor Playlist Spotify", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.ExtraBold)
            Spacer(Modifier.height(4.dp))
            Text(
                "Tempel link playlist Spotify publik (tanpa login). Lagu dicocokkan otomatis ke katalog Zunify.",
                color = c.textMuted,
                fontSize = 12.sp
            )
            Spacer(Modifier.height(14.dp))
            OutlinedTextField(
                value = url,
                onValueChange = { url = it },
                placeholder = { Text("https://open.spotify.com/playlist/...", color = c.textMuted) },
                leadingIcon = { Icon(Icons.Rounded.Link, null, tint = c.uiAccentText) },
                singleLine = true,
                enabled = !isLoading,
                modifier = Modifier.fillMaxWidth()
            )
            if (isLoading || statusText.isNotEmpty()) {
                Spacer(Modifier.height(12.dp))
                if (isLoading) {
                    LinearProgressIndicator(
                        progress = { progress.coerceIn(0.05f, 1f) },
                        color = c.uiAccent,
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(99.dp))
                    )
                    Spacer(Modifier.height(6.dp))
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (importedOk) {
                        Icon(Icons.Rounded.CheckCircle, null, tint = Color(0xFF22C55E), modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(6.dp))
                    }
                    Text(statusText, color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
            }
            Spacer(Modifier.height(16.dp))
            ZunifyPillButton(
                label = if (isLoading) "Mengimpor..." else "Mulai Impor",
                active = true,
                onClick = {
                    if (isLoading || url.isBlank()) return@ZunifyPillButton
                    isLoading = true
                    importedOk = false
                    statusText = "Membaca daftar lagu Spotify..."
                    progress = 0.08f
                    scope.launch {
                        val pl = onImport(url.trim()) { p ->
                            statusText = "${p.playlistName}: ${p.done} / ${p.total} lagu"
                            progress = if (p.total > 0) p.done.toFloat() / p.total.toFloat() else 0.5f
                        }
                        isLoading = false
                        if (pl != null) {
                            importedOk = true
                            statusText = "Berhasil impor \"${pl.name}\" (${pl.songs.size} lagu)!"
                        } else {
                            statusText = "Gagal membaca playlist. Pastikan link publik & valid."
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth().height(44.dp)
            )
        }
    }
}
