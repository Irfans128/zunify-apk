package com.fannz.zunify.ui.sheets

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.widget.Toast
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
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
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FormatAlignCenter
import androidx.compose.material.icons.rounded.FormatAlignLeft
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.InstallMobile
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.SaveAlt
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.SystemUpdate
import androidx.compose.material.icons.rounded.Translate
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.BiasAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.core.content.FileProvider
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.AppInfo
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UpdateInfo
import com.fannz.zunify.model.WeeklyRapot
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.time.LocalDate
import java.util.Locale

/**
 * Returns true ONLY if today is on or before 13 December 2026 AND user hasn't seen it yet.
 */
fun shouldShowZidnyBirthdayGreeting(app: ZunifyApp): Boolean {
    if (app.prefs.seenZidnyBirthday2026) return false
    val cutoff = LocalDate.of(2026, 12, 13)
    return !LocalDate.now().isAfter(cutoff)
}

/**
 * Pixel-faithful Flutter `zidny_birthday_dialog.dart`:
 * - Custom full-bleed Dialog (radius 26dp / brutal 18dp + 4dp shadow)
 * - 340dp swipeable 3-photo HorizontalPager carousel (`zidny_1..3.jpg`) with per-photo face centering
 * - Top-left badge "🎂 10 Desember 2026 • Spesial" + bottom 80dp dark scrim + animated width-expanding pill dots
 * - Exact Indonesian greeting wording + "— Fannz & Zunify" + full-width "Aamiin, Lanjut Dengerin Musik 🎧" CTA!
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ZidnyBirthdayDialog(
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val photoSpecs = remember {
        listOf(
            Triple("images/zidny_1.jpg", 0.42f, "Zidny 1"),
            Triple("images/zidny_2.jpg", -0.10f, "Zidny 2"),
            Triple("images/zidny_3.jpg", -0.16f, "Zidny 3")
        ).mapNotNull { (path, biasY, desc) ->
            val bmp = runCatching { ctx.assets.open(path).use { BitmapFactory.decodeStream(it) } }.getOrNull()
            if (bmp != null) Triple(bmp, biasY, desc) else null
        }
    }

    val r = if (c.isBrutal) 18.dp else 26.dp
    val shape = RoundedCornerShape(r)
    val outer = if (c.isBrutal) Modifier.brutalHardShadow(4.dp, r, c.brutalShadow) else Modifier

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth(0.90f)
                .then(outer)
                .clip(shape)
                .background(c.sheetBg)
                .border(BorderStroke(if (c.isBrutal) 2.2.dp else 1.dp, if (c.isBrutal) c.brutalBorder else c.divider), shape)
                .verticalScroll(rememberScrollState())
        ) {
            if (photoSpecs.isNotEmpty()) {
                val pagerState = rememberPagerState(pageCount = { photoSpecs.size })
                Box(modifier = Modifier.fillMaxWidth().height(340.dp)) {
                    HorizontalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
                        val (bmp, biasY, desc) = photoSpecs[page]
                        Image(
                            bitmap = bmp.asImageBitmap(),
                            contentDescription = desc,
                            contentScale = ContentScale.Crop,
                            alignment = BiasAlignment(0f, biasY),
                            modifier = Modifier.fillMaxSize()
                        )
                    }
                    // Bottom 80dp dark gradient scrim for crisp dots & smooth blend
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(84.dp)
                            .align(Alignment.BottomCenter)
                            .background(Brush.verticalGradient(listOf(Color.Transparent, Color(0xCC07090F))))
                    )
                    // Top-left Accent Badge: 🎂 10 Desember 2026 • Spesial
                    Box(
                        modifier = Modifier
                            .align(Alignment.TopStart)
                            .padding(14.dp)
                            .clip(RoundedCornerShape(99.dp))
                            .background(Color(0xCC0B0E18))
                            .border(1.dp, c.uiAccent.copy(alpha = 0.65f), RoundedCornerShape(99.dp))
                            .padding(horizontal = 12.dp, vertical = 5.dp)
                    ) {
                        Text(
                            text = "🎂 10 Desember 2026 • Spesial",
                            color = Color.White,
                            fontSize = 11.2.sp,
                            fontWeight = FontWeight.Black
                        )
                    }
                    // Animated width-expanding pill dot indicators (18dp active vs 6dp inactive)
                    Row(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .padding(bottom = 14.dp),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        repeat(photoSpecs.size) { idx ->
                            val active = pagerState.currentPage == idx
                            val w by animateDpAsState(if (active) 18.dp else 6.dp, tween(200), label = "zd_dot")
                            Box(
                                modifier = Modifier
                                    .width(w)
                                    .height(6.dp)
                                    .clip(RoundedCornerShape(99.dp))
                                    .background(if (active) Color.White else Color(0x66FFFFFF))
                            )
                        }
                    }
                }
            }

            Column(modifier = Modifier.fillMaxWidth().padding(20.dp)) {
                Text(
                    text = "Selamat Ulang Tahun, Zidny! 🎉",
                    color = c.textPrimary,
                    fontSize = 19.sp,
                    fontWeight = FontWeight.Black
                )
                Spacer(Modifier.height(10.dp))
                Text(
                    text = "Barakallahu fi umrik, bro! Spesial di 10 Desember 2026 ini, semoga di umur yang baru makin sehat, makin lancar rezekinya, tercapai semua impiannya, dan selalu seru bareng terus. Nikmatin musik favoritmu di Zunify v3.0!",
                    color = c.textSecondary,
                    fontSize = 13.2.sp,
                    lineHeight = 20.sp
                )
                Spacer(Modifier.height(10.dp))
                Text(
                    text = "— Fannz & Zunify",
                    color = c.uiAccentText,
                    fontSize = 12.8.sp,
                    fontWeight = FontWeight.ExtraBold
                )
                Spacer(Modifier.height(16.dp))
                ZunifyPillButton(
                    label = "Aamiin, Lanjut Dengerin Musik 🎧",
                    active = true,
                    onClick = onDismiss,
                    modifier = Modifier.fillMaxWidth().height(46.dp)
                )
            }
        }
    }
}

private data class WhatsNewCardDef(
    val icon: ImageVector,
    val colorHex: Long,
    val title: String,
    val desc: String
)

/**
 * Pixel-faithful Flutter `whats_new_v3_sheet.dart`:
 * - BARU DI v3.0.0 badge + Close X + "Selamat Datang di Zunify 3.0" + subtitle
 * - 6 colored icon badge feature cards
 * - 2 Bottom Buttons: "Studio Tema" + "Mulai Dengarkan"
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WhatsNewV3Sheet(
    onOpenThemeStudio: () -> Unit = {},
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val items = listOf(
        WhatsNewCardDef(Icons.Rounded.Speed, 0xFF38BDF8, "100% Native Kotlin + Jetpack Compose", "Rombak total ke kode Android native murni: ukuran APK cuma ~5 MB universal, startup kilat & 120Hz super mulus."),
        WhatsNewCardDef(Icons.Rounded.Palette, 0xFFF59E0B, "3 Tema Visual & Classic iPod Hitam Matte", "Liquid Glass, Neo-Brutalism berbayangan keras 3D, dan Classic iPod (Silver & Hitam Matte) dengan Click Wheel presisi."),
        WhatsNewCardDef(Icons.Rounded.Lyrics, 0xFFA78BFA, "Lirik 7 Sumber + Cari Lagu via Lirik", "Prioritas Apple Music Studio TTML, auto-scroll akurat, cara baca (Romanization), terjemahan ID & pencarian potongan lirik."),
        WhatsNewCardDef(Icons.Rounded.GraphicEq, 0xFF34D399, "Audio Anti-Hening & Kualitas Auto Adaptif", "Media3 MediaSessionService dengan audio focus native, Lossless FLAC 16/24-bit, dan kualitas Auto sesuai sinyal."),
        WhatsNewCardDef(Icons.Rounded.Equalizer, 0xFFFB7185, "Equalizer Studio 5-Band & Tempo/Pitch", "Fader vertikal ±15dB, 9 preset studio, Balance L/R, Audio Mono, USB DAC Bit-Perfect, plus Slowed/Nightcore Studio."),
        WhatsNewCardDef(Icons.Rounded.LibraryMusic, 0xFF22D3EE, "Impor Spotify/YouTube & Rapot Wrapped", "Impor playlist publik tanpa login, Rapot Mingguan 7-hari + Poster Studio HD, serta Kartu Lagu 8 template.")
    )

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
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(99.dp))
                        .background(c.uiAccent.copy(alpha = 0.18f))
                        .padding(horizontal = 10.dp, vertical = 4.dp)
                ) {
                    Text("BARU DI v${AppInfo.VERSION}", color = c.uiAccentText, fontSize = 10.sp, fontWeight = FontWeight.Black, letterSpacing = 1.sp)
                }
                Spacer(Modifier.weight(1f))
                ZunifyIconButton(icon = Icons.Rounded.Close, onClick = onDismiss, size = 32.dp, iconSize = 16.dp)
            }
            Text("Selamat Datang di Zunify 3.0", color = c.textPrimary, fontSize = 22.sp, fontWeight = FontWeight.Black)
            Text(
                "Pembaruan terbesar untuk tampilan, lirik, pemutaran, dan koleksi musikmu.",
                color = c.textMuted,
                fontSize = 12.5.sp
            )
            Spacer(Modifier.height(2.dp))
            items.forEach { item ->
                val tint = Color(item.colorHex)
                ZunifySurface(cornerRadius = 15.dp, paddingVertical = 11.dp, tint = tint) {
                    Row(verticalAlignment = Alignment.Top) {
                        Box(
                            modifier = Modifier
                                .size(36.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(tint.copy(alpha = 0.20f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(item.icon, null, tint = tint, modifier = Modifier.size(19.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(item.title, color = c.textPrimary, fontSize = 13.8.sp, fontWeight = FontWeight.ExtraBold)
                            Spacer(Modifier.height(2.dp))
                            Text(item.desc, color = c.textSecondary, fontSize = 11.8.sp, lineHeight = 16.5.sp)
                        }
                    }
                }
            }
            Spacer(Modifier.height(4.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton(
                    label = "Studio Tema",
                    icon = Icons.Rounded.Palette,
                    onClick = onOpenThemeStudio,
                    modifier = Modifier.weight(1f).height(44.dp)
                )
                ZunifyPillButton(
                    label = "Mulai Dengarkan",
                    active = true,
                    onClick = onDismiss,
                    modifier = Modifier.weight(1.2f).height(44.dp)
                )
            }
        }
    }
}

private data class PosterThemeDef(val name: String, val bgTop: Int, val bgBot: Int, val fg: Int, val sub: Int, val accent: Int)

private val POSTER_THEMES = listOf(
    PosterThemeDef("Liquid Glass", 0xFF0E1629.toInt(), 0xFF060911.toInt(), 0xFFFFFFFF.toInt(), 0xFFB8C4DC.toInt(), 0xFF38BDF8.toInt()),
    PosterThemeDef("Neo-Brutalism", 0xFFFAF4E6.toInt(), 0xFFF2E6CA.toInt(), 0xFF111111.toInt(), 0xFF475569.toInt(), 0xFFFAAE2B.toInt()),
    PosterThemeDef("Classic iPod", 0xFFF1F4F8.toInt(), 0xFFD9DFE7.toInt(), 0xFF0F172A.toInt(), 0xFF475569.toInt(), 0xFF2563EB.toInt()),
    PosterThemeDef("Rose Quartz", 0xFF281020.toInt(), 0xFF120810.toInt(), 0xFFFFF1F6.toInt(), 0xFFE2A8C2.toInt(), 0xFFF472B6.toInt()),
    PosterThemeDef("Lavender", 0xFF1B1433.toInt(), 0xFF0B0818.toInt(), 0xFFF5F3FF.toInt(), 0xFFC4B5FD.toInt(), 0xFFA78BFA.toInt()),
    PosterThemeDef("Matcha", 0xFF0F241D.toInt(), 0xFF07120E.toInt(), 0xFFECFDF5.toInt(), 0xFFA7F3D0.toInt(), 0xFF34D399.toInt()),
    PosterThemeDef("Champagne", 0xFF241C12.toInt(), 0xFF110D08.toInt(), 0xFFFFFBEB.toInt(), 0xFFFDE68A.toInt(), 0xFFF59E0B.toInt())
)

/**
 * Full 2-Mode Zunify Wrapped / Weekly Rapot Sheet matching Flutter `weekly_rapot_modal.dart`:
 * - Mode 0 (Statistik): Hero 42sp minutes + 3 mini stat pills + Vibe Persona + 7-Day Bar Chart (Sen-Min)
 *   + Top Artists horizontal circular avatar carousel + Clickable Playable Top Songs + "Buka Poster Studio" CTA
 * - Mode 1 (Poster HD): 3 swipeable editorial posters (Ringkasan, Top 5 Lagu, Artis & Aura) + 7 themes + HD PNG Share!
 */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
