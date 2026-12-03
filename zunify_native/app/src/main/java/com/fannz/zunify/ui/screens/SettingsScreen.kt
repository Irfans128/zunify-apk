package com.fannz.zunify.ui.screens

import android.graphics.BitmapFactory
import android.widget.Toast
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Album
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.BlurOn
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.FlashOn
import androidx.compose.material.icons.rounded.FormatAlignCenter
import androidx.compose.material.icons.rounded.FormatAlignLeft
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.HorizontalRule
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.NewReleases
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.QrCode2
import androidx.compose.material.icons.rounded.RadioButtonChecked
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.SystemUpdate
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.Usb
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.AccentPresets
import com.fannz.zunify.model.AppInfo
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.model.UpdateInfo
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.sheets.EqualizerBottomSheet
import com.fannz.zunify.ui.sheets.UpdateBottomSheet
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow
import kotlinx.coroutines.launch
import kotlin.math.abs

/**
 * Overhauled Clean SettingsScreen:
 * - Group 1 (Tampilan & Personalisasi): 3-Theme Quick Switcher + Pratinjau, 1-Tap Dark Mode,
 *   Warna & Aksen (no duplicate dark switch), Pemutar & Lirik (Cover 3D/Vinyl, Waveform/Minimal,
 *   Lyric Align & Size + Live Preview — zero useless filler knobs!), Selera Musik.
 * - Group 2 (Audio & Penyimpanan): Auto Adaptive Quality + 4 manual tiers, Pemutaran Pro, EQ, Smart Cache.
 * - Group 3 (Aplikasi & Dukungan): Apa yang Baru v3.0.0, Pembaruan, ZunifyG, Donasi QRIS.
 */
