package com.fannz.zunify.ui.player

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.DragInteraction
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.MyLocation
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.LyricLine
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin

/**
 * Pixel-faithful Flutter Synced Lyrics View (Apple Music / Studio Style):
 * - FIXED Auto-Scroll: Detects manual user drags ONLY via `DragInteraction.Start` (programmatic
 *   `animateScrollToItem` NEVER trips manual mode!) + 3.2-second auto-resume timer!
 * - Smooth 50ms interpolated karaoke word-by-word progress fill + subtle upward lift on active word!
 * - Animated 3-dot instrumental interlude indicator during long rests
 * - Renders Romanization (`Cara Baca`) + Indonesian Translation (`Terjemahan`) cleanly
 * - Top & bottom soft edge fade masks + bottom-right `"Ikuti Lirik"` floating pill
 * - Empty state with MusicNote icon & `"Muat Ulang Lirik"` retry pill button!
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SyncedLyricsView(
    app: ZunifyApp,
    centerAligned: Boolean,
    fontScale: Float,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val lyr by app.lyricsEngine.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    val basePosMs by app.playback.positionMs.collectAsState()
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()

    var userManualScroll by remember { mutableStateOf(false) }
    var lastUserDragMs by remember { mutableLongStateOf(0L) }
    var snappedInitialForId by remember { mutableStateOf<String?>(null) }

    // Smooth 50ms interpolated position clock for silky word-by-word karaoke sweep!
    var smoothPosMs by remember { mutableLongStateOf(basePosMs) }
    LaunchedEffect(basePosMs, pb.isPlaying, pb.playbackSpeed) {
        smoothPosMs = basePosMs
        if (pb.isPlaying) {
            val stepMs = 50L
            while (true) {
                delay(stepMs)
                smoothPosMs += (stepMs * pb.playbackSpeed).toLong()
            }
        }
    }

    // FIXED: Detect ONLY actual user finger drags (never programmatic animateScrollToItem!)
    LaunchedEffect(listState.interactionSource) {
        listState.interactionSource.interactions.collect { interaction ->
            if (interaction is DragInteraction.Start) {
                userManualScroll = true
                lastUserDragMs = System.currentTimeMillis()
            }
        }
    }

    // Auto-resume auto-scroll 3.2 seconds after user finishes manual browsing (matching Flutter!)
    LaunchedEffect(userManualScroll, lastUserDragMs) {
        if (userManualScroll) {
            delay(3_200L)
            userManualScroll = false
        }
    }

    // Immediate jump on open + smooth scroll on every active line change!
    LaunchedEffect(lyr.activeLineIndex, lyr.videoId, lyr.lyrics?.lines?.size, userManualScroll) {
        val idx = lyr.activeLineIndex
        val lines = lyr.lyrics?.lines ?: return@LaunchedEffect
        if (idx in lines.indices && !userManualScroll) {
            val viewportH = listState.layoutInfo.viewportSize.height
            val targetOffset = if (viewportH > 0) -(viewportH * 0.28f).toInt() else -200
            if (snappedInitialForId != lyr.videoId) {
                snappedInitialForId = lyr.videoId
                listState.scrollToItem(idx, scrollOffset = targetOffset)
            } else {
                listState.animateScrollToItem(idx, scrollOffset = targetOffset)
            }
        }
    }

    Box(modifier = modifier.fillMaxSize()) {
        when {
            lyr.isLoading -> {
                Column(
                    modifier = Modifier.align(Alignment.Center),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    CircularProgressIndicator(color = c.uiAccent)
                    Spacer(Modifier.height(12.dp))
                    Text("Memuat lirik lagu...", color = c.textMuted, fontSize = 13.sp, fontWeight = FontWeight.Medium)
                }
            }

            lyr.lyrics == null || lyr.lyrics!!.lines.isEmpty() -> {
                Column(
                    modifier = Modifier.align(Alignment.Center).padding(horizontal = 28.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Box(
                        modifier = Modifier
                            .size(56.dp)
                            .clip(CircleShape)
                            .background(c.subtleFill),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.MusicNote, null, tint = c.textMuted, modifier = Modifier.size(28.dp))
                    }
                    Spacer(Modifier.height(14.dp))
                    Text(
                        text = "Lirik belum ditemukan untuk lagu ini",
                        color = c.textPrimary,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.ExtraBold,
                        textAlign = TextAlign.Center
                    )
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = "Mungkin instrumental atau koneksi tadi sempat terputus.",
                        color = c.textMuted,
                        fontSize = 12.5.sp,
                        textAlign = TextAlign.Center
                    )
                    Spacer(Modifier.height(16.dp))
                    ZunifyPillButton(
                        label = "Muat Ulang Lirik",
                        icon = Icons.Rounded.Refresh,
                        active = true,
                        onClick = { app.lyricsEngine.reloadCurrent() }
                    )
                }
            }

            else -> {
                val synced = lyr.lyrics!!
                val effPosMs = smoothPosMs + lyr.syncOffsetMs
                val activeIdx = lyr.activeLineIndex
                val activeColor = if (c.isLightCanvas) Color(0xFF111111) else Color.White
                val mutedColor = if (c.isLightCanvas) Color(0xFF3E4554) else Color(0xFFB5BECE)

                // Check if currently inside an instrumental interlude (>4.5s gap before first line or between lines)
                val firstTs = synced.lines.firstOrNull()?.timestampMs ?: 0L
                val showIntroInterlude = synced.isSynced && activeIdx == -1 && firstTs > 4500L && effPosMs < firstTs - 500L

                LazyColumn(
                    state = listState,
                    contentPadding = PaddingValues(top = 56.dp, bottom = 120.dp, start = 22.dp, end = 22.dp),
                    verticalArrangement = Arrangement.spacedBy(20.dp),
                    modifier = Modifier.fillMaxSize()
                ) {
                    if (showIntroInterlude) {
                        item(key = "intro_dots") {
                            InstrumentalInterludeDots(
                                centerAligned = centerAligned,
                                color = c.uiAccent
                            )
                        }
                    }

                    itemsIndexed(synced.lines, key = { i, l -> "${i}_${l.timestampMs}" }) { index, line ->
                        val isActive = synced.isSynced && index == activeIdx
                        val dist = if (activeIdx >= 0) abs(index - activeIdx) else 1
                        val targetScale = if (isActive) 1.0f else 0.91f
                        val targetAlpha = when {
                            !synced.isSynced -> 0.90f
                            isActive -> 1.0f
                            dist == 1 -> 0.50f
                            dist == 2 -> 0.34f
                            else -> 0.22f
                        }
                        val animScale by animateFloatAsState(targetScale, tween(220), label = "lyr_scale")
                        val animAlpha by animateFloatAsState(targetAlpha, tween(220), label = "lyr_alpha")

                        val nextLine = synced.lines.getOrNull(index + 1)
                        val lineEndMs = line.endMs ?: (line.timestampMs + 5500L)
                        val showGapDots = isActive && nextLine != null &&
                            (nextLine.timestampMs - lineEndMs > 5500L) && effPosMs > lineEndMs + 400L

                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .graphicsLayer {
                                    scaleX = animScale
                                    scaleY = animScale
                                    alpha = animAlpha
                                    transformOrigin = if (centerAligned) TransformOrigin(0.5f, 0.5f) else TransformOrigin(0f, 0.5f)
                                }
                                .clip(RoundedCornerShape(12.dp))
                                .clickable {
                                    if (synced.isSynced) {
                                        userManualScroll = false
                                        app.playback.seekTo(line.timestampMs)
                                    }
                                }
                                .padding(vertical = 4.dp),
                            horizontalAlignment = if (centerAligned) Alignment.CenterHorizontally else Alignment.Start
                        ) {
                            LyricLineContent(
                                line = line,
                                isActive = isActive,
                                effPosMs = effPosMs,
                                centerAligned = centerAligned,
                                fontScale = fontScale,
                                showRomanization = lyr.showRomanization,
                                showTranslation = lyr.showTranslation,
                                activeColor = activeColor,
                                accentColor = c.uiAccentText,
                                mutedColor = mutedColor,
                                isLightCanvas = c.isLightCanvas
                            )
                            if (showGapDots) {
                                Spacer(Modifier.height(14.dp))
                                InstrumentalInterludeDots(centerAligned = centerAligned, color = c.uiAccent)
                            }
                        }
                    }
                }

                // Soft Top & Bottom Edge Fade Masks (matching Flutter ShaderMask edge fades!)
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(38.dp)
                        .align(Alignment.TopCenter)
                        .background(Brush.verticalGradient(listOf(c.scaffoldBg.copy(alpha = 0.85f), Color.Transparent)))
                )
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(54.dp)
                        .align(Alignment.BottomCenter)
                        .background(Brush.verticalGradient(listOf(Color.Transparent, c.scaffoldBg.copy(alpha = 0.92f))))
                )

                // Bottom-Right Floating "Ikuti Lirik" Re-Center Pill (matching Flutter placement!)
                AnimatedVisibility(
                    visible = userManualScroll && synced.isSynced,
                    enter = fadeIn(tween(160)),
                    exit = fadeOut(tween(160)),
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(end = 16.dp, bottom = 14.dp)
                ) {
                    ZunifyPillButton(
                        label = "Ikuti Lirik",
                        icon = Icons.Rounded.MyLocation,
                        active = true,
                        onClick = {
                            userManualScroll = false
                            val idx = lyr.activeLineIndex
                            if (idx in synced.lines.indices) {
                                scope.launch {
                                    val vh = listState.layoutInfo.viewportSize.height
                                    listState.animateScrollToItem(idx, scrollOffset = if (vh > 0) -(vh * 0.28f).toInt() else -200)
                                }
                            }
                        }
                    )
                }
            }
        }
    }
}

@Composable
private fun InstrumentalInterludeDots(
    centerAligned: Boolean,
    color: Color
) {
    val inf = rememberInfiniteTransition(label = "interlude")
    val p by inf.animateFloat(
        initialValue = 0f,
        targetValue = (2.0 * PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(1500, easing = LinearEasing), RepeatMode.Restart),
        label = "interlude_p"
    )
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
        horizontalArrangement = if (centerAligned) Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally) else Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        for (i in 0..2) {
            val wave = (0.5f + 0.5f * sin(p - i * 0.9f)).coerceIn(0f, 1f)
            Box(
                modifier = Modifier
                    .size((8f + 4f * wave).dp)
                    .graphicsLayer {
                        translationY = -4f * wave
                        alpha = 0.35f + 0.65f * wave
                    }
                    .clip(CircleShape)
                    .background(color)
            )
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun LyricLineContent(
    line: LyricLine,
    isActive: Boolean,
    effPosMs: Long,
    centerAligned: Boolean,
    fontScale: Float,
    showRomanization: Boolean,
    showTranslation: Boolean,
    activeColor: Color,
    accentColor: Color,
    mutedColor: Color,
    isLightCanvas: Boolean
) {
    val baseSize = (26f * fontScale).sp
    val lineH = (34f * fontScale).sp
    val align = if (centerAligned) TextAlign.Center else TextAlign.Start

    if (isActive && line.words.isNotEmpty()) {
        FlowRow(
            horizontalArrangement = if (centerAligned) {
                Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally)
            } else {
                Arrangement.spacedBy(6.dp)
            },
            verticalArrangement = Arrangement.spacedBy(2.dp),
            modifier = Modifier.fillMaxWidth()
        ) {
            for (w in line.words) {
                val dur = (w.endMs - w.startMs).coerceAtLeast(100L).toFloat()
                val wProg = ((effPosMs - w.startMs).toFloat() / dur).coerceIn(0f, 1f)
                val wordCol = lerp(activeColor.copy(alpha = 0.40f), activeColor, wProg)
                val lift = if (wProg in 0.05f..0.95f) (-1.8f * sin(wProg * PI).toFloat()) else 0f
                Text(
                    text = w.text,
                    color = wordCol,
                    fontSize = baseSize,
                    lineHeight = lineH,
                    fontWeight = FontWeight.Black,
                    modifier = Modifier.graphicsLayer { translationY = lift }
                )
            }
        }
    } else {
        Text(
            text = line.text,
            color = if (isActive) activeColor else mutedColor,
            fontSize = baseSize,
            lineHeight = lineH,
            fontWeight = if (isActive) FontWeight.Black else FontWeight.Bold,
            textAlign = align,
            modifier = Modifier.fillMaxWidth()
        )
    }

    // Romanization (`Cara Baca`) line for J-Pop / K-Pop / non-Latin tracks
    if (showRomanization && !line.romanizedText.isNullOrBlank()) {
        Spacer(Modifier.height(4.dp))
        Text(
            text = line.romanizedText,
            color = accentColor.copy(alpha = if (isActive) 0.92f else 0.72f),
            fontSize = ((if (isActive) 15f else 13.5f) * fontScale).sp,
            lineHeight = (20f * fontScale).sp,
            fontWeight = FontWeight.SemiBold,
            textAlign = align,
            modifier = Modifier.fillMaxWidth()
        )
    }

    // Indonesian Translation line
    if (showTranslation && !line.translatedIndoText.isNullOrBlank()) {
        Spacer(Modifier.height(4.dp))
        Text(
            text = line.translatedIndoText,
            color = if (isLightCanvas) Color(0xFF4B5563) else Color.White.copy(alpha = if (isActive) 0.76f else 0.62f),
            fontSize = (14.8f * fontScale).sp,
            lineHeight = (20f * fontScale).sp,
            fontWeight = FontWeight.SemiBold,
            textAlign = align,
            modifier = Modifier.fillMaxWidth()
        )
    }
}
