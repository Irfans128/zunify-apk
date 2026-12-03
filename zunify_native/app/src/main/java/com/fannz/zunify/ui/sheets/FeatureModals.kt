package com.fannz.zunify.ui.sheets

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoGraph
import androidx.compose.material.icons.rounded.Cake
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.NewReleases
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.AppInfo
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UpdateInfo
import com.fannz.zunify.model.WeeklyRapot
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifySurface
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.time.LocalDate

/**
 * Returns true ONLY if today is on or before 13 December 2026 AND user hasn't seen it yet.
 */
fun shouldShowZidnyBirthdayGreeting(app: ZunifyApp): Boolean {
    if (app.prefs.seenZidnyBirthday2026) return false
    val cutoff = LocalDate.of(2026, 12, 13)
    return !LocalDate.now().isAfter(cutoff)
}

@Composable
fun ZidnyBirthdayDialog(
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val photos = remember {
        listOf("images/zidny_1.jpg", "images/zidny_2.jpg", "images/zidny_3.jpg").mapNotNull { path ->
            runCatching { ctx.assets.open(path).use { BitmapFactory.decodeStream(it) } }.getOrNull()
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = c.sheetBg,
        title = {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.Cake, null, tint = Color(0xFFF59E0B), modifier = Modifier.size(24.dp))
                Spacer(Modifier.width(8.dp))
                Text("Selamat Ulang Tahun, Zidny!", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            }
        },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(99.dp))
                        .background(Color(0x28F59E0B))
                        .padding(horizontal = 12.dp, vertical = 4.dp)
                ) {
                    Text("10 Desember 2026", color = Color(0xFFF59E0B), fontSize = 12.sp, fontWeight = FontWeight.Black)
                }
                Spacer(Modifier.height(12.dp))
                if (photos.isNotEmpty()) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        photos.forEach { bmp ->
                            Image(
                                bitmap = bmp.asImageBitmap(),
                                contentDescription = "Zidny",
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .weight(1f)
                                    .aspectRatio(0.85f)
                                    .clip(RoundedCornerShape(12.dp))
                            )
                        }
                    }
                    Spacer(Modifier.height(12.dp))
                }
                Text(
                    text = "Happy Birthday Zidny! Semoga sehat selalu, panjang umur, makin sukses, dan semua hal baik yang dicita-citakan tercapai di tahun ini.\n\nSelamat menikmati rilis spesial Zunify v${AppInfo.VERSION} — dibuat khusus oleh Fannz.",
                    color = c.textSecondary,
                    fontSize = 13.sp,
                    lineHeight = 19.sp,
                    textAlign = TextAlign.Center
                )
            }
        },
        confirmButton = {
            ZunifyPillButton(label = "Terima Kasih!", active = true, onClick = onDismiss)
        }
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WhatsNewV3Sheet(onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val items = listOf(
        "100% Native Kotlin + Jetpack Compose + Media3" to
            "Rombak total ke kode native Android murni: APK jauh lebih kecil, startup kilat, RAM hemat, & scroll 120Hz mulus.",
        "Audio Background Anti-Hening & Transisi Halus" to
            "Media3 MediaSessionService dengan penanganan audio focus native + fade halus tiap pindah lagu.",
        "3 Tema Visual & Pengaturan Lebih Rapi" to
            "Liquid Glass, Neo-Brutalism, dan Classic iPod (termasuk Hitam Matte) dengan tombol pilihan tema langsung & pratinjau lirik live.",
        "Lossless FLAC, Kualitas Auto & Equalizer Pro" to
            "FLAC 16/24-bit multi-mirror, Auto kualitas adaptif sesuai sinyal, EQ 5-band + BassBoost + Balance L/R tanpa bug.",
        "Lirik 7 Sumber + Cari Lagu via Lirik & Suara" to
            "Prioritas Apple Music Studio TTML & LyricsPlus, auto-scroll presisi awal buka, terjemahan Indonesia, & cari lagu dari potongan lirik."
    )

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.NewReleases, null, tint = c.uiAccentText, modifier = Modifier.size(24.dp))
                Spacer(Modifier.width(10.dp))
                Text("Apa yang Baru di v${AppInfo.VERSION}", color = c.textPrimary, fontSize = 19.sp, fontWeight = FontWeight.Black)
            }
            items.forEach { (title, desc) ->
                ZunifySurface(cornerRadius = 14.dp) {
                    Row(verticalAlignment = Alignment.Top) {
                        Icon(Icons.Rounded.CheckCircle, null, tint = c.uiAccentText, modifier = Modifier.padding(top = 2.dp).size(17.dp))
                        Spacer(Modifier.width(10.dp))
                        Column {
                            Text(title, color = c.textPrimary, fontSize = 13.8.sp, fontWeight = FontWeight.ExtraBold)
                            Spacer(Modifier.height(2.dp))
                            Text(desc, color = c.textMuted, fontSize = 12.sp, lineHeight = 17.sp)
                        }
                    }
                }
            }
            Spacer(Modifier.height(4.dp))
            ZunifyPillButton(label = "Keren, Lanjut!", active = true, onClick = onDismiss, modifier = Modifier.fillMaxWidth().height(44.dp))
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WeeklyRapotSheet(app: ZunifyApp, onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    var rapot by remember { mutableStateOf<WeeklyRapot?>(null) }

    LaunchedEffect(Unit) {
        rapot = app.rapotDb.buildWeeklyRapot()
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.AutoGraph, null, tint = c.uiAccentText, modifier = Modifier.size(24.dp))
                Spacer(Modifier.width(10.dp))
                Text("Rapot Mingguan", color = c.textPrimary, fontSize = 19.sp, fontWeight = FontWeight.Black)
            }

            val r = rapot
            if (r == null) {
                Box(Modifier.fillMaxWidth().height(120.dp), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(color = c.uiAccent)
                }
            } else {
                ZunifySurface(cornerRadius = 18.dp, tint = c.uiAccent) {
                    Column {
                        Text(r.vibeTitle, color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
                        Spacer(Modifier.height(4.dp))
                        Text(r.vibeSummary, color = c.textSecondary, fontSize = 12.5.sp, lineHeight = 18.sp)
                        Spacer(Modifier.height(12.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                            Column {
                                Text("${r.totalMinutes} menit", color = c.uiAccentText, fontSize = 20.sp, fontWeight = FontWeight.Black)
                                Text("Waktu dengar", color = c.textMuted, fontSize = 11.sp)
                            }
                            Column {
                                Text("${r.totalPlays}x", color = c.uiAccentText, fontSize = 20.sp, fontWeight = FontWeight.Black)
                                Text("Total putar", color = c.textMuted, fontSize = 11.sp)
                            }
                        }
                        Spacer(Modifier.height(8.dp))
                        Text("Jam Favorit: ${r.peakHourLabel}", color = c.textMuted, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                    }
                }

                if (r.topSongs.isNotEmpty()) {
                    Text("Lagu Teratas Minggu Ini", color = c.textPrimary, fontSize = 15.sp, fontWeight = FontWeight.ExtraBold)
                    r.topSongs.forEachIndexed { idx, (song, plays) ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("${idx + 1}", color = c.uiAccentText, fontWeight = FontWeight.Black, modifier = Modifier.width(22.dp))
                            ZunifyArtwork(url = song.compactThumbUrl, size = 40.dp, cornerRadius = 8.dp)
                            Spacer(Modifier.width(10.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(song.title, color = c.textPrimary, fontWeight = FontWeight.Bold, fontSize = 13.5.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(song.artist, color = c.textMuted, fontSize = 11.5.sp, maxLines = 1)
                            }
                            Text("${plays}x", color = c.textSecondary, fontWeight = FontWeight.ExtraBold, fontSize = 12.sp)
                        }
                    }
                }

                if (r.topArtists.isNotEmpty()) {
                    Text("Artis Paling Sering Diputar", color = c.textPrimary, fontSize = 15.sp, fontWeight = FontWeight.ExtraBold)
                    r.topArtists.forEachIndexed { idx, (artist, plays) ->
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("${idx + 1}. $artist", color = c.textPrimary, fontWeight = FontWeight.Bold, fontSize = 13.5.sp)
                            Text("${plays}x putar", color = c.textMuted, fontSize = 12.sp)
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShareCardSheet(
    app: ZunifyApp,
    song: Song,
    onDismiss: () -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val lyr = app.lyricsEngine.state.value
    val activeQuote = lyr.lyrics?.lines?.getOrNull(lyr.activeLineIndex.coerceAtLeast(0))?.text.orEmpty()
    var stylePolaroid by remember { mutableStateOf(false) }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Bagikan Kartu Lagu", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ZunifyPillButton(label = "Minimalis", active = !stylePolaroid, onClick = { stylePolaroid = false })
                ZunifyPillButton(label = "Polaroid", active = stylePolaroid, onClick = { stylePolaroid = true })
            }

            // Live Card Preview
            val cardBg = if (stylePolaroid) Color(0xFFFAF8F3) else Color(0xFF101522)
            val cardFg = if (stylePolaroid) Color(0xFF111111) else Color.White
            val cardSub = if (stylePolaroid) Color(0xFF475569) else Color(0xB8FFFFFF)
            Column(
                modifier = Modifier
                    .fillMaxWidth(0.84f)
                    .clip(RoundedCornerShape(if (stylePolaroid) 14.dp else 22.dp))
                    .background(cardBg)
                    .border(1.2.dp, c.divider, RoundedCornerShape(if (stylePolaroid) 14.dp else 22.dp))
                    .padding(16.dp)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    ZunifyArtwork(url = song.highResArtUrl, size = 56.dp, cornerRadius = 12.dp)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(song.title, color = cardFg, fontSize = 15.5.sp, fontWeight = FontWeight.Black, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(song.artist, color = cardSub, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                    }
                }
                if (activeQuote.isNotBlank()) {
                    Spacer(Modifier.height(14.dp))
                    Text("“$activeQuote”", color = cardFg, fontSize = 17.sp, fontWeight = FontWeight.ExtraBold, lineHeight = 23.sp)
                }
                Spacer(Modifier.height(14.dp))
                Text("Zunify • v${AppInfo.VERSION}", color = cardSub.copy(alpha = 0.7f), fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold)
            }

            ZunifyPillButton(
                label = "Bagikan Sekarang",
                icon = Icons.Rounded.Share,
                active = true,
                onClick = {
                    scope.launch {
                        val file = withContext(Dispatchers.IO) {
                            renderShareCardPng(ctx, song, activeQuote, stylePolaroid)
                        }
                        if (file != null) {
                            val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", file)
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_TEXT, "Sedang mendengarkan ${song.title} — ${song.artist} di Zunify")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            ctx.startActivity(Intent.createChooser(intent, "Bagikan Kartu Zunify"))
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth().height(44.dp)
            )
        }
    }
}

private fun renderShareCardPng(ctx: android.content.Context, song: Song, quote: String, polaroid: Boolean): File? =
    runCatching {
        val w = 900
        val h = 1100
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)
        cv.drawColor(if (polaroid) 0xFFFAF8F3.toInt() else 0xFF0E1320.toInt())

        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (polaroid) 0xFF111111.toInt() else 0xFFFFFFFF.toInt()
            textSize = 54f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (polaroid) 0xFF475569.toInt() else 0xFFB8C2D6.toInt()
            textSize = 36f
        }
        val quotePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = titlePaint.color
            textSize = 46f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }

        val rect = RectF(60f, 60f, w - 60f, h - 60f)
        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4f
            color = if (polaroid) 0x22000000 else 0x28FFFFFF
        }
        cv.drawRoundRect(rect, 44f, 44f, borderPaint)
        cv.drawText(song.title.take(28), 110f, 220f, titlePaint)
        cv.drawText(song.artist.take(36), 110f, 285f, subPaint)
        if (quote.isNotBlank()) {
            val words = quote.split(" ")
            var line = ""
            var y = 470f
            for (word in words) {
                val test = if (line.isEmpty()) word else "$line $word"
                if (quotePaint.measureText(test) > w - 220f) {
                    cv.drawText(line, 110f, y, quotePaint)
                    y += 66f
                    line = word
                } else line = test
            }
            if (line.isNotEmpty()) cv.drawText(line, 110f, y, quotePaint)
        }
        cv.drawText("Zunify v${AppInfo.VERSION}", 110f, h - 120f, subPaint)

        val out = File(ctx.cacheDir, "zunify_share_${System.currentTimeMillis()}.png")
        FileOutputStream(out).use { bmp.compress(Bitmap.CompressFormat.PNG, 95, it) }
        bmp.recycle()
        out
    }.getOrNull()

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun QrisDonationSheet(onDismiss: () -> Unit) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val qrBmp = remember {
        runCatching { ctx.assets.open("images/qris_fannz_full.jpg").use { BitmapFactory.decodeStream(it) } }.getOrNull()
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text("Dukung Pengembangan Zunify", color = c.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.Black)
            Spacer(Modifier.height(4.dp))
            Text("Scan QRIS di bawah ini jika ingin traktir kopi buat Fannz", color = c.textMuted, fontSize = 12.sp, textAlign = TextAlign.Center)
            Spacer(Modifier.height(14.dp))
            if (qrBmp != null) {
                Image(
                    bitmap = qrBmp.asImageBitmap(),
                    contentDescription = "QRIS Fannz",
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.fillMaxWidth(0.82f).clip(RoundedCornerShape(16.dp))
                )
            }
            Spacer(Modifier.height(14.dp))
            ZunifyPillButton(label = "Tutup", active = true, onClick = onDismiss, modifier = Modifier.fillMaxWidth().height(42.dp))
        }
    }
}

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
    var downloading by remember { mutableStateOf(false) }
    var progress by remember { mutableFloatStateOf(0f) }
    var statusMsg by remember { mutableStateOf("") }

    val targetUrl = if (isZunifyG) info.zunifyGUrl ?: info.apkUrl else info.apkUrl
    val targetName = if (isZunifyG) info.zunifyGName ?: "ZunifyG.apk" else info.apkName
    val targetSize = if (isZunifyG) info.zunifyGSizeBytes else info.apkSizeBytes

    ModalBottomSheet(onDismissRequest = { if (!downloading) onDismiss() }, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text(
                text = if (isZunifyG) "Unduh ZunifyG Ultra-Lite" else "Pembaruan Tersedia v${info.version}",
                color = c.textPrimary,
                fontSize = 18.sp,
                fontWeight = FontWeight.Black
            )
            if (info.changelog.isNotBlank()) {
                Text(info.changelog, color = c.textSecondary, fontSize = 12.5.sp, lineHeight = 18.sp, maxLines = 8, overflow = TextOverflow.Ellipsis)
            }
            if (downloading || statusMsg.isNotEmpty()) {
                if (downloading) {
                    LinearProgressIndicator(
                        progress = { progress.coerceIn(0.03f, 1f) },
                        color = c.uiAccent,
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(99.dp))
                    )
                }
                Text(statusMsg, color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.Bold)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (!isZunifyG && !downloading) {
                    TextButton(onClick = {
                        app.updateService.skipVersion(info.version)
                        onDismiss()
                    }) { Text("Lewati", color = c.textMuted, fontWeight = FontWeight.Bold) }
                }
                ZunifyPillButton(
                    label = if (downloading) "Mengunduh ${(progress * 100).toInt()}%" else "Unduh & Install",
                    icon = Icons.Rounded.Download,
                    active = true,
                    onClick = {
                        if (downloading) return@ZunifyPillButton
                        downloading = true
                        statusMsg = "Mengunduh $targetName..."
                        scope.launch {
                            val file = app.updateService.downloadApk(targetUrl, targetName, targetSize) { p ->
                                progress = p
                            }
                            downloading = false
                            if (file != null) {
                                statusMsg = "Membuka installer Android..."
                                app.updateService.installApk(ctx, file)
                            } else {
                                statusMsg = "Unduhan gagal. Periksa koneksi internetmu."
                            }
                        }
                    },
                    modifier = Modifier.weight(1f).height(44.dp)
                )
            }
        }
    }
}