fun WeeklyRapotSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val lib by app.library.state.collectAsState()
    val scope = rememberCoroutineScope()
    var rapot by remember { mutableStateOf<WeeklyRapot?>(null) }
    var loading by remember { mutableStateOf(true) }
    var mode by remember { mutableIntStateOf(0) } // 0 = Statistik, 1 = Poster HD
    var posterThemeIdx by remember { mutableIntStateOf(0) }

    LaunchedEffect(Unit) {
        rapot = app.rapotDb.buildWeeklyRapot()
        loading = false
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
                .padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // Header
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "REPLAY • ${rapot?.weekLabel ?: "MINGGU INI"}".uppercase(),
                        color = c.uiAccentText,
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = 1.2.sp
                    )
                    Text("Zunify Wrapped", color = c.textPrimary, fontSize = 22.sp, fontWeight = FontWeight.Black)
                }
                ZunifyIconButton(icon = Icons.Rounded.Close, onClick = onDismiss, size = 34.dp, iconSize = 17.dp)
            }

            // Segmented Rail: Statistik | Poster HD
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton("Statistik", active = mode == 0, onClick = { mode = 0 }, modifier = Modifier.weight(1f))
                ZunifyPillButton("Poster HD", Icons.Rounded.AutoAwesome, active = mode == 1, onClick = { mode = 1 }, modifier = Modifier.weight(1f))
            }

            if (loading) {
                Box(Modifier.fillMaxWidth().height(200.dp), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(color = c.uiAccent)
                }
            } else {
                val r = rapot!!
                if (mode == 0) {
                    // --- MODE 0: STATISTIK DASHBOARD ---
                    ZunifySurface(cornerRadius = 20.dp, tint = c.uiAccent) {
                        Column {
                            Text("REPLAY MINGGUAN • ${lib.username.uppercase()}", color = c.uiAccentText, fontSize = 10.sp, fontWeight = FontWeight.Black, letterSpacing = 1.sp)
                            Spacer(Modifier.height(4.dp))
                            Row(verticalAlignment = Alignment.Bottom) {
                                Text("${r.totalMinutes}", color = c.textPrimary, fontSize = 42.sp, fontWeight = FontWeight.Black)
                                Spacer(Modifier.width(8.dp))
                                Text("menit (${r.formattedListenTime})", color = c.textSecondary, fontSize = 13.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(bottom = 8.dp))
                            }
                            Spacer(Modifier.height(10.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                                RapotMiniPill("Total Putar", "${r.totalPlays}x", Modifier.weight(1f))
                                RapotMiniPill("Lagu Unik", "${r.uniqueSongs}", Modifier.weight(1f))
                                RapotMiniPill("Artis", "${r.uniqueArtists}", Modifier.weight(1f))
                            }
                            Spacer(Modifier.height(12.dp))
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(c.cardBg.copy(alpha = 0.7f))
                                    .border(1.dp, c.divider, RoundedCornerShape(12.dp))
                                    .padding(10.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Rounded.AutoAwesome, null, tint = c.uiAccentText, modifier = Modifier.size(20.dp))
                                Spacer(Modifier.width(10.dp))
                                Column {
                                    Text(r.vibeTitle, color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.Black)
                                    Text("${r.vibeSummary} (${r.peakHourLabel})", color = c.textSecondary, fontSize = 11.5.sp, lineHeight = 16.sp)
                                }
                            }
                        }
                    }

                    // 7-Day Listening Activity Bar Chart (Sen - Min)
                    ZunifySurface(cornerRadius = 18.dp) {
                        Column {
                            Text("Aktivitas 7 Hari Terakhir", color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.ExtraBold)
                            Spacer(Modifier.height(12.dp))
                            val days = listOf("Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min")
                            val maxVal = (r.minutesPerWeekday.maxOrNull() ?: 1).coerceAtLeast(1)
                            Row(
                                modifier = Modifier.fillMaxWidth().height(92.dp),
                                horizontalArrangement = Arrangement.SpaceEvenly,
                                verticalAlignment = Alignment.Bottom
                            ) {
                                days.forEachIndexed { idx, d ->
                                    val mins = r.minutesPerWeekday.getOrElse(idx) { 0 }
                                    val frac = (mins.toFloat() / maxVal.toFloat()).coerceIn(0.08f, 1f)
                                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.weight(1f)) {
                                        if (mins > 0) {
                                            Text("${mins}m", color = c.textMuted, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                                        }
                                        Spacer(Modifier.height(3.dp))
                                        Box(
                                            modifier = Modifier
                                                .width(16.dp)
                                                .height((56f * frac).dp)
                                                .clip(RoundedCornerShape(topStart = 6.dp, topEnd = 6.dp))
                                                .background(if (mins > 0) c.uiAccent else c.divider)
                                        )
                                        Spacer(Modifier.height(5.dp))
                                        Text(d, color = c.textSecondary, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                                    }
                                }
                            }
                        }
                    }

                    // Top Artists Circular Avatar Carousel
                    if (r.topArtistStats.isNotEmpty()) {
                        Text("Artis Teratas Minggu Ini", color = c.textPrimary, fontSize = 15.sp, fontWeight = FontWeight.ExtraBold)
                        LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            items(r.topArtistStats, key = { it.name }) { st ->
                                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.width(76.dp)) {
                                    Box(
                                        modifier = Modifier
                                            .size(64.dp)
                                            .clip(CircleShape)
                                            .background(c.uiAccent.copy(alpha = 0.16f))
                                            .border(1.4.dp, c.uiAccent.copy(alpha = 0.5f), CircleShape),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text(st.name.take(2).uppercase(), color = c.uiAccentText, fontWeight = FontWeight.Black)
                                        if (st.thumbnailUrl.isNotBlank()) {
                                            AsyncImage(st.thumbnailUrl, st.name, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                                        }
                                    }
                                    Spacer(Modifier.height(5.dp))
                                    Text(st.name, color = c.textPrimary, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text("${st.totalMinutes}m • ${st.playCount}x", color = c.textMuted, fontSize = 10.sp)
                                }
                            }
                        }
                    }

                    // Playable Top Songs!
                    if (r.topSongs.isNotEmpty()) {
                        Text("Lagu Paling Sering Diputar", color = c.textPrimary, fontSize = 15.sp, fontWeight = FontWeight.ExtraBold)
                        val queue = r.topSongs.map { it.first }
                        r.topSongs.forEachIndexed { idx, (song, count) ->
                            ZunifySurface(
                                cornerRadius = 14.dp,
                                paddingHorizontal = 10.dp,
                                paddingVertical = 8.dp,
                                onClick = {
                                    app.playback.playSong(song, queue, "Zunify Wrapped")
                                    onDismiss()
                                }
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text("#${idx + 1}", color = c.uiAccentText, fontSize = 14.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(28.dp))
                                    ZunifyArtwork(url = song.compactThumbUrl, size = 44.dp, cornerRadius = 10.dp)
                                    Spacer(Modifier.width(10.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(song.title, color = c.textPrimary, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                        Text(song.artist, color = c.textMuted, fontSize = 11.5.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    }
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(99.dp))
                                            .background(c.uiAccent.copy(alpha = 0.16f))
                                            .padding(horizontal = 8.dp, vertical = 3.dp)
                                    ) {
                                        Text("${count}x", color = c.uiAccentText, fontSize = 11.sp, fontWeight = FontWeight.Black)
                                    }
                                }
                            }
                        }
                    }

                    ZunifyPillButton(
                        label = "Buka Poster Studio Wrapped HD",
                        icon = Icons.Rounded.AutoAwesome,
                        active = true,
                        onClick = { mode = 1 },
                        modifier = Modifier.fillMaxWidth().height(44.dp)
                    )
                } else {
                    // --- MODE 1: 3-SLIDE HD POSTER STUDIO (7 THEMES + PNG EXPORT!) ---
                    val slidePager = rememberPagerState(pageCount = { 3 })
                    val pt = POSTER_THEMES[posterThemeIdx]
                    val pBg = Brush.verticalGradient(listOf(Color(pt.bgTop), Color(pt.bgBot)))
                    val pFg = Color(pt.fg)
                    val pSub = Color(pt.sub)
                    val pAcc = Color(pt.accent)

                    LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        itemsIndexed(POSTER_THEMES) { idx, t ->
                            ZunifyPillButton(label = t.name, active = posterThemeIdx == idx, onClick = { posterThemeIdx = idx })
                        }
                    }

                    HorizontalPager(
                        state = slidePager,
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        pageSpacing = 12.dp,
                        modifier = Modifier.fillMaxWidth().height(340.dp)
                    ) { slide ->
                        Column(
                            modifier = Modifier
                                .fillMaxSize()
                                .clip(RoundedCornerShape(22.dp))
                                .background(pBg)
                                .border(1.4.dp, pAcc.copy(alpha = 0.45f), RoundedCornerShape(22.dp))
                                .padding(20.dp),
                            verticalArrangement = Arrangement.SpaceBetween
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("ZUNIFY WRAPPED", color = pAcc, fontSize = 10.sp, fontWeight = FontWeight.Black, letterSpacing = 1.4.sp, modifier = Modifier.weight(1f))
                                Text(r.weekLabel, color = pSub, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                            }
                            when (slide) {
                                0 -> Column {
                                    Text(lib.username, color = pSub, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                                    Text("${r.totalMinutes} Menit", color = pFg, fontSize = 36.sp, fontWeight = FontWeight.Black)
                                    Spacer(Modifier.height(6.dp))
                                    Text("${r.totalPlays} putaran • ${r.uniqueSongs} lagu • ${r.uniqueArtists} artis", color = pSub, fontSize = 12.5.sp)
                                    Spacer(Modifier.height(14.dp))
                                    Text("Aura: ${r.vibeTitle}", color = pAcc, fontSize = 17.sp, fontWeight = FontWeight.Black)
                                    Text(r.peakHourLabel, color = pSub, fontSize = 12.sp)
                                }
                                1 -> Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Text("TOP 5 LAGU MINGGU INI", color = pAcc, fontSize = 12.sp, fontWeight = FontWeight.Black)
                                    r.topSongs.take(5).forEachIndexed { i, (s, cnt) ->
                                        Text("${i + 1}. ${s.title} — ${s.artist} (${cnt}x)", color = pFg, fontSize = 13.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    }
                                    if (r.topSongs.isEmpty()) Text("Belum ada data minggu ini.", color = pSub, fontSize = 13.sp)
                                }
                                else -> Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Text("TOP ARTIS & AURA", color = pAcc, fontSize = 12.sp, fontWeight = FontWeight.Black)
                                    r.topArtists.take(5).forEachIndexed { i, (a, cnt) ->
                                        Text("${i + 1}. $a • ${cnt}x putar", color = pFg, fontSize = 14.sp, fontWeight = FontWeight.ExtraBold)
                                    }
                                    Spacer(Modifier.height(6.dp))
                                    Text(r.vibeSummary, color = pSub, fontSize = 12.sp)
                                }
                            }
                            Text("Zunify v${AppInfo.VERSION} • @fannnamikaze_", color = pSub.copy(alpha = 0.7f), fontSize = 10.sp, fontWeight = FontWeight.Bold)
                        }
                    }

                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                        listOf("Ringkasan", "Top 5 Lagu", "Artis & Aura").forEachIndexed { i, lbl ->
                            Text(
                                text = lbl,
                                color = if (slidePager.currentPage == i) c.uiAccentText else c.textMuted,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(horizontal = 8.dp)
                            )
                        }
                    }

                    ZunifyPillButton(
                        label = "Bagikan Poster HD",
                        icon = Icons.Rounded.Share,
                        active = true,
                        onClick = {
                            scope.launch {
                                val file = withContext(Dispatchers.IO) {
                                    renderWrappedPosterPng(ctx, r, lib.username, slidePager.currentPage, pt)
                                }
                                if (file != null) shareImageFile(ctx, file, "Zunify Wrapped Minggu Ini!")
                            }
                        },
                        modifier = Modifier.fillMaxWidth().height(44.dp)
                    )
                }
            }
        }
    }
}

