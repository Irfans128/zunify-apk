package com.fannz.zunify.ui.player

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Album
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.FastForward
import androidx.compose.material.icons.rounded.FastRewind
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.RepeatOne
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.RepeatMode
import com.fannz.zunify.ui.theme.LocalZunifyColors
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.hypot

/**
 * Authentic Classic iPod Player (100% Pixel-Faithful to Flutter `ipod_classic_player.dart`):
 * - Authentic vertical silhouette: Top Drag Handle -> Recessed Glossy LCD -> Beveled Rotary Click Wheel -> Bottom Utility Dock
 * - LCD Status Bar: 3-stop Platinum Gloss gradient, Aqua Blue Play/Pause icon, "Now Playing"/"Lirik",
 *   inline Aa (Romanization) & ID (Translation) pills, Shuffle/Repeat icons, "X of Y" counter, & Metallic Green Battery!
 * - Cover Flow LCD: 3D Perspective Tilted artwork + mirrored reflection + horizontal swipe skip +
 *   interactive draggable Glossy Aqua Progress Bar + negative remaining time (`-2:14`)!
 * - Retro White Lyrics LCD: Viral minimalist pure-white single-phrase lowercase justified lyrics + 2.5dp hairline bar!
 * - FIXED Click Wheel Scrubbing: Uses `rememberUpdatedState` + true song duration (never clamps to 10 minutes!)
 */
