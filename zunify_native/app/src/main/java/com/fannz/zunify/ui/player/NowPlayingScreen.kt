package com.fannz.zunify.ui.player

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Album
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.BookmarkAdd
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CropSquare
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
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.Translate
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.PlaybackSpeedPresets
import com.fannz.zunify.model.RepeatMode
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.ui.components.MiniAudioSpectrumBars
import com.fannz.zunify.ui.components.SongActionBottomSheet
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.extractPrimaryArtistName
import com.fannz.zunify.ui.sheets.AudioOutputBottomSheet
import com.fannz.zunify.ui.sheets.EqualizerBottomSheet
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow
import com.fannz.zunify.ui.theme.liquidOpticalRim
import kotlinx.coroutines.delay
import java.util.Locale
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/**
 * Full-Screen Now Playing matching Flutter v3.0.0:
 * - Routes Classic iPod -> IpodClassicPlayer
 * - Live drag-down pill + translation/corner-rounding dismiss physics
 * - Borderless header (ArrowBack + "LIRIK" in lyrics mode; MoreHoriz opens SongActionBottomSheet!)
 * - 3D Artwork (pause scale 0.90 + swipe left/right/up + Cover/Vinyl floating toggle + ambient glow/brutal shadow)
 * - FIXED Spinning Vinyl Disc (zero pause snap-reset! 48-bar circular spectrum + sweep sheen + micro-grooves)
 * - Fullscreen Lyrics Collapsed Mini Bottom Bar (gives 85% height to lyrics!) + Lyrics Settings Sheet
 * - Unified Floating Bottom Utility Capsule (5 icons + live output dot, sleep countdown, download ring, queue count)
 * - Complete Audio Tools (Tempo & Pitch Studio, dedicated Sleep Timer, Quality, Crossfade, A-B, Bookmarks) & Queue!
 */
