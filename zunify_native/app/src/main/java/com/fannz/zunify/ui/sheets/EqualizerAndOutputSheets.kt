package com.fannz.zunify.ui.sheets

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.BluetoothAudio
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.RestartAlt
import androidx.compose.material.icons.rounded.Speaker
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.Usb
import androidx.compose.material.icons.rounded.VolumeUp
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.EqPresets
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifySurface
import kotlin.math.abs
import kotlin.math.roundToInt

private val EQ_FREQ_LABELS = listOf("60Hz", "230Hz", "910Hz", "3.6kHz", "14kHz")

/**
 * Clean Hardware 5-Band Equalizer + BassBoost + Virtualizer + Stereo Balance + Auto-Gain
 * (No Room/Soundstage bloat, 100% live native Android DSP).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EqualizerBottomSheet(
    app: ZunifyApp,
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val dsp by app.dspEngine.state.collectAsState()

    LaunchedEffect(Unit) {
        val sid = app.playback.exoPlayer.audioSessionId
        if (sid > 0) app.dspEngine.bindToSession(sid)
        app.dspEngine.refreshStatus()
    }

    val statusText = when {
        !dsp.eqEnabled && abs(dsp.stereoBalance) < 0.04f -> "Nonaktif"
        dsp.dspStatus.sessionBound -> "Aktif"
        else -> "Siaga"
    }
    val statusColor = when (statusText) {
        "Aktif" -> Color(0xFF22C55E)
        "Siaga" -> Color(0xFFF59E0B)
        else -> c.textMuted
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            // Header
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (dsp.eqEnabled) c.uiAccent.copy(alpha = 0.18f) else c.subtleFill),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Equalizer, null, tint = if (dsp.eqEnabled) c.uiAccentText else c.textMuted)
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Equalizer", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
                        Spacer(Modifier.width(8.dp))
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(99.dp))
                                .background(statusColor.copy(alpha = 0.16f))
                                .padding(horizontal = 8.dp, vertical = 2.dp)
                        ) {
                            Text(statusText, color = statusColor, fontSize = 10.sp, fontWeight = FontWeight.ExtraBold)
                        }
                    }
                    Text(
                        text = if (dsp.eqEnabled) dsp.presetName else "Geser band atau pilih preset untuk aktifkan",
                        color = c.textMuted,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                Switch(checked = dsp.eqEnabled, onCheckedChange = { app.dspEngine.setEqEnabled(it) })
            }

            // Preset Chips
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(EqPresets.all, key = { it.name }) { preset ->
                    ZunifyPillButton(
                        label = preset.name,
                        active = dsp.eqEnabled && dsp.presetName == preset.name,
                        onClick = { app.dspEngine.applyPreset(preset) }
                    )
                }
            }

            // Interactive Response Curve Console
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(Color(0xFF0C0F17))
                    .border(BorderStroke(1.dp, Color(0x1AFFFFFF)), RoundedCornerShape(16.dp))
                    .padding(14.dp)
            ) {
                EqResponseCurveCanvas(
                    bandsMb = dsp.bandsMb,
                    activeColor = if (dsp.eqEnabled) c.uiAccent else Color(0xFF64748B),
                    modifier = Modifier.fillMaxWidth().height(92.dp)
                )
            }

            // 5-Band Sliders
            ZunifySurface(cornerRadius = 16.dp) {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    for (i in 0 until 5) {
                        val db = dsp.bandsMb.getOrElse(i) { 0 } / 100f
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(EQ_FREQ_LABELS[i], color = c.textSecondary, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.width(48.dp))
                            Slider(
                                value = db,
                                onValueChange = { app.dspEngine.setBandLevel(i, (it * 100f).roundToInt()) },
                                valueRange = -12f..12f,
                                colors = SliderDefaults.colors(thumbColor = c.uiAccent, activeTrackColor = c.uiAccent),
                                modifier = Modifier.weight(1f)
                            )
                            Text(
                                text = "${if (db >= 0f) "+" else ""}${db.roundToInt()}dB",
                                color = if (abs(db) > 0.4f && dsp.eqEnabled) c.uiAccentText else c.textMuted,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.ExtraBold,
                                modifier = Modifier.width(42.dp)
                            )
                        }
                    }
                }
            }

            // Bass Boost, Virtualizer & Stereo Balance L/R
            ZunifySurface(cornerRadius = 16.dp) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    LabeledSliderRow(
                        label = "Bass Boost",
                        valueText = "${dsp.bassBoost / 10}%",
                        value = dsp.bassBoost / 1000f,
                        onValueChange = { app.dspEngine.setBassBoost((it * 1000f).roundToInt()) }
                    )
                    LabeledSliderRow(
                        label = "3D Virtualizer",
                        valueText = "${dsp.virtualizer / 10}%",
                        value = dsp.virtualizer / 1000f,
                        onValueChange = { app.dspEngine.setVirtualizer((it * 1000f).roundToInt()) }
                    )
                    val balPct = (dsp.stereoBalance * 100f).roundToInt()
                    val balText = when {
                        abs(balPct) < 4 -> "Tengah"
                        balPct < 0 -> "Kiri ${abs(balPct)}%"
                        else -> "Kanan $balPct%"
                    }
                    LabeledSliderRow(
                        label = "Stereo Balance L/R",
                        valueText = balText,
                        value = (dsp.stereoBalance + 1f) / 2f,
                        onValueChange = { v ->
                            val raw = (v * 2f) - 1f
                            app.dspEngine.setStereoBalance(if (abs(raw) < 0.05f) 0f else raw)
                        }
                    )
                }
            }

            // Reset button
            ZunifyPillButton(
                label = "Reset ke Flat",
                icon = Icons.Rounded.RestartAlt,
                onClick = { app.dspEngine.resetAll() },
                modifier = Modifier.fillMaxWidth().height(42.dp)
            )
        }
    }
}

@Composable
private fun LabeledSliderRow(
    label: String,
    valueText: String,
    value: Float,
    onValueChange: (Float) -> Unit
) {
    val c = LocalZunifyColors.current
    Column {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(label, color = c.textPrimary, fontSize = 13.sp, fontWeight = FontWeight.Bold)
            Text(valueText, color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
        }
        Slider(
            value = value.coerceIn(0f, 1f),
            onValueChange = onValueChange,
            colors = SliderDefaults.colors(thumbColor = c.uiAccent, activeTrackColor = c.uiAccent)
        )
    }
}

@Composable
private fun EqResponseCurveCanvas(
    bandsMb: List<Int>,
    activeColor: Color,
    modifier: Modifier = Modifier
) {
    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        val midY = h / 2f

        // Zero dB center line
        drawLine(Color(0x28FFFFFF), Offset(0f, midY), Offset(w, midY), strokeWidth = 1.dp.toPx())

        val pts = (0 until 5).map { i ->
            val x = (i.toFloat() / 4f) * (w - 16.dp.toPx()) + 8.dp.toPx()
            val norm = (bandsMb.getOrElse(i) { 0 } / 1200f).coerceIn(-1f, 1f)
            val y = midY - norm * (h * 0.38f)
            Offset(x, y)
        }

        val curve = Path().apply {
            moveTo(pts.first().x, pts.first().y)
            for (i in 0 until pts.lastIndex) {
                val p0 = pts[i]
                val p1 = pts[i + 1]
                val cx = (p0.x + p1.x) / 2f
                cubicTo(cx, p0.y, cx, p1.y, p1.x, p1.y)
            }
        }
        val fillPath = Path().apply {
            addPath(curve)
            lineTo(pts.last().x, h)
            lineTo(pts.first().x, h)
            close()
        }

        drawPath(
            path = fillPath,
            brush = Brush.verticalGradient(listOf(activeColor.copy(alpha = 0.32f), Color.Transparent))
        )
        drawPath(
            path = curve,
            color = activeColor,
            style = Stroke(width = 2.6.dp.toPx(), cap = StrokeCap.Round)
        )
        pts.forEach { pt ->
            drawCircle(color = activeColor, radius = 4.dp.toPx(), center = pt)
        }
    }
}

/**
 * Spotify-style Native Audio Output Switcher Sheet (TWS / Speaker / Wired / USB DAC + Volume).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AudioOutputBottomSheet(
    app: ZunifyApp,
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val out by app.audioOutput.state.collectAsState()

    LaunchedEffect(Unit) { app.audioOutput.refresh() }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Output Audio", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            Text(
                text = "Aktif sekarang: ${out.activeDeviceName}",
                color = c.uiAccentText,
                fontSize = 12.5.sp,
                fontWeight = FontWeight.Bold
            )

            // Connected devices list
            out.devices.forEach { dev ->
                val icon = when (dev.category) {
                    "bluetooth" -> Icons.Rounded.BluetoothAudio
                    "wired" -> Icons.Rounded.Headphones
                    "usb" -> Icons.Rounded.Usb
                    else -> Icons.Rounded.Speaker
                }
                ZunifySurface(
                    cornerRadius = 14.dp,
                    tint = if (dev.isActive) c.uiAccent else null,
                    onClick = { app.audioOutput.openOutputSwitcher(ctx) },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .size(38.dp)
                                .clip(CircleShape)
                                .background(if (dev.isActive) c.uiAccent.copy(alpha = 0.20f) else c.subtleFill),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(icon, null, tint = if (dev.isActive) c.uiAccentText else c.textSecondary, modifier = Modifier.size(20.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(dev.name, color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.ExtraBold)
                            Text(
                                text = if (dev.isActive) "Sedang memutar di perangkat ini" else "Ketuk untuk pindah output",
                                color = if (dev.isActive) c.uiAccentText else c.textMuted,
                                fontSize = 11.2.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                        if (dev.isActive) {
                            Icon(Icons.Rounded.CheckCircle, null, tint = c.uiAccentText, modifier = Modifier.size(20.dp))
                        }
                    }
                }
            }

            // Volume Control
            ZunifySurface(cornerRadius = 14.dp) {
                Column {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.VolumeUp, null, tint = c.uiAccentText, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("Volume Media", color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                        Text("${(out.volume * 100f).roundToInt()}%", color = c.uiAccentText, fontSize = 12.5.sp, fontWeight = FontWeight.ExtraBold)
                    }
                    Slider(
                        value = out.volume,
                        onValueChange = { app.audioOutput.setMediaVolume(it) },
                        colors = SliderDefaults.colors(thumbColor = c.uiAccent, activeTrackColor = c.uiAccent)
                    )
                }
            }

            ZunifyPillButton(
                label = "Pindah Output (TWS / Speaker)",
                icon = Icons.Rounded.SwapHoriz,
                active = true,
                onClick = { app.audioOutput.openOutputSwitcher(ctx) },
                modifier = Modifier.fillMaxWidth().height(44.dp)
            )
        }
    }
}