@Composable
fun IpodClassicPlayer(
    app: ZunifyApp,
    onDismiss: () -> Unit,
    onOpenQueue: () -> Unit,
    onOpenOutput: () -> Unit,
    onOpenTools: () -> Unit
) {
    val c = LocalZunifyColors.current
    val haptic = LocalHapticFeedback.current
    val pb by app.playback.state.collectAsState()
    val posMs by app.playback.positionMs.collectAsState()
    val lib by app.library.state.collectAsState()
    val lyr by app.lyricsEngine.state.collectAsState()
    val song = pb.currentSong ?: return

    var showLyricsInLcd by remember { mutableStateOf(false) }
    var dragDismissAccum by remember { mutableFloatStateOf(0f) }

    val isDarkIpod = !c.isLightCanvas
    val chassisGradient = if (isDarkIpod) {
        listOf(Color(0xFF1F232C), Color(0xFF14171E), Color(0xFF0A0C10))
    } else {
        listOf(Color(0xFFF3F5F8), Color(0xFFE5E9EE), Color(0xFFD5DCE4))
    }

    val livePosState by rememberUpdatedState(posMs)
    val liveDurState by rememberUpdatedState(
        if (pb.durationMs > 0L) pb.durationMs else (song.durationSeconds * 1000L).coerceAtLeast(180_000L)
    )
    val latestOnDismiss by rememberUpdatedState(onDismiss)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(chassisGradient))
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 18.dp, vertical = 6.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        // 1. Dedicated Top Drag Handle (drag down OR tap to exit Classic iPod cleanly!)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(30.dp)
                .clickable { latestOnDismiss() }
                .pointerInput(Unit) {
                    detectVerticalDragGestures(
                        onDragStart = { dragDismissAccum = 0f },
                        onVerticalDrag = { _, dy -> dragDismissAccum += dy },
                        onDragEnd = {
                            if (dragDismissAccum > 42f) latestOnDismiss()
                            dragDismissAccum = 0f
                        }
                    )
                },
            contentAlignment = Alignment.Center
        ) {
            Box(
                modifier = Modifier
                    .width(44.dp)
                    .height(4.5.dp)
                    .clip(RoundedCornerShape(99.dp))
                    .background(if (isDarkIpod) Color(0x55FFFFFF) else Color(0x40000000))
            )
        }

        // 2. Recessed Glossy Glass LCD Screen (flex weight ~1.18)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .weight(1.18f)
                .clip(RoundedCornerShape(16.dp))
                .background(if (isDarkIpod) Color(0xFF060709) else Color(0xFF11141B))
                .border(BorderStroke(2.2.dp, if (isDarkIpod) Color(0xFF343B4A) else Color(0xFF9EA6B2)), RoundedCornerShape(16.dp))
                .padding(5.dp)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .clip(RoundedCornerShape(11.dp))
                    .background(
                        if (showLyricsInLcd) Brush.verticalGradient(listOf(Color.White, Color.White))
                        else Brush.verticalGradient(listOf(Color(0xFFFFFFFF), Color(0xFFF3F6FA)))
                    )
            ) {
                // Authentic 3-Stop Platinum Glossy iPod LCD Status Bar
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(
                            Brush.verticalGradient(
                                listOf(Color(0xFFFCFDFF), Color(0xFFEAECEF), Color(0xFFD5D9E0))
                            )
                        )
                        .border(0.6.dp, Color(0xFFA7B0BE))
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    // Aqua Blue Play/Pause Icon
                    Icon(
                        imageVector = if (pb.isPlaying) Icons.Rounded.PlayArrow else Icons.Rounded.Pause,
                        contentDescription = null,
                        tint = Color(0xFF2563EB),
                        modifier = Modifier.size(15.dp)
                    )
                    Spacer(Modifier.width(4.dp))
                    Text(
                        text = if (showLyricsInLcd) "Lirik" else "Now Playing",
                        color = Color(0xFF111827),
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        modifier = Modifier.weight(1f)
                    )

                    if (showLyricsInLcd) {
                        // Inline Aa (Romanization) & ID (Translation) pills in Retro White Lyrics LCD!
                        if (lyr.lyrics?.hasNonLatinScript == true) {
                            LcdMiniPill("Aa", lyr.showRomanization) { app.lyricsEngine.toggleRomanization() }
                            Spacer(Modifier.width(4.dp))
                        }
                        if (lyr.lyrics?.shouldShowTranslation == true) {
                            LcdMiniPill("ID", lyr.showTranslation) { app.lyricsEngine.toggleTranslation() }
                            Spacer(Modifier.width(6.dp))
                        }
                    } else {
                        // Shuffle & Repeat Blue Icons + "X of Y" Queue Counter
                        if (pb.isShuffle) {
                            Icon(Icons.Rounded.Shuffle, null, tint = Color(0xFF2563EB), modifier = Modifier.size(12.dp))
                            Spacer(Modifier.width(4.dp))
                        }
                        if (pb.repeatMode != RepeatMode.OFF) {
                            Icon(
                                if (pb.repeatMode == RepeatMode.ONE) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat,
                                null,
                                tint = Color(0xFF2563EB),
                                modifier = Modifier.size(12.dp)
                            )
                            Spacer(Modifier.width(4.dp))
                        }
                        val qTotal = pb.queue.size.coerceAtLeast(1)
                        val qIdx = (pb.currentIndex + 1).coerceIn(1, qTotal)
                        Text(
                            text = "$qIdx of $qTotal",
                            color = Color(0xFF374151),
                            fontSize = 10.sp,
                            fontWeight = FontWeight.Bold
                        )
                        Spacer(Modifier.width(6.dp))
                    }

                    // Authentic Retro Metallic Green Battery Icon!
                    IpodRetroBatteryIcon()
                }

                if (showLyricsInLcd) {
                    // Viral Minimalist Pure-White Single-Phrase Lowercase Justified Retro Lyrics LCD!
                    IpodRetroWhiteLyricsBody(
                        app = app,
                        posMs = posMs,
                        durationMs = liveDurState,
                        modifier = Modifier.weight(1f)
                    )
                } else {
                    // Authentic Cover Flow LCD with 3D Perspective Tilt + Mirrored Reflection + Glossy Aqua Scrubber
                    var lcdSwipe by remember { mutableFloatStateOf(0f) }
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxWidth()
                            .pointerInput(song.videoId) {
                                detectHorizontalDragGestures(
                                    onDragStart = { lcdSwipe = 0f },
                                    onHorizontalDrag = { _, d -> lcdSwipe += d },
                                    onDragEnd = {
                                        if (lcdSwipe < -60f) app.playback.skipNext(manual = true)
                                        else if (lcdSwipe > 60f) app.playback.skipPrevious()
                                        lcdSwipe = 0f
                                    }
                                )
                            }
                            .padding(horizontal = 14.dp, vertical = 10.dp),
                        verticalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(
                            modifier = Modifier.weight(1f).fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            // 3D Perspective Tilted Artwork + Mirror Reflection Underneath!
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Box(
                                    modifier = Modifier
                                        .size(116.dp)
                                        .graphicsLayer {
                                            rotationY = 12f
                                            cameraDistance = 14f * density
                                        }
                                        .shadow(10.dp, RoundedCornerShape(6.dp))
                                        .clip(RoundedCornerShape(6.dp))
                                        .background(Color(0xFFE5E7EB))
                                ) {
                                    AsyncImage(
                                        model = song.highResArtUrl,
                                        contentDescription = song.title,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                                // Mirrored fading reflection under Cover Flow art
                                Box(
                                    modifier = Modifier
                                        .width(116.dp)
                                        .height(16.dp)
                                        .graphicsLayer {
                                            rotationY = 12f
                                            scaleY = -1f
                                            alpha = 0.20f
                                            cameraDistance = 14f * density
                                        }
                                        .clip(RoundedCornerShape(4.dp))
                                ) {
                                    AsyncImage(
                                        model = song.highResArtUrl,
                                        contentDescription = null,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                    Box(
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .background(Brush.verticalGradient(listOf(Color.White, Color.Transparent)))
                                    )
                                }
                            }

                            Spacer(Modifier.width(14.dp))

                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = song.title,
                                    color = Color(0xFF0F172A),
                                    fontSize = 15.5.sp,
                                    fontWeight = FontWeight.Black,
                                    lineHeight = 19.sp,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Spacer(Modifier.height(4.dp))
                                Text(
                                    text = song.artist,
                                    color = Color(0xFF475569),
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                if (song.album.isNotBlank()) {
                                    Spacer(Modifier.height(2.dp))
                                    Text(
                                        text = song.album,
                                        color = Color(0xFF64748B),
                                        fontSize = 11.sp,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                                Spacer(Modifier.height(6.dp))
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    if (pb.formatLabel.isNotBlank()) {
                                        Box(
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(4.dp))
                                                .background(Color(0x182563EB))
                                                .padding(horizontal = 5.dp, vertical = 2.dp)
                                        ) {
                                            Text(pb.formatLabel, color = Color(0xFF2563EB), fontSize = 9.sp, fontWeight = FontWeight.Black)
                                        }
                                    }
                                    val isFav = lib.isFavorite(song.videoId)
                                    Icon(
                                        imageVector = if (isFav) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                                        contentDescription = "Suka",
                                        tint = if (isFav) Color(0xFF2563EB) else Color(0xFF94A3B8),
                                        modifier = Modifier
                                            .size(18.dp)
                                            .clickable { app.library.toggleFavorite(song) }
                                    )
                                }
                            }
                        }

                        // Interactive Draggable Glossy Aqua Progress Bar + Negative Remaining Time (-2:14)
                        val ratio = (posMs.toFloat() / liveDurState.toFloat()).coerceIn(0f, 1f)
                        val remMs = (liveDurState - posMs).coerceAtLeast(0L)
                        Column(modifier = Modifier.fillMaxWidth()) {
                            IpodGlossyAquaProgressBar(
                                ratio = ratio,
                                onSeekRatio = { r -> app.playback.seekTo((r * liveDurState).toLong()) }
                            )
                            Spacer(Modifier.height(4.dp))
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(formatTimeMs(posMs), color = Color(0xFF475569), fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
                                Text("-${formatTimeMs(remMs)}", color = Color(0xFF475569), fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }
            }
        }

        Spacer(Modifier.height(18.dp))

        // 3. Authentic Beveled Rotary Click Wheel DIRECTLY BELOW LCD (exact iPod silhouette!)
        Box(
            modifier = Modifier
                .weight(1.02f)
                .fillMaxWidth(),
            contentAlignment = Alignment.Center
        ) {
            var lastAngle by remember { mutableStateOf<Double?>(null) }
            val wheelGradient = if (isDarkIpod) {
                Brush.linearGradient(listOf(Color(0xFF222630), Color(0xFF161922), Color(0xFF101218)))
            } else {
                Brush.linearGradient(listOf(Color(0xFFFFFFFF), Color(0xFFF6F8FB), Color(0xFFE9EEF5)))
            }
            val wheelFg = if (isDarkIpod) Color(0xFFE2E8F0) else Color(0xFF475569)

            Box(
                modifier = Modifier
                    .fillMaxHeight(0.92f)
                    .aspectRatio(1f)
                    .shadow(if (isDarkIpod) 14.dp else 10.dp, CircleShape)
                    .clip(CircleShape)
                    .background(wheelGradient)
                    .border(BorderStroke(1.4.dp, c.ipodWheelBorder), CircleShape)
                    .pointerInput(song.videoId) {
                        detectDragGestures(
                            onDragStart = { offset ->
                                val cx = size.width / 2f
                                val cy = size.height / 2f
                                val dx = offset.x - cx
                                val dy = offset.y - cy
                                lastAngle = if (hypot(dx, dy) > size.width * 0.21f) atan2(dy.toDouble(), dx.toDouble()) else null
                            },
                            onDrag = { change, _ ->
                                val cx = size.width / 2f
                                val cy = size.height / 2f
                                val dx = change.position.x - cx
                                val dy = change.position.y - cy
                                if (hypot(dx, dy) < size.width * 0.19f) return@detectDragGestures
                                val cur = atan2(dy.toDouble(), dx.toDouble())
                                val prev = lastAngle
                                if (prev != null) {
                                    var delta = cur - prev
                                    if (delta > PI) delta -= 2 * PI
                                    if (delta < -PI) delta += 2 * PI
                                    if (kotlin.math.abs(delta) > 0.14) {
                                        val jumpMs = (delta * 9_500.0).toLong()
                                        val next = (livePosState + jumpMs).coerceIn(0L, liveDurState)
                                        app.playback.seekTo(next)
                                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        lastAngle = cur
                                    }
                                } else {
                                    lastAngle = cur
                                }
                            },
                            onDragEnd = { lastAngle = null },
                            onDragCancel = { lastAngle = null }
                        )
                    },
                contentAlignment = Alignment.Center
            ) {
                // Subtle 90% inner precision ring
                Box(
                    modifier = Modifier
                        .fillMaxSize(0.90f)
                        .border(0.6.dp, c.ipodWheelBorder.copy(alpha = 0.45f), CircleShape)
                )

                // Top: MENU (closes lyrics OR exits iPod screen)
                Box(
                    modifier = Modifier
                        .align(Alignment.TopCenter)
                        .padding(top = 12.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            if (showLyricsInLcd) showLyricsInLcd = false else onDismiss()
                        }
                        .padding(horizontal = 16.dp, vertical = 6.dp)
                ) {
                    Text("MENU", color = wheelFg, fontSize = 11.5.sp, fontWeight = FontWeight.Black, letterSpacing = 1.4.sp)
                }

                // Left: Previous
                Box(
                    modifier = Modifier
                        .align(Alignment.CenterStart)
                        .padding(start = 12.dp)
                        .clip(CircleShape)
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            app.playback.skipPrevious()
                        }
                        .padding(10.dp)
                ) {
                    Icon(Icons.Rounded.FastRewind, contentDescription = "Sebelumnya", tint = wheelFg, modifier = Modifier.size(22.dp))
                }

                // Right: Next
                Box(
                    modifier = Modifier
                        .align(Alignment.CenterEnd)
                        .padding(end = 12.dp)
                        .clip(CircleShape)
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            app.playback.skipNext(manual = true)
                        }
                        .padding(10.dp)
                ) {
                    Icon(Icons.Rounded.FastForward, contentDescription = "Berikutnya", tint = wheelFg, modifier = Modifier.size(22.dp))
                }

                // Bottom: Play / Pause
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .padding(bottom = 12.dp)
                        .clip(CircleShape)
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            app.playback.togglePlayPause()
                        }
                        .padding(10.dp)
                ) {
                    Icon(
                        imageVector = if (pb.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                        contentDescription = "Play/Pause",
                        tint = wheelFg,
                        modifier = Modifier.size(23.dp)
                    )
                }

                // Concave Gradient Center Button (35% wheel diameter, blue icon + LIRIK/COVER + press scale!)
                val centerInteraction = remember { MutableInteractionSource() }
                val centerPressed by centerInteraction.collectIsPressedAsState()
                val centerScale by animateFloatAsState(if (centerPressed) 0.93f else 1f, tween(90), label = "ipod_center")
                val centerBrush = if (isDarkIpod) {
                    Brush.linearGradient(listOf(Color(0xFF0E1016), Color(0xFF1C202B)))
                } else {
                    Brush.linearGradient(listOf(Color(0xFFDCE1E8), Color(0xFFF4F6FA)))
                }
                Column(
                    modifier = Modifier
                        .fillMaxSize(0.36f)
                        .scale(centerScale)
                        .clip(CircleShape)
                        .background(centerBrush)
                        .border(BorderStroke(1.2.dp, c.ipodWheelBorder), CircleShape)
                        .clickable(interactionSource = centerInteraction, indication = null) {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            showLyricsInLcd = !showLyricsInLcd
                        },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center
                ) {
                    Icon(
                        imageVector = if (showLyricsInLcd) Icons.Rounded.Album else Icons.Rounded.Lyrics,
                        contentDescription = null,
                        tint = c.ipodAccent,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = if (showLyricsInLcd) "COVER" else "LIRIK",
                        color = wheelFg,
                        fontSize = 9.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = 0.9.sp
                    )
                }
            }
        }

        Spacer(Modifier.height(10.dp))

        // 4. Unified Floating Utility Pill Dock at the VERY BOTTOM (exact Flutter placement!)
        val isDl = lib.isDownloaded(song.videoId)
        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(99.dp))
                .background(if (isDarkIpod) Color(0xFF161922) else Color(0xFFF7F9FC))
                .border(1.dp, c.ipodWheelBorder, RoundedCornerShape(99.dp))
                .padding(horizontal = 10.dp, vertical = 6.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            IpodDockIcon(Icons.Rounded.Headphones, onOpenOutput, false)
            IpodDockIcon(Icons.Rounded.Equalizer, onOpenTools, false)
            IpodDockIcon(
                icon = if (isDl) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                onClick = {
                    if (isDl) app.library.deleteDownload(song.videoId) else app.library.downloadSong(song)
                },
                active = isDl
            )
            IpodDockIcon(Icons.AutoMirrored.Rounded.QueueMusic, onOpenQueue, false)
        }
    }
}

