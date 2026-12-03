package com.fannz.zunify.ui.components

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.PlaylistAdd
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.ContentPaste
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.QueuePlayNext
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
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
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalClipboardManager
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
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.brutalHardShadow
import com.fannz.zunify.ui.theme.liquidOpticalRim
import kotlinx.coroutines.launch

/**
 * Live 4-bar equalizer spectrum indicator matching Flutter's MiniAudioSpectrumBars!
 */
@Composable
fun MiniAudioSpectrumBars(
    isPlaying: Boolean,
    color: Color,
    height: Dp = 12.dp,
    modifier: Modifier = Modifier
) {
    val inf = rememberInfiniteTransition(label = "spec_bars")
    val b1 by inf.animateFloat(0.28f, 1.0f, infiniteRepeatable(tween(420, easing = LinearEasing), RepeatMode.Reverse), label = "b1")
    val b2 by inf.animateFloat(0.95f, 0.32f, infiniteRepeatable(tween(340, easing = LinearEasing), RepeatMode.Reverse), label = "b2")
    val b3 by inf.animateFloat(0.40f, 0.96f, infiniteRepeatable(tween(490, easing = LinearEasing), RepeatMode.Reverse), label = "b3")
    val b4 by inf.animateFloat(0.85f, 0.26f, infiniteRepeatable(tween(380, easing = LinearEasing), RepeatMode.Reverse), label = "b4")
    val vals = if (isPlaying) listOf(b1, b2, b3, b4) else listOf(0.32f, 0.52f, 0.38f, 0.28f)

    Row(
        modifier = modifier.height(height),
        horizontalArrangement = Arrangement.spacedBy(2.dp),
        verticalAlignment = Alignment.Bottom
    ) {
        vals.forEach { frac ->
            Box(
                modifier = Modifier
                    .width(2.4.dp)
                    .height(height * frac.coerceIn(0.22f, 1f))
                    .clip(RoundedCornerShape(2.dp))
                    .background(color)
            )
        }
    }
}