private fun renderWrappedPosterPng(ctx: Context, r: WeeklyRapot, username: String, slide: Int, pt: PosterThemeDef): File? =
    runCatching {
        val w = 1080
        val h = 1664
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)
        val bgPaint = Paint().apply {
            shader = LinearGradient(0f, 0f, 0f, h.toFloat(), pt.bgTop, pt.bgBot, Shader.TileMode.CLAMP)
        }
        cv.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bgPaint)
        val accP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = pt.accent; textSize = 36f; typeface = Typeface.DEFAULT_BOLD }
        val fgP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = pt.fg; textSize = 84f; typeface = Typeface.DEFAULT_BOLD }
        val bodyP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = pt.fg; textSize = 46f; typeface = Typeface.DEFAULT_BOLD }
        val subP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = pt.sub; textSize = 38f }

        cv.drawText("ZUNIFY WRAPPED • ${r.weekLabel.uppercase()}", 84f, 150f, accP)
        when (slide) {
            0 -> {
                cv.drawText(username, 84f, 360f, subP)
                cv.drawText("${r.totalMinutes} Menit", 84f, 470f, fgP)
                cv.drawText("${r.totalPlays} putaran • ${r.uniqueSongs} lagu • ${r.uniqueArtists} artis", 84f, 560f, subP)
                cv.drawText(r.vibeTitle, 84f, 760f, accP.apply { textSize = 58f })
                cv.drawText(r.peakHourLabel, 84f, 840f, subP)
            }
            1 -> {
                cv.drawText("TOP 5 LAGU", 84f, 310f, fgP)
                r.topSongs.take(5).forEachIndexed { idx, (s, cnt) ->
                    val y = 460f + idx * 170f
                    cv.drawText("${idx + 1}. ${s.title.take(26)}", 84f, y, bodyP)
                    cv.drawText("${s.artist.take(30)} • ${cnt}x", 136f, y + 54f, subP)
                }
            }
            else -> {
                cv.drawText("TOP ARTIS", 84f, 310f, fgP)
                r.topArtists.take(5).forEachIndexed { idx, (a, cnt) ->
                    cv.drawText("${idx + 1}. $a (${cnt}x)", 84f, 460f + idx * 130f, bodyP)
                }
                cv.drawText(r.vibeTitle, 84f, 1220f, accP.apply { textSize = 52f })
            }
        }
        cv.drawText("Zunify v${AppInfo.VERSION}", 84f, h - 100f, subP)
        val out = File(ctx.cacheDir, "zunify_wrapped_${System.currentTimeMillis()}.png")
        FileOutputStream(out).use { bmp.compress(Bitmap.CompressFormat.PNG, 95, it) }
        bmp.recycle()
        out
    }.getOrNull()

