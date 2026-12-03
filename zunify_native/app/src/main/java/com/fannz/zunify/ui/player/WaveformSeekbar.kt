package com.fannz.zunify.ui.player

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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import com.fannz.zunify.model.SongBookmark
import com.fannz.zunify.ui.theme.LocalZunifyColors
import kotlin.math.abs
import kotlin.math.sin

/**
 * Lightweight 120Hz Waveform / Minimalist Seekbar with A-B Loop highlight & Bookmark pins.
 */
@Composable
fun ZunifyPlayerSeekbar(
    songId: String,
    positionMs: Long,
    durationMs: Long,
    waveformEnabled: Boolean,
    loopStartMs: Long?,
    loopEndMs: Long?,
    bookmarks: List<SongBookmark>,
    onSeek: (Long) -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    var isDragging by remember { mutableStateOf(false) }
    var dragFraction by remember { mutableFloatStateOf(0f) }

    val safeDur = durationMs.coerceAtLeast(1L)
    val liveFraction = (positionMs.toFloat() / safeDur.toFloat()).coerceIn(0f, 1f)
    val displayFraction = if (isDragging) dragFraction else liveFraction

    // Deterministic waveform heights per track (computed once per songId)
    val barHeights = remember(songId) {
        val count = 48
        var seed = songId.hashCode() * 31 + 17
        FloatArray(count) { i ->
            seed = seed * 1103515245 + 12345
            val rand = ((seed ushr 16) and 0x7FFF) / 32767f
            val env = 0.45f + 0.55f * abs(sin((i.toFloat() / count) * Math.PI * 3.2)).toFloat()
            (0.22f + rand * 0.78f * env).coerceIn(0.18f, 1f)
        }
    }

    val activeColor = c.uiAccent
    val inactiveColor = if (c.isLightCanvas) Color(0x28111111) else Color(0x36FFFFFF)
    val goldColor = Color(0xFFFFD54F)

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(if (waveformEnabled) 38.dp else 28.dp)
            .pointerInput(songId, safeDur) {
                detectTapGestures { offset ->
                    val f = (offset.x / size.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                    onSeek((f * safeDur).toLong())
                }
            }
            .pointerInput(songId, safeDur) {
                detectHorizontalDragGestures(
                    onDragStart = { offset ->
                        isDragging = true
                        dragFraction = (offset.x / size.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                    },
                    onHorizontalDrag = { change, _ ->
                        change.consume()
                        dragFraction = (change.position.x / size.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                    },
                    onDragEnd = {
                        isDragging = false
                        onSeek((dragFraction * safeDur).toLong())
                    },
                    onDragCancel = { isDragging = false }
                )
            }
    ) {
        val w = size.width
        val h = size.height
        val cy = h / 2f

        // A-B Loop range highlight
        if (loopStartMs != null && safeDur > 1000L) {
            val ax = (loopStartMs.toFloat() / safeDur.toFloat()).coerceIn(0f, 1f) * w
            val bx = if (loopEndMs != null) {
                (loopEndMs.toFloat() / safeDur.toFloat()).coerceIn(0f, 1f) * w
            } else ax + 4.dp.toPx()
            drawRoundRect(
                color = goldColor.copy(alpha = 0.22f),
                topLeft = Offset(minOf(ax, bx), 2.dp.toPx()),
                size = Size(abs(bx - ax).coerceAtLeast(3.dp.toPx()), h - 4.dp.toPx()),
                cornerRadius = CornerRadius(6.dp.toPx(), 6.dp.toPx())
            )
        }

        if (waveformEnabled) {
            val count = barHeights.size
            val slotW = w / count
            val barW = (slotW * 0.56f).coerceIn(2.dp.toPx(), 4.5.dp.toPx())
            val maxBarH = h * 0.78f
            val corner = CornerRadius(barW / 2f, barW / 2f)

            for (i in 0 until count) {
                val barFrac = (i + 0.5f) / count
                val barH = (barHeights[i] * maxBarH).coerceAtLeast(4.dp.toPx())
                val x = i * slotW + (slotW - barW) / 2f
                val isPlayed = barFrac <= displayFraction
                drawRoundRect(
                    color = if (isPlayed) activeColor else inactiveColor,
                    topLeft = Offset(x, cy - barH / 2f),
                    size = Size(barW, barH),
                    cornerRadius = corner
                )
            }
        } else {
            val trackH = if (isDragging) 6.dp.toPx() else 4.dp.toPx()
            val cr = CornerRadius(trackH / 2f, trackH / 2f)
            drawRoundRect(
                color = inactiveColor,
                topLeft = Offset(0f, cy - trackH / 2f),
                size = Size(w, trackH),
                cornerRadius = cr
            )
            drawRoundRect(
                color = activeColor,
                topLeft = Offset(0f, cy - trackH / 2f),
                size = Size((w * displayFraction).coerceAtLeast(trackH), trackH),
                cornerRadius = cr
            )
            drawCircle(
                color = activeColor,
                radius = if (isDragging) 8.dp.toPx() else 5.5.dp.toPx(),
                center = Offset(w * displayFraction, cy)
            )
        }

        // Favorite moment bookmark pins
        if (safeDur > 1000L) {
            for (b in bookmarks) {
                val bx = (b.positionMs.toFloat() / safeDur.toFloat()).coerceIn(0f, 1f) * w
                drawCircle(color = goldColor, radius = 3.dp.toPx(), center = Offset(bx, 4.dp.toPx()))
            }
        }
    }
}

fun formatTimeMs(ms: Long): String {
    val totalSec = (ms / 1000L).coerceAtLeast(0L)
    val min = totalSec / 60L
    val sec = totalSec % 60L
    return "$min:${sec.toString().padStart(2, '0')}"
}
