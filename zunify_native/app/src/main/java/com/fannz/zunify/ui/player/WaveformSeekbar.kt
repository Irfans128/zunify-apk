package com.fannz.zunify.ui.player

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import com.fannz.zunify.model.SongBookmark
import com.fannz.zunify.ui.theme.LocalZunifyColors
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin

/**
 * Pixel-faithful Flutter Waveform & Apple Music Thumbless Minimalist Seekbar:
 * - Waveform Mode: 44 deterministic bars with live wave breath + playhead proximity pulse while playing,
 *   vertical accent->white gradient in Liquid Glass, scrubbing height boost (28 -> 34dp) + crisp vertical needle,
 *   A-B Loop range tint + vertical edge markers, & Bookmark gold pins.
 * - Minimalist Mode: Thick Apple Music-style thumbless capsule (6dp / 9dp brutal, expands to 12dp when scrubbing)
 *   with accent->white gradient fill and zero Material circle thumb!
 */
@Composable
fun ZunifyPlayerSeekbar(
    songId: String,
    positionMs: Long,
    durationMs: Long,
    isPlaying: Boolean,
    waveformEnabled: Boolean,
    loopStartMs: Long?,
    loopEndMs: Long?,
    bookmarks: List<SongBookmark>,
    onSeek: (Long) -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val safeDur = durationMs.coerceAtLeast(1L)
    val liveProgress = (positionMs.toFloat() / safeDur.toFloat()).coerceIn(0f, 1f)

    var dragging by remember { mutableStateOf(false) }
    var dragRatio by remember { mutableFloatStateOf(liveProgress) }
    val progress = if (dragging) dragRatio else liveProgress

    // 44 deterministic organic waveform bars seeded by songId
    val bars = remember(songId) {
        var h = songId.hashCode().toLong()
        List(44) { i ->
            h = (h * 1103515245L + 12345L) and 0x7fffffffL
            val env = sin((i.toDouble() / 43.0) * PI).toFloat()
            val rnd = ((h % 1000L).toFloat() / 1000f)
            (0.24f + env * 0.42f + rnd * 0.34f).coerceIn(0.20f, 1f)
        }
    }

    val inf = rememberInfiniteTransition(label = "wf_breath")
    val phase by inf.animateFloat(
        initialValue = 0f,
        targetValue = (2.0 * PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(2200, easing = LinearEasing), RepeatMode.Restart),
        label = "wf_phase"
    )

    val canvasHeight by animateDpAsState(
        targetValue = when {
            waveformEnabled && dragging -> 40.dp
            waveformEnabled -> 34.dp
            dragging -> 28.dp
            else -> 24.dp
        },
        animationSpec = tween(140),
        label = "seek_h"
    )

    val activeColor = c.uiAccent
    val inactiveColor = if (c.isLightCanvas) Color(0x30111111) else Color(0x30FFFFFF)

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(canvasHeight)
            .pointerInput(songId, safeDur) {
                detectTapGestures { offset ->
                    val r = (offset.x / size.width.toFloat()).coerceIn(0f, 1f)
                    onSeek((r * safeDur).toLong())
                }
            }
            .pointerInput(songId, safeDur) {
                detectHorizontalDragGestures(
                    onDragStart = { offset ->
                        dragging = true
                        dragRatio = (offset.x / size.width.toFloat()).coerceIn(0f, 1f)
                    },
                    onHorizontalDrag = { change, _ ->
                        change.consume()
                        dragRatio = (change.position.x / size.width.toFloat()).coerceIn(0f, 1f)
                    },
                    onDragEnd = {
                        dragging = false
                        onSeek((dragRatio * safeDur).toLong())
                    },
                    onDragCancel = { dragging = false }
                )
            }
    ) {
        val w = size.width
        val h = size.height
        val centerY = h / 2f

        // A-B Loop Highlight Span + Crisp Vertical A/B Edge Markers
        if (loopStartMs != null) {
            val sx = (loopStartMs.toFloat() / safeDur.toFloat()).coerceIn(0f, 1f) * w
            val ex = ((loopEndMs ?: durationMs).toFloat() / safeDur.toFloat()).coerceIn(0f, 1f) * w
            if (ex > sx) {
                drawRoundRect(
                    color = activeColor.copy(alpha = 0.20f),
                    topLeft = Offset(sx, 2.dp.toPx()),
                    size = Size(ex - sx, h - 4.dp.toPx()),
                    cornerRadius = CornerRadius(6.dp.toPx(), 6.dp.toPx())
                )
                drawLine(activeColor, Offset(sx, 2.dp.toPx()), Offset(sx, h - 2.dp.toPx()), strokeWidth = 1.8.dp.toPx())
                if (loopEndMs != null) {
                    drawLine(activeColor, Offset(ex, 2.dp.toPx()), Offset(ex, h - 2.dp.toPx()), strokeWidth = 1.8.dp.toPx())
                }
            }
        }

        if (waveformEnabled) {
            val count = bars.size
            val slot = w / count
            val barW = (slot * 0.56f).coerceIn(2.4.dp.toPx(), 4.5.dp.toPx())
            val headIdx = progress * (count - 1)
            val maxBarH = h * (if (dragging) 0.90f else 0.80f)

            for (i in 0 until count) {
                val frac = i.toFloat() / (count - 1).toFloat()
                val played = frac <= progress
                val distToHead = abs(i - headIdx)
                val breath = if (isPlaying) {
                    1f + 0.08f * sin(phase + i * 0.45f) +
                        if (distToHead < 3.5f) (1f - distToHead / 3.5f) * 0.16f else 0f
                } else 1f
                val bh = (bars[i] * maxBarH * breath).coerceIn(4.dp.toPx(), h - 2.dp.toPx())
                val x = i * slot + (slot - barW) / 2f
                val top = centerY - bh / 2f

                if (played && c.isLiquid) {
                    drawRoundRect(
                        brush = Brush.verticalGradient(
                            colors = listOf(Color.White.copy(alpha = 0.88f), activeColor),
                            startY = top,
                            endY = top + bh
                        ),
                        topLeft = Offset(x, top),
                        size = Size(barW, bh),
                        cornerRadius = CornerRadius(barW, barW)
                    )
                } else {
                    drawRoundRect(
                        color = if (played) activeColor else inactiveColor,
                        topLeft = Offset(x, top),
                        size = Size(barW, bh),
                        cornerRadius = CornerRadius(barW, barW)
                    )
                }
            }

            // Crisp vertical playhead needle while scrubbing!
            if (dragging) {
                val nx = (w * progress).coerceIn(2.dp.toPx(), w - 2.dp.toPx())
                drawRoundRect(
                    color = if (c.isLightCanvas) Color(0xFF111111) else Color.White,
                    topLeft = Offset(nx - 1.5.dp.toPx(), 1.dp.toPx()),
                    size = Size(3.dp.toPx(), h - 2.dp.toPx()),
                    cornerRadius = CornerRadius(2.dp.toPx(), 2.dp.toPx())
                )
            }
        } else {
            // Apple Music Thumbless Capsule Seekbar (expands smoothly on drag!)
            val barH = when {
                dragging -> 11.dp.toPx()
                c.isBrutal -> 8.5.dp.toPx()
                else -> 6.dp.toPx()
            }
            val top = centerY - barH / 2f
            val r = barH / 2f

            drawRoundRect(
                color = inactiveColor,
                topLeft = Offset(0f, top),
                size = Size(w, barH),
                cornerRadius = CornerRadius(r, r)
            )
            val fillW = (w * progress).coerceIn(0f, w)
            if (fillW > 0f) {
                val fillBrush = if (c.isLiquid) {
                    Brush.horizontalGradient(listOf(activeColor, Color.White.copy(alpha = 0.90f)))
                } else {
                    Brush.horizontalGradient(listOf(activeColor, activeColor))
                }
                drawRoundRect(
                    brush = fillBrush,
                    topLeft = Offset(0f, top),
                    size = Size(fillW, barH),
                    cornerRadius = CornerRadius(r, r)
                )
            }
            if (c.isBrutal) {
                drawRoundRect(
                    color = c.brutalBorder,
                    topLeft = Offset(0f, top),
                    size = Size(w, barH),
                    cornerRadius = CornerRadius(r, r),
                    style = Stroke(width = 1.4.dp.toPx())
                )
            }
        }

        // Bookmark Pins
        for (bm in bookmarks) {
            val bx = (bm.positionMs.toFloat() / safeDur.toFloat()).coerceIn(0f, 1f) * w
            drawCircle(
                color = Color(0xFFF59E0B),
                radius = 3.6.dp.toPx(),
                center = Offset(bx, centerY)
            )
        }
    }
}