@Composable
fun ZunifyArtwork(
    url: String,
    size: Dp,
    cornerRadius: Dp = 10.dp,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val effR = when {
        c.isIpod -> cornerRadius.coerceAtMost(8.dp)
        c.isBrutal -> cornerRadius.coerceAtMost(12.dp)
        else -> cornerRadius
    }
    val shape = RoundedCornerShape(effR)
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

/**
 * Matches Flutter's IosGlassPillButton:
 * - Liquid Glass: translucent smoked glass with tint bloom + optical rim (NEVER loud solid opaque!)
 * - Neo-Brutalism: bold ink border + zero-blur 2.2dp hard offset shadow + press snap-into-shadow
 * - Classic iPod: crisp contrast-safe capsule with blue accent
 */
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
    val scale by animateFloatAsState(if (pressed && !c.isBrutal) 0.95f else 1f, tween(90), label = "pill_scale")
    val pressOff by animateDpAsState(if (pressed && c.isBrutal) 2.dp else 0.dp, tween(70), label = "pill_off")

    val tint = activeColor ?: c.uiAccent
    val onTint = when {
        activeColor != null -> if (activeColor.luminance() > 0.44f) Color(0xFF111111) else Color.White
        else -> c.onAccent
    }
    val r = if (c.isBrutal) 11.dp else 99.dp
    val shape = RoundedCornerShape(r)

    val deco = when {
        c.isBrutal -> {
            val bg = if (active) tint else c.cardBg
            Modifier
                .brutalHardShadow(offsetDp = if (pressed) 0.5.dp else 2.2.dp, cornerRadius = r, shadowColor = c.brutalShadow)
                .offset(x = pressOff, y = pressOff)
                .clip(shape)
                .background(bg)
                .border(BorderStroke(1.7.dp, c.brutalBorder), shape)
        }
        c.isIpod -> {
            val bg = if (active) tint else c.cardBg
            Modifier
                .clip(shape)
                .background(bg)
                .border(BorderStroke(1.dp, if (active) tint else c.ipodWheelBorder), shape)
        }
        else -> {
            // Liquid Glass: Translucent frosted glass pill + specular rim!
            val bgBrush = if (active) {
                Brush.linearGradient(listOf(tint.copy(alpha = 0.30f), tint.copy(alpha = 0.16f)))
            } else {
                Brush.linearGradient(listOf(Color(0x20FFFFFF), Color(0x10FFFFFF)))
            }
            val borderCol = if (active) tint.copy(alpha = 0.58f) else Color(0x28FFFFFF)
            Modifier
                .clip(shape)
                .background(bgBrush)
                .border(BorderStroke(1.dp, borderCol), shape)
        }
    }

    val fg = when {
        c.isLiquid && active -> Color.White
        active -> onTint
        else -> c.textPrimary
    }
    val iconTint = when {
        c.isLiquid && active -> if (activeColor != null) activeColor else c.accentText
        else -> fg
    }

    Row(
        modifier = modifier
            .scale(scale)
            .then(deco)
            .clickable(interactionSource = interaction, indication = null) {
                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onClick()
            }
            .padding(horizontal = 13.dp, vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center
    ) {
        if (icon != null) {
            Icon(icon, contentDescription = null, tint = iconTint, modifier = Modifier.size(15.dp))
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
    val haptic = LocalHapticFeedback.current
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed && !c.isBrutal) 0.92f else 1f, tween(85), label = "icon_scale")
    val pressOff by animateDpAsState(if (pressed && c.isBrutal) 2.dp else 0.dp, tween(70), label = "icon_off")

    val tint = activeColor ?: c.uiAccent
    val onTint = if (activeColor != null) {
        if (activeColor.luminance() > 0.44f) Color(0xFF111111) else Color.White
    } else c.onAccent
    val r = if (c.isBrutal) 12.dp else (size / 2)
    val shape = if (c.isBrutal) RoundedCornerShape(12.dp) else CircleShape

    val deco = when {
        c.isBrutal -> {
            Modifier
                .brutalHardShadow(offsetDp = if (pressed) 0.5.dp else 2.2.dp, cornerRadius = r, shadowColor = c.brutalShadow)
                .offset(x = pressOff, y = pressOff)
                .clip(shape)
                .background(if (active) tint else c.cardBg)
                .border(BorderStroke(1.7.dp, c.brutalBorder), shape)
        }
        c.isIpod -> {
            Modifier
                .clip(shape)
                .background(if (active) tint else c.ipodWheelBg)
                .border(BorderStroke(1.dp, if (active) tint else c.ipodWheelBorder), shape)
        }
        else -> {
            val bg = if (active) tint.copy(alpha = 0.26f) else Color(0x1CFFFFFF)
            val rim = if (active) tint.copy(alpha = 0.58f) else Color(0x2AFFFFFF)
            Modifier
                .clip(shape)
                .background(bg)
                .border(BorderStroke(1.dp, rim), shape)
        }
    }

    val fg = when {
        c.isLiquid && active -> if (activeColor != null) activeColor else c.accentText
        active -> onTint
        else -> c.textPrimary
    }

    Box(
        modifier = modifier
            .size(size)
            .scale(scale)
            .then(deco)
            .clickable(interactionSource = interaction, indication = null) {
                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onClick()
            },
        contentAlignment = Alignment.Center
    ) {
        Icon(icon, contentDescription = contentDescription, tint = fg, modifier = Modifier.size(iconSize))
    }
}

@Composable
fun ZunifySectionHeader(
    title: String,
    subtitle: String? = null,
    actionLabel: String? = null,
    onAction: (() -> Unit)? = null,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                color = c.textPrimary,
                fontSize = 18.sp,
                fontWeight = FontWeight.ExtraBold,
                letterSpacing = (-0.3).sp
            )
            if (!subtitle.isNullOrBlank()) {
                Spacer(Modifier.height(2.dp))
                Text(
                    text = subtitle,
                    color = c.textMuted,
                    fontSize = 11.8.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
        if (actionLabel != null && onAction != null) {
            Text(
                text = actionLabel,
                color = c.uiAccentText,
                fontSize = 12.2.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClick = onAction)
                    .padding(horizontal = 8.dp, vertical = 4.dp)
            )
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ZunifySongRow(
    song: Song,
    isCurrent: Boolean,
    isPlaying: Boolean = isCurrent,
    isFavorite: Boolean,
    isDownloaded: Boolean,
    downloadProgress: Float? = null,
    rank: Int? = null,
    onClick: () -> Unit,
    onMoreClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val haptic = LocalHapticFeedback.current
    val r = if (c.isBrutal) 13.dp else 14.dp
    val shape = RoundedCornerShape(r)

    val rowDeco = when {
        isCurrent && c.isBrutal -> Modifier
            .brutalHardShadow(2.4.dp, r, c.brutalShadow)
            .clip(shape)
            .background(c.cardBg)
            .border(BorderStroke(1.8.dp, c.brutalBorder), shape)
        isCurrent && c.isIpod -> Modifier
            .clip(shape)
            .background(c.ipodAccent.copy(alpha = if (c.isLightCanvas) 0.12f else 0.18f))
            .border(BorderStroke(1.dp, c.ipodAccent.copy(alpha = 0.45f)), shape)
        isCurrent -> Modifier
            .clip(shape)
            .background(c.uiAccent.copy(alpha = 0.14f))
            .border(BorderStroke(1.dp, c.uiAccent.copy(alpha = 0.35f)), shape)
        else -> Modifier.clip(shape)
    }

    val favTint = if (c.isBrutal) Color(0xFFE11D48) else c.uiAccentText

    Row(
        modifier = modifier
            .fillMaxWidth()
            .then(rowDeco)
            .combinedClickable(
                onClick = onClick,
                onLongClick = {
                    haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                    onMoreClick()
                }
            )
            .padding(horizontal = 10.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        if (rank != null) {
            Box(modifier = Modifier.width(24.dp), contentAlignment = Alignment.Center) {
                Text(
                    text = rank.toString().padStart(2, '0'),
                    color = if (rank <= 3) c.textPrimary else c.textMuted,
                    fontSize = 12.5.sp,
                    fontWeight = if (rank <= 3) FontWeight.Black else FontWeight.Bold
                )
            }
            Spacer(Modifier.width(6.dp))
        }

        Box(contentAlignment = Alignment.Center) {
            ZunifyArtwork(url = song.compactThumbUrl, size = 48.dp, cornerRadius = 11.dp)
            if (isCurrent) {
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .clip(RoundedCornerShape(if (c.isIpod) 8.dp else 11.dp))
                        .background(Color(0x88000000)),
                    contentAlignment = Alignment.Center
                ) {
                    MiniAudioSpectrumBars(isPlaying = isPlaying, color = Color.White, height = 14.dp)
                }
            }
        }

        Spacer(Modifier.width(12.dp))

        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = song.title,
                color = if (isCurrent) c.uiAccentText else c.textPrimary,
                fontSize = 14.sp,
                fontWeight = if (isCurrent) FontWeight.ExtraBold else FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Spacer(Modifier.height(2.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (isDownloaded) {
                    Icon(
                        imageVector = Icons.Rounded.DownloadDone,
                        contentDescription = "Offline",
                        tint = c.uiAccentText,
                        modifier = Modifier.size(13.dp)
                    )
                    Spacer(Modifier.width(4.dp))
                }
                Text(
                    text = song.artist,
                    color = c.textMuted,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Medium,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false)
                )
            }
        }

        if (downloadProgress != null) {
            CircularProgressIndicator(
                progress = { downloadProgress.coerceIn(0f, 1f) },
                color = c.uiAccent,
                strokeWidth = 2.dp,
                modifier = Modifier.padding(end = 6.dp).size(18.dp)
            )
        } else if (isFavorite) {
            Icon(
                imageVector = Icons.Rounded.Favorite,
                contentDescription = "Disukai",
                tint = favTint,
                modifier = Modifier.padding(end = 4.dp).size(15.dp)
            )
        }

        IconButton(onClick = onMoreClick, modifier = Modifier.size(34.dp)) {
            Icon(
                imageVector = Icons.Rounded.MoreVert,
                contentDescription = "Opsi lagu",
                tint = c.textMuted,
                modifier = Modifier.size(18.dp)
            )
        }
    }
}

fun extractPrimaryArtistName(rawArtist: String): String =
    rawArtist.split(Regex("\\s*(?:feat\\.?|ft\\.?|&|,|×|x)\\s*", RegexOption.IGNORE_CASE))
        .firstOrNull()?.trim()?.ifBlank { rawArtist } ?: rawArtist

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
    onShareCard: (() -> Unit)? = null,
    onRemoveFromPlaylist: (() -> Unit)? = null
) {
    val c = LocalZunifyColors.current
    var showPlaylistPicker by remember { mutableStateOf(false) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp)
                .padding(bottom = 26.dp)
        ) {
            // Song Header with duration & quick heart toggle (matching Flutter showSongActionSheet)
            Row(verticalAlignment = Alignment.CenterVertically) {
                ZunifyArtwork(url = song.highResArtUrl, size = 54.dp, cornerRadius = 12.dp)
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = song.title,
                        color = c.textPrimary,
                        fontSize = 15.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = "${song.artist} • ${song.formattedDuration}",
                        color = c.textMuted,
                        fontSize = 12.2.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                IconButton(onClick = { onToggleFavorite() }) {
                    Icon(
                        imageVector = if (isFavorite) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                        contentDescription = "Suka",
                        tint = if (isFavorite) (if (c.isBrutal) Color(0xFFE11D48) else c.uiAccentText) else c.textMuted
                    )
                }
            }

            Spacer(Modifier.height(14.dp))
            HorizontalDivider(color = c.divider)
            Spacer(Modifier.height(8.dp))

            SheetActionItem(Icons.Rounded.QueuePlayNext, "Putar Berikutnya") {
                onPlayNext(); onDismiss()
            }
            SheetActionItem(Icons.AutoMirrored.Rounded.QueueMusic, "Tambahkan ke Antrean") {
                onAddToQueue(); onDismiss()
            }
            SheetActionItem(Icons.AutoMirrored.Rounded.PlaylistAdd, "Simpan ke Playlist") {
                showPlaylistPicker = true
            }
            SheetActionItem(
                icon = if (isDownloaded) Icons.Rounded.DeleteOutline else Icons.Rounded.Download,
                label = if (isDownloaded) "Hapus dari Unduhan Offline" else "Unduh untuk Offline"
            ) {
                onDownloadToggle(); onDismiss()
            }
            if (onShareCard != null) {
                SheetActionItem(Icons.Rounded.Share, "Bagikan Kartu / Lirik") {
                    onDismiss(); onShareCard()
                }
            }
            SheetActionItem(Icons.Rounded.Person, "Lihat Profil ${extractPrimaryArtistName(song.artist)}") {
                onDismiss(); onOpenArtist()
            }
            if (canRemoveFromPlaylist && onRemoveFromPlaylist != null) {
                SheetActionItem(Icons.Rounded.DeleteOutline, "Hapus dari Playlist Ini", tint = Color(0xFFFF5C77)) {
                    onRemoveFromPlaylist(); onDismiss()
                }
            }
        }
    }

    if (showPlaylistPicker) {
        AddToPlaylistDialog(
            playlists = playlists,
            onDismiss = { showPlaylistPicker = false },
            onSelectPlaylist = { plId ->
                onAddToPlaylist(plId)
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
            .padding(horizontal = 6.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(36.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(if (tint != null) tint.copy(alpha = 0.14f) else c.subtleFill),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, contentDescription = null, tint = fg, modifier = Modifier.size(19.dp))
        }
        Spacer(Modifier.width(12.dp))
        Text(
            text = label,
            color = fg,
            fontSize = 14.sp,
            fontWeight = FontWeight.SemiBold,
            modifier = Modifier.weight(1f),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.textMuted, modifier = Modifier.size(18.dp))
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AddToPlaylistDialog(
    playlists: List<Playlist>,
    onDismiss: () -> Unit,
    onSelectPlaylist: (String) -> Unit,
    onCreateNew: (String) -> Unit
) {
    val c = LocalZunifyColors.current
    var showCreate by remember { mutableStateOf(false) }
    var newName by remember { mutableStateOf("") }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp)
                .padding(bottom = 26.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    "Simpan ke Playlist",
                    color = c.textPrimary,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Black,
                    modifier = Modifier.weight(1f)
                )
                ZunifyPillButton(
                    label = "Playlist Baru",
                    icon = Icons.Rounded.Add,
                    active = true,
                    onClick = { showCreate = true }
                )
            }
            Spacer(Modifier.height(14.dp))
            if (playlists.isEmpty()) {
                Text(
                    "Belum ada playlist. Buat yang pertama sekarang!",
                    color = c.textMuted,
                    fontSize = 13.sp,
                    modifier = Modifier.padding(vertical = 18.dp)
                )
            } else {
                LazyColumn(
                    modifier = Modifier.heightIn(max = 300.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    items(playlists, key = { it.id }) { pl ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(14.dp))
                                .background(c.subtleFill)
                                .border(0.8.dp, c.divider, RoundedCornerShape(14.dp))
                                .clickable { onSelectPlaylist(pl.id) }
                                .padding(horizontal = 12.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(38.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(c.uiAccent.copy(alpha = 0.16f)),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.Rounded.MusicNote, null, tint = c.uiAccentText, modifier = Modifier.size(19.dp))
                            }
                            Spacer(Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(pl.name, color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text("${pl.songs.size} lagu", color = c.textMuted, fontSize = 11.5.sp)
                            }
                            Icon(Icons.Rounded.Add, null, tint = c.uiAccentText, modifier = Modifier.size(20.dp))
                        }
                    }
                }
            }
        }
    }

    if (showCreate) {
        AlertDialog(
            onDismissRequest = { showCreate = false },
            containerColor = c.sheetBg,
            title = { Text("Playlist Baru", color = c.textPrimary, fontWeight = FontWeight.ExtraBold) },
            text = {
                OutlinedTextField(
                    value = newName,
                    onValueChange = { newName = it },
                    placeholder = { Text("Nama playlist...") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                ZunifyPillButton(
                    label = "Buat",
                    active = true,
                    onClick = {
                        if (newName.isNotBlank()) {
                            onCreateNew(newName.trim())
                            showCreate = false
                        }
                    }
                )
            },
            dismissButton = { TextButton(onClick = { showCreate = false }) { Text("Batal") } }
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ImportSpotifySheet(
    onDismiss: () -> Unit,
    onImport: suspend (String, (SpotifyImporter.ImportProgress) -> Unit) -> Playlist?,
    onImportedSuccess: ((Playlist) -> Unit)? = null
) {
    val c = LocalZunifyColors.current
    val clipboard = LocalClipboardManager.current
    val scope = rememberCoroutineScope()
    var url by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var progress by remember { mutableStateOf<SpotifyImporter.ImportProgress?>(null) }
    var statusMsg by remember { mutableStateOf<String?>(null) }

    ModalBottomSheet(
        onDismissRequest = { if (!busy) onDismiss() },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(c.uiAccent.copy(alpha = 0.16f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Link, contentDescription = null, tint = c.uiAccentText)
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "Impor Playlist Publik",
                        color = c.textPrimary,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Text(
                        text = "Spotify atau YouTube Music — tanpa login!",
                        color = c.textMuted,
                        fontSize = 12.sp
                    )
                }
            }
            Spacer(Modifier.height(14.dp))
            OutlinedTextField(
                value = url,
                onValueChange = { url = it },
                placeholder = { Text("https://open.spotify.com/playlist/... atau youtube.com/playlist?list=...") },
                singleLine = true,
                enabled = !busy,
                trailingIcon = {
                    if (!busy) {
                        TextButton(onClick = {
                            clipboard.getText()?.text?.trim()?.takeIf { it.isNotEmpty() }?.let { url = it }
                        }) {
                            Icon(Icons.Rounded.ContentPaste, null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("Tempel", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth()
            )
            if (busy && progress != null) {
                val p = progress!!
                Spacer(Modifier.height(12.dp))
                Text(
                    text = "Memproses ${p.playlistName} (${p.done}/${p.total})...",
                    color = c.uiAccentText,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold
                )
                Spacer(Modifier.height(6.dp))
                LinearProgressIndicator(
                    progress = { if (p.total > 0) p.done.toFloat() / p.total else 0f },
                    color = c.uiAccent,
                    modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(99.dp))
                )
            }
            if (statusMsg != null) {
                Spacer(Modifier.height(8.dp))
                Text(statusMsg!!, color = c.textSecondary, fontSize = 12.sp)
            }
            Spacer(Modifier.height(16.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton(
                    label = "Batal",
                    active = false,
                    onClick = { if (!busy) onDismiss() },
                    modifier = Modifier.weight(1f).height(44.dp)
                )
                ZunifyPillButton(
                    label = if (busy) "Mengimpor..." else "Impor Sekarang",
                    icon = Icons.Rounded.CloudDownload,
                    active = true,
                    onClick = {
                        if (busy || url.isBlank()) return@ZunifyPillButton
                        busy = true
                        statusMsg = null
                        scope.launch {
                            val pl = onImport(url.trim()) { pr -> progress = pr }
                            busy = false
                            if (pl != null) {
                                onDismiss()
                                onImportedSuccess?.invoke(pl)
                            } else {
                                statusMsg = "Gagal impor. Pastikan link playlist Spotify / YouTube bersifat Publik."
                            }
                        }
                    },
                    modifier = Modifier.weight(1.4f).height(44.dp)
                )
            }
        }
    }
}
