package com.fannz.zunify.ui.player

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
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
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.FastForward
import androidx.compose.material.icons.rounded.FastRewind
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.SpeakerGroup
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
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
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.hypot

/**
 * Authentic iPod Classic 6th Gen Player (Silver & Hitam Matte Dark):
 * - Top drag handle & MENU button both exit cleanly
 * - Recessed black glass LCD bezel + classic aqua status bar
 * - Cover Flow LCD view <-> Retro white minimalist synced lyrics view (toggle via Center button!)
 * - Rotary Click Wheel scrubbing with haptic ticks
 */
@Composable
fun IpodClassicPlayer(
    app: ZunifyApp,
    onDismiss: () -> Unit,
    onOpenEqualizer: () -> Unit,
    onOpenOutput: () -> Unit,
    onOpenQueue: () -> Unit,
    onOpenMore: () -> Unit
) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()
    val posMs by app.playback.positionMs.collectAsState()
    val lib by app.library.state.collectAsState()
    val lyrState by app.lyricsEngine.state.collectAsState()
    val haptic = LocalHapticFeedback.current

    val song = pb.currentSong ?: return
    val isDarkIpod = !c.isLightCanvas
    var showLyrics by remember { mutableStateOf(false) }

    val chassisColors = if (isDarkIpod) {
        listOf(Color(0xFF282C36), Color(0xFF171A22), Color(0xFF0E1016))
    } else {
        listOf(Color(0xFFF6F8FA), Color(0xFFE6EAF0), Color(0xFFD5DCE6))
    }
    val bezelOuter = if (isDarkIpod) Color(0xFF3A4050) else Color(0xFFBCC4D0)
    val wheelBg = if (isDarkIpod) Color(0xFF1B1F2A) else Color.White
    val wheelText = if (isDarkIpod) Color(0xFFCBD5E1) else Color(0xFF475569)
    val centerBg = if (isDarkIpod) Color(0xFF10131B) else Color(0xFFE2E6EC)

    val ratio = if (pb.durationMs > 0L) (posMs.toFloat() / pb.durationMs.toFloat()).coerceIn(0f, 1f) else 0f
    val isFav = lib.isFavorite(song.videoId)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(chassisColors))
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 18.dp, vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        // Working Top Drag Handle to exit Classic iPod Player
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .pointerInput(Unit) {
                    var totalDrag = 0f
                    detectVerticalDragGestures(
                        onDragStart = { totalDrag = 0f },
                        onVerticalDrag = { _, dragAmount -> totalDrag += dragAmount },
                        onDragEnd = {
                            if (totalDrag > 52f) {
                                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onDismiss()
                            }
                        }
                    )
                }
                .clickable { onDismiss() }
                .padding(vertical = 8.dp),
            contentAlignment = Alignment.Center
        ) {
            Box(
                modifier = Modifier
                    .width(42.dp)
                    .height(4.dp)
                    .clip(RoundedCornerShape(4.dp))
                    .background(if (isDarkIpod) Color(0x40FFFFFF) else Color(0x36000000))
            )
        }

        // 1. Recessed Black Glass LCD Screen
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .weight(1.05f)
                .clip(RoundedCornerShape(20.dp))
                .background(Brush.linearGradient(listOf(Color(0xFF1F232C), Color(0xFF0A0C10))))
                .border(BorderStroke(1.5.dp, bezelOuter), RoundedCornerShape(20.dp))
                .padding(5.5.dp)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .clip(RoundedCornerShape(14.5.dp))
                    .background(Color.White)
            ) {
                // Classic Platinum Aqua LCD Status Bar
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(30.dp)
                        .background(Brush.verticalGradient(listOf(Color(0xFFF6F8FB), Color(0xFFDDE3EC))))
                        .padding(horizontal = 11.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = if (showLyrics) "Lirik" else "Now Playing",
                        color = Color(0xFF0F172A),
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        modifier = Modifier.weight(1f)
                    )
                    if (pb.formatLabel.isNotBlank()) {
                        Text(
                            text = pb.formatLabel,
                            color = Color(0xFF2563EB),
                            fontSize = 9.5.sp,
                            fontWeight = FontWeight.Black
                        )
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(0.8.dp).background(Color(0xFFCBD5E1)))

                // LCD Body
                if (showLyrics) {
                    val lcdListState = rememberLazyListState()
                    val synced = lyrState.lyrics
                    LaunchedEffect(synced, lyrState.activeLineIndex) {
                        if (synced != null && synced.isSynced && lyrState.activeLineIndex >= 0) {
                            runCatching { lcdListState.animateScrollToItem(lyrState.activeLineIndex, -90) }
                        }
                    }
                    if (synced == null || synced.lines.isEmpty()) {
                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            Text(
                                text = if (lyrState.isLoading) "Memuat lirik..." else "Lirik belum tersedia",
                                color = Color(0xFF475569),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                    } else {
                        LazyColumn(
                            state = lcdListState,
                            contentPadding = PaddingValues(16.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier.fillMaxSize()
                        ) {
                            itemsIndexed(synced.lines) { idx, line ->
                                val isAct = synced.isSynced && idx == lyrState.activeLineIndex
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { if (synced.isSynced) app.playback.seekTo(line.timestampMs) }
                                ) {
                                    Text(
                                        text = line.text,
                                        color = if (isAct) Color(0xFF0F172A) else Color(0xFF94A3B8),
                                        fontSize = if (isAct) 17.sp else 14.5.sp,
                                        fontWeight = if (isAct) FontWeight.Black else FontWeight.SemiBold,
                                        lineHeight = 22.sp
                                    )
                                    if (lyrState.showTranslation && !line.translatedIndoText.isNullOrBlank()) {
                                        Text(
                                            text = line.translatedIndoText,
                                            color = if (isAct) Color(0xFF2563EB) else Color(0xFFB0BAC9),
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.Medium
                                        )
                                    }
                                }
                            }
                        }
                    }
                } else {
                    // Classic Cover Flow + Metadata + Aqua Progress Bar
                    Column(
                        modifier = Modifier.fillMaxSize().padding(14.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.SpaceBetween
                    ) {
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .aspectRatio(1f)
                                .padding(vertical = 4.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color(0xFFE2E8F0))
                                .clickable { showLyrics = true }
                        ) {
                            AsyncImage(
                                model = song.highResArtUrl,
                                contentDescription = song.title,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize()
                            )
                        }
                        Spacer(Modifier.height(8.dp))
                        Text(
                            text = song.title,
                            color = Color(0xFF0F172A),
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Black,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            textAlign = TextAlign.Center
                        )
                        Text(
                            text = song.artist,
                            color = Color(0xFF475569),
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            textAlign = TextAlign.Center
                        )
                        Spacer(Modifier.height(8.dp))
                        LinearProgressIndicator(
                            progress = { ratio },
                            color = Color(0xFF2563EB),
                            trackColor = Color(0xFFCBD5E1),
                            modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(99.dp))
                        )
                        Spacer(Modifier.height(3.dp))
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text(formatTimeMs(posMs), color = Color(0xFF475569), fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
                            Text(formatTimeMs(pb.durationMs), color = Color(0xFF475569), fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }
        }

        Spacer(Modifier.height(14.dp))

        // 2. Classic Utility Row
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceEvenly
        ) {
            ZunifyIconButton(
                icon = if (isFav) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                active = isFav,
                activeColor = Color(0xFFFF4D6D),
                size = 38.dp,
                onClick = { app.library.toggleFavorite(song) }
            )
            ZunifyIconButton(icon = Icons.Rounded.Equalizer, size = 38.dp, onClick = onOpenEqualizer)
            ZunifyIconButton(icon = Icons.Rounded.SpeakerGroup, size = 38.dp, onClick = onOpenOutput)
            ZunifyIconButton(icon = Icons.AutoMirrored.Rounded.QueueMusic, size = 38.dp, onClick = onOpenQueue)
            ZunifyIconButton(icon = Icons.Rounded.MoreHoriz, size = 38.dp, onClick = onOpenMore)
        }

        Spacer(Modifier.height(16.dp))

        // 3. Precision Recessed Click Wheel with Rotary Scrubbing + Haptics
        var lastAngle by remember { mutableDoubleStateOf(Double.NaN) }
        var accAngle by remember { mutableDoubleStateOf(0.0) }

        Box(
            modifier = Modifier
                .size(226.dp)
                .clip(CircleShape)
                .background(wheelBg)
                .border(BorderStroke(1.5.dp, c.ipodWheelBorder), CircleShape)
                .pointerInput(Unit) {
                    detectDragGestures(
                        onDragStart = { offset ->
                            val dx = offset.x - size.width / 2f
                            val dy = offset.y - size.height / 2f
                            lastAngle = atan2(dy.toDouble(), dx.toDouble())
                            accAngle = 0.0
                        },
                        onDrag = { change, _ ->
                            val pos = change.position
                            val dx = pos.x - size.width / 2f
                            val dy = pos.y - size.height / 2f
                            if (hypot(dx, dy) < size.width * 0.19f) return@detectDragGestures
                            val angle = atan2(dy.toDouble(), dx.toDouble())
                            if (!lastAngle.isNaN()) {
                                var delta = angle - lastAngle
                                if (delta > PI) delta -= 2 * PI
                                if (delta < -PI) delta += 2 * PI
                                accAngle += delta
                                val stepRad = 0.30
                                if (kotlin.math.abs(accAngle) >= stepRad) {
                                    val steps = (accAngle / stepRad).toInt()
                                    accAngle -= steps * stepRad
                                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    val dur = pb.durationMs.coerceAtLeast(600_000L)
                                    val next = (app.playback.positionMs.value + steps * 3000L).coerceIn(0L, dur)
                                    app.playback.seekTo(next)
                                }
                            }
                            lastAngle = angle
                        },
                        onDragEnd = { lastAngle = Double.NaN; accAngle = 0.0 }
                    )
                },
            contentAlignment = Alignment.Center
        ) {
            // MENU (Top)
            Text(
                text = "MENU",
                color = wheelText,
                fontSize = 12.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = 1.sp,
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = 18.dp)
                    .clickable {
                        if (showLyrics) showLyrics = false else onDismiss()
                    }
                    .padding(horizontal = 14.dp, vertical = 4.dp)
            )
            // Prev (Left)
            Icon(
                imageVector = Icons.Rounded.FastRewind,
                contentDescription = "Sebelumnya",
                tint = wheelText,
                modifier = Modifier
                    .align(Alignment.CenterStart)
                    .padding(start = 18.dp)
                    .size(28.dp)
                    .clickable { app.playback.skipPrevious() }
            )
            // Next (Right)
            Icon(
                imageVector = Icons.Rounded.FastForward,
                contentDescription = "Berikutnya",
                tint = wheelText,
                modifier = Modifier
                    .align(Alignment.CenterEnd)
                    .padding(end = 18.dp)
                    .size(28.dp)
                    .clickable { app.playback.skipNext(manual = true) }
            )
            // Play / Pause (Bottom)
            Icon(
                imageVector = if (pb.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                contentDescription = "Putar/Jeda",
                tint = wheelText,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 18.dp)
                    .size(28.dp)
                    .clickable { app.playback.togglePlayPause() }
            )

            // Recessed Center Select Button (Toggles Cover Flow <-> Lyrics)
            Box(
                modifier = Modifier
                    .size(84.dp)
                    .clip(CircleShape)
                    .background(centerBg)
                    .border(BorderStroke(1.2.dp, c.ipodWheelBorder), CircleShape)
                    .clickable {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        showLyrics = !showLyrics
                    },
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = if (showLyrics) "COVER" else "LIRIK",
                    color = wheelText.copy(alpha = 0.72f),
                    fontSize = 10.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = 0.8.sp
                )
            }
        }
        Spacer(Modifier.height(6.dp))
    }
}
