package com.fannz.zunify.ui.player

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.MyLocation
import androidx.compose.material.icons.rounded.Translate
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.LyricLine
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import kotlinx.coroutines.launch
import kotlin.math.abs

/**
 * Apple Music-inspired Synced Lyrics View (100% Native 120Hz Smooth):
 * - Auto-centers immediately upon opening (never requires tapping "Ikuti Lirik" initially!)
 * - Zero stacked GPU blur layers: depth via smooth scale & opacity falloff
 * - Word-by-word highlight when Apple Music TTML / LyricsPlus data is available
 * - Primary vocalist only, unified alignment (Rata Kiri or Rata Tengah), zero left-right duet
 */
@Composable
fun SyncedLyricsView(
    app: ZunifyApp,
    centerAligned: Boolean,
    fontScale: Float,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val lyrState by app.lyricsEngine.state.collectAsState()
    val posMs by app.playback.positionMs.collectAsState()
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()

    var userManualScroll by remember(lyrState.songId) { mutableStateOf(false) }

    // Detect manual user scroll drag
    LaunchedEffect(listState.isScrollInProgress) {
        if (listState.isScrollInProgress) {
            userManualScroll = true
        }
    }

    // Immediate & continuous smooth auto-scroll to active line
    LaunchedEffect(lyrState.lyrics, lyrState.activeLineIndex, userManualScroll) {
        val lyr = lyrState.lyrics ?: return@LaunchedEffect
        if (!lyr.isSynced || userManualScroll) return@LaunchedEffect
        val idx = lyrState.activeLineIndex.coerceIn(0, lyr.lines.lastIndex.coerceAtLeast(0))
        runCatching {
            listState.animateScrollToItem(index = idx, scrollOffset = -180)
        }
    }

    Box(modifier = modifier.fillMaxSize()) {
        when {
            lyrState.isLoading -> {
                Column(
                    modifier = Modifier.align(Alignment.Center),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    CircularProgressIndicator(color = c.uiAccent)
                    Spacer(Modifier.height(12.dp))
                    Text("Mencari lirik sinkron...", color = c.textMuted, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                }
            }

            lyrState.lyrics == null || lyrState.lyrics!!.lines.isEmpty() -> {
                Column(
                    modifier = Modifier.align(Alignment.Center).padding(horizontal = 32.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        text = "Lirik tidak tersedia",
                        color = c.textPrimary,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = "Belum ditemukan lirik yang cocok untuk lagu ini.",
                        color = c.textMuted,
                        fontSize = 13.sp,
                        textAlign = TextAlign.Center
                    )
                }
            }

            else -> {
                val synced = lyrState.lyrics!!
                val activeIdx = lyrState.activeLineIndex
                val textAlign = if (centerAligned) TextAlign.Center else TextAlign.Start
                val pivotX = if (centerAligned) 0.5f else 0f

                LazyColumn(
                    state = listState,
                    contentPadding = PaddingValues(top = 64.dp, bottom = 140.dp, start = 18.dp, end = 18.dp),
                    verticalArrangement = Arrangement.spacedBy(18.dp),
                    modifier = Modifier.fillMaxSize()
                ) {
                    itemsIndexed(synced.lines, key = { idx, line -> "${idx}_${line.timestampMs}" }) { idx, line ->
                        val isActive = synced.isSynced && idx == activeIdx
                        val dist = if (activeIdx >= 0) abs(idx - activeIdx) else 1

                        val targetScale = when {
                            !synced.isSynced -> 0.96f
                            isActive -> 1.0f
                            dist == 1 -> 0.94f
                            else -> 0.90f
                        }
                        val targetAlpha = when {
                            !synced.isSynced -> 0.88f
                            isActive -> 1.0f
                            dist == 1 -> 0.50f
                            dist == 2 -> 0.30f
                            else -> 0.18f
                        }
                        val animScale by animateFloatAsState(targetScale, tween(220), label = "lyr_scale")
                        val animAlpha by animateFloatAsState(targetAlpha, tween(220), label = "lyr_alpha")

                        LyricLineRow(
                            line = line,
                            isActive = isActive,
                            posMs = posMs,
                            showTranslation = lyrState.showTranslation && synced.shouldShowTranslation,
                            textAlign = textAlign,
                            fontScale = fontScale,
                            primaryColor = c.textPrimary,
                            mutedColor = c.textSecondary,
                            modifier = Modifier
                                .fillMaxWidth()
                                .graphicsLayer {
                                    scaleX = animScale
                                    scaleY = animScale
                                    transformOrigin = TransformOrigin(pivotX, 0.5f)
                                }
                                .alpha(animAlpha)
                                .clickable {
                                    userManualScroll = false
                                    if (synced.isSynced) app.playback.seekTo(line.timestampMs)
                                }
                        )
                    }

                    item(key = "lyric_source_footer") {
                        Spacer(Modifier.height(16.dp))
                        Text(
                            text = "Sumber: ${synced.source}",
                            color = c.textMuted.copy(alpha = 0.65f),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.SemiBold,
                            textAlign = textAlign,
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                }

                // Bottom floating Lyric Controls ("Ikuti Lirik" + Terjemahan ID)
                Row(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .padding(bottom = 10.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (userManualScroll && synced.isSynced) {
                        ZunifyPillButton(
                            label = "Ikuti Lirik",
                            icon = Icons.Rounded.MyLocation,
                            active = true,
                            onClick = {
                                userManualScroll = false
                                val target = lyrState.activeLineIndex.coerceAtLeast(0)
                                scope.launch {
                                    runCatching { listState.animateScrollToItem(target, -180) }
                                }
                            }
                        )
                    }
                    if (synced.shouldShowTranslation) {
                        ZunifyPillButton(
                            label = if (lyrState.showTranslation) "Terjemahan ON" else "Terjemahan",
                            icon = Icons.Rounded.Translate,
                            active = lyrState.showTranslation,
                            onClick = { app.lyricsEngine.toggleTranslation() }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun LyricLineRow(
    line: LyricLine,
    isActive: Boolean,
    posMs: Long,
    showTranslation: Boolean,
    textAlign: TextAlign,
    fontScale: Float,
    primaryColor: Color,
    mutedColor: Color,
    modifier: Modifier = Modifier
) {
    val mainSize = (23f * fontScale).sp
    val lineHeight = (30f * fontScale).sp

    Column(modifier = modifier) {
        if (isActive && line.words.size >= 2) {
            val annotated = buildAnnotatedString {
                line.words.forEachIndexed { idx, w ->
                    val sung = posMs + 90L >= w.startMs
                    withStyle(
                        SpanStyle(
                            color = if (sung) primaryColor else primaryColor.copy(alpha = 0.42f),
                            fontWeight = FontWeight.Black
                        )
                    ) {
                        append(w.text)
                    }
                    if (idx < line.words.lastIndex) append(" ")
                }
            }
            Text(
                text = annotated,
                fontSize = mainSize,
                lineHeight = lineHeight,
                textAlign = textAlign,
                letterSpacing = (-0.4).sp,
                modifier = Modifier.fillMaxWidth()
            )
        } else {
            Text(
                text = line.text,
                color = primaryColor,
                fontSize = mainSize,
                lineHeight = lineHeight,
                fontWeight = if (isActive) FontWeight.Black else FontWeight.ExtraBold,
                textAlign = textAlign,
                letterSpacing = (-0.4).sp,
                modifier = Modifier.fillMaxWidth()
            )
        }

        if (showTranslation && !line.translatedIndoText.isNullOrBlank()) {
            Spacer(Modifier.height(4.dp))
            Text(
                text = line.translatedIndoText,
                color = mutedColor.copy(alpha = if (isActive) 0.88f else 0.72f),
                fontSize = (13.5f * fontScale).sp,
                lineHeight = (18f * fontScale).sp,
                fontWeight = FontWeight.SemiBold,
                textAlign = textAlign,
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}