@Composable
private fun RapotMiniPill(label: String, value: String, modifier: Modifier = Modifier) {
    val c = LocalZunifyColors.current
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(12.dp))
            .background(c.cardBg.copy(alpha = 0.72f))
            .padding(horizontal = 10.dp, vertical = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(value, color = c.textPrimary, fontSize = 15.sp, fontWeight = FontWeight.Black)
        Text(label, color = c.textMuted, fontSize = 10.sp, fontWeight = FontWeight.SemiBold)
    }
}

private data class ShareTemplateDef(
    val id: String,
    val label: String,
    val bgTop: Int,
    val bgBot: Int,
    val fg: Int,
    val sub: Int,
    val border: Int,
    val isVertical916: Boolean = false
)

// Exact 8 Flutter Share Card Templates!
private val SHARE_TEMPLATES = listOf(
    ShareTemplateDef("liquid", "💧 Liquid Glass", 0xFF10182B.toInt(), 0xFF070B14.toInt(), 0xFFFFFFFF.toInt(), 0xFFB8C4DC.toInt(), 0x38FFFFFF),
    ShareTemplateDef("apple", "🎵 Apple Music", 0xFF1E1B2E.toInt(), 0xFF0D0B14.toInt(), 0xFFFFFFFF.toInt(), 0xFFD4C6F0.toInt(), 0x26FFFFFF),
    ShareTemplateDef("vinyl", "💿 Vinyl Studio", 0xFF121318.toInt(), 0xFF08090C.toInt(), 0xFFF8FAFC.toInt(), 0xFF94A3B8.toInt(), 0x3838BDF8),
    ShareTemplateDef("polaroid", "📸 Polaroid Matte", 0xFFFAF8F3.toInt(), 0xFFF2EEE4.toInt(), 0xFF111111.toInt(), 0xFF475569.toInt(), 0x26000000),
    ShareTemplateDef("pastel", "🌸 Pastel Aurora", 0xFFFCE7F3.toInt(), 0xFFEDE9FE.toInt(), 0xFF1E1B4B.toInt(), 0xFF6B21A8.toInt(), 0x30A855F7),
    ShareTemplateDef("brutal", "⚡ Neo-Brutalism", 0xFFFAF4E6.toInt(), 0xFFF5E6C4.toInt(), 0xFF111111.toInt(), 0xFF334155.toInt(), 0xFF111111.toInt()),
    ShareTemplateDef("minimal", "🤍 Minimalist White", 0xFFFFFFFF.toInt(), 0xFFF8FAFC.toInt(), 0xFF0F172A.toInt(), 0xFF64748B.toInt(), 0x220F172A),
    ShareTemplateDef("story916", "🎞️ Polaroid 9:16", 0xFF0F172A.toInt(), 0xFF020617.toInt(), 0xFFFFFFFF.toInt(), 0xFFCBD5E1.toInt(), 0x38FFFFFF, isVertical916 = true)
)