@Composable
private fun IpodDockIcon(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    onClick: () -> Unit,
    active: Boolean
) {
    val c = LocalZunifyColors.current
    Box(
        modifier = Modifier
            .size(34.dp)
            .clip(CircleShape)
            .background(if (active) c.ipodAccent.copy(alpha = 0.16f) else Color.Transparent)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(icon, null, tint = if (active) c.ipodAccent else c.textSecondary, modifier = Modifier.size(19.dp))
    }
}

@Composable
private fun LcdMiniPill(label: String, active: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(5.dp))
            .background(if (active) Color(0xFF2563EB) else Color(0x18111827))
            .clickable(onClick = onClick)
            .padding(horizontal = 6.dp, vertical = 2.dp)
    ) {
        Text(
            text = label,
            color = if (active) Color.White else Color(0xFF374151),
            fontSize = 9.5.sp,
            fontWeight = FontWeight.Black
        )
    }
}

@Composable
private fun IpodRetroBatteryIcon() {
    Canvas(modifier = Modifier.width(22.dp).height(11.dp)) {
        val bodyW = size.width - 3.dp.toPx()
        // Outer metallic casing
        drawRoundRect(
            color = Color(0xFF4B5563),
            topLeft = Offset(0f, 0.5.dp.toPx()),
            size = Size(bodyW, size.height - 1.dp.toPx()),
            cornerRadius = CornerRadius(2.dp.toPx(), 2.dp.toPx())
        )
        // Metallic green inner charge gradient (#6EE7B7 -> #16A34A)
        drawRoundRect(
            brush = Brush.verticalGradient(listOf(Color(0xFF6EE7B7), Color(0xFF16A34A))),
            topLeft = Offset(1.4.dp.toPx(), 1.8.dp.toPx()),
            size = Size((bodyW - 2.8.dp.toPx()) * 0.86f, size.height - 3.6.dp.toPx()),
            cornerRadius = CornerRadius(1.2.dp.toPx(), 1.2.dp.toPx())
        )
        // Terminal nub
        drawRoundRect(
            color = Color(0xFF4B5563),
            topLeft = Offset(bodyW + 0.5.dp.toPx(), size.height * 0.28f),
            size = Size(2.2.dp.toPx(), size.height * 0.44f),
            cornerRadius = CornerRadius(1.dp.toPx(), 1.dp.toPx())
        )
    }
}

