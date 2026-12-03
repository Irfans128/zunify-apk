package com.fannz.zunify.ui.player

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode as AnimRepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectVerticalDragGestures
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.BookmarkAdd
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Loop
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.RepeatOne
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material.icons.rounded.Speaker
import androidx.compose.material.icons.rounded.Usb
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.RepeatMode
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.sheets.AudioOutputBottomSheet
import com.fannz.zunify.ui.sheets.EqualizerBottomSheet
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface

@Composable
fun NowPlayingScreen(
    app: ZunifyApp,
    onDismiss: () -> Unit,
    onOpenArtist: (String, String?) -> Unit,
    onOpenShareCard: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val themeState by app.themeController.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    val posMs by app.playback.positionMs.collectAsState()
    val lib by app.library.state.collectAsState()
    val outState by app.audioOutput.state.collectAsState()

    val song = pb.currentSong ?: return

    var showLyrics by remember { mutableStateOf(false) }
    var showEqualizer by remember { mutableStateOf(false) }
    var showOutput by remember { mutableStateOf(false) }
    var showQueue by remember { mutableStateOf(false) }
    var showMoreSheet by remember { mutableStateOf(false) }

    if (c.themeMode == UiThemeMode.CLASSIC_IPOD) {
        IpodClassicPlayer(
            app = app,
            onDismiss = onDismiss,
            onOpenEqualizer = { showEqualizer = true },
            onOpenOutput = { showOutput = true },
            onOpenQueue = { showQueue = true },
            onOpenMore = { showMoreSheet = true }
        )
    } else {
        val isFav = lib.isFavorite(song.videoId)
        val outIcon = when (outState.activeCategory) {
            "bluetooth", "wired" -> Icons.Rounded.Headphones
            "usb" -> Icons.Rounded.Usb
            else -> Icons.Rounded.Speaker
        }

        ZunifyBackdrop(intensity = 0.54f) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 8.dp)
            ) {
                // Top Drag Handle + Header
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .pointerInput(Unit) {
                            var dy = 0f
                            detectVerticalDragGestures(
                                onDragStart = { dy = 0f },
                                onVerticalDrag = { _, d -> dy += d },
                                onDragEnd = { if (dy > 55f) onDismiss() }
                            )
                        },
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    ZunifyIconButton(icon = Icons.Rounded.KeyboardArrowDown, size = 38.dp, onClick = onDismiss)
                    Column(
                        modifier = Modifier.weight(1f).padding(horizontal = 10.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Text(
                            text = (pb.contextName ?: "SEDANG DIPUTAR").uppercase(),
                            color = c.textMuted,
                            fontSize = 10.sp,
                            fontWeight = FontWeight.ExtraBold,
                            letterSpacing = 0.9.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        if (pb.formatLabel.isNotBlank()) {
                            Text(
                                text = pb.formatLabel,
                                color = if (pb.isLosslessActive) Color(0xFF22C55E) else c.uiAccentText,
                                fontSize = 10.5.sp,
                                fontWeight = FontWeight.Black
                            )
                        }
                    }
                    ZunifyIconButton(icon = Icons.Rounded.MoreHoriz, size = 38.dp, onClick = { showMoreSheet = true })
                }

                Spacer(Modifier.height(10.dp))

                // Main Center Area: Artwork/Vinyl OR Full-Screen Synced Lyrics
                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                    AnimatedContent(
                        targetState = showLyrics,
                        transitionSpec = { fadeIn(tween(200)) togetherWith fadeOut(tween(150)) },
                        label = "np_body"
                    ) { lyricsVisible ->
                        if (lyricsVisible) {
                            SyncedLyricsView(
                                app = app,
                                centerAligned = themeState.lyricsCenterAligned,
                                fontScale = themeState.lyricsFontScale
                            )
                        } else {
                            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                                if (themeState.playerCoverStyle == "vinyl") {
                                    SpinningVinylArtwork(
                                        imageUrl = song.highResArtUrl,
                                        isPlaying = pb.isPlaying
                                    )
                                } else {
                                    val artShape = RoundedCornerShape(if (c.isBrutal) 18.dp else 26.dp)
                                    Box(
                                        modifier = Modifier
                                            .fillMaxWidth(0.86f)
                                            .aspectRatio(1f)
                                            .clip(artShape)
                                            .background(c.subtleFill)
                                            .then(
                                                if (c.isBrutal) Modifier.border(2.4.dp, c.brutalBorder, artShape)
                                                else Modifier.border(1.dp, Color(0x28FFFFFF), artShape)
                                            )
                                    ) {
                                        AsyncImage(
                                            model = song.highResArtUrl,
                                            contentDescription = song.title,
                                            contentScale = ContentScale.Crop,
                                            modifier = Modifier.fillMaxSize()
                                        )
                                    }
                                }
                            }
                        }
                    }
                }

                Spacer(Modifier.height(10.dp))

                // Title + Artist + Favorite
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = song.title,
                            color = c.textPrimary,
                            fontSize = 21.sp,
                            fontWeight = FontWeight.Black,
                            letterSpacing = (-0.4).sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Spacer(Modifier.height(2.dp))
                        Text(
                            text = song.artist,
                            color = c.textSecondary,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.clickable {
                                onDismiss()
                                onOpenArtist(song.artist, song.browseId)
                            }
                        )
                    }
                    Spacer(Modifier.width(10.dp))
                    ZunifyIconButton(
                        icon = if (isFav) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                        active = isFav,
                        activeColor = Color(0xFFFF4D6D),
                        size = 42.dp,
                        onClick = { app.library.toggleFavorite(song) }
                    )
                }

                if (pb.errorMessage != null) {
                    Spacer(Modifier.height(6.dp))
                    Text(pb.errorMessage!!, color = Color(0xFFEF4444), fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                }

                Spacer(Modifier.height(10.dp))

                // Waveform / Minimalist Seekbar
                ZunifyPlayerSeekbar(
                    songId = song.videoId,
                    positionMs = posMs,
                    durationMs = pb.durationMs,
                    waveformEnabled = themeState.waveformSeekbarEnabled,
                    loopStartMs = pb.loopStartMs,
                    loopEndMs = pb.loopEndMs,
                    bookmarks = pb.bookmarks,
                    onSeek = { app.playback.seekTo(it) }
                )
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(formatTimeMs(posMs), color = c.textMuted, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                    Text(formatTimeMs(pb.durationMs), color = c.textMuted, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                }

                Spacer(Modifier.height(8.dp))

                // Transport Controls
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(onClick = { app.playback.toggleShuffle() }) {
                        Icon(
                            Icons.Rounded.Shuffle,
                            contentDescription = "Acak",
                            tint = if (pb.isShuffle) c.uiAccent else c.textMuted,
                            modifier = Modifier.size(23.dp)
                        )
                    }
                    IconButton(onClick = { app.playback.skipPrevious() }, modifier = Modifier.size(48.dp)) {
                        Icon(Icons.Rounded.SkipPrevious, contentDescription = "Sebelumnya", tint = c.textPrimary, modifier = Modifier.size(34.dp))
                    }
                    Box(
                        modifier = Modifier
                            .size(66.dp)
                            .clip(if (c.isBrutal) RoundedCornerShape(18.dp) else CircleShape)
                            .background(c.uiAccent)
                            .then(
                                if (c.isBrutal) Modifier.border(2.2.dp, c.brutalBorder, RoundedCornerShape(18.dp))
                                else Modifier
                            )
                            .clickable { app.playback.togglePlayPause() },
                        contentAlignment = Alignment.Center
                    ) {
                        if (pb.isLoading) {
                            CircularProgressIndicator(color = c.onAccent, strokeWidth = 2.6.dp, modifier = Modifier.size(26.dp))
                        } else {
                            Icon(
                                imageVector = if (pb.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                contentDescription = "Putar/Jeda",
                                tint = c.onAccent,
                                modifier = Modifier.size(34.dp)
                            )
                        }
                    }
                    IconButton(onClick = { app.playback.skipNext(manual = true) }, modifier = Modifier.size(48.dp)) {
                        Icon(Icons.Rounded.SkipNext, contentDescription = "Berikutnya", tint = c.textPrimary, modifier = Modifier.size(34.dp))
                    }
                    IconButton(onClick = { app.playback.cycleRepeatMode() }) {
                        Icon(
                            imageVector = if (pb.repeatMode == RepeatMode.ONE) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat,
                            contentDescription = "Ulangi",
                            tint = if (pb.repeatMode != RepeatMode.OFF) c.uiAccent else c.textMuted,
                            modifier = Modifier.size(23.dp)
                        )
                    }
                }

                Spacer(Modifier.height(10.dp))

                // Bottom Utility Pill Row (Lirik, Output, EQ, Antrean)
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    ZunifyPillButton(
                        label = "Lirik",
                        icon = Icons.Rounded.Lyrics,
                        active = showLyrics,
                        onClick = { showLyrics = !showLyrics }
                    )
                    ZunifyIconButton(icon = outIcon, size = 38.dp, onClick = { showOutput = true })
                    ZunifyIconButton(icon = Icons.Rounded.Equalizer, size = 38.dp, onClick = { showEqualizer = true })
                    ZunifyIconButton(icon = Icons.Rounded.Share, size = 38.dp, onClick = { onOpenShareCard(song) })
                    ZunifyIconButton(icon = Icons.AutoMirrored.Rounded.QueueMusic, size = 38.dp, onClick = { showQueue = true })
                }
                Spacer(Modifier.height(6.dp))
            }
        }
    }

    if (showEqualizer) {
        EqualizerBottomSheet(app = app, onDismiss = { showEqualizer = false })
    }
    if (showOutput) {
        AudioOutputBottomSheet(app = app, onDismiss = { showOutput = false })
    }
    if (showQueue) {
        QueueBottomSheet(app = app, onDismiss = { showQueue = false })
    }
    if (showMoreSheet) {
        PlayerToolsBottomSheet(
            app = app,
            song = song,
            onDismiss = { showMoreSheet = false },
            onOpenShareCard = { showMoreSheet = false; onOpenShareCard(song) }
        )
    }
}