/**
 * Complete Share Card Modal matching Flutter `share_card_modal.dart`:
 * - 8 Curated Templates
 * - Scrollable Multi-Line Lyric Picker (1–5 lines) + live `X/5 Baris` pill
 * - Alignment toggle (Rata Kiri / Rata Tengah) + Indonesian Translation toggle
 * - FIXED `renderShareCardPng()` that downloads & draws the actual rounded album artwork!
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShareCardSheet(app: ZunifyApp, song: Song, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val lyr by app.lyricsEngine.state.collectAsState()
    val allLines = lyr.lyrics?.lines.orEmpty()

    var templateIdx by remember { mutableIntStateOf(0) }
    var centerAlign by remember { mutableStateOf(false) }
    var includeTrans by remember { mutableStateOf(false) }
    var selectedIndices by remember(song.videoId, allLines.size) {
        val initIdx = lyr.activeLineIndex.takeIf { it in allLines.indices } ?: 0
        mutableStateOf(if (allLines.isNotEmpty()) listOf(initIdx) else emptyList())
    }
    var rendering by remember { mutableStateOf(false) }

    val tpl = SHARE_TEMPLATES[templateIdx]
    val cardFg = Color(tpl.fg)
    val cardSub = Color(tpl.sub)
    val chosenLines = selectedIndices.sorted().mapNotNull { allLines.getOrNull(it) }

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
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text("Bagikan Kartu Lagu", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                if (allLines.isNotEmpty()) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(99.dp))
                            .background(c.uiAccent.copy(alpha = 0.16f))
                            .padding(horizontal = 9.dp, vertical = 3.dp)
                    ) {
                        Text("${selectedIndices.size}/5 Baris", color = c.uiAccentText, fontSize = 11.sp, fontWeight = FontWeight.Black)
                    }
                }
            }

            // 8 Templates Selector
            LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                itemsIndexed(SHARE_TEMPLATES) { idx, t ->
                    ZunifyPillButton(label = t.label, active = templateIdx == idx, onClick = { templateIdx = idx })
                }
            }

            // Alignment + Translation toggles
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton(
                    label = if (centerAlign) "Rata Tengah" else "Rata Kiri",
                    icon = if (centerAlign) Icons.Rounded.FormatAlignCenter else Icons.Rounded.FormatAlignLeft,
                    onClick = { centerAlign = !centerAlign },
                    modifier = Modifier.weight(1f)
                )
                if (allLines.any { !it.translatedIndoText.isNullOrBlank() }) {
                    ZunifyPillButton(
                        label = "Terjemahan",
                        icon = Icons.Rounded.Translate,
                        active = includeTrans,
                        onClick = { includeTrans = !includeTrans },
                        modifier = Modifier.weight(1f)
                    )
                }
            }

            // Live Card Preview
            val cardShape = RoundedCornerShape(if (tpl.id == "brutal") 14.dp else 22.dp)
            Column(
                modifier = Modifier
                    .fillMaxWidth(0.88f)
                    .clip(cardShape)
                    .background(Brush.verticalGradient(listOf(Color(tpl.bgTop), Color(tpl.bgBot))))
                    .border(BorderStroke(if (tpl.id == "brutal") 2.2.dp else 1.2.dp, Color(tpl.border)), cardShape)
                    .padding(18.dp),
                horizontalAlignment = if (centerAlign) Alignment.CenterHorizontally else Alignment.Start
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                    ZunifyArtwork(url = song.highResArtUrl, size = 56.dp, cornerRadius = 12.dp)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(song.title, color = cardFg, fontSize = 15.5.sp, fontWeight = FontWeight.Black, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(song.artist, color = cardSub, fontSize = 12.2.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                    }
                }
                if (chosenLines.isNotEmpty()) {
                    Spacer(Modifier.height(14.dp))
                    chosenLines.forEach { ln ->
                        Text(
                            text = ln.text,
                            color = cardFg,
                            fontSize = 16.sp,
                            fontWeight = FontWeight.ExtraBold,
                            lineHeight = 22.sp,
                            textAlign = if (centerAlign) TextAlign.Center else TextAlign.Start,
                            modifier = Modifier.fillMaxWidth()
                        )
                        if (includeTrans && !ln.translatedIndoText.isNullOrBlank()) {
                            Text(
                                text = ln.translatedIndoText,
                                color = cardSub,
                                fontSize = 12.sp,
                                textAlign = if (centerAlign) TextAlign.Center else TextAlign.Start,
                                modifier = Modifier.fillMaxWidth()
                            )
                        }
                        Spacer(Modifier.height(4.dp))
                    }
                }
                Spacer(Modifier.height(12.dp))
                Text("Zunify • v${AppInfo.VERSION}", color = cardSub.copy(alpha = 0.72f), fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold)
            }

            // Multi-line Lyric Picker (select up to 5 lines!)
            if (allLines.isNotEmpty()) {
                Text("Ketuk baris lirik untuk dipilih (maks. 5)", color = c.textMuted, fontSize = 11.5.sp, modifier = Modifier.fillMaxWidth())
                LazyColumn(
                    modifier = Modifier.fillMaxWidth().heightIn(max = 150.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    itemsIndexed(allLines) { idx, line ->
                        val picked = idx in selectedIndices
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(if (picked) c.uiAccent.copy(alpha = 0.16f) else c.subtleFill)
                                .clickable {
                                    selectedIndices = when {
                                        picked -> selectedIndices - idx
                                        selectedIndices.size < 5 -> selectedIndices + idx
                                        else -> selectedIndices
                                    }
                                }
                                .padding(horizontal = 10.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(line.text, color = if (picked) c.uiAccentText else c.textPrimary, fontSize = 12.2.sp, fontWeight = if (picked) FontWeight.Bold else FontWeight.Normal, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                            if (picked) Icon(Icons.Rounded.Check, null, tint = c.uiAccentText, modifier = Modifier.size(16.dp))
                        }
                    }
                }
            }

            ZunifyPillButton(
                label = if (rendering) "Menyiapkan Kartu..." else "Bagikan Kartu HD",
                icon = Icons.Rounded.Share,
                active = true,
                onClick = {
                    if (rendering) return@ZunifyPillButton
                    rendering = true
                    scope.launch {
                        val file = withContext(Dispatchers.IO) {
                            renderShareCardPng(
                                ctx = ctx,
                                song = song,
                                lines = chosenLines.map { it.text to (if (includeTrans) it.translatedIndoText else null) },
                                tpl = tpl,
                                centerAlign = centerAlign
                            )
                        }
                        rendering = false
                        if (file != null) {
                            shareImageFile(ctx, file, "Sedang mendengarkan ${song.title} — ${song.artist} di Zunify")
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth().height(44.dp)
            )
        }
    }
}

/**
 * FIXED PNG Renderer: Downloads & draws the real rounded album cover artwork + gradient + multi-line wrapped lyrics!
 */