@Composable
fun NowPlayingScreen(
    app: ZunifyApp,
    onDismiss: () -> Unit,
    onOpenArtist: (String, String?) -> Unit,
    onOpenShareCard: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val ts by app.themeController.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    val posMs by app.playback.positionMs.collectAsState()
    val lib by app.library.state.collectAsState()
    val lyr by app.lyricsEngine.state.collectAsState()
    val outState by app.audioOutput.state.collectAsState()
    val song = pb.currentSong ?: return

    var showLyrics by remember { mutableStateOf(false) }
    var showQueue by remember { mutableStateOf(false) }
    var showEq by remember { mutableStateOf(false) }
    var showOutput by remember { mutableStateOf(false) }
    var showTools by remember { mutableStateOf(false) }
    var showSongActions by remember { mutableStateOf(false) }
    var showLyricsSettings by remember { mutableStateOf(false) }
    var showSpeedStudio by remember { mutableStateOf(false) }
    var showSleepSheet by remember { mutableStateOf(false) }

    if (c.themeMode == UiThemeMode.CLASSIC_IPOD) {
        IpodClassicPlayer(
            app = app,
            onDismiss = onDismiss,
            onOpenQueue = { showQueue = true },
            onOpenOutput = { showOutput = true },
            onOpenTools = { showTools = true }
        )
        PlayerOverlays(
            app = app,
            song = song,
            showQueue = showQueue, onDismissQueue = { showQueue = false },
            showEq = showEq, onDismissEq = { showEq = false },
            showOutput = showOutput, onDismissOutput = { showOutput = false },
            showTools = showTools, onDismissTools = { showTools = false },
            showSongActions = showSongActions, onDismissSongActions = { showSongActions = false },
            showLyricsSettings = showLyricsSettings, onDismissLyricsSettings = { showLyricsSettings = false },
            showSpeedStudio = showSpeedStudio, onDismissSpeedStudio = { showSpeedStudio = false },
            showSleepSheet = showSleepSheet, onDismissSleepSheet = { showSleepSheet = false },
            onOpenEq = { showTools = false; showEq = true },
            onOpenOutput = { showTools = false; showOutput = true },
            onOpenSpeed = { showTools = false; showSpeedStudio = true },
            onOpenSleep = { showTools = false; showSleepSheet = true },
            onOpenArtist = onOpenArtist,
            onOpenShareCard = onOpenShareCard
        )
        return
    }

    // Live Drag-to-Dismiss Physics (smooth Y shift + corner rounding + scale down!)
    var dragOffsetY by remember { mutableFloatStateOf(0f) }
    val dragProgress = (dragOffsetY / 360f).coerceIn(0f, 1f)
    val dragCorner = (dragProgress * 28f).dp

    val latestOnDismiss by rememberUpdatedState(onDismiss)

    Box(
        modifier = Modifier
            .fillMaxSize()
            .graphicsLayer {
                translationY = dragOffsetY.coerceAtLeast(0f)
                val sc = 1f - dragProgress * 0.06f
                scaleX = sc
                scaleY = sc
            }
            .clip(RoundedCornerShape(topStart = dragCorner, topEnd = dragCorner))
    ) {
        ZunifyBackdrop(intensity = 0.62f, imageUrl = song.highResArtUrl) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                // 1. Top Drag Handle Pill (turns accent while dragging!)
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(22.dp)
                        .pointerInput(Unit) {
                            detectVerticalDragGestures(
                                onDragEnd = {
                                    if (dragOffsetY > 110f) latestOnDismiss()
                                    dragOffsetY = 0f
                                },
                                onDragCancel = { dragOffsetY = 0f },
                                onVerticalDrag = { _, dy ->
                                    dragOffsetY = (dragOffsetY + dy).coerceAtLeast(0f)
                                }
                            )
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Box(
                        modifier = Modifier
                            .width(40.dp)
                            .height(4.5.dp)
                            .clip(RoundedCornerShape(99.dp))
                            .background(if (dragOffsetY > 8f) c.uiAccent else c.textMuted.copy(alpha = 0.45f))
                    )
                }

                // 2. Borderless Top Bar (ArrowBack + "LIRIK" in lyrics mode; MoreHoriz -> SongActionBottomSheet!)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .clickable { if (showLyrics) showLyrics = false else onDismiss() },
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = if (showLyrics) Icons.AutoMirrored.Rounded.ArrowBack else Icons.Rounded.KeyboardArrowDown,
                            contentDescription = "Tutup",
                            tint = c.textPrimary,
                            modifier = Modifier.size(if (showLyrics) 22.dp else 28.dp)
                        )
                    }
                    Column(
                        modifier = Modifier.weight(1f),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Text(
                            text = if (showLyrics) "LIRIK" else (pb.contextName ?: "SEDANG DIPUTAR").uppercase(),
                            color = c.textMuted,
                            fontSize = 10.sp,
                            fontWeight = FontWeight.Black,
                            letterSpacing = 1.2.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        if (!showLyrics && pb.formatLabel.isNotBlank()) {
                            Spacer(Modifier.height(2.dp))
                            Text(
                                text = pb.formatLabel,
                                color = if (pb.isLosslessActive) Color(0xFFF59E0B) else c.uiAccentText,
                                fontSize = 10.5.sp,
                                fontWeight = FontWeight.ExtraBold
                            )
                        }
                    }
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .clickable { showSongActions = true },
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.MoreHoriz, contentDescription = "Opsi Lagu", tint = c.textPrimary, modifier = Modifier.size(24.dp))
                    }
                }

                // 3. Center Stage: Fullscreen Lyrics OR 3D Artwork / Spinning Vinyl
                if (showLyrics) {
                    // 85% Screen Height for Fullscreen Synced Lyrics!
                    SyncedLyricsView(
                        app = app,
                        centerAligned = ts.lyricsCenterAligned,
                        fontScale = ts.lyricsFontScale,
                        modifier = Modifier.weight(1f).fillMaxWidth()
                    )

                    // Flutter's Whisper-Thin Collapsed Lyrics Mini Control Bar!
                    LyricsCollapsedMiniBar(
                        app = app,
                        song = song,
                        posMs = posMs,
                        durationMs = pb.durationMs.coerceAtLeast(1L),
                        isPlaying = pb.isPlaying,
                        hasNonLatin = lyr.lyrics?.hasNonLatinScript == true,
                        canTranslate = lyr.lyrics?.shouldShowTranslation == true,
                        showRoman = lyr.showRomanization,
                        showTrans = lyr.showTranslation,
                        onOpenLyricsSettings = { showLyricsSettings = true }
                    )
                } else {
                    // Cover Mode: 3D Artwork vs Spinning Vinyl with swipe gestures & floating toggle!
                    var artDragX by remember { mutableFloatStateOf(0f) }
                    var artDragY by remember { mutableFloatStateOf(0f) }
                    val playScale by animateFloatAsState(if (pb.isPlaying) 1.0f else 0.90f, tween(280), label = "art_sc")
                    val isVinyl = ts.playerCoverStyle == "vinyl"

                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxWidth()
                            .pointerInput(song.videoId) {
                                detectHorizontalDragGestures(
                                    onDragStart = { artDragX = 0f },
                                    onHorizontalDrag = { _, dx -> artDragX += dx },
                                    onDragEnd = {
                                        if (artDragX < -75f) app.playback.skipNext(manual = true)
                                        else if (artDragX > 75f) app.playback.skipPrevious()
                                        artDragX = 0f
                                    }
                                )
                            }
                            .pointerInput(song.videoId) {
                                detectVerticalDragGestures(
                                    onDragStart = { artDragY = 0f },
                                    onVerticalDrag = { _, dy -> artDragY += dy },
                                    onDragEnd = {
                                        if (artDragY < -70f) showLyrics = true
                                        else if (artDragY > 95f) onDismiss()
                                        artDragY = 0f
                                    }
                                )
                            },
                        contentAlignment = Alignment.Center
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth(0.86f)
                                .aspectRatio(1f)
                                .graphicsLayer {
                                    scaleX = playScale
                                    scaleY = playScale
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            if (isVinyl) {
                                SpinningVinylDisc(
                                    artUrl = song.highResArtUrl,
                                    isPlaying = pb.isPlaying,
                                    accent = c.uiAccent,
                                    secondary = c.secondaryAccent
                                )
                            } else {
                                val r = if (c.isBrutal) 18.dp else 28.dp
                                val shape = RoundedCornerShape(r)
                                val artDeco = when {
                                    c.isBrutal -> Modifier
                                        .brutalHardShadow(if (pb.isPlaying) 6.dp else 4.dp, r, c.brutalShadow)
                                        .clip(shape)
                                        .border(2.6.dp, c.brutalBorder, shape)
                                    else -> Modifier
                                        .shadow(
                                            elevation = if (pb.isPlaying) 28.dp else 14.dp,
                                            shape = shape,
                                            ambientColor = c.ambient,
                                            spotColor = c.ambient
                                        )
                                        .clip(shape)
                                        .border(1.1.dp, Color(0x33FFFFFF), shape)
                                }
                                Box(modifier = Modifier.fillMaxSize().then(artDeco)) {
                                    AsyncImage(
                                        model = song.highResArtUrl,
                                        contentDescription = song.title,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                            }

                            // Floating 32dp Cover 3D <-> Vinyl Quick Toggle Button (top-right of artwork!)
                            Box(
                                modifier = Modifier
                                    .align(Alignment.TopEnd)
                                    .padding(10.dp)
                                    .size(32.dp)
                                    .clip(CircleShape)
                                    .background(Color(0x990A0C12))
                                    .border(0.9.dp, Color(0x40FFFFFF), CircleShape)
                                    .clickable {
                                        app.themeController.setPlayerCoverStyle(if (isVinyl) "artwork" else "vinyl")
                                    },
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(
                                    imageVector = if (isVinyl) Icons.Rounded.CropSquare else Icons.Rounded.Album,
                                    contentDescription = "Ganti gaya sampul",
                                    tint = Color.White,
                                    modifier = Modifier.size(16.dp)
                                )
                            }
                        }
                    }

                    // 4. Title / Artist (with chevron) + Borderless Share & Favorite Icons
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(top = 6.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = song.title,
                                color = c.textPrimary,
                                fontSize = 21.sp,
                                fontWeight = FontWeight.Black,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Spacer(Modifier.height(2.dp))
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .clip(RoundedCornerShape(6.dp))
                                    .clickable { onOpenArtist(extractPrimaryArtistName(song.artist), song.browseId) }
                            ) {
                                Text(
                                    text = song.artist,
                                    color = c.textSecondary,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f, fill = false)
                                )
                                Icon(
                                    imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                                    contentDescription = null,
                                    tint = c.textMuted,
                                    modifier = Modifier.size(17.dp)
                                )
                            }
                        }
                        Spacer(Modifier.width(6.dp))
                        IconButton(onClick = { onOpenShareCard(song) }, modifier = Modifier.size(38.dp)) {
                            Icon(Icons.Rounded.Share, contentDescription = "Bagikan", tint = c.textSecondary, modifier = Modifier.size(21.dp))
                        }
                        val isFav = lib.isFavorite(song.videoId)
                        IconButton(onClick = { app.library.toggleFavorite(song) }, modifier = Modifier.size(38.dp)) {
                            Icon(
                                imageVector = if (isFav) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                                contentDescription = "Suka",
                                tint = if (isFav) (if (c.isBrutal) Color(0xFFE11D48) else c.uiAccentText) else c.textSecondary,
                                modifier = Modifier.size(23.dp)
                            )
                        }
                    }

                    Spacer(Modifier.height(10.dp))

                    // 5. Animated Waveform / Apple Music Capsule Seekbar + Time Labels + A-B / Bookmark Chip!
                    ZunifyPlayerSeekbar(
                        songId = song.videoId,
                        positionMs = posMs,
                        durationMs = pb.durationMs.coerceAtLeast(1L),
                        isPlaying = pb.isPlaying,
                        waveformEnabled = ts.waveformSeekbarEnabled,
                        loopStartMs = pb.loopStartMs,
                        loopEndMs = pb.loopEndMs,
                        bookmarks = pb.bookmarks,
                        onSeek = { app.playback.seekTo(it) }
                    )
                    Spacer(Modifier.height(4.dp))
                    var bookmarkCycleIdx by remember(song.videoId) { mutableIntStateOf(0) }
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(formatTimeMs(posMs), color = c.textMuted, fontSize = 11.2.sp, fontWeight = FontWeight.Bold)

                        // Interactive Center Chip: A-B Loop OR Bookmark Jump!
                        when {
                            pb.loopStartMs != null -> {
                                val lbl = if (pb.loopEndMs != null) {
                                    "A–B ${formatTimeMs(pb.loopStartMs!!)}→${formatTimeMs(pb.loopEndMs!!)} ×"
                                } else "Loop A ${formatTimeMs(pb.loopStartMs!!)} ×"
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(99.dp))
                                        .background(c.uiAccent.copy(alpha = 0.18f))
                                        .clickable { app.playback.clearAbLoop() }
                                        .padding(horizontal = 9.dp, vertical = 2.dp)
                                ) {
                                    Text(lbl, color = c.uiAccentText, fontSize = 10.sp, fontWeight = FontWeight.Black)
                                }
                            }
                            pb.bookmarks.isNotEmpty() -> {
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(99.dp))
                                        .background(Color(0x22F59E0B))
                                        .clickable {
                                            val b = pb.bookmarks[bookmarkCycleIdx % pb.bookmarks.size]
                                            bookmarkCycleIdx++
                                            app.playback.seekTo(b.positionMs)
                                        }
                                        .padding(horizontal = 9.dp, vertical = 2.dp)
                                ) {
                                    Text("★ ${pb.bookmarks.size} Momen", color = Color(0xFFF59E0B), fontSize = 10.sp, fontWeight = FontWeight.Black)
                                }
                            }
                        }

                        Text(formatTimeMs(pb.durationMs), color = c.textMuted, fontSize = 11.2.sp, fontWeight = FontWeight.Bold)
                    }

                    if (pb.errorMessage != null) {
                        Spacer(Modifier.height(4.dp))
                        Text(pb.errorMessage!!, color = Color(0xFFFF6B6B), fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                    }

                    Spacer(Modifier.height(10.dp))

                    // 6. Primary Playback Controls (66dp White Glow Circle in Liquid Glass / Brutal Circle + Shuffle/Repeat Dots!)
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceEvenly,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            IconButton(onClick = { app.playback.toggleShuffle() }) {
                                Icon(
                                    imageVector = Icons.Rounded.Shuffle,
                                    contentDescription = "Acak",
                                    tint = if (pb.isShuffle) c.uiAccentText else c.textMuted,
                                    modifier = Modifier.size(22.dp)
                                )
                            }
                            Box(
                                modifier = Modifier
                                    .size(4.dp)
                                    .clip(CircleShape)
                                    .background(if (pb.isShuffle) c.uiAccentText else Color.Transparent)
                            )
                        }

                        IconButton(onClick = { app.playback.skipPrevious() }, modifier = Modifier.size(48.dp)) {
                            Icon(Icons.Rounded.SkipPrevious, contentDescription = "Sebelumnya", tint = c.textPrimary, modifier = Modifier.size(34.dp))
                        }

                        // Exact Flutter 66dp Play/Pause Circle!
                        val playBg = if (c.isLiquid) Color.White else c.uiAccent
                        val playFg = if (c.isLiquid) Color(0xFF111111) else c.onAccent
                        val playOuter = if (c.isBrutal) {
                            Modifier
                                .brutalHardShadow(3.5.dp, 33.dp, c.brutalShadow)
                                .border(2.4.dp, c.brutalBorder, CircleShape)
                        } else {
                            Modifier.shadow(22.dp, CircleShape, ambientColor = c.uiAccent, spotColor = c.uiAccent)
                        }
                        Box(
                            modifier = Modifier
                                .size(66.dp)
                                .then(playOuter)
                                .clip(CircleShape)
                                .background(playBg)
                                .clickable { app.playback.togglePlayPause() },
                            contentAlignment = Alignment.Center
                        ) {
                            if (pb.isLoading) {
                                CircularProgressIndicator(color = playFg, strokeWidth = 2.6.dp, modifier = Modifier.size(26.dp))
                            } else {
                                AnimatedContent(
                                    targetState = pb.isPlaying,
                                    transitionSpec = {
                                        (scaleIn(tween(140), initialScale = 0.72f) + fadeIn(tween(140))) togetherWith
                                            (scaleOut(tween(120), targetScale = 0.72f) + fadeOut(tween(120)))
                                    },
                                    label = "np_play_icon"
                                ) { playing ->
                                    Icon(
                                        imageVector = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                        contentDescription = "Play/Pause",
                                        tint = playFg,
                                        modifier = Modifier.size(36.dp)
                                    )
                                }
                            }
                        }

                        IconButton(onClick = { app.playback.skipNext(manual = true) }, modifier = Modifier.size(48.dp)) {
                            Icon(Icons.Rounded.SkipNext, contentDescription = "Berikutnya", tint = c.textPrimary, modifier = Modifier.size(34.dp))
                        }

                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            IconButton(onClick = { app.playback.cycleRepeatMode() }) {
                                Icon(
                                    imageVector = if (pb.repeatMode == RepeatMode.ONE) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat,
                                    contentDescription = "Ulangi",
                                    tint = if (pb.repeatMode != RepeatMode.OFF) c.uiAccentText else c.textMuted,
                                    modifier = Modifier.size(22.dp)
                                )
                            }
                            Box(
                                modifier = Modifier
                                    .size(4.dp)
                                    .clip(CircleShape)
                                    .background(if (pb.repeatMode != RepeatMode.OFF) c.uiAccentText else Color.Transparent)
                            )
                        }
                    }

                    Spacer(Modifier.height(14.dp))

                    // 7. Unified Floating Utility Capsule (5 Icons + Live Badges matching Flutter!)
                    val isDl = lib.isDownloaded(song.videoId)
                    val dlProg = lib.activeDownloads[song.videoId]
                    val upcomingCount = (pb.queue.size - pb.currentIndex - 1).coerceAtLeast(0)
                    val hasSleep = pb.sleepTimerEndMs != null || pb.stopAfterCurrentSong
                    val externalOutput = outState.activeCategory != "speaker"

                    val capR = if (c.isBrutal) 14.dp else 24.dp
                    val capShape = RoundedCornerShape(capR)
                    val capDeco = if (c.isBrutal) {
                        Modifier
                            .brutalHardShadow(2.6.dp, capR, c.brutalShadow)
                            .clip(capShape)
                            .background(c.cardBg)
                            .border(1.8.dp, c.brutalBorder, capShape)
                    } else {
                        Modifier
                            .clip(capShape)
                            .background(Color(0x9E141A29))
                            .liquidOpticalRim(capR, c.oledDarkMode)
                    }

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = 12.dp)
                            .then(capDeco)
                            .padding(horizontal = 6.dp, vertical = 6.dp),
                        horizontalArrangement = Arrangement.SpaceEvenly,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        UtilityDockItem(Icons.Rounded.Lyrics, active = false, badge = null) { showLyrics = true }
                        UtilityDockDivider()
                        UtilityDockItem(Icons.Rounded.Headphones, active = externalOutput, dotBadge = externalOutput) { showOutput = true }
                        UtilityDockDivider()
                        UtilityDockItem(
                            Icons.Rounded.Tune,
                            active = hasSleep || pb.speedPresetId != "normal",
                            badge = if (hasSleep) "⏱" else null
                        ) { showTools = true }
                        UtilityDockDivider()
                        Box(
                            modifier = Modifier
                                .size(38.dp)
                                .clip(CircleShape)
                                .clickable {
                                    if (isDl) app.library.deleteDownload(song.videoId)
                                    else app.library.downloadSong(song)
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            if (dlProg != null) {
                                CircularProgressIndicator(progress = { dlProg }, color = c.uiAccent, strokeWidth = 2.2.dp, modifier = Modifier.size(20.dp))
                            } else {
                                Icon(
                                    imageVector = if (isDl) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                                    contentDescription = "Unduh",
                                    tint = if (isDl) c.uiAccentText else c.textSecondary,
                                    modifier = Modifier.size(21.dp)
                                )
                            }
                        }
                        UtilityDockDivider()
                        UtilityDockItem(
                            Icons.AutoMirrored.Rounded.QueueMusic,
                            active = false,
                            badge = if (upcomingCount > 0) upcomingCount.coerceAtMost(99).toString() else null
                        ) { showQueue = true }
                    }
                }
            }
        }
    }

    PlayerOverlays(
        app = app,
        song = song,
        showQueue = showQueue, onDismissQueue = { showQueue = false },
        showEq = showEq, onDismissEq = { showEq = false },
        showOutput = showOutput, onDismissOutput = { showOutput = false },
        showTools = showTools, onDismissTools = { showTools = false },
        showSongActions = showSongActions, onDismissSongActions = { showSongActions = false },
        showLyricsSettings = showLyricsSettings, onDismissLyricsSettings = { showLyricsSettings = false },
        showSpeedStudio = showSpeedStudio, onDismissSpeedStudio = { showSpeedStudio = false },
        showSleepSheet = showSleepSheet, onDismissSleepSheet = { showSleepSheet = false },
        onOpenEq = { showTools = false; showEq = true },
        onOpenOutput = { showTools = false; showOutput = true },
        onOpenSpeed = { showTools = false; showSpeedStudio = true },
        onOpenSleep = { showTools = false; showSleepSheet = true },
        onOpenArtist = onOpenArtist,
        onOpenShareCard = onOpenShareCard
    )
}