@Composable
fun SettingsScreen(
    app: ZunifyApp,
    onOpenThemeStudio: () -> Unit,
    onOpenTasteEditor: () -> Unit,
    onOpenWhatsNew: () -> Unit,
    onOpenQris: () -> Unit
) {
    val c = LocalZunifyColors.current
    val scope = rememberCoroutineScope()
    val ts by app.themeController.state.collectAsState()
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    val net by app.networkMonitor.info.collectAsState()
    val dsp by app.dspEngine.state.collectAsState()
    val cacheStats by app.smartCache.stats.collectAsState()

    var showEditName by remember { mutableStateOf(false) }
    var showColorSheet by remember { mutableStateOf(false) }
    var showPlayerLyricsSheet by remember { mutableStateOf(false) }
    var showPlaybackProSheet by remember { mutableStateOf(false) }
    var showEqualizer by remember { mutableStateOf(false) }
    var showCacheSheet by remember { mutableStateOf(false) }
    var updateSheetState by remember { mutableStateOf<Pair<UpdateInfo, Boolean>?>(null) }
    var updateStatusBanner by remember { mutableStateOf<String?>(null) }

    LazyColumn(
        modifier = Modifier.fillMaxSize().statusBarsPadding(),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 190.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp)
    ) {
        item {
            Text(
                text = "Pengaturan",
                color = c.textPrimary,
                fontSize = 28.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = (-0.8).sp
            )
        }

        // 1. Profile Header Card
        item {
            ZunifySurface(cornerRadius = 18.dp, onClick = { showEditName = true }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(48.dp)
                            .clip(if (c.isBrutal) RoundedCornerShape(12.dp) else CircleShape)
                            .background(if (c.isBrutal) c.accent else c.uiAccent.copy(alpha = 0.18f))
                            .border(
                                BorderStroke(if (c.isBrutal) 1.8.dp else 1.2.dp, if (c.isBrutal) c.brutalBorder else c.uiAccent.copy(alpha = 0.5f)),
                                if (c.isBrutal) RoundedCornerShape(12.dp) else CircleShape
                            ),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = lib.username.firstOrNull()?.uppercaseChar()?.toString() ?: "Z",
                            color = if (c.isBrutal) c.onAccent else c.uiAccentText,
                            fontSize = 20.sp,
                            fontWeight = FontWeight.Black
                        )
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(lib.username, color = c.textPrimary, fontSize = 16.5.sp, fontWeight = FontWeight.Black, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text("${lib.favorites.size} Disukai • ${lib.playlists.size} Playlist", color = c.textMuted, fontSize = 11.8.sp, fontWeight = FontWeight.SemiBold)
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(99.dp))
                            .background(c.subtleFill)
                            .border(0.8.dp, c.divider, RoundedCornerShape(99.dp))
                            .padding(horizontal = 10.dp, vertical = 5.dp)
                    ) {
                        Text("Ubah", color = c.uiAccentText, fontSize = 11.2.sp, fontWeight = FontWeight.ExtraBold)
                    }
                }
            }
        }

        // 2. Group 1 — Tampilan & Personalisasi
        item {
            SectionTitle("TAMPILAN & PERSONALISASI")
            Spacer(Modifier.height(8.dp))
            ZunifySurface(cornerRadius = 20.dp) {
                Column {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Gaya Tema", color = c.textPrimary, fontSize = 13.8.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .clickable(onClick = onOpenThemeStudio)
                                .padding(horizontal = 4.dp, vertical = 2.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text("Pratinjau", color = c.uiAccentText, fontSize = 11.8.sp, fontWeight = FontWeight.ExtraBold)
                            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.uiAccentText, modifier = Modifier.size(16.dp))
                        }
                    }
                    Spacer(Modifier.height(10.dp))

                    // 3-Theme Instant Selector (Zero "BARU" tag!)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        QuickThemeTile(
                            title = "Liquid",
                            sub = "Kaca",
                            selected = ts.themeMode == UiThemeMode.LIQUID_GLASS,
                            badgeColors = listOf(Color(0xFF1A2542), Color(0xFF0A0E1A)),
                            dotColor = Color(0xFF38BDF8),
                            icon = Icons.Rounded.BlurOn,
                            iconColor = Color.White,
                            onClick = { app.themeController.setThemeMode(UiThemeMode.LIQUID_GLASS) },
                            modifier = Modifier.weight(1f)
                        )
                        QuickThemeTile(
                            title = "Brutalism",
                            sub = "Editorial",
                            selected = ts.themeMode == UiThemeMode.NEO_BRUTALISM,
                            badgeColors = if (ts.oledDarkMode) listOf(Color(0xFF1F232F), Color(0xFF12151E))
                            else listOf(Color(0xFFFAF4E6), Color(0xFFF1E3C6)),
                            dotColor = Color(0xFFFAAE2B),
                            icon = Icons.Rounded.GridView,
                            iconColor = if (ts.oledDarkMode) Color(0xFFFAAE2B) else Color(0xFF111111),
                            onClick = { app.themeController.setThemeMode(UiThemeMode.NEO_BRUTALISM) },
                            modifier = Modifier.weight(1f)
                        )
                        QuickThemeTile(
                            title = "Classic iPod",
                            sub = "Retro",
                            selected = ts.themeMode == UiThemeMode.CLASSIC_IPOD,
                            badgeColors = if (ts.oledDarkMode) listOf(Color(0xFF282D38), Color(0xFF13161F))
                            else listOf(Color(0xFFF3F6FA), Color(0xFFD9E0E8)),
                            dotColor = Color(0xFF2563EB),
                            icon = Icons.Rounded.RadioButtonChecked,
                            iconColor = if (ts.oledDarkMode) Color(0xFF60A5FA) else Color(0xFF1E293B),
                            onClick = { app.themeController.setThemeMode(UiThemeMode.CLASSIC_IPOD) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Spacer(Modifier.height(12.dp))
                    HorizontalDivider(color = c.divider, thickness = 0.7.dp)

                    // 1-Tap Inline Mode Gelap Switch
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        SettingsIconBadge(Icons.Rounded.DarkMode, Color(0xFF475569))
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = when (ts.themeMode) {
                                    UiThemeMode.CLASSIC_IPOD -> "iPod Hitam Matte"
                                    UiThemeMode.NEO_BRUTALISM -> "Mode Gelap Editorial"
                                    UiThemeMode.LIQUID_GLASS -> "Hitam Pekat AMOLED"
                                },
                                color = c.textPrimary,
                                fontSize = 14.sp,
                                fontWeight = FontWeight.Bold
                            )
                            Text(
                                text = when (ts.themeMode) {
                                    UiThemeMode.CLASSIC_IPOD -> "Bodi grafit gelap dengan kontras tinggi"
                                    UiThemeMode.NEO_BRUTALISM -> "Ubah kanvas krem menjadi gelap pekat"
                                    UiThemeMode.LIQUID_GLASS -> "Latar hitam murni, hemat daya & ringan"
                                },
                                color = c.textMuted,
                                fontSize = 11.sp
                            )
                        }
                        Switch(checked = ts.oledDarkMode, onCheckedChange = { app.themeController.setOledDarkMode(it) })
                    }
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.Palette,
                        iconBg = Color(0xFFEC4899),
                        title = "Warna & Aksen",
                        valueText = if (ts.dynamicFullAccentEnabled) "Ikuti Sampul" else AccentPresets.byId(ts.accentPresetId).name,
                        onClick = { showColorSheet = true }
                    )
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.Lyrics,
                        iconBg = Color(0xFF8B5CF6),
                        title = "Pemutar & Lirik",
                        valueText = "${if (ts.playerCoverStyle == "vinyl") "Vinyl" else "Sampul 3D"} • ${if (ts.waveformSeekbarEnabled) "Wave" else "Garis"}",
                        onClick = { showPlayerLyricsSheet = true }
                    )
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.AutoAwesome,
                        iconBg = Color(0xFFF43F5E),
                        title = "Selera Musik & Algoritma",
                        valueText = if (lib.hasTasteSeeds) "${lib.tasteSeedArtists.size} Artis • ${lib.tasteSeedSongs.size} Lagu" else "Atur",
                        onClick = onOpenTasteEditor
                    )
                }
            }
        }

        // 3. Group 2 — Audio & Penyimpanan
        item {
            SectionTitle("AUDIO & PENYIMPANAN")
            Spacer(Modifier.height(8.dp))
            ZunifySurface(cornerRadius = 20.dp) {
                Column {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Kualitas Streaming", color = c.textPrimary, fontSize = 13.8.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
                        val summary = when (pb.qualityTier) {
                            AudioQualityTier.AUTO -> "Auto • ${net.label}"
                            AudioQualityTier.LOSSLESS -> "FLAC Hi-Fi"
                            AudioQualityTier.HIGH -> "AAC Tinggi"
                            AudioQualityTier.STANDARD -> "Standar"
                            AudioQualityTier.LOW -> "Hemat Data"
                        }
                        Text(summary, color = c.uiAccentText, fontSize = 11.4.sp, fontWeight = FontWeight.ExtraBold)
                    }
                    Spacer(Modifier.height(10.dp))

                    // Auto Adaptive Network Quality Card
                    val isAuto = pb.qualityTier == AudioQualityTier.AUTO
                    val qAccent = c.uiAccent
                    val onQ = c.onAccent
                    val autoR = if (c.isBrutal) 11.dp else 14.dp
                    val autoShape = RoundedCornerShape(autoR)
                    val autoOuter = if (c.isBrutal) Modifier.brutalHardShadow(2.4.dp, autoR, c.brutalShadow) else Modifier
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .then(autoOuter)
                            .clip(autoShape)
                            .background(if (isAuto) qAccent else if (c.isBrutal) c.cardBg else if (c.isIpod && c.isLightCanvas) Color(0xFFE3E9F0) else c.subtleFill)
                            .border(BorderStroke(if (c.isBrutal) 1.8.dp else 1.dp, if (c.isBrutal) c.brutalBorder else if (isAuto) qAccent else c.divider), autoShape)
                            .clickable { app.playback.setQualityTier(AudioQualityTier.AUTO) }
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(Icons.Rounded.AutoAwesome, null, tint = if (isAuto) onQ else c.uiAccentText, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(9.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text("Auto (Sesuai Jaringan)", color = if (isAuto) onQ else c.textPrimary, fontSize = 12.8.sp, fontWeight = FontWeight.ExtraBold)
                            val effLabel = when (net.recommendedTier) {
                                AudioQualityTier.HIGH -> "Tinggi (AAC+)"
                                AudioQualityTier.STANDARD -> "Standar (128k)"
                                else -> "Rendah (64k)"
                            }
                            Text(
                                text = if (isAuto) "Aktif: ${net.label} → $effLabel" else "Otomatis atur kualitas sesuai sinyal",
                                color = if (isAuto) onQ.copy(alpha = 0.82f) else c.textMuted,
                                fontSize = 10.5.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                        if (isAuto) Icon(Icons.Rounded.CheckCircle, null, tint = onQ, modifier = Modifier.size(18.dp))
                    }
                    Spacer(Modifier.height(8.dp))

                    // 4 Manual Tiers
                    Row(horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                        listOf(
                            Triple(AudioQualityTier.LOW, "Rendah", "Hemat"),
                            Triple(AudioQualityTier.STANDARD, "Standar", "128k"),
                            Triple(AudioQualityTier.HIGH, "Tinggi", "AAC+"),
                            Triple(AudioQualityTier.LOSSLESS, "Lossless", "FLAC")
                        ).forEach { (tier, lbl, sub) ->
                            val sel = pb.qualityTier == tier
                            val qr = if (c.isBrutal) 10.dp else 12.dp
                            val sh = RoundedCornerShape(qr)
                            val qOuter = if (c.isBrutal) Modifier.brutalHardShadow(2.2.dp, qr, c.brutalShadow) else Modifier
                            Column(
                                modifier = Modifier
                                    .weight(1f)
                                    .then(qOuter)
                                    .clip(sh)
                                    .background(if (sel) qAccent else if (c.isBrutal) c.cardBg else if (c.isIpod && c.isLightCanvas) Color(0xFFE3E9F0) else c.subtleFill)
                                    .border(if (c.isBrutal) 1.7.dp else 1.dp, if (c.isBrutal) c.brutalBorder else if (sel) qAccent else c.divider, sh)
                                    .clickable { app.playback.setQualityTier(tier) }
                                    .padding(vertical = 9.dp, horizontal = 4.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text(lbl, color = if (sel) onQ else c.textPrimary, fontSize = 11.8.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1)
                                Text(sub, color = if (sel) onQ.copy(alpha = 0.78f) else c.textMuted, fontSize = 9.8.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                    }

                    Spacer(Modifier.height(8.dp))
                    val qHelper = when (pb.qualityTier) {
                        AudioQualityTier.AUTO -> "Mode Auto memilih Tinggi di Wi-Fi, Standar di 4G/5G stabil, dan Rendah saat sinyal lemah."
                        AudioQualityTier.LOSSLESS -> "Memutar FLAC 16/24-bit dari katalog Hi-Fi; otomatis fallback ke Tinggi AAC+ jika lagu belum tersedia."
                        AudioQualityTier.HIGH -> "Kualitas tinggi jernih (AAC+/Opus) — ideal untuk TWS dan earphone kabel."
                        AudioQualityTier.STANDARD -> "Kualitas seimbang (128 kbps) untuk pemakaian kuota harian."
                        AudioQualityTier.LOW -> "Hemat kuota maksimal (~64 kbps), lancar bahkan di jaringan terbatas."
                    }
                    Text(qHelper, color = c.textMuted, fontSize = 11.sp, lineHeight = 15.5.sp)

                    Spacer(Modifier.height(10.dp))
                    HorizontalDivider(color = c.divider, thickness = 0.7.dp)

                    SettingsMenuRow(
                        icon = Icons.Rounded.Tune,
                        iconBg = Color(0xFF10B981),
                        title = "Pemutaran & Audio Pro",
                        valueText = if (pb.crossfadeSeconds > 0) "Automix ${pb.crossfadeSeconds}s" else if (pb.skipSilence) "Skip Silence" else "Normal",
                        onClick = { showPlaybackProSheet = true }
                    )
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.Equalizer,
                        iconBg = Color(0xFFF59E0B),
                        title = "Equalizer",
                        valueText = if (dsp.eqEnabled) dsp.presetName else if (abs(dsp.stereoBalance) >= 0.04f) "Balance L/R" else "Mati",
                        onClick = { showEqualizer = true }
                    )
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.Bolt,
                        iconBg = Color(0xFF0EA5E9),
                        title = "Smart Audio Cache",
                        valueText = if (cacheStats.enabled) "${cacheStats.formattedUsage} / ${cacheStats.maxMb} MB" else "Mati",
                        onClick = { showCacheSheet = true }
                    )
                }
            }
        }

        // 4. Group 3 — Aplikasi & Dukungan
        item {
            SectionTitle("APLIKASI & DUKUNGAN")
            Spacer(Modifier.height(8.dp))
            ZunifySurface(cornerRadius = 20.dp) {
                Column {
                    SettingsMenuRow(
                        icon = Icons.Rounded.NewReleases,
                        iconBg = Color(0xFF8B5CF6),
                        title = "Apa yang Baru di v${AppInfo.VERSION}",
                        valueText = "Lihat",
                        onClick = onOpenWhatsNew
                    )
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.SystemUpdate,
                        iconBg = Color(0xFF14B8A6),
                        title = "Pembaruan Aplikasi",
                        valueText = "v${AppInfo.VERSION}",
                        onClick = {
                            updateStatusBanner = "Memeriksa pembaruan..."
                            scope.launch {
                                val info = app.updateService.checkForUpdate(manual = true)
                                if (info != null) {
                                    updateStatusBanner = null
                                    updateSheetState = info to false
                                } else {
                                    updateStatusBanner = "Zunify kamu sudah versi terbaru (v${AppInfo.VERSION})."
                                }
                            }
                        }
                    )
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.FlashOn,
                        iconBg = Color(0xFF22C55E),
                        title = "ZunifyG • Ultra-Lite",
                        valueText = "Unduh",
                        onClick = {
                            updateStatusBanner = "Mengambil link ZunifyG..."
                            scope.launch {
                                val info = app.updateService.fetchLatestRelease()
                                if (info != null && info.hasZunifyG) {
                                    updateStatusBanner = null
                                    updateSheetState = info to true
                                } else {
                                    updateStatusBanner = "Link ZunifyG belum tersedia saat ini."
                                }
                            }
                        }
                    )
                    MenuRowDivider()

                    SettingsMenuRow(
                        icon = Icons.Rounded.QrCode2,
                        iconBg = Color(0xFFF43F5E),
                        title = "Donasi QRIS",
                        valueText = "Dukung",
                        onClick = onOpenQris
                    )
                }
            }
            if (updateStatusBanner != null) {
                Spacer(Modifier.height(8.dp))
                Text(updateStatusBanner!!, color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 4.dp))
            }
        }

        // 5. Creator Signature with bundled 20x20 Zunify App Logo (matching Flutter!)
        item {
            val ctx = LocalContext.current
            val logoBmp = remember {
                runCatching { ctx.assets.open("images/zunify_logo.png").use { BitmapFactory.decodeStream(it) } }.getOrNull()
            }
            Column(modifier = Modifier.fillMaxWidth().padding(top = 4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (logoBmp != null) {
                        Image(
                            bitmap = logoBmp.asImageBitmap(),
                            contentDescription = "Zunify",
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.size(20.dp).clip(RoundedCornerShape(6.dp))
                        )
                        Spacer(Modifier.width(7.dp))
                    }
                    Text(AppInfo.CREATOR_SIGNATURE, color = c.textSecondary, fontSize = 12.2.sp, fontWeight = FontWeight.ExtraBold)
                }
                Spacer(Modifier.height(3.dp))
                Text(AppInfo.CREATOR_CONTACT, color = c.textMuted, fontSize = 11.2.sp, fontWeight = FontWeight.SemiBold)
            }
        }
    }

    // --- Dialogs & Sheets ---
    if (showEditName) {
        var edited by remember { mutableStateOf(lib.username) }
        AlertDialog(
            onDismissRequest = { showEditName = false },
            containerColor = c.sheetBg,
            title = { Text("Ubah Nama", color = c.textPrimary, fontWeight = FontWeight.ExtraBold) },
            text = {
                OutlinedTextField(value = edited, onValueChange = { edited = it }, singleLine = true, modifier = Modifier.fillMaxWidth())
            },
            confirmButton = {
                TextButton(onClick = { app.library.updateUsername(edited); showEditName = false }) {
                    Text("Simpan", color = c.uiAccentText, fontWeight = FontWeight.ExtraBold)
                }
            },
            dismissButton = { TextButton(onClick = { showEditName = false }) { Text("Batal", color = c.textMuted) } }
        )
    }

    if (showColorSheet) {
        ColorAccentSheet(app = app, onDismiss = { showColorSheet = false })
    }
    if (showPlayerLyricsSheet) {
        PlayerLyricsSheet(app = app, onDismiss = { showPlayerLyricsSheet = false })
    }
    if (showPlaybackProSheet) {
        PlaybackProSheet(app = app, onDismiss = { showPlaybackProSheet = false })
    }
    if (showEqualizer) {
        EqualizerBottomSheet(app = app, onDismiss = { showEqualizer = false })
    }
    if (showCacheSheet) {
        SmartCacheSheet(app = app, onDismiss = { showCacheSheet = false })
    }
    updateSheetState?.let { (info, isG) ->
        UpdateBottomSheet(app = app, info = info, isZunifyG = isG, onDismiss = { updateSheetState = null })
    }
}