private fun renderShareCardPng(
    ctx: Context,
    song: Song,
    lines: List<Pair<String, String?>>,
    tpl: ShareTemplateDef,
    centerAlign: Boolean
): File? = runCatching {
    val w = 1080
    val h = if (tpl.isVertical916) 1920 else 1350
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val cv = Canvas(bmp)

    // Gradient background
    val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(0f, 0f, 0f, h.toFloat(), tpl.bgTop, tpl.bgBot, Shader.TileMode.CLAMP)
    }
    cv.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bgPaint)

    // Outer card border frame
    val frame = RectF(64f, 64f, w - 64f, h - 64f)
    val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = if (tpl.id == "brutal") 8f else 4f
        color = tpl.border
    }
    cv.drawRoundRect(frame, 48f, 48f, borderPaint)

    // Download and draw real rounded Album Cover Artwork!
    val artBmp = runCatching {
        val conn = (URL(song.highResArtUrl).openConnection() as HttpURLConnection).apply {
            connectTimeout = 6_000
            readTimeout = 6_000
            instanceFollowRedirects = true
        }
        try {
            if (conn.responseCode == 200) BitmapFactory.decodeStream(conn.inputStream) else null
        } finally {
            conn.disconnect()
        }
    }.getOrNull()

    val artRect = RectF(112f, 128f, 292f, 308f)
    if (artBmp != null) {
        cv.save()
        val clipPath = Path().apply { addRoundRect(artRect, 28f, 28f, Path.Direction.CW) }
        cv.clipPath(clipPath)
        cv.drawBitmap(artBmp, null, artRect, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
        cv.restore()
        artBmp.recycle()
    } else {
        val ph = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = tpl.border }
        cv.drawRoundRect(artRect, 28f, 28f, ph)
    }

    val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = tpl.fg
        textSize = 50f
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }
    val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = tpl.sub
        textSize = 36f
    }
    val quotePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = tpl.fg
        textSize = 52f
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        textAlign = if (centerAlign) Paint.Align.CENTER else Paint.Align.LEFT
    }
    val transPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = tpl.sub
        textSize = 36f
        textAlign = if (centerAlign) Paint.Align.CENTER else Paint.Align.LEFT
    }

    cv.drawText(song.title.take(24), 328f, 208f, titlePaint)
    cv.drawText(song.artist.take(30), 328f, 266f, subPaint)

    val textX = if (centerAlign) w / 2f else 112f
    val maxLineW = w - 224f
    var y = if (tpl.isVertical916) 560f else 440f

    for ((lyricText, transText) in lines) {
        for (wrapped in wrapText(lyricText, quotePaint, maxLineW)) {
            if (y > h - 220f) break
            cv.drawText(wrapped, textX, y, quotePaint)
            y += 68f
        }
        if (!transText.isNullOrBlank()) {
            for (wrapped in wrapText(transText, transPaint, maxLineW)) {
                if (y > h - 200f) break
                cv.drawText(wrapped, textX, y, transPaint)
                y += 48f
            }
        }
        y += 22f
    }

    cv.drawText("Zunify • v${AppInfo.VERSION}", 112f, h - 118f, subPaint)

    val out = File(ctx.cacheDir, "zunify_share_${System.currentTimeMillis()}.png")
    FileOutputStream(out).use { bmp.compress(Bitmap.CompressFormat.PNG, 95, it) }
    bmp.recycle()
    out
}.getOrNull()