@Composable
private fun SpinningVinylArtwork(imageUrl: String, isPlaying: Boolean) {
    val c = LocalZunifyColors.current
    val inf = rememberInfiniteTransition(label = "vinyl_spin")
    val angle by inf.animateFloat(
        initialValue = 0f,
        targetValue = 360f,
        animationSpec = infiniteRepeatable(
            animation = tween(18_000, easing = LinearEasing),
            repeatMode = AnimRepeatMode.Restart
        ),
        label = "vinyl_angle"
    )

    Box(
        modifier = Modifier
            .fillMaxWidth(0.82f)
            .aspectRatio(1f)
            .rotate(if (isPlaying) angle else 0f)
            .clip(CircleShape)
            .background(Color(0xFF12141B))
            .border(BorderStroke(3.dp, Color(0xFF282D3B)), CircleShape),
        contentAlignment = Alignment.Center
    ) {
        AsyncImage(
            model = imageUrl,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier
                .fillMaxWidth(0.64f)
                .aspectRatio(1f)
                .clip(CircleShape)
                .border(2.dp, c.uiAccent.copy(alpha = 0.7f), CircleShape)
        )
        Box(
            modifier = Modifier
                .size(22.dp)
                .clip(CircleShape)
                .background(c.scaffoldBg)
                .border(2.dp, Color(0xFF33394A), CircleShape)
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun QueueBottomSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()
    val lib by app.library.state.collectAsState()

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 24.dp)) {
            Text("Antrean (${pb.queue.size} lagu)", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            Spacer(Modifier.height(10.dp))
            LazyColumn(
                contentPadding = PaddingValues(bottom = 24.dp),
                modifier = Modifier.height(360.dp)
            ) {
                itemsIndexed(pb.queue, key = { idx, s -> "${idx}_${s.videoId}" }) { idx, s ->
                    ZunifySongRow(
                        song = s,
                        isCurrent = idx == pb.currentIndex,
                        isFavorite = lib.isFavorite(s.videoId),
                        isDownloaded = lib.isDownloaded(s.videoId),
                        onClick = { app.playback.playQueueIndex(idx) },
                        onMoreClick = {}
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlayerToolsBottomSheet(
    app: ZunifyApp,
    song: Song,
    onDismiss: () -> Unit,
    onOpenShareCard: () -> Unit
) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()
    val lib by app.library.state.collectAsState()
    val isDl = lib.isDownloaded(song.videoId)

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Alat Pemutar Pro", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)

            // A-B Loop Section
            ZunifySurface(cornerRadius = 14.dp) {
                Column {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Loop, null, tint = c.uiAccentText, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("A-B Loop Bagian Lagu", color = c.textPrimary, fontWeight = FontWeight.ExtraBold, fontSize = 14.sp)
                    }
                    Spacer(Modifier.height(8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        ZunifyPillButton(
                            label = pb.loopStartMs?.let { "A: ${formatTimeMs(it)}" } ?: "Set Titik A",
                            active = pb.loopStartMs != null,
                            onClick = { app.playback.setLoopPointA() },
                            modifier = Modifier.weight(1f)
                        )
                        ZunifyPillButton(
                            label = pb.loopEndMs?.let { "B: ${formatTimeMs(it)}" } ?: "Set Titik B",
                            active = pb.loopEndMs != null,
                            onClick = { app.playback.setLoopPointB() },
                            modifier = Modifier.weight(1f)
                        )
                        if (pb.loopStartMs != null) {
                            ZunifyPillButton(label = "Reset", onClick = { app.playback.clearAbLoop() })
                        }
                    }
                }
            }

            // Sleep Timer
            ZunifySurface(cornerRadius = 14.dp) {
                Column {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Bedtime, null, tint = c.uiAccentText, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("Sleep Timer", color = c.textPrimary, fontWeight = FontWeight.ExtraBold, fontSize = 14.sp, modifier = Modifier.weight(1f))
                        if (pb.sleepTimerEndMs != null || pb.stopAfterCurrentSong) {
                            Text("Batal", color = Color(0xFFEF4444), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.clickable { app.playback.cancelSleepTimer() })
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf(15, 30, 45, 60).forEach { m ->
                            ZunifyPillButton(
                                label = "${m}m",
                                onClick = { app.playback.setSleepTimerMinutes(m) },
                                modifier = Modifier.weight(1f)
                            )
                        }
                        ZunifyPillButton(
                            label = "Akhir",
                            active = pb.stopAfterCurrentSong,
                            onClick = { app.playback.setStopAfterCurrentSong(!pb.stopAfterCurrentSong) },
                            modifier = Modifier.weight(1.1f)
                        )
                    }
                }
            }

            // Quick Actions: Bookmark, Download, Share Card
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ZunifyPillButton(
                    label = "Bookmark",
                    icon = Icons.Rounded.BookmarkAdd,
                    onClick = { app.playback.addBookmark() },
                    modifier = Modifier.weight(1f)
                )
                ZunifyPillButton(
                    label = if (isDl) "Tersimpan" else "Unduh",
                    icon = if (isDl) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                    active = isDl,
                    onClick = {
                        if (isDl) app.library.deleteDownload(song.videoId)
                        else app.library.downloadSong(song)
                    },
                    modifier = Modifier.weight(1f)
                )
                ZunifyPillButton(
                    label = "Bagikan",
                    icon = Icons.Rounded.Share,
                    active = true,
                    onClick = onOpenShareCard,
                    modifier = Modifier.weight(1f)
                )
            }

            if (pb.bookmarks.isNotEmpty()) {
                HorizontalDivider(color = c.divider)
                pb.bookmarks.forEach { b ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(10.dp))
                            .clickable { app.playback.seekTo(b.positionMs); onDismiss() }
                            .padding(vertical = 6.dp, horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(formatTimeMs(b.positionMs), color = c.uiAccentText, fontWeight = FontWeight.Black, fontSize = 13.sp)
                        Spacer(Modifier.width(10.dp))
                        Text(b.label, color = c.textPrimary, fontWeight = FontWeight.SemiBold, fontSize = 13.sp, modifier = Modifier.weight(1f))
                        Text("Hapus", color = c.textMuted, fontSize = 11.sp, modifier = Modifier.clickable { app.playback.removeBookmark(b.id) })
                    }
                }
            }
        }
    }
}