@Composable
private fun SectionTitle(text: String) {
    val c = LocalZunifyColors.current
    Text(text, color = c.textMuted, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.9.sp, modifier = Modifier.padding(start = 4.dp))
}

@Composable
private fun MenuRowDivider() {
    val c = LocalZunifyColors.current
    HorizontalDivider(color = c.divider, thickness = 0.7.dp, modifier = Modifier.padding(start = 46.dp))
}

@Composable
private fun SettingsIconBadge(icon: ImageVector, bg: Color) {
    val c = LocalZunifyColors.current
    Box(
        modifier = Modifier
            .size(34.dp)
            .clip(RoundedCornerShape(if (c.isBrutal) 9.dp else 10.dp))
            .background(if (c.isBrutal) bg else bg.copy(alpha = if (c.isLightCanvas) 0.14f else 0.20f))
            .then(if (c.isBrutal) Modifier.border(1.5.dp, c.brutalBorder, RoundedCornerShape(9.dp)) else Modifier),
        contentAlignment = Alignment.Center
    ) {
        Icon(icon, null, tint = if (c.isBrutal) Color.White else bg, modifier = Modifier.size(18.dp))
    }
}

@Composable
private fun SettingsMenuRow(
    icon: ImageVector,
    iconBg: Color,
    title: String,
    valueText: String,
    onClick: () -> Unit
) {
    val c = LocalZunifyColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(10.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        SettingsIconBadge(icon, iconBg)
        Spacer(Modifier.width(12.dp))
        Text(title, color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
        Spacer(Modifier.width(8.dp))
        Text(valueText, color = c.textMuted, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Spacer(Modifier.width(2.dp))
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.textMuted, modifier = Modifier.size(19.dp))
    }
}

@Composable
private fun QuickThemeTile(
    title: String,
    sub: String,
    selected: Boolean,
    badgeColors: List<Color>,
    dotColor: Color,
    icon: ImageVector,
    iconColor: Color,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val r = if (c.isBrutal) 11.dp else 14.dp
    val shape = RoundedCornerShape(r)
    val bg = when {
        c.isBrutal && selected -> lerp(c.cardBg, c.uiAccent, 0.28f)
        c.isBrutal -> c.cardBg
        selected -> c.uiAccent.copy(alpha = if (c.isLightCanvas) 0.14f else 0.18f)
        c.isIpod && c.isLightCanvas -> Color(0xFFE7ECF2)
        else -> c.subtleFill
    }
    val borderCol = when {
        c.isBrutal -> c.brutalBorder
        selected -> c.uiAccent
        else -> c.divider
    }
    val outer = if (c.isBrutal && selected) Modifier.brutalHardShadow(2.2.dp, r, c.brutalShadow) else Modifier

    Column(
        modifier = modifier
            .then(outer)
            .clip(shape)
            .background(bg)
            .border(BorderStroke(if (c.isBrutal && selected) 2.2.dp else if (selected) 1.6.dp else 0.9.dp, borderCol), shape)
            .clickable(onClick = onClick)
            .padding(vertical = 10.dp, horizontal = 6.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Box {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(RoundedCornerShape(11.dp))
                    .background(Brush.linearGradient(badgeColors))
                    .border(1.dp, c.divider, RoundedCornerShape(11.dp)),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, null, tint = iconColor, modifier = Modifier.size(19.dp))
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(4.dp)
                        .size(7.dp)
                        .clip(CircleShape)
                        .background(dotColor)
                )
            }
            if (selected) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .size(17.dp)
                        .clip(CircleShape)
                        .background(c.uiAccent)
                        .border(1.5.dp, c.cardBg, CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Check, null, tint = c.onAccent, modifier = Modifier.size(10.dp))
                }
            }
        }
        Spacer(Modifier.height(7.dp))
        Text(title, color = c.textPrimary, fontSize = 11.6.sp, fontWeight = if (selected) FontWeight.Black else FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(sub, color = if (selected) c.uiAccentText else c.textMuted, fontSize = 9.8.sp, fontWeight = FontWeight.Bold)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ColorAccentSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val ts by app.themeController.state.collectAsState()

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp)) {
            Text("Warna & Aksen", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            Spacer(Modifier.height(8.dp))
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                Column(modifier = Modifier.weight(1f)) {
                    Text("Ikuti Warna Sampul Lagu", color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    Text("Aksen tombol otomatis mengikuti cover aktif", color = c.textMuted, fontSize = 11.2.sp)
                }
                Switch(checked = ts.dynamicFullAccentEnabled, onCheckedChange = { app.themeController.setDynamicFullAccent(it) })
            }
            if (ts.themeMode == UiThemeMode.LIQUID_GLASS) {
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Cahaya Latar Sampul", color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                        Text("Pantulan lembut warna sampul di latar belakang", color = c.textMuted, fontSize = 11.2.sp)
                    }
                    Switch(checked = ts.dynamicAlbumColorEnabled, onCheckedChange = { app.themeController.setDynamicAlbumColor(it) })
                }
            }
            Spacer(Modifier.height(10.dp))
            Text("Pilihan Warna Manual", color = c.textSecondary, fontSize = 12.2.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(10.dp))
            AccentPresets.all.chunked(2).forEach { pair ->
                Row(modifier = Modifier.fillMaxWidth().padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    pair.forEach { preset ->
                        val pCol = Color(preset.primaryArgb)
                        val sCol = Color(preset.secondaryArgb)
                        val sel = !ts.dynamicFullAccentEnabled && ts.accentPresetId == preset.id
                        val onP = if (pCol.luminance() > 0.45f) Color(0xFF111111) else Color.White
                        val sh = RoundedCornerShape(13.dp)
                        Row(
                            modifier = Modifier
                                .weight(1f)
                                .height(46.dp)
                                .clip(sh)
                                .background(if (sel) pCol.copy(alpha = 0.18f) else c.subtleFill)
                                .border(if (sel) 1.5.dp else 0.9.dp, if (sel) pCol else c.divider, sh)
                                .clickable { app.themeController.setAccentPreset(preset.id) }
                                .padding(horizontal = 10.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Box(
                                modifier = Modifier.size(20.dp).clip(CircleShape).background(Brush.linearGradient(listOf(pCol, sCol))),
                                contentAlignment = Alignment.Center
                            ) {
                                if (sel) Icon(Icons.Rounded.Check, null, tint = onP, modifier = Modifier.size(13.dp))
                            }
                            Spacer(Modifier.width(8.dp))
                            Text(preset.name, color = c.textPrimary, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlayerLyricsSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val ts by app.themeController.state.collectAsState()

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
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text("Pemutar & Lirik", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)

            Column {
                Text("Gaya Sampul Pemutar", color = c.textSecondary, fontSize = 12.2.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ZunifyPillButton(
                        label = "Sampul 3D",
                        icon = Icons.Rounded.Album,
                        active = ts.playerCoverStyle != "vinyl",
                        onClick = { app.themeController.setPlayerCoverStyle("artwork") },
                        modifier = Modifier.weight(1f)
                    )
                    ZunifyPillButton(
                        label = "Vinyl Berputar",
                        icon = Icons.Rounded.RadioButtonChecked,
                        active = ts.playerCoverStyle == "vinyl",
                        onClick = { app.themeController.setPlayerCoverStyle("vinyl") },
                        modifier = Modifier.weight(1f)
                    )
                }
                if (ts.themeMode == UiThemeMode.CLASSIC_IPOD) {
                    Spacer(Modifier.height(4.dp))
                    Text("Tema Classic iPod memakai tampilan Cover Flow bawaan.", color = c.textMuted, fontSize = 11.sp)
                }
            }

            Column {
                Text("Gaya Bar Durasi", color = c.textSecondary, fontSize = 12.2.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ZunifyPillButton(
                        label = "Waveform",
                        icon = Icons.Rounded.GraphicEq,
                        active = ts.waveformSeekbarEnabled,
                        onClick = { app.themeController.setWaveformSeekbarEnabled(true) },
                        modifier = Modifier.weight(1f)
                    )
                    ZunifyPillButton(
                        label = "Garis Minimal",
                        icon = Icons.Rounded.HorizontalRule,
                        active = !ts.waveformSeekbarEnabled,
                        onClick = { app.themeController.setWaveformSeekbarEnabled(false) },
                        modifier = Modifier.weight(1f)
                    )
                }
            }

            Column {
                Text("Posisi & Ukuran Lirik", color = c.textSecondary, fontSize = 12.2.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ZunifyPillButton(
                        label = "Rata Kiri",
                        icon = Icons.Rounded.FormatAlignLeft,
                        active = !ts.lyricsCenterAligned,
                        onClick = { app.themeController.setLyricsCenterAligned(false) },
                        modifier = Modifier.weight(1f)
                    )
                    ZunifyPillButton(
                        label = "Rata Tengah",
                        icon = Icons.Rounded.FormatAlignCenter,
                        active = ts.lyricsCenterAligned,
                        onClick = { app.themeController.setLyricsCenterAligned(true) },
                        modifier = Modifier.weight(1f)
                    )
                }
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ZunifyPillButton(label = "Kecil", active = ts.lyricsFontScale < 0.95f, onClick = { app.themeController.setLyricsFontScale(0.90f) }, modifier = Modifier.weight(1f))
                    ZunifyPillButton(label = "Normal", active = ts.lyricsFontScale in 0.95f..1.07f, onClick = { app.themeController.setLyricsFontScale(1.0f) }, modifier = Modifier.weight(1f))
                    ZunifyPillButton(label = "Besar", active = ts.lyricsFontScale > 1.07f, onClick = { app.themeController.setLyricsFontScale(1.14f) }, modifier = Modifier.weight(1f))
                }
                Spacer(Modifier.height(10.dp))

                // Live Mini Lyric Preview Box
                val align = if (ts.lyricsCenterAligned) TextAlign.Center else TextAlign.Start
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(c.subtleFill)
                        .border(0.9.dp, c.divider, RoundedCornerShape(14.dp))
                        .padding(14.dp)
                ) {
                    Text(
                        text = "Setiap nada terasa lebih dekat",
                        color = c.textPrimary,
                        fontSize = (15.5f * ts.lyricsFontScale).sp,
                        fontWeight = FontWeight.Black,
                        textAlign = align,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = "Mengalir halus mengikuti irama",
                        color = c.textMuted,
                        fontSize = (13.5f * ts.lyricsFontScale).sp,
                        fontWeight = FontWeight.Bold,
                        textAlign = align,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlaybackProSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()
    val dsp by app.dspEngine.state.collectAsState()

    LaunchedEffect(Unit) { app.dspEngine.refreshStatus() }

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
                Text("Pemutaran & Audio Pro", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .background(c.uiAccent.copy(alpha = 0.16f))
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                ) {
                    Text("Dual-Deck DSP", color = c.uiAccentText, fontSize = 10.sp, fontWeight = FontWeight.Black)
                }
            }

            Column {
                Text("Automix Crossfade", color = c.textSecondary, fontSize = 12.2.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf(0, 3, 4, 6, 8).forEach { sec ->
                        ZunifyPillButton(
                            label = if (sec == 0) "Off" else "${sec}s",
                            active = pb.crossfadeSeconds == sec,
                            onClick = { app.playback.setCrossfadeSeconds(sec) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
            }

            ToggleRow("Skip Silence (Lewati Hening)", "Pangkas jeda hening otomatis di awal/akhir lagu", pb.skipSilence) {
                app.playback.setSkipSilence(it)
            }
            ToggleRow("Normalisasi Volume (Auto-Gain)", "Jaga volume lagu FLAC & lama tetap seimbang", dsp.loudnessEnabled) {
                app.dspEngine.setLoudnessNorm(it)
            }
            if (dsp.loudnessEnabled) {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                    listOf(250 to "Lembut +2.5dB", 350 to "Seimbang +3.5dB", 550 to "Kuat +5.5dB").forEach { (gain, lbl) ->
                        ZunifyPillButton(
                            label = lbl,
                            active = dsp.loudnessGainMb == gain,
                            onClick = { app.dspEngine.setLoudnessNorm(true, gain) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
            }
            ToggleRow("Prioritas Hi-Res 24-bit (DASH)", "Coba FLAC 24-bit dulu saat mode Lossless aktif", pb.hiRes24Bit) {
                app.playback.setHiRes24Bit(it)
            }
            ZunifySurface(cornerRadius = 14.dp) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Usb, null, tint = if (dsp.usbDacStatus.bitPerfectActive) Color(0xFF22C55E) else c.uiAccentText)
                    Spacer(Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("USB DAC Bit-Perfect", color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                        val khz = dsp.usbDacStatus.maxSampleRate / 1000
                        val sub = when {
                            !dsp.usbDacStatus.supportedApi -> "Memerlukan Android 14+ & USB Audio DAC"
                            !dsp.usbDacStatus.usbConnected -> "Colokkan USB DAC eksternal untuk bypass mixer"
                            dsp.usbDacStatus.bitPerfectActive -> "Aktif di ${dsp.usbDacStatus.dacName} (hingga ${khz} kHz Bit-Perfect)"
                            else -> "${dsp.usbDacStatus.dacName} terdeteksi (${khz} kHz)"
                        }
                        Text(sub, color = c.textMuted, fontSize = 11.2.sp)
                    }
                    IconButton(onClick = { app.dspEngine.refreshStatus() }, modifier = Modifier.size(32.dp)) {
                        Icon(Icons.Rounded.Refresh, "Refresh DAC", tint = c.textMuted, modifier = Modifier.size(18.dp))
                    }
                    Switch(
                        checked = dsp.bitPerfectEnabled,
                        enabled = dsp.usbDacStatus.supportedApi,
                        onCheckedChange = { app.dspEngine.setBitPerfectUsbDac(it) }
                    )
                }
            }
            ToggleRow("Putar Otomatis Saat Antrean Habis", "Lanjutkan otomatis dengan lagu sejenis (Radio)", pb.autoplayEnabled) {
                app.playback.setAutoplayEnabled(it)
            }
        }
    }
}

@Composable
private fun ToggleRow(title: String, subtitle: String, checked: Boolean, onCheckedChange: (Boolean) -> Unit) {
    val c = LocalZunifyColors.current
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
        Column(modifier = Modifier.weight(1f)) {
            Text(title, color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.Bold)
            Text(subtitle, color = c.textMuted, fontSize = 11.2.sp)
        }
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SmartCacheSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val stats by app.smartCache.stats.collectAsState()

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Smart Audio Cache", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            Text("Simpan sementara lagu yang baru diputar agar putar ulang 0 detik dan lebih hemat kuota.", color = c.textSecondary, fontSize = 12.2.sp)
            ZunifySurface(cornerRadius = 14.dp) {
                Column {
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(stats.formattedUsage, color = c.textPrimary, fontSize = 20.sp, fontWeight = FontWeight.Black)
                        Text(if (stats.enabled) " / ${stats.maxMb} MB" else " • Nonaktif", color = c.textMuted, fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                        Spacer(Modifier.weight(1f))
                        Text("${stats.trackCount} lagu", color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                    }
                    Spacer(Modifier.height(10.dp))
                    LinearProgressIndicator(
                        progress = { stats.fillRatio },
                        color = c.uiAccent,
                        trackColor = c.divider,
                        modifier = Modifier.fillMaxWidth().height(7.dp).clip(RoundedCornerShape(99.dp))
                    )
                }
            }
            Text("Batas Penyimpanan Cache", color = c.textSecondary, fontSize = 12.2.sp, fontWeight = FontWeight.Bold)
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf(0 to "Mati", 150 to "150M", 300 to "300M", 500 to "500M", 1024 to "1GB").forEach { (mb, lbl) ->
                    ZunifyPillButton(
                        label = lbl,
                        active = stats.maxMb == mb,
                        onClick = { app.smartCache.setMaxMb(mb) },
                        modifier = Modifier.weight(1f)
                    )
                }
            }
            val hasCache = stats.usedBytes > 0L
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (hasCache) Color(0x22EF4444) else c.subtleFill)
                    .border(1.2.dp, if (hasCache) Color(0xFFEF4444) else c.divider, RoundedCornerShape(14.dp))
                    .clickable(enabled = hasCache) {
                        scope.launch {
                            app.smartCache.clearAllCache()
                            Toast.makeText(ctx, "Smart Audio Cache berhasil dibersihkan!", Toast.LENGTH_SHORT).show()
                        }
                    }
                    .padding(vertical = 12.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = if (hasCache) "Bersihkan Semua Cache (${stats.formattedUsage})" else "Cache Sudah Bersih",
                    color = if (hasCache) Color(0xFFEF4444) else c.textMuted,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.ExtraBold
                )
            }
        }
    }
}