private fun wrapText(text: String, paint: Paint, maxW: Float): List<String> {
    val words = text.split(" ")
    val out = ArrayList<String>()
    var cur = ""
    for (word in words) {
        val test = if (cur.isEmpty()) word else "$cur $word"
        if (paint.measureText(test) > maxW && cur.isNotEmpty()) {
            out.add(cur)
            cur = word
        } else cur = test
    }
    if (cur.isNotEmpty()) out.add(cur)
    return out
}

private fun shareImageFile(ctx: Context, file: File, text: String) {
    val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", file)
    val intent = Intent(Intent.ACTION_SEND).apply {
        type = "image/png"
        putExtra(Intent.EXTRA_STREAM, uri)
        putExtra(Intent.EXTRA_TEXT, text)
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    ctx.startActivity(Intent.createChooser(intent, "Bagikan dari Zunify"))
}

/**
 * Pixel-faithful Flutter `qris_donation_sheet.dart`:
 * - Styled Header with Heart icon box + "Donasi QRIS" + Close X
 * - Merchant Card: 7FANNZ STORE, NMID: ID1026599848318, QRIS badge, crisp white 204dp square `qris_fannz_qr.png` frame
 * - Bottom Action Row: "Simpan QRIS" (saves `qris_fannz_full.jpg` to Gallery!) + "Bagikan QRIS" button!
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun QrisDonationSheet(onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val qrBmp = remember {
        runCatching { ctx.assets.open("images/qris_fannz_qr.png").use { BitmapFactory.decodeStream(it) } }.getOrNull()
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
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            // Header
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(38.dp)
                        .clip(RoundedCornerShape(11.dp))
                        .background(Color(0x22FF4D6D)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Favorite, null, tint = Color(0xFFFF4D6D), modifier = Modifier.size(20.dp))
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text("Donasi QRIS", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
                    Text("Dukung pengembangan Zunify oleh Fannz", color = c.textMuted, fontSize = 11.8.sp)
                }
                ZunifyIconButton(icon = Icons.Rounded.Close, onClick = onDismiss, size = 34.dp, iconSize = 16.dp)
            }

            // Merchant Card (7FANNZ STORE / NMID: ID1026599848318)
            ZunifySurface(cornerRadius = 20.dp) {
                Column(modifier = Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text("7FANNZ STORE", color = c.textPrimary, fontSize = 15.5.sp, fontWeight = FontWeight.Black)
                            Text("NMID: ID1026599848318", color = c.textMuted, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(7.dp))
                                .background(c.uiAccent.copy(alpha = 0.16f))
                                .padding(horizontal = 8.dp, vertical = 3.dp)
                        ) {
                            Text("QRIS", color = c.uiAccentText, fontSize = 11.sp, fontWeight = FontWeight.Black)
                        }
                    }
                    Spacer(Modifier.height(14.dp))
                    Box(
                        modifier = Modifier
                            .size(218.dp)
                            .clip(RoundedCornerShape(16.dp))
                            .background(Color.White)
                            .border(1.4.dp, if (c.isBrutal) c.brutalBorder else Color(0x22000000), RoundedCornerShape(16.dp))
                            .padding(10.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        if (qrBmp != null) {
                            Image(
                                bitmap = qrBmp.asImageBitmap(),
                                contentDescription = "QRIS 7FANNZ STORE",
                                contentScale = ContentScale.Fit,
                                modifier = Modifier.fillMaxSize()
                            )
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    Text("Mendukung semua e-Wallet & m-Banking", color = c.textMuted, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                }
            }

            // Action Buttons: Simpan QRIS + Bagikan QRIS
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                ZunifyPillButton(
                    label = "Simpan QRIS",
                    icon = Icons.Rounded.SaveAlt,
                    active = true,
                    onClick = {
                        scope.launch {
                            val ok = withContext(Dispatchers.IO) { saveQrisToGallery(ctx) }
                            Toast.makeText(
                                ctx,
                                if (ok) "QRIS disimpan ke Galeri (QRIS_7FANNZ_STORE.jpg)!" else "Gagal menyimpan QRIS.",
                                Toast.LENGTH_SHORT
                            ).show()
                        }
                    },
                    modifier = Modifier.weight(1f).height(46.dp)
                )
                ZunifyIconButton(
                    icon = Icons.Rounded.Share,
                    onClick = {
                        scope.launch {
                            val f = withContext(Dispatchers.IO) {
                                runCatching {
                                    val dst = File(ctx.cacheDir, "QRIS_7FANNZ_STORE.jpg")
                                    ctx.assets.open("images/qris_fannz_full.jpg").use { inp ->
                                        FileOutputStream(dst).use { out -> inp.copyTo(out) }
                                    }
                                    dst
                                }.getOrNull()
                            }
                            if (f != null) {
                                val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", f)
                                val intent = Intent(Intent.ACTION_SEND).apply {
                                    type = "image/jpeg"
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    putExtra(Intent.EXTRA_TEXT, "QRIS Donasi Zunify — 7FANNZ STORE")
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                ctx.startActivity(Intent.createChooser(intent, "Bagikan QRIS"))
                            }
                        }
                    },
                    size = 46.dp,
                    iconSize = 21.dp
                )
            }
        }
    }
}

private fun saveQrisToGallery(ctx: Context): Boolean = runCatching {
    val bytes = ctx.assets.open("images/qris_fannz_full.jpg").use { it.readBytes() }
    val cv = ContentValues().apply {
        put(MediaStore.Images.Media.DISPLAY_NAME, "QRIS_7FANNZ_STORE.jpg")
        put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Zunify")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
    }
    val uri = ctx.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv) ?: return false
    ctx.contentResolver.openOutputStream(uri)?.use { it.write(bytes) } ?: return false
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        cv.clear()
        cv.put(MediaStore.Images.Media.IS_PENDING, 0)
        ctx.contentResolver.update(uri, cv, null, null)
    }
    true
}.getOrDefault(false)

/**
 * Pixel-faithful Flutter `update_sheet.dart`:
 * - 48x48 rounded icon box + "Update Tersedia" + "v3.0.0 → vX.Y.Z • XX MB" accent subtitle
 * - Scrollable themed changelog card with parsed accent bullet dots
 * - Cached APK "Install Sekarang" button + green outlined "Download ZunifyG" button + "Nanti" & "Lewati versi ini"!
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun UpdateBottomSheet(
    app: ZunifyApp,
    info: UpdateInfo,
    isZunifyG: Boolean = false,
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()

    var activeZunifyG by remember { mutableStateOf(isZunifyG) }
    var downloading by remember { mutableStateOf(false) }
    var progress by remember { mutableFloatStateOf(0f) }
    var errorMsg by remember { mutableStateOf<String?>(null) }

    val targetUrl = if (activeZunifyG) info.zunifyGUrl.orEmpty() else info.apkUrl
    val targetName = if (activeZunifyG) info.zunifyGName.orEmpty().ifBlank { "ZunifyG.apk" } else info.apkName
    val targetSize = if (activeZunifyG) info.zunifyGSizeBytes else info.apkSizeBytes
    val targetSizeLabel = if (targetSize > 0L) String.format(Locale.US, "%.1f MB", targetSize / (1024.0 * 1024.0)) else ""
    var cachedFile by remember(targetName, targetSize) {
        mutableStateOf(app.updateService.getCachedApkIfReady(targetName, targetSize))
    }

    val bullets = remember(info.changelog) {
        info.changelog.lines()
            .map { it.trim().removePrefix("-").removePrefix("*").removePrefix("•").trim() }
            .filter { it.isNotEmpty() && !it.startsWith("#") }
    }

    ModalBottomSheet(
        onDismissRequest = { if (!downloading) onDismiss() },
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
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(c.uiAccent.copy(alpha = 0.16f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.SystemUpdate, null, tint = c.uiAccentText, modifier = Modifier.size(26.dp))
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = if (activeZunifyG) "Download ZunifyG Gaming" else "Update Tersedia",
                        color = c.textPrimary,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Black
                    )
                    Text(
                        text = "v${AppInfo.VERSION} → v${info.version}${if (targetSizeLabel.isNotBlank()) " • $targetSizeLabel" else ""}",
                        color = c.uiAccentText,
                        fontSize = 12.2.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                }
            }

            if (bullets.isNotEmpty()) {
                Text("Yang baru", color = c.textSecondary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                ZunifySurface(cornerRadius = 15.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        bullets.take(8).forEach { line ->
                            Row(verticalAlignment = Alignment.Top) {
                                Text("•", color = c.uiAccentText, fontSize = 14.sp, fontWeight = FontWeight.Black)
                                Spacer(Modifier.width(8.dp))
                                Text(line, color = c.textSecondary, fontSize = 12.2.sp, lineHeight = 17.sp)
                            }
                        }
                    }
                }
            }

            if (downloading) {
                LinearProgressIndicator(
                    progress = { progress },
                    color = c.uiAccent,
                    modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(99.dp))
                )
                Text("Mengunduh $targetName (${(progress * 100).toInt()}%)...", color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.Bold)
            }
            if (errorMsg != null) Text(errorMsg!!, color = Color(0xFFFF5C77), fontSize = 12.sp)

            // Primary CTA: "Install Sekarang" if already downloaded, else "Download & Install"
            ZunifyPillButton(
                label = when {
                    downloading -> "Mengunduh..."
                    cachedFile != null -> "Install Sekarang"
                    else -> "Download & Install"
                },
                icon = if (cachedFile != null) Icons.Rounded.InstallMobile else Icons.Rounded.Download,
                active = true,
                onClick = {
                    if (downloading) return@ZunifyPillButton
                    val ready = cachedFile
                    if (ready != null && ready.exists()) {
                        val started = app.updateService.installApk(ctx, ready)
                        if (!started) errorMsg = "Aktifkan izin 'Install aplikasi tidak dikenal' lalu ketuk Install Sekarang lagi."
                        return@ZunifyPillButton
                    }
                    if (targetUrl.isBlank()) return@ZunifyPillButton
                    downloading = true
                    errorMsg = null
                    scope.launch {
                        val file = app.updateService.downloadApk(targetUrl, targetName, targetSize) { p -> progress = p }
                        downloading = false
                        if (file != null) {
                            cachedFile = file
                            val started = app.updateService.installApk(ctx, file)
                            if (!started) errorMsg = "Aktifkan izin 'Install aplikasi tidak dikenal' lalu ketuk Install Sekarang."
                        } else {
                            errorMsg = "Gagal mengunduh APK. Periksa internet lalu coba lagi."
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth().height(46.dp)
            )

            // Green outlined ZunifyG button when on standard update sheet!
            if (!activeZunifyG && info.hasZunifyG && !downloading) {
                val gMb = if (info.zunifyGSizeBytes > 0L) String.format(Locale.US, " • %.1f MB", info.zunifyGSizeBytes / (1024.0 * 1024.0)) else ""
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(99.dp))
                        .background(Color(0x1600E676))
                        .border(1.2.dp, Color(0xFF00E676), RoundedCornerShape(99.dp))
                        .clickable { activeZunifyG = true }
                        .padding(vertical = 11.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = "Download ZunifyG (HP Kentang / Gaming$gMb)",
                        color = Color(0xFF00E676),
                        fontSize = 12.2.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                }
            }

            // Bottom Row: "Nanti" + "Lewati versi ini"
            if (!downloading) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    TextButton(onClick = onDismiss) {
                        Text("Nanti", color = c.textMuted, fontWeight = FontWeight.Bold)
                    }
                    if (!activeZunifyG) {
                        TextButton(onClick = { app.updateService.skipVersion(info.version); onDismiss() }) {
                            Text("Lewati versi ini", color = c.textMuted, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }
        }
    }
}