@Composable
private fun IpodGlossyAquaProgressBar(
    ratio: Float,
    onSeekRatio: (Float) -> Unit
) {
    val latestOnSeek by rememberUpdatedState(onSeekRatio)
    Canvas(
        modifier = Modifier
            .fillMaxWidth()
            .height(14.dp)
            .pointerInput(Unit) {
                detectTapGestures { off -> latestOnSeek((off.x / size.width.toFloat()).coerceIn(0f, 1f)) }
            }
            .pointerInput(Unit) {
                detectHorizontalDragGestures { change, _ ->
                    change.consume()
                    latestOnSeek((change.position.x / size.width.toFloat()).coerceIn(0f, 1f))
                }
            }
    ) {
        val barH = 10.5.dp.toPx()
        val top = (size.height - barH) / 2f
        val r = 3.5.dp.toPx()
        // Inset platinum track
        drawRoundRect(
            brush = Brush.verticalGradient(listOf(Color(0xFFDDE3EC), Color(0xFFF1F5F9)), top, top + barH),
            topLeft = Offset(0f, top),
            size = Size(size.width, barH),
            cornerRadius = CornerRadius(r, r)
        )
        // 3-stop Glossy Aqua Blue Fill (#93C5FD -> #3B82F6 -> #1D4ED8)
        val fillW = (size.width * ratio).coerceIn(0f, size.width)
        if (fillW > 0f) {
            drawRoundRect(
                brush = Brush.verticalGradient(
                    listOf(Color(0xFF93C5FD), Color(0xFF3B82F6), Color(0xFF1D4ED8)),
                    top,
                    top + barH
                ),
                topLeft = Offset(0f, top),
                size = Size(fillW, barH),
                cornerRadius = CornerRadius(r, r)
            )
        }
        // Crisp inset border
        drawRoundRect(
            color = Color(0xFF94A3B8),
            topLeft = Offset(0f, top),
            size = Size(size.width, barH),
            cornerRadius = CornerRadius(r, r),
            style = androidx.compose.ui.graphics.drawscope.Stroke(width = 0.8.dp.toPx())
        )
    }
}