@Composable
private fun UtilityDockItem(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    active: Boolean,
    badge: String? = null,
    dotBadge: Boolean = false,
    onClick: () -> Unit
) {
    val c = LocalZunifyColors.current
    Box(
        modifier = Modifier
            .size(38.dp)
            .clip(CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(icon, null, tint = if (active) c.uiAccentText else c.textSecondary, modifier = Modifier.size(21.dp))
        if (dotBadge) {
            Box(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(6.dp)
                    .size(7.dp)
                    .clip(CircleShape)
                    .background(Color(0xFF22C55E))
            )
        } else if (!badge.isNullOrBlank()) {
            Box(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(2.dp)
                    .clip(RoundedCornerShape(99.dp))
                    .background(c.uiAccent)
                    .padding(horizontal = 4.dp, vertical = 0.5.dp)
            ) {
                Text(badge, color = c.onAccent, fontSize = 8.sp, fontWeight = FontWeight.Black)
            }
        }
    }
}

@Composable
private fun UtilityDockDivider() {
    val c = LocalZunifyColors.current
    Box(modifier = Modifier.width(0.8.dp).height(18.dp).background(c.divider))
}

@Composable
private fun LyricsCollapsedMiniBar(
    app: ZunifyApp,
    song: Song,
    posMs: Long,
    durationMs: Long,
    isPlaying: Boolean,
    hasNonLatin: Boolean,
    canTranslate: Boolean,
    showRoman: Boolean,
    showTrans: Boolean,
    onOpenLyricsSettings: () -> Unit
) {
    val c = LocalZunifyColors.current
    val ratio = (posMs.toFloat() / durationMs.coerceAtLeast(1L).toFloat()).coerceIn(0f, 1f)
    Column(modifier = Modifier.fillMaxWidth().padding(bottom = 10.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(3.dp)) {
            drawRect(c.divider.copy(alpha = 0.4f))
            if (ratio > 0f) drawRect(c.uiAccent, size = androidx.compose.ui.geometry.Size(size.width * ratio, size.height))
        }
        Spacer(Modifier.height(10.dp))
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            ZunifyArtwork(url = song.compactThumbUrl, size = 38.dp, cornerRadius = 9.dp)
            Spacer(Modifier.width(10.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(song.title, color = c.textPrimary, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(song.artist, color = c.textMuted, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            if (hasNonLatin) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .background(if (showRoman) c.uiAccent.copy(alpha = 0.22f) else Color.Transparent)
                        .clickable { app.lyricsEngine.toggleRomanization() }
                        .padding(horizontal = 7.dp, vertical = 6.dp)
                ) {
                    Text("Aa", color = if (showRoman) c.uiAccentText else c.textMuted, fontSize = 12.sp, fontWeight = FontWeight.Black)
                }
            }
            if (canTranslate) {
                IconButton(onClick = { app.lyricsEngine.toggleTranslation() }, modifier = Modifier.size(34.dp)) {
                    Icon(Icons.Rounded.Translate, "Terjemahan", tint = if (showTrans) c.uiAccentText else c.textMuted, modifier = Modifier.size(19.dp))
                }
            }
            IconButton(onClick = onOpenLyricsSettings, modifier = Modifier.size(34.dp)) {
                Icon(Icons.Rounded.Tune, "Pengaturan Lirik", tint = c.textSecondary, modifier = Modifier.size(19.dp))
            }
            Spacer(Modifier.width(4.dp))
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(CircleShape)
                    .background(if (c.isLiquid) Color.White else c.uiAccent)
                    .clickable { app.playback.togglePlayPause() },
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                    contentDescription = "Play/Pause",
                    tint = if (c.isLiquid) Color(0xFF111111) else c.onAccent,
                    modifier = Modifier.size(22.dp)
                )
            }
        }
    }
}

