package com.fannz.zunify.ui.sheets

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import androidx.compose.material.icons.rounded.Bluetooth
import androidx.compose.material.icons.rounded.BluetoothAudio
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.Hearing
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.RestartAlt
import androidx.compose.material.icons.rounded.Speaker
import androidx.compose.material.icons.rounded.SpeakerGroup
import androidx.compose.material.icons.rounded.SurroundSound
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.Usb
import androidx.compose.material.icons.rounded.VolumeDown
import androidx.compose.material.icons.rounded.VolumeOff
import androidx.compose.material.icons.rounded.VolumeUp
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.EqPresets
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifySurface
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

private val BAND_FREQS = listOf("60Hz", "230Hz", "910Hz", "3.6kHz", "14kHz")
private val BAND_ROLES = listOf("Sub", "Bass", "Mid", "Presence", "Air")

/**
 * Pixel-faithful Flutter Studio Equalizer Sheet (NO Room/Soundstage!):
 * - Unified dark studio console card combining Curve Visualizer (+15/0/-15 axis labels, dashed 0dB,
 *   vertical gridlines, 3-layer ringed dots) + 5 VERTICAL Faders (±15dB, Sub/Bass/Mid/Presence/Air, 0dB snap!)
 * - All 9 Flutter presets + active preset subtitle + inline header Reset pill
 * - Bass Boost & Efek Ruang 3D with icons
 * - Stereo Balance with L/R end labels + tap-to-reset
 * - Audio Mono (Gabung L + R) accessibility card at bottom!
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EqualizerBottomSheet(
    app: ZunifyApp,
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val dsp by app.dspEngine.state.collectAsState()
    val pb by app.playback.state.collectAsState()

    LaunchedEffect(Unit) {
        val sid = app.playback.exoPlayer.audioSessionId
        if (sid > 0) app.dspEngine.bindToSession(sid)
        app.dspEngine.refreshStatus()
    }

    val activePresetObj = remember(dsp.presetName) { EqPresets.findByName(dsp.presetName) }
    val isModified = dsp.eqEnabled || dsp.bandsMb.any { it != 0 } || dsp.bassBoost > 0 || dsp.virtualizer > 0 || abs(dsp.stereoBalance) > 0.02f

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 18.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // 1. Header with status dot, subtitle, inline Reset pill & Master Switch
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(c.uiAccent.copy(alpha = 0.16f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Equalizer, null, tint = c.uiAccentText)
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Equalizer DSP", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
                        Spacer(Modifier.width(7.dp))
                        Box(
                            modifier = Modifier
                                .size(7.dp)
                                .clip(CircleShape)
                                .background(if (dsp.dspStatus.eqReady && dsp.eqEnabled) Color(0xFF22C55E) else c.textMuted)
                        )
                    }
                    val sub = activePresetObj?.let { "${it.name} · ${it.subtitle}" }
                        ?: if (dsp.dspStatus.eqReady) "Kustom · DSP Hardware Aktif"
                        else if (pb.currentSong == null) "Putar lagu dulu untuk mengaktifkan DSP"
                        else "Menyiapkan sesi audio..."
                    Text(sub, color = c.textMuted, fontSize = 11.2.sp, maxLines = 1)
                }
                if (isModified) {
                    ZunifyPillButton(label = "Reset", icon = Icons.Rounded.RestartAlt, onClick = { app.dspEngine.resetAll() })
                    Spacer(Modifier.width(8.dp))
                }
                Switch(checked = dsp.eqEnabled, onCheckedChange = { app.dspEngine.setEqEnabled(it) })
            }

            // 2. All 9 Flutter Presets
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(EqPresets.all, key = { it.name }) { preset ->
                    ZunifyPillButton(
                        label = preset.name,
                        active = dsp.eqEnabled && dsp.presetName.equals(preset.name, true),
                        onClick = { app.dspEngine.applyPreset(preset) }
                    )
                }
            }

            // 3. Unified Dark Studio Console Card (Curve + 5 VERTICAL ±15dB Faders!)
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(18.dp))
                    .background(Color(0xFF0C0E14))
                    .border(1.dp, Color(0x26FFFFFF), RoundedCornerShape(18.dp))
                    .padding(14.dp)
            ) {
                EqStudioCurveCanvas(
                    bandsMb = dsp.bandsMb,
                    enabled = dsp.eqEnabled,
                    accent = c.uiAccent
                )
                Spacer(Modifier.height(10.dp))
                HorizontalDivider(color = Color(0x18FFFFFF))
                Spacer(Modifier.height(12.dp))

                // 5 Side-by-Side Vertical Faders (`Sub`, `Bass`, `Mid`, `Presence`, `Air`)
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceEvenly
                ) {
                    for (i in 0 until 5) {
                        val dbVal = dsp.bandsMb.getOrElse(i) { 0 } / 100f
                        Column(
                            modifier = Modifier.weight(1f),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(6.dp))
                                    .background(if (dsp.eqEnabled && abs(dbVal) > 0.2f) c.uiAccent.copy(alpha = 0.22f) else Color(0x14FFFFFF))
                                    .padding(horizontal = 5.dp, vertical = 2.dp)
                            ) {
                                Text(
                                    text = String.format(Locale.US, "%+.1f", dbVal),
                                    color = if (dsp.eqEnabled) Color.White else Color(0xFF838A9C),
                                    fontSize = 10.sp,
                                    fontWeight = FontWeight.Black
                                )
                            }
                            Spacer(Modifier.height(6.dp))
                            VerticalEqFader(
                                value = dbVal,
                                enabled = dsp.eqEnabled,
                                accent = c.uiAccent,
                                onValueChange = { raw ->
                                    val mb = (raw * 100f).roundToInt()
                                    // ±45mB 0dB snap detent!
                                    val snapped = if (abs(mb) <= 45) 0 else mb
                                    app.dspEngine.setBandLevel(i, snapped)
                                }
                            )
                            Spacer(Modifier.height(6.dp))
                            Text(BAND_FREQS[i], color = Color.White, fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold)
                            Text(BAND_ROLES[i], color = Color(0xFF838A9C), fontSize = 9.5.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }

            // 4. Bass Boost & 3D Virtualizer with Icons
            ZunifySurface(cornerRadius = 16.dp) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Speaker, null, tint = c.uiAccentText, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("Bass Boost", color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
                        Text("${(dsp.bassBoost / 10)}%", color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.Black)
                    }
                    Slider(
                        value = dsp.bassBoost / 1000f,
                        onValueChange = { app.dspEngine.setBassBoost((it * 1000f).roundToInt()) },
                        colors = SliderDefaults.colors(thumbColor = c.uiAccent, activeTrackColor = c.uiAccent)
                    )

                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.SurroundSound, null, tint = c.uiAccentText, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("Efek Ruang 3D", color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
                        Text("${(dsp.virtualizer / 10)}%", color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.Black)
                    }
                    Slider(
                        value = dsp.virtualizer / 1000f,
                        onValueChange = { app.dspEngine.setVirtualizer((it * 1000f).roundToInt()) },
                        colors = SliderDefaults.colors(thumbColor = c.uiAccent, activeTrackColor = c.uiAccent)
                    )
                }
            }

            // 5. Stereo Balance L/R with End Labels & Tap-to-Reset!
            ZunifySurface(cornerRadius = 16.dp) {
                Column {
                    val balPct = (abs(dsp.stereoBalance) * 100f).roundToInt()
                    val balText = when {
                        dsp.stereoBalance < -0.05f -> "Kiri $balPct% · Reset"
                        dsp.stereoBalance > 0.05f -> "Kanan $balPct% · Reset"
                        else -> "Seimbang (Tengah)"
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Balance Stereo (L / R)", color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
                        Text(
                            text = balText,
                            color = c.uiAccentText,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .clickable { app.dspEngine.setStereoBalance(0f) }
                                .padding(horizontal = 6.dp, vertical = 2.dp)
                        )
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("L", color = c.textMuted, fontSize = 12.sp, fontWeight = FontWeight.Black)
                        Slider(
                            value = dsp.stereoBalance,
                            onValueChange = { raw -> app.dspEngine.setStereoBalance(if (abs(raw) < 0.06f) 0f else raw) },
                            valueRange = -1f..1f,
                            colors = SliderDefaults.colors(thumbColor = c.uiAccent, activeTrackColor = c.uiAccent),
                            modifier = Modifier.weight(1f).padding(horizontal = 8.dp)
                        )
                        Text("R", color = c.textMuted, fontSize = 12.sp, fontWeight = FontWeight.Black)
                    }
                }
            }

            // 6. Audio Mono (Gabung L + R) Accessibility Card (exact Flutter equalizer_sheet.dart:620-686!)
            ZunifySurface(cornerRadius = 16.dp, onClick = { app.dspEngine.openSystemMonoAudioSettings() }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(38.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .background(c.uiAccent.copy(alpha = 0.14f)),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.Hearing, null, tint = c.uiAccentText, modifier = Modifier.size(20.dp))
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Audio Mono (Gabung L + R)", color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                        Text("Berguna saat memakai TWS sebelah saja", color = c.textMuted, fontSize = 11.5.sp)
                    }
                    ZunifyPillButton(
                        label = if (dsp.systemMonoAudio) "Aktif" else "Atur",
                        active = dsp.systemMonoAudio,
                        onClick = { app.dspEngine.openSystemMonoAudioSettings() }
                    )
                }
            }
        }
    }
}

@Composable
private fun VerticalEqFader(
    value: Float,
    enabled: Boolean,
    accent: Color,
    onValueChange: (Float) -> Unit
) {
    Box(
        modifier = Modifier.height(152.dp).width(44.dp),
        contentAlignment = Alignment.Center
    ) {
        // 0dB center reference tick mark
        Box(
            modifier = Modifier
                .width(16.dp)
                .height(1.dp)
                .background(Color(0x36FFFFFF))
        )
        Slider(
            value = value.coerceIn(-15f, 15f),
            onValueChange = onValueChange,
            valueRange = -15f..15f,
            colors = SliderDefaults.colors(
                thumbColor = if (enabled) Color.White else Color(0xFF6B7280),
                activeTrackColor = if (enabled) accent else Color(0xFF4B5563),
                inactiveTrackColor = Color(0x28FFFFFF)
            ),
            modifier = Modifier
                .graphicsLayer {
                    rotationZ = 270f
                    transformOrigin = TransformOrigin(0f, 0f)
                }
                .layout { measurable, constraints ->
                    val placeable = measurable.measure(
                        Constraints(
                            minWidth = constraints.minHeight,
                            maxWidth = constraints.maxHeight,
                            minHeight = constraints.minWidth,
                            maxHeight = constraints.maxWidth
                        )
                    )
                    layout(placeable.height, placeable.width) {
                        placeable.place(-placeable.width, 0)
                    }
                }
                .width(152.dp)
                .height(44.dp)
        )
    }
}

@Composable
private fun EqStudioCurveCanvas(
    bandsMb: List<Int>,
    enabled: Boolean,
    accent: Color
) {
    Row(modifier = Modifier.fillMaxWidth().height(70.dp), verticalAlignment = Alignment.CenterVertically) {
        // Left Axis Labels (+15 / 0dB / -15)
        Column(
            modifier = Modifier.height(66.dp).padding(end = 8.dp),
            verticalArrangement = Arrangement.SpaceBetween,
            horizontalAlignment = Alignment.End
        ) {
            Text("+15", color = Color(0xFF64748B), fontSize = 8.5.sp, fontWeight = FontWeight.Bold)
            Text("0dB", color = Color(0xFF94A3B8), fontSize = 8.5.sp, fontWeight = FontWeight.Black)
            Text("-15", color = Color(0xFF64748B), fontSize = 8.5.sp, fontWeight = FontWeight.Bold)
        }
        Canvas(modifier = Modifier.weight(1f).height(66.dp)) {
            val w = size.width
            val h = size.height
            val padX = 12.dp.toPx()
            val usableW = w - padX * 2f
            val midY = h / 2f

            // Dashed 0dB center line
            drawLine(
                color = Color(0x30FFFFFF),
                start = Offset(0f, midY),
                end = Offset(w, midY),
                strokeWidth = 1.dp.toPx(),
                pathEffect = PathEffect.dashPathEffect(floatArrayOf(8f, 6f), 0f)
            )

            val pts = List(5) { i ->
                val x = padX + (usableW * i / 4f)
                val norm = (bandsMb.getOrElse(i) { 0 }.toFloat() / 1500f).coerceIn(-1f, 1f)
                val y = midY - norm * (h * 0.42f)
                // Vertical gridline
                drawLine(Color(0x16FFFFFF), Offset(x, 4f), Offset(x, h - 4f), strokeWidth = 0.8.dp.toPx())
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
            val fill = Path().apply {
                addPath(curve)
                lineTo(pts.last().x, h)
                lineTo(pts.first().x, h)
                close()
            }
            val lineCol = if (enabled) accent else Color(0xFF64748B)
            drawPath(fill, Brush.verticalGradient(listOf(lineCol.copy(alpha = 0.34f), Color.Transparent)))
            drawPath(curve, lineCol, style = Stroke(width = 2.6.dp.toPx(), cap = StrokeCap.Round))

            // 3-layer ringed studio dots
            pts.forEach { pt ->
                drawCircle(lineCol.copy(alpha = 0.25f), radius = 8.dp.toPx(), center = pt)
                drawCircle(lineCol, radius = 4.5.dp.toPx(), center = pt)
                drawCircle(Color.White, radius = 2.dp.toPx(), center = pt)
            }
        }
    }
}

/**
 * Pixel-faithful Spotify-Style Audio Output Sheet matching Flutter `audio_output_sheet.dart`:
 * - Header "Perangkat Audio" + Refresh icon button
 * - Highlighted Active Device Hero Card ("MEMUTAR DI") with embedded Live Media Volume Slider!
 * - Detected output devices list
 * - Bottom 2-button row: "Pindah Output Audio" + "Bluetooth" + OEM fallback tip banner!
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
    var switchTip by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) { app.audioOutput.refresh() }

    val activeIcon = when (out.activeCategory) {
        "bluetooth" -> Icons.Rounded.BluetoothAudio
        "wired" -> Icons.Rounded.Headphones
        "usb" -> Icons.Rounded.Usb
        else -> Icons.Rounded.Speaker
    }
    val activeSubtitle = when (out.activeCategory) {
        "bluetooth" -> "Bluetooth / TWS Audio"
        "wired" -> "Headset / AUX Kabel"
        "usb" -> "USB DAC Audio"
        else -> "Speaker Bawaan HP"
    }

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
            // 1. Header with Refresh Icon
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text("Perangkat Audio", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
                    Text("Pilih output suara ke TWS, Speaker HP, atau DAC", color = c.textMuted, fontSize = 11.8.sp)
                }
                ZunifyIconButton(
                    icon = Icons.Rounded.Refresh,
                    onClick = { app.audioOutput.refresh() },
                    size = 34.dp,
                    iconSize = 18.dp
                )
            }

            // 2. Spotify-Style Active Device Hero Card + Embedded Media Volume Slider!
            val heroAccent = if (c.isIpod) c.ipodAccent else Color(0xFF22C55E)
            ZunifySurface(cornerRadius = 18.dp, tint = heroAccent) {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(heroAccent.copy(alpha = 0.20f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(activeIcon, null, tint = heroAccent, modifier = Modifier.size(24.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Box(Modifier.size(7.dp).clip(CircleShape).background(heroAccent))
                                Spacer(Modifier.width(6.dp))
                                Text("MEMUTAR DI", color = heroAccent, fontSize = 10.sp, fontWeight = FontWeight.Black, letterSpacing = 1.sp)
                            }
                            Text(out.activeDeviceName, color = c.textPrimary, fontSize = 15.5.sp, fontWeight = FontWeight.Black)
                            Text(activeSubtitle, color = c.textMuted, fontSize = 11.5.sp)
                        }
                    }

                    HorizontalDivider(color = c.divider.copy(alpha = 0.6f))

                    // Embedded Media Volume Slider inside Hero Card
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = when {
                                out.volume <= 0.01f -> Icons.Rounded.VolumeOff
                                out.volume < 0.5f -> Icons.Rounded.VolumeDown
                                else -> Icons.Rounded.VolumeUp
                            },
                            contentDescription = null,
                            tint = heroAccent,
                            modifier = Modifier.size(20.dp)
                        )
                        Slider(
                            value = out.volume,
                            onValueChange = { app.audioOutput.setMediaVolume(it) },
                            colors = SliderDefaults.colors(thumbColor = heroAccent, activeTrackColor = heroAccent),
                            modifier = Modifier.weight(1f).padding(horizontal = 8.dp)
                        )
                        Text(
                            "${(out.volume * 100f).roundToInt()}%",
                            color = c.textPrimary,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.ExtraBold,
                            textAlign = TextAlign.End,
                            modifier = Modifier.width(36.dp)
                        )
                    }
                }
            }

            // 3. Connected Output Devices List
            if (out.devices.isNotEmpty()) {
                Text("Perangkat Terdeteksi", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                out.devices.forEach { dev ->
                    val icon = when (dev.category) {
                        "bluetooth" -> Icons.Rounded.BluetoothAudio
                        "wired" -> Icons.Rounded.Headphones
                        "usb" -> Icons.Rounded.Usb
                        else -> Icons.Rounded.Speaker
                    }
                    ZunifySurface(
                        cornerRadius = 14.dp,
                        paddingVertical = 10.dp,
                        tint = if (dev.isActive) c.uiAccent else null,
                        onClick = {
                            val res = app.audioOutput.openOutputSwitcher(ctx)
                            if (res == "panel") switchTip = "Pilih output media dari panel volume sistem atau Control Center."
                        }
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(icon, null, tint = if (dev.isActive) c.uiAccentText else c.textSecondary, modifier = Modifier.size(21.dp))
                            Spacer(Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(dev.name, color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                                Text(dev.category.uppercase(), color = c.textMuted, fontSize = 10.5.sp)
                            }
                            if (dev.isActive) {
                                Icon(Icons.Rounded.CheckCircle, null, tint = c.uiAccentText, modifier = Modifier.size(19.dp))
                            }
                        }
                    }
                }
            }

            if (switchTip != null) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(c.uiAccent.copy(alpha = 0.12f))
                        .padding(10.dp)
                ) {
                    Text(switchTip!!, color = c.textSecondary, fontSize = 11.8.sp)
                }
            }

            // 4. Bottom 2-Button Row: Pindah Output Audio + Bluetooth
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton(
                    label = "Pindah Output Audio",
                    icon = Icons.Rounded.SwapHoriz,
                    active = true,
                    onClick = {
                        val res = app.audioOutput.openOutputSwitcher(ctx)
                        switchTip = when (res) {
                            "panel" -> "Pilih output di Panel Volume sistem atau Control Center HP kamu."
                            "bluetooth" -> "Sambungkan atau pilih perangkat TWS di Pengaturan Bluetooth."
                            else -> null
                        }
                    },
                    modifier = Modifier.weight(1.5f).height(44.dp)
                )
                ZunifyPillButton(
                    label = "Bluetooth",
                    icon = Icons.Rounded.Bluetooth,
                    onClick = { app.audioOutput.openBluetoothSettings(ctx) },
                    modifier = Modifier.weight(1f).height(44.dp)
                )
            }
        }
    }
}