/**
 * Viral Minimalist Pure-White Single-Phrase Lowercase Lyrics LCD (matching Flutter ipod_classic_player.dart:676-979!)
 */
@Composable
private fun IpodRetroWhiteLyricsBody(
    app: ZunifyApp,
    posMs: Long,
    durationMs: Long,
    modifier: Modifier = Modifier
) {
    val lyr by app.lyricsEngine.state.collectAsState()
    val lines = lyr.lyrics?.lines.orEmpty()
    val activeLine = if (lyr.lyrics?.isSynced == true) lines.getOrNull(lyr.activeLineIndex) else lines.firstOrNull()
    val ratio = (posMs.toFloat() / durationMs.coerceAtLeast(1L).toFloat()).coerceIn(0f, 1f)

    Column(modifier = modifier.fillMaxWidth().background(Color.White)) {
        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(horizontal = 18.dp, vertical = 14.dp),
            contentAlignment = Alignment.Center
        ) {
            when {
                lyr.isLoading -> {
                    Text("memuat lirik...", color = Color(0xFF94A3B8), fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                }
                lines.isEmpty() -> {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("lirik belum tersedia", color = Color(0xFF64748B), fontSize = 13.sp, fontWeight = FontWeight.Bold)
                        Spacer(Modifier.height(10.dp))
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(99.dp))
                                .background(Color(0x162563EB))
                                .clickable { app.lyricsEngine.reloadCurrent() }
                                .padding(horizontal = 12.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.Refresh, null, tint = Color(0xFF2563EB), modifier = Modifier.size(14.dp))
                            Spacer(Modifier.width(5.dp))
                            Text("muat ulang lirik", color = Color(0xFF2563EB), fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
                else -> {
                    AnimatedContent(
                        targetState = activeLine?.text?.lowercase().orEmpty(),
                        transitionSpec = { fadeIn(tween(190)) togetherWith fadeOut(tween(150)) },
                        label = "ipod_retro_phrase"
                    ) { phrase ->
                        Column(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            if (phrase.isNotBlank()) {
                                val words = phrase.split(Regex("\\s+")).filter { it.isNotBlank() }
                                if (words.size in 4..8) {
                                    // Edge-to-edge 2-line justified viral lowercase aesthetic!
                                    val mid = (words.size + 1) / 2
                                    val row1 = words.take(mid)
                                    val row2 = words.drop(mid)
                                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                        row1.forEach { w ->
                                            Text(w, color = Color(0xFF0F172A), fontSize = 21.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.4).sp)
                                        }
                                    }
                                    Spacer(Modifier.height(2.dp))
                                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                        row2.forEach { w ->
                                            Text(w, color = Color(0xFF0F172A), fontSize = 21.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.4).sp)
                                        }
                                    }
                                } else {
                                    Text(
                                        text = phrase,
                                        color = Color(0xFF0F172A),
                                        fontSize = if (phrase.length > 44) 17.sp else 21.sp,
                                        lineHeight = 26.sp,
                                        fontWeight = FontWeight.Bold,
                                        letterSpacing = (-0.4).sp,
                                        textAlign = TextAlign.Center
                                    )
                                }
                            }
                            if (lyr.showRomanization && !activeLine?.romanizedText.isNullOrBlank()) {
                                Spacer(Modifier.height(8.dp))
                                Text(
                                    text = activeLine!!.romanizedText!!.lowercase(),
                                    color = Color(0xFF2563EB),
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    textAlign = TextAlign.Center
                                )
                            }
                            if (lyr.showTranslation && !activeLine?.translatedIndoText.isNullOrBlank()) {
                                Spacer(Modifier.height(6.dp))
                                Text(
                                    text = activeLine!!.translatedIndoText!!.lowercase(),
                                    color = Color(0xFF64748B),
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Medium,
                                    textAlign = TextAlign.Center
                                )
                            }
                        }
                    }
                }
            }
        }
        // Signature 2.5dp black hairline progress bar at LCD bottom
        Canvas(modifier = Modifier.fillMaxWidth().height(2.5.dp)) {
            drawRect(Color(0x16000000))
            if (ratio > 0f) {
                drawRect(Color(0xFF111111), size = Size(size.width * ratio, size.height))
            }
        }
    }
}

fun formatTimeMs(ms: Long): String {
    val totalSec = (ms / 1000L).coerceAtLeast(0L)
    return "${totalSec / 60}:${(totalSec % 60).toString().padStart(2, '0')}"
}