/**
 * FIXED Spinning Vinyl Disc (matching Flutter `vinyl_disc_widget.dart`):
 * - Continuous frame-stepped angle that PAUSES IN PLACE without EVER snapping back to 0°!
 * - 48-bar circular animated neon audio spectrum equalizer ring around rim
 * - Anisotropic SweepGradient metallic sheen + concentric micro-grooves + accent groove ring
 * - 45% center label + 17dp dark spindle hole with accent ring
 */
@Composable
private fun SpinningVinylDisc(
    artUrl: String,
    isPlaying: Boolean,
    accent: Color,
    secondary: Color
) {
    var angle by remember { mutableFloatStateOf(0f) }
    var phase by remember { mutableFloatStateOf(0f) }

    LaunchedEffect(isPlaying) {
        if (!isPlaying) return@LaunchedEffect
        var lastNs = 0L
        while (true) {
            withFrameNanos { now ->
                if (lastNs != 0L) {
                    val dtSec = ((now - lastNs) / 1_000_000_000.0).toFloat().coerceIn(0f, 0.05f)
                    angle = (angle + dtSec * 32.7f) % 360f // ~11 sec/rev
                    phase = (phase + dtSec * 4.2f) % (2f * PI.toFloat())
                }
                lastNs = now
            }
        }
    }

    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        // 48-bar circular neon audio spectrum equalizer ring around the vinyl!
        Canvas(modifier = Modifier.fillMaxSize()) {
            val center = Offset(size.width / 2f, size.height / 2f)
            val discR = size.minDimension * 0.42f
            val bars = 48
            for (i in 0 until bars) {
                val rad = (i.toFloat() / bars) * 2f * PI.toFloat()
                val amp = if (isPlaying) {
                    (0.30f + 0.70f * (0.5f + 0.5f * sin(phase * 1.4f + i * 0.65f) * cos(phase * 0.8f - i * 0.35f)))
                } else 0.14f
                val barLen = (size.minDimension * 0.065f) * amp
                val sx = center.x + cos(rad) * (discR + 4.dp.toPx())
                val sy = center.y + sin(rad) * (discR + 4.dp.toPx())
                val ex = center.x + cos(rad) * (discR + 4.dp.toPx() + barLen)
                val ey = center.y + sin(rad) * (discR + 4.dp.toPx() + barLen)
                drawLine(
                    color = if (i % 2 == 0) accent.copy(alpha = 0.82f) else secondary.copy(alpha = 0.72f),
                    start = Offset(sx, sy),
                    end = Offset(ex, ey),
                    strokeWidth = 2.6.dp.toPx(),
                    cap = StrokeCap.Round
                )
            }
        }

        // Rotating Vinyl Platter (never resets on pause!)
        Box(
            modifier = Modifier
                .fillMaxSize(0.84f)
                .rotate(angle),
            contentAlignment = Alignment.Center
        ) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                val r = size.minDimension / 2f
                val center = Offset(r, r)
                // Anisotropic metallic vinyl sweep sheen
                drawCircle(
                    brush = Brush.sweepGradient(
                        listOf(
                            Color(0xFF0A0B0F),
                            Color(0xFF232836),
                            Color(0xFF0A0B0F),
                            Color(0xFF1E2330),
                            Color(0xFF0A0B0F)
                        ),
                        center = center
                    ),
                    radius = r,
                    center = center
                )
                // Outer accent rim
                drawCircle(
                    color = accent.copy(alpha = 0.65f),
                    radius = r - 1.dp.toPx(),
                    center = center,
                    style = Stroke(width = 2.dp.toPx())
                )
                // Concentric vinyl micro-grooves
                var gr = r * 0.52f
                while (gr < r * 0.94f) {
                    drawCircle(
                        color = Color(0x18FFFFFF),
                        radius = gr,
                        center = center,
                        style = Stroke(width = 0.7.dp.toPx())
                    )
                    gr += 4.5.dp.toPx()
                }
                // Signature accent groove ring at 0.76r
                drawCircle(
                    color = accent.copy(alpha = 0.35f),
                    radius = r * 0.76f,
                    center = center,
                    style = Stroke(width = 1.2.dp.toPx())
                )
            }

            // 45% Center Label with 4dp black border
            Box(
                modifier = Modifier
                    .fillMaxSize(0.45f)
                    .clip(CircleShape)
                    .border(4.dp, Color(0xFF090A0E), CircleShape)
            ) {
                AsyncImage(
                    model = artUrl,
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
            }

            // 17dp Dark Spindle Hole with 2.2dp Accent Ring
            Box(
                modifier = Modifier
                    .size(17.dp)
                    .clip(CircleShape)
                    .background(Color(0xFF0A0B0F))
                    .border(2.2.dp, accent, CircleShape)
            )
        }
    }
}

@Composable
private fun PlayerOverlays(
    app: ZunifyApp,
    song: Song,
    showQueue: Boolean, onDismissQueue: () -> Unit,
    showEq: Boolean, onDismissEq: () -> Unit,
    showOutput: Boolean, onDismissOutput: () -> Unit,
    showTools: Boolean, onDismissTools: () -> Unit,
    showSongActions: Boolean, onDismissSongActions: () -> Unit,
    showLyricsSettings: Boolean, onDismissLyricsSettings: () -> Unit,
    showSpeedStudio: Boolean, onDismissSpeedStudio: () -> Unit,
    showSleepSheet: Boolean, onDismissSleepSheet: () -> Unit,
    onOpenEq: () -> Unit,
    onOpenOutput: () -> Unit,
    onOpenSpeed: () -> Unit,
    onOpenSleep: () -> Unit,
    onOpenArtist: (String, String?) -> Unit,
    onOpenShareCard: (Song) -> Unit
) {
    val lib by app.library.state.collectAsState()
    if (showQueue) QueueBottomSheet(app = app, onDismiss = onDismissQueue)
    if (showEq) EqualizerBottomSheet(app = app, onDismiss = onDismissEq)
    if (showOutput) AudioOutputBottomSheet(app = app, onDismiss = onDismissOutput)
    if (showTools) {
        PlayerToolsBottomSheet(
            app = app,
            song = song,
            onDismiss = onDismissTools,
            onOpenEq = onOpenEq,
            onOpenOutput = onOpenOutput,
            onOpenSpeedStudio = onOpenSpeed,
            onOpenSleepTimer = onOpenSleep,
            onOpenShareCard = { onDismissTools(); onOpenShareCard(song) }
        )
    }
    if (showLyricsSettings) LyricsSettingsSheet(app = app, onDismiss = onDismissLyricsSettings)
    if (showSpeedStudio) TempoPitchStudioSheet(app = app, onDismiss = onDismissSpeedStudio)
    if (showSleepSheet) SleepTimerBottomSheet(app = app, onDismiss = onDismissSleepSheet)
    if (showSongActions) {
        SongActionBottomSheet(
            song = song,
            isFavorite = lib.isFavorite(song.videoId),
            isDownloaded = lib.isDownloaded(song.videoId),
            playlists = lib.playlists,
            onDismiss = onDismissSongActions,
            onPlayNext = { app.playback.playNextInQueue(song) },
            onAddToQueue = { app.playback.addToQueue(song) },
            onToggleFavorite = { app.library.toggleFavorite(song) },
            onDownloadToggle = {
                if (lib.isDownloaded(song.videoId)) app.library.deleteDownload(song.videoId)
                else app.library.downloadSong(song)
            },
            onAddToPlaylist = { id -> app.library.addSongToPlaylist(id, song) },
            onCreatePlaylistWithSong = { name -> app.library.createPlaylist(name, song) },
            onOpenArtist = { onOpenArtist(extractPrimaryArtistName(song.artist), song.browseId) },
            onShareCard = { onOpenShareCard(song) }
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun LyricsSettingsSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val lyr by app.lyricsEngine.state.collectAsState()
    val ts by app.themeController.state.collectAsState()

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
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text("Pengaturan Lirik", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)

            if (lyr.availableSources.isNotEmpty()) {
                Text("Sumber Lirik (${lyr.lyrics?.source ?: "-"})", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    items(lyr.availableSources) { src ->
                        ZunifyPillButton(
                            label = src,
                            active = lyr.lyrics?.source == src,
                            onClick = { app.lyricsEngine.selectProvider(src) }
                        )
                    }
                }
            }

            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Lirik Rata Tengah", color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                Switch(checked = ts.lyricsCenterAligned, onCheckedChange = { app.themeController.setLyricsCenterAligned(it) })
            }

            Column {
                val secStr = String.format(Locale.US, "%+.2fs", lyr.syncOffsetMs / 1000f)
                Text("Sinkronisasi Waktu ($secStr)", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    ZunifyPillButton("-0.25s", onClick = { app.lyricsEngine.adjustSyncOffset(-250L) }, modifier = Modifier.weight(1f))
                    ZunifyPillButton("Reset", active = lyr.syncOffsetMs == 0L, onClick = { app.lyricsEngine.resetSyncOffset() }, modifier = Modifier.weight(1f))
                    ZunifyPillButton("+0.25s", onClick = { app.lyricsEngine.adjustSyncOffset(250L) }, modifier = Modifier.weight(1f))
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TempoPitchStudioSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()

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
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text("Studio Tempo & Pitch", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(PlaybackSpeedPresets.all) { preset ->
                    ZunifyPillButton(
                        label = preset.label,
                        active = pb.speedPresetId == preset.id,
                        onClick = { app.playback.applySpeedPreset(preset) }
                    )
                }
            }
            Column {
                Text("Kecepatan Tempo (${String.format(Locale.US, "%.2fx", pb.playbackSpeed)})", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                Slider(
                    value = pb.playbackSpeed,
                    onValueChange = { app.playback.setPlaybackSpeedAndPitch(it, pb.playbackPitch, "custom") },
                    valueRange = 0.6f..1.6f
                )
            }
            Column {
                Text("Nada / Pitch (${String.format(Locale.US, "%.2fx", pb.playbackPitch)})", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                Slider(
                    value = pb.playbackPitch,
                    onValueChange = { app.playback.setPlaybackSpeedAndPitch(pb.playbackSpeed, it, "custom") },
                    valueRange = 0.6f..1.5f
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SleepTimerBottomSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()
    var nowMs by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(pb.sleepTimerEndMs) {
        while (pb.sleepTimerEndMs != null) {
            nowMs = System.currentTimeMillis()
            delay(1_000L)
        }
    }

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
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.Bedtime, null, tint = c.uiAccentText)
                Spacer(Modifier.width(8.dp))
                Text("Sleep Timer", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            }
            pb.sleepTimerEndMs?.let { end ->
                val remSec = ((end - nowMs) / 1000L).coerceAtLeast(0L)
                ZunifySurface(cornerRadius = 14.dp, tint = c.uiAccent) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text("Timer Aktif", color = c.uiAccentText, fontSize = 11.sp, fontWeight = FontWeight.Black)
                            Text(
                                "${remSec / 60}m ${(remSec % 60).toString().padStart(2, '0')}d lagi",
                                color = c.textPrimary,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Black
                            )
                        }
                        ZunifyPillButton("+5 Menit", active = true, onClick = { app.playback.extendSleepTimer(5) })
                    }
                }
            }
            // 3x2 Grid (5, 10, 15, 30, 45, 60 menit)
            listOf(listOf(5, 10, 15), listOf(30, 45, 60)).forEach { rowMins ->
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    rowMins.forEach { m ->
                        ZunifyPillButton(
                            label = "${m}m",
                            onClick = { app.playback.setSleepTimerMinutes(m) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton(
                    label = "Akhir Lagu Ini",
                    active = pb.stopAfterCurrentSong,
                    onClick = { app.playback.setStopAfterCurrentSong(!pb.stopAfterCurrentSong) },
                    modifier = Modifier.weight(1f)
                )
                if (pb.sleepTimerEndMs != null || pb.stopAfterCurrentSong) {
                    ZunifyPillButton(
                        label = "Matikan",
                        onClick = { app.playback.cancelSleepTimer() },
                        modifier = Modifier.weight(1f)
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun QueueBottomSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp)
                .padding(bottom = 24.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = "Antrean Putar (${pb.queue.size})",
                    color = c.textPrimary,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Black,
                    modifier = Modifier.weight(1f)
                )
                ZunifyPillButton(
                    label = "Acak Antrean",
                    icon = Icons.Rounded.Shuffle,
                    onClick = { app.playback.shuffleUpcomingQueue() }
                )
            }
            Spacer(Modifier.height(12.dp))

            // Highlighted "SEDANG DIPUTAR" card with live MiniAudioSpectrumBars!
            pb.currentSong?.let { cur ->
                Text("SEDANG DIPUTAR", color = c.uiAccentText, fontSize = 10.sp, fontWeight = FontWeight.Black, letterSpacing = 1.sp)
                Spacer(Modifier.height(6.dp))
                ZunifySurface(cornerRadius = 14.dp, paddingHorizontal = 10.dp, paddingVertical = 8.dp, tint = c.uiAccent) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        ZunifyArtwork(url = cur.compactThumbUrl, size = 44.dp, cornerRadius = 10.dp)
                        Spacer(Modifier.width(10.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(cur.title, color = c.textPrimary, fontSize = 13.8.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(cur.artist, color = c.textMuted, fontSize = 11.8.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        MiniAudioSpectrumBars(isPlaying = pb.isPlaying, color = c.uiAccentText, height = 14.dp)
                    }
                }
                Spacer(Modifier.height(12.dp))
            }

            Text(
                text = "BERIKUTNYA DI ANTREAN • ${pb.contextName ?: "Radio"}",
                color = c.textMuted,
                fontSize = 10.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = 0.8.sp
            )
            Spacer(Modifier.height(6.dp))

            LazyColumn(
                modifier = Modifier.heightIn(max = 360.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                itemsIndexed(pb.queue, key = { idx, s -> "${idx}_${s.videoId}" }) { idx, item ->
                    if (idx == pb.currentIndex) return@itemsIndexed
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .clickable {
                                app.playback.playQueueIndex(idx)
                                onDismiss()
                            }
                            .padding(horizontal = 6.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        ZunifyArtwork(url = item.compactThumbUrl, size = 42.dp, cornerRadius = 9.dp)
                        Spacer(Modifier.width(10.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(item.title, color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(item.artist, color = c.textMuted, fontSize = 11.5.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        if (idx > pb.currentIndex + 1) {
                            IconButton(onClick = { app.playback.reorderQueue(idx, pb.currentIndex + 1) }, modifier = Modifier.size(32.dp)) {
                                Icon(Icons.Rounded.ArrowUpward, "Naikkan", tint = c.textMuted, modifier = Modifier.size(16.dp))
                            }
                        }
                        IconButton(onClick = { app.playback.removeFromQueue(idx) }, modifier = Modifier.size(32.dp)) {
                            Icon(Icons.Rounded.Close, "Hapus", tint = c.textMuted, modifier = Modifier.size(16.dp))
                        }
                    }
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
    onOpenEq: () -> Unit,
    onOpenOutput: () -> Unit,
    onOpenSpeedStudio: () -> Unit,
    onOpenSleepTimer: () -> Unit,
    onOpenShareCard: () -> Unit
) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()
    val ts by app.themeController.state.collectAsState()
    val dsp by app.dspEngine.state.collectAsState()
    val outState by app.audioOutput.state.collectAsState()
    val lib by app.library.state.collectAsState()
    val isDl = lib.isDownloaded(song.videoId)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Audio Tools", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                if (pb.formatLabel.isNotBlank()) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .background(c.uiAccent.copy(alpha = 0.16f))
                            .padding(horizontal = 8.dp, vertical = 3.dp)
                    ) {
                        Text(pb.formatLabel, color = c.uiAccentText, fontSize = 10.sp, fontWeight = FontWeight.Black)
                    }
                }
            }

            // Live Output Device Banner
            ZunifySurface(cornerRadius = 14.dp, paddingVertical = 10.dp, onClick = onOpenOutput) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Headphones, null, tint = Color(0xFF22C55E), modifier = Modifier.size(20.dp))
                    Spacer(Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("MEMUTAR DI", color = Color(0xFF22C55E), fontSize = 9.5.sp, fontWeight = FontWeight.Black)
                        Text(outState.activeDeviceName, color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                    }
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.textMuted)
                }
            }

            // 2x2 Quick Action Grid (EQ, Tempo & Pitch, Sleep Timer, Download)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton("Equalizer DSP", Icons.Rounded.Equalizer, active = dsp.eqEnabled, onClick = onOpenEq, modifier = Modifier.weight(1f).height(42.dp))
                ZunifyPillButton("Tempo & Pitch", Icons.Rounded.Speed, active = pb.speedPresetId != "normal", onClick = onOpenSpeedStudio, modifier = Modifier.weight(1f).height(42.dp))
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton("Sleep Timer", Icons.Rounded.Bedtime, active = pb.sleepTimerEndMs != null || pb.stopAfterCurrentSong, onClick = onOpenSleepTimer, modifier = Modifier.weight(1f).height(42.dp))
                ZunifyPillButton(
                    label = if (isDl) "Tersimpan" else "Unduh Offline",
                    icon = if (isDl) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                    active = isDl,
                    onClick = { if (isDl) app.library.deleteDownload(song.videoId) else app.library.downloadSong(song) },
                    modifier = Modifier.weight(1f).height(42.dp)
                )
            }

            // Quick 5-Tier Streaming Quality
            Text("Kualitas Streaming", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                items(AudioQualityTier.entries) { tier ->
                    ZunifyPillButton(
                        label = tier.label,
                        active = pb.qualityTier == tier,
                        onClick = { app.playback.setQualityTier(tier) }
                    )
                }
            }

            // Quick Crossfade
            Text("Automix Crossfade (${pb.crossfadeSeconds}d)", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                listOf(0, 2, 4, 6, 8).forEach { sec ->
                    ZunifyPillButton(
                        label = if (sec == 0) "Off" else "${sec}d",
                        active = pb.crossfadeSeconds == sec,
                        onClick = { app.playback.setCrossfadeSeconds(sec) },
                        modifier = Modifier.weight(1f)
                    )
                }
            }

            // A-B Loop & Bookmark
            ZunifySurface(cornerRadius = 14.dp, paddingVertical = 10.dp) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("A-B Loop & Momen Favorit", color = c.textPrimary, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        ZunifyPillButton(
                            label = if (pb.loopStartMs != null) "A: ${formatTimeMs(pb.loopStartMs!!)}" else "Titik A",
                            icon = Icons.Rounded.Loop,
                            active = pb.loopStartMs != null,
                            onClick = { app.playback.setLoopPointA() },
                            modifier = Modifier.weight(1f)
                        )
                        ZunifyPillButton(
                            label = if (pb.loopEndMs != null) "B: ${formatTimeMs(pb.loopEndMs!!)}" else "Titik B",
                            active = pb.loopEndMs != null,
                            onClick = { app.playback.setLoopPointB() },
                            modifier = Modifier.weight(1f)
                        )
                        if (pb.loopStartMs != null) {
                            ZunifyPillButton("Reset", onClick = { app.playback.clearAbLoop() })
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        ZunifyPillButton("Tandai Detik", Icons.Rounded.BookmarkAdd, onClick = { app.playback.addBookmark() }, modifier = Modifier.weight(1f))
                        ZunifyPillButton("Kartu Lagu", Icons.Rounded.Share, onClick = onOpenShareCard, modifier = Modifier.weight(1f))
                    }
                    if (pb.bookmarks.isNotEmpty()) {
                        LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            items(pb.bookmarks, key = { it.id }) { b ->
                                ZunifyPillButton(
                                    label = "${formatTimeMs(b.positionMs)} ×",
                                    onClick = { app.playback.seekTo(b.positionMs) }
                                )
                            }
                        }
                    }
                }
            }

            // 3 Audio Pro Toggles
            HorizontalDivider(color = c.divider)
            ToolToggleRow("Lewati Bagian Hening (Skip Silence)", pb.skipSilence) { app.playback.setSkipSilence(it) }
            ToolToggleRow("Normalisasi Volume (Auto-Gain)", dsp.loudnessEnabled) { app.dspEngine.setLoudnessNorm(it) }
            ToolToggleRow("Waveform Seekbar Dinamis", ts.waveformSeekbarEnabled) { app.themeController.setWaveformSeekbarEnabled(it) }
        }
    }
}

@Composable
private fun ToolToggleRow(label: String, checked: Boolean, onToggle: (Boolean) -> Unit) {
    val c = LocalZunifyColors.current
    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onToggle)
    }
}
