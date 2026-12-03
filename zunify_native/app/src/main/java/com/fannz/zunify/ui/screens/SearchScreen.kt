package com.fannz.zunify.ui.screens

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AddLink
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.FormatQuote
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.LocalFireDepartment
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.NorthWest
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Spa
import androidx.compose.material.icons.rounded.WbTwilight
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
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
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.ArtistSummary
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.ui.components.ImportSpotifySheet
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.PlusJakartaSans
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow
import com.fannz.zunify.ui.theme.liquidOpticalRim
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private data class MoodGenre(
    val title: String,
    val subtitle: String,
    val query: String,
    val accentHex: Long,
    val icon: ImageVector
)

// Exact 8 Flutter Mood & Genre cards in exact order, colors, icons & queries!
private val MOOD_CATEGORIES = listOf(
    MoodGenre("Pop Indonesia", "Hits Lokal", "Lagu Pop Indonesia Hits Terbaru", 0xFFFF4D6D, Icons.Rounded.LocalFireDepartment),
    MoodGenre("Top Global", "Viral Dunia", "Top Global Hits 2025", 0xFF38BDF8, Icons.Rounded.Public),
    MoodGenre("Indie & Senja", "Akustik & Folk", "Hindia Perunggu Feast Indie", 0xFFF59E0B, Icons.Rounded.WbTwilight),
    MoodGenre("Galau Malam", "Baper & Sedih", "Lagu Galau Indonesia Terbaik", 0xFF38BDF8, Icons.Rounded.NightsStay),
    MoodGenre("J-Pop & Anime", "OST & Jepang", "J-Pop Anime Hits YOASOBI", 0xFFEC4899, Icons.Rounded.AutoAwesome),
    MoodGenre("K-Pop Hits", "Idol & Dance", "K-Pop Hits Terbaru 2025", 0xFFA855F7, Icons.Rounded.Bolt),
    MoodGenre("R&B & Hip-Hop", "Chill & Groove", "R&B Chill Slow Vibes", 0xFFF43F5E, Icons.Rounded.Headphones),
    MoodGenre("Lofi & Fokus", "Belajar & Kerja", "Lofi Study Beats Chill", 0xFF14B8A6, Icons.Rounded.Spa)
)

// Exact Flutter Popular Searches starting with #01 Night Changes - One Direction
private val POPULAR_SEARCHES = listOf(
    "Night Changes - One Direction",
    "Multo - Cup of Joe",
    "Evaluasi - Hindia",
    "Untungnya Hidup Harus Tetap Berjalan - Bernadya",
    "Birds of a Feather - Billie Eilish",
    "Die With A Smile - Bruno Mars"
)

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SearchScreen(
    app: ZunifyApp,
    onOpenArtist: (String, String?) -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val keyboard = LocalSoftwareKeyboardController.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    val scope = rememberCoroutineScope()

    var query by remember { mutableStateOf("") }
    var lyricMode by remember { mutableStateOf(false) }
    var isSearching by remember { mutableStateOf(false) }
    var showAllHistory by remember { mutableStateOf(false) }
    var showVoiceSheet by remember { mutableStateOf(false) }
    var showImportSheet by remember { mutableStateOf(false) }

    var suggestions by remember { mutableStateOf<List<String>>(emptyList()) }
    var songResults by remember { mutableStateOf<List<Song>>(emptyList()) }
    var lyricResults by remember { mutableStateOf<List<Pair<Song, String>>>(emptyList()) }
    var matchedArtist by remember { mutableStateOf<ArtistSummary?>(null) }

    var suggestJob by remember { mutableStateOf<Job?>(null) }
    var searchJob by remember { mutableStateOf<Job?>(null) }

    fun executeSearch(term: String, asLyric: Boolean = lyricMode) {
        val q = term.trim()
        if (q.isEmpty()) return
        query = q
        suggestions = emptyList()
        keyboard?.hide()
        app.library.addSearchHistory(q)
        searchJob?.cancel()
        searchJob = scope.launch {
            isSearching = true
            matchedArtist = null
            if (asLyric) {
                songResults = emptyList()
                lyricResults = app.ytMusic.searchSongsByLyrics(q)
            } else {
                lyricResults = emptyList()
                val songs = app.ytMusic.searchSongs(q, 24)
                songResults = songs
                matchedArtist = app.ytMusic.resolveArtistForSearchQuery(q)
            }
            isSearching = false
        }
    }

    val micPermLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted) showVoiceSheet = true
    }

    fun onTapVoice() {
        val ok = ContextCompat.checkSelfPermission(ctx, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        if (ok) showVoiceSheet = true else micPermLauncher.launch(Manifest.permission.RECORD_AUDIO)
    }

    fun onQueryChanged(newVal: String) {
        query = newVal
        suggestJob?.cancel()
        if (newVal.isBlank()) {
            suggestions = emptyList()
            songResults = emptyList()
            lyricResults = emptyList()
            matchedArtist = null
            return
        }
        if (lyricMode) {
            suggestions = emptyList()
            // Flutter auto-search in lyric mode after 680ms when >= 9 chars & >= 2 words!
            val trimmed = newVal.trim()
            if (trimmed.length >= 9 && trimmed.split(Regex("\\s+")).size >= 2) {
                suggestJob = scope.launch {
                    delay(680L)
                    executeSearch(trimmed, asLyric = true)
                }
            }
            return
        }
        suggestJob = scope.launch {
            delay(280L)
            suggestions = app.ytMusic.getSuggestions(newVal.trim())
        }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = PaddingValues(bottom = 148.dp)
    ) {
        // 1. Header with "JELAJAH" kicker + Import pill
        item(key = "header") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "JELAJAH",
                        color = c.uiAccentText,
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = 1.4.sp
                    )
                    Text(
                        text = "Cari",
                        color = c.textPrimary,
                        fontSize = 27.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = (-0.5).sp
                    )
                }
                ZunifyPillButton(
                    label = "Import",
                    icon = Icons.Rounded.AddLink,
                    onClick = { showImportSheet = true }
                )
            }
        }

        // 2. Search Capsule Input (Theme-consistent + Classic iPod Dark Mode safe!)
        item(key = "search_bar") {
            val barR = if (c.isBrutal) 14.dp else 18.dp
            val barShape = RoundedCornerShape(barR)
            val barBg = when {
                c.isIpod && !c.isLightCanvas -> Color(0xFF1A1E28)
                c.isIpod -> Color(0xFFFFFFFF)
                c.isBrutal -> c.cardBg
                else -> Color(0xFF151A28)
            }
            val barBorder = when {
                c.isBrutal -> c.brutalBorder
                c.isIpod -> c.ipodWheelBorder
                else -> Color(0x2EFFFFFF)
            }
            val outerMod = if (c.isBrutal) Modifier.brutalHardShadow(2.6.dp, barR, c.brutalShadow) else Modifier

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .then(outerMod)
                    .clip(barShape)
                    .background(barBg)
                    .border(BorderStroke(if (c.isBrutal) 1.8.dp else 1.dp, barBorder), barShape)
                    .padding(start = 14.dp, end = 8.dp, top = 7.dp, bottom = 7.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    imageVector = if (lyricMode) Icons.Rounded.FormatQuote else Icons.Rounded.Search,
                    contentDescription = null,
                    tint = if (lyricMode) c.uiAccentText else c.textMuted,
                    modifier = Modifier.size(20.dp)
                )
                Spacer(Modifier.width(10.dp))
                Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
                    if (query.isEmpty()) {
                        Text(
                            text = if (lyricMode) "Ketik potongan lirik yang terngiang..." else "Cari lagu, artis, atau album...",
                            color = c.textMuted,
                            fontSize = 13.8.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    BasicTextField(
                        value = query,
                        onValueChange = ::onQueryChanged,
                        singleLine = true,
                        textStyle = TextStyle(
                            color = c.textPrimary,
                            fontFamily = PlusJakartaSans,
                            fontSize = 14.5.sp,
                            fontWeight = FontWeight.SemiBold
                        ),
                        cursorBrush = SolidColor(c.uiAccent),
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                        keyboardActions = KeyboardActions(onSearch = { executeSearch(query) }),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                if (query.isNotEmpty()) {
                    IconButton(onClick = { onQueryChanged("") }, modifier = Modifier.size(32.dp)) {
                        Icon(Icons.Rounded.Cancel, contentDescription = "Hapus", tint = c.textMuted, modifier = Modifier.size(18.dp))
                    }
                }
                // Translucent white mic button on dark themes matching Flutter search_screen.dart:1219-1246
                val micBg = if (c.isLightCanvas) c.subtleFill else Color(0x1FFFFFFF)
                val micRim = if (c.isLightCanvas) c.divider else Color(0x38FFFFFF)
                val micFg = if (c.isLightCanvas) c.textPrimary else Color.White
                Box(
                    modifier = Modifier
                        .size(34.dp)
                        .clip(CircleShape)
                        .background(micBg)
                        .border(0.9.dp, micRim, CircleShape)
                        .clickable(onClick = ::onTapVoice),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Mic, contentDescription = "Cari suara", tint = micFg, modifier = Modifier.size(18.dp))
                }
            }
        }

        // 3. Mode Switcher (Lagu & Artis vs Cari via Lirik)
        item(key = "mode_pills") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                ZunifyPillButton(
                    label = "Lagu & Artis",
                    icon = Icons.Rounded.MusicNote,
                    active = !lyricMode,
                    onClick = {
                        lyricMode = false
                        if (query.isNotBlank()) executeSearch(query, asLyric = false)
                    }
                )
                ZunifyPillButton(
                    label = "Cari via Lirik",
                    icon = Icons.Rounded.FormatQuote,
                    active = lyricMode,
                    onClick = {
                        lyricMode = true
                        if (query.isNotBlank()) executeSearch(query, asLyric = true)
                    }
                )
            }
        }

        if (isSearching) {
            item(key = "searching") {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(vertical = 48.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    CircularProgressIndicator(color = c.uiAccent, strokeWidth = 2.6.dp, modifier = Modifier.size(30.dp))
                    Spacer(Modifier.height(10.dp))
                    Text(
                        text = if (lyricMode) "Mencocokkan potongan lirik..." else "Mencari lagu...",
                        color = c.textMuted,
                        fontSize = 12.5.sp
                    )
                }
            }
            return@LazyColumn
        }

        // 4. Autocomplete Suggestions with Accent Highlighted Substring
        if (suggestions.isNotEmpty() && songResults.isEmpty() && lyricResults.isEmpty()) {
            items(suggestions, key = { "sug_$it" }) { sug ->
                val highlighted = remember(sug, query, c.uiAccentText, c.textPrimary) {
                    buildAnnotatedString {
                        val idx = sug.indexOf(query.trim(), ignoreCase = true)
                        if (idx >= 0 && query.isNotBlank()) {
                            append(sug.substring(0, idx))
                            withStyle(SpanStyle(color = c.uiAccentText, fontWeight = FontWeight.ExtraBold)) {
                                append(sug.substring(idx, idx + query.trim().length))
                            }
                            append(sug.substring(idx + query.trim().length))
                        } else {
                            append(sug)
                        }
                    }
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { executeSearch(sug) }
                        .padding(horizontal = 20.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(Icons.Rounded.Search, null, tint = c.textMuted, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(12.dp))
                    Text(
                        text = highlighted,
                        color = c.textPrimary,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.weight(1f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Icon(
                        imageVector = Icons.Rounded.NorthWest,
                        contentDescription = null,
                        tint = c.textMuted,
                        modifier = Modifier
                            .size(18.dp)
                            .clickable { query = sug }
                    )
                }
            }
            return@LazyColumn
        }

        // 5A. Lyric Search Results
        if (lyricMode && lyricResults.isNotEmpty()) {
            items(lyricResults, key = { "lyr_${it.first.videoId}" }) { (song, quote) ->
                ZunifySurface(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 5.dp),
                    cornerRadius = 16.dp,
                    paddingHorizontal = 10.dp,
                    paddingVertical = 10.dp,
                    onClick = { app.playback.playSong(song, lyricResults.map { it.first }, "Hasil Cari Lirik") }
                ) {
                    Column {
                        ZunifySongRow(
                            song = song,
                            isCurrent = pb.currentSong?.videoId == song.videoId,
                            isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                            isFavorite = lib.isFavorite(song.videoId),
                            isDownloaded = lib.isDownloaded(song.videoId),
                            downloadProgress = lib.activeDownloads[song.videoId],
                            onClick = { app.playback.playSong(song, lyricResults.map { it.first }, "Hasil Cari Lirik") },
                            onMoreClick = { onOpenSongActions(song) }
                        )
                        Spacer(Modifier.height(6.dp))
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(c.uiAccent.copy(alpha = 0.12f))
                                .padding(horizontal = 10.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.FormatQuote, null, tint = c.uiAccentText, modifier = Modifier.size(15.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = "“$quote”",
                                color = c.textSecondary,
                                fontSize = 12.sp,
                                fontStyle = FontStyle.Italic,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }
                }
            }
            return@LazyColumn
        }

        // 5B. Standard Song Results (+ Verified Matched Artist Card)
        if (songResults.isNotEmpty()) {
            matchedArtist?.let { art ->
                item(key = "matched_artist") {
                    ZunifySurface(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp, vertical = 6.dp),
                        cornerRadius = 18.dp,
                        onClick = { onOpenArtist(art.name, art.browseId) }
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(
                                modifier = Modifier
                                    .size(54.dp)
                                    .clip(CircleShape)
                                    .background(c.subtleFill)
                            ) {
                                if (art.avatarUrl.isNotBlank()) {
                                    AsyncImage(
                                        model = art.avatarUrl,
                                        contentDescription = art.name,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                            }
                            Spacer(Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text("ARTIS", color = c.uiAccentText, fontSize = 10.sp, fontWeight = FontWeight.Black, letterSpacing = 1.sp)
                                Text(art.name, color = c.textPrimary, fontSize = 16.sp, fontWeight = FontWeight.ExtraBold)
                                Text(art.subtitle, color = c.textMuted, fontSize = 11.5.sp)
                            }
                            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.textMuted)
                        }
                    }
                }
            }
            items(songResults, key = { "res_${it.videoId}" }) { song ->
                ZunifySongRow(
                    song = song,
                    isCurrent = pb.currentSong?.videoId == song.videoId,
                    isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                    isFavorite = lib.isFavorite(song.videoId),
                    isDownloaded = lib.isDownloaded(song.videoId),
                    downloadProgress = lib.activeDownloads[song.videoId],
                    onClick = { app.playback.playSong(song, emptyList(), "Pencarian") },
                    onMoreClick = { onOpenSongActions(song) },
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)
                )
            }
            return@LazyColumn
        }

        // Empty State when searched with 0 results
        if (query.isNotBlank() && !isSearching) {
            item(key = "empty_search") {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 48.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        text = if (lyricMode) "Lirik tidak ditemukan" else "Lagu tidak ditemukan",
                        color = c.textPrimary,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = "Coba kata kunci lain atau ketik potongan lirik yang lebih spesifik.",
                        color = c.textMuted,
                        fontSize = 12.5.sp,
                        textAlign = TextAlign.Center
                    )
                }
            }
            return@LazyColumn
        }

        // 6. Idle Discovery: Search History Capsules (185dp max clamp + iPod Dark Mode safe!)
        if (lib.searchHistory.isNotEmpty()) {
            item(key = "history_section") {
                val visibleHistory = if (showAllHistory) lib.searchHistory else lib.searchHistory.take(6)
                Column(modifier = Modifier.padding(horizontal = 20.dp, vertical = 6.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = "Terakhir Dicari",
                            color = c.textPrimary,
                            fontSize = 15.5.sp,
                            fontWeight = FontWeight.ExtraBold,
                            modifier = Modifier.weight(1f)
                        )
                        Text(
                            text = "Hapus Semua",
                            color = c.uiAccentText,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(if (c.isBrutal) 11.dp else 8.dp))
                                .clickable { app.library.clearSearchHistory() }
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                    }
                    Spacer(Modifier.height(8.dp))
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        visibleHistory.forEach { h ->
                            HistoryCapsule(
                                text = h,
                                onTap = { executeSearch(h) },
                                onRemove = { app.library.removeSearchHistory(h) }
                            )
                        }
                        if (!showAllHistory && lib.searchHistory.size > 6) {
                            HistoryCapsule(
                                text = "+${lib.searchHistory.size - 6} lainnya",
                                onTap = { showAllHistory = true },
                                onRemove = null
                            )
                        }
                    }
                }
            }
        }

        // 7. Mood & Genre 2-Column Grid (Exact 8 Flutter Cards with prism bloom / brutal watermark!)
        item(key = "mood_header") {
            Text(
                text = "Jelajahi Mood & Genre",
                color = c.textPrimary,
                fontSize = 16.5.sp,
                fontWeight = FontWeight.ExtraBold,
                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 10.dp)
            )
        }
        items(MOOD_CATEGORIES.chunked(2), key = { it.first().title }) { pair ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 5.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                pair.forEach { cat ->
                    MoodCategoryCard(
                        cat = cat,
                        onClick = {
                            lyricMode = false
                            executeSearch(cat.query, asLyric = false)
                        },
                        modifier = Modifier.weight(1f)
                    )
                }
                if (pair.size == 1) Spacer(Modifier.weight(1f))
            }
        }

        // 8. Popular Searches Ranked
        item(key = "popular_searches") {
            Column(modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 20.dp)) {
                Text(
                    text = "Paling Banyak Dicari",
                    color = c.textPrimary,
                    fontSize = 16.5.sp,
                    fontWeight = FontWeight.ExtraBold
                )
                Spacer(Modifier.height(8.dp))
                POPULAR_SEARCHES.forEachIndexed { idx, term ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .clickable {
                                lyricMode = false
                                executeSearch(term, asLyric = false)
                            }
                            .padding(vertical = 10.dp, horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = (idx + 1).toString().padStart(2, '0'),
                            color = if (idx < 3) c.uiAccentText else c.textMuted,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Black,
                            modifier = Modifier.width(28.dp)
                        )
                        Text(
                            text = term,
                            color = c.textPrimary,
                            fontSize = 13.8.sp,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.weight(1f),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.textMuted, modifier = Modifier.size(18.dp))
                    }
                    if (idx < POPULAR_SEARCHES.lastIndex) {
                        HorizontalDivider(color = c.divider.copy(alpha = 0.55f), thickness = 0.6.dp, modifier = Modifier.padding(start = 34.dp))
                    }
                }
            }
        }
    }

    if (showVoiceSheet) {
        VoiceSearchBottomSheet(
            app = app,
            onDismiss = { showVoiceSheet = false },
            onResult = { spoken ->
                showVoiceSheet = false
                executeSearch(spoken, asLyric = lyricMode)
            }
        )
    }

    if (showImportSheet) {
        ImportSpotifySheet(
            onDismiss = { showImportSheet = false },
            onImport = { u, cb -> app.library.importSpotifyPlaylist(u, cb) }
        )
    }
}

@Composable
private fun HistoryCapsule(
    text: String,
    onTap: () -> Unit,
    onRemove: (() -> Unit)?
) {
    val c = LocalZunifyColors.current
    val r = if (c.isBrutal) 11.dp else 99.dp
    val shape = RoundedCornerShape(r)
    val bg = when {
        c.isIpod && !c.isLightCanvas -> Color(0xFF1A1E28)
        c.isIpod -> Color(0xFFF3F6FA)
        c.isBrutal -> c.cardBg
        else -> c.subtleFill
    }
    val borderCol = when {
        c.isBrutal -> c.brutalBorder
        c.isIpod -> c.ipodWheelBorder
        else -> c.divider
    }
    val outer = if (c.isBrutal) Modifier.brutalHardShadow(2.dp, r, c.brutalShadow) else Modifier

    Row(
        modifier = outer
            .clip(shape)
            .background(bg)
            .border(BorderStroke(if (c.isBrutal) 1.5.dp else 0.9.dp, borderCol), shape)
            .clickable(onClick = onTap)
            .padding(start = 11.dp, end = if (onRemove != null) 6.dp else 11.dp, top = 7.dp, bottom = 7.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(Icons.Rounded.History, null, tint = c.textMuted, modifier = Modifier.size(13.dp))
        Spacer(Modifier.width(6.dp))
        Text(
            text = text,
            color = c.textPrimary,
            fontSize = 12.2.sp,
            fontWeight = FontWeight.SemiBold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.widthIn(max = 185.dp)
        )
        if (onRemove != null) {
            Spacer(Modifier.width(4.dp))
            Box(
                modifier = Modifier
                    .size(20.dp)
                    .clip(CircleShape)
                    .clickable(onClick = onRemove),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Rounded.Close, contentDescription = "Hapus riwayat", tint = c.textMuted, modifier = Modifier.size(12.dp))
            }
        }
    }
}

@Composable
private fun MoodCategoryCard(
    cat: MoodGenre,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    val accent = Color(cat.accentHex)
    val r = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> 14.dp
        UiThemeMode.CLASSIC_IPOD -> 14.dp
        UiThemeMode.LIQUID_GLASS -> 18.dp
    }
    val shape = RoundedCornerShape(r)
    val cardHeight = if (c.isBrutal) 80.dp else 68.dp

    val bg = when {
        c.isBrutal -> Brush.linearGradient(listOf(accent.copy(alpha = 0.24f), c.cardBg))
        c.isIpod && !c.isLightCanvas -> Brush.verticalGradient(listOf(Color(0xFF1D222E), Color(0xFF151922)))
        c.isIpod -> Brush.verticalGradient(listOf(Color(0xFFFFFFFF), Color(0xFFECEFF4)))
        else -> Brush.linearGradient(listOf(accent.copy(alpha = 0.24f), Color(0xCC111626)))
    }
    val borderCol = when {
        c.isBrutal -> c.brutalBorder
        c.isIpod -> c.ipodWheelBorder
        else -> accent.copy(alpha = 0.34f)
    }
    val outer = if (c.isBrutal) Modifier.brutalHardShadow(3.dp, r, c.brutalShadow) else Modifier

    Box(
        modifier = modifier
            .height(cardHeight)
            .then(outer)
            .clip(shape)
            .background(bg)
            .then(if (c.isLiquid) Modifier.liquidOpticalRim(r, c.oledDarkMode) else Modifier.border(BorderStroke(if (c.isBrutal) 1.9.dp else 1.dp, borderCol), shape))
            .clickable(onClick = onClick)
    ) {
        // Liquid Glass radial prism bloom behind icon badge
        if (c.isLiquid) {
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .background(
                        Brush.radialGradient(
                            colors = listOf(accent.copy(alpha = 0.28f), Color.Transparent),
                            center = Offset(48f, 90f),
                            radius = 150f
                        )
                    )
            )
        }
        // Neo-Brutalism signature rotated watermark icon at bottom-right!
        if (c.isBrutal) {
            Icon(
                imageVector = cat.icon,
                contentDescription = null,
                tint = accent.copy(alpha = if (c.isLightCanvas) 0.20f else 0.16f),
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .size(56.dp)
                    .rotate(-13f)
            )
        }
        Row(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(accent.copy(alpha = if (c.isLightCanvas) 0.18f else 0.24f)),
                contentAlignment = Alignment.Center
            ) {
                Icon(cat.icon, contentDescription = null, tint = accent, modifier = Modifier.size(19.dp))
            }
            Spacer(Modifier.width(9.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = cat.title,
                    color = c.textPrimary,
                    fontSize = 12.8.sp,
                    fontWeight = FontWeight.ExtraBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = cat.subtitle,
                    color = c.textMuted,
                    fontSize = 10.5.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (!c.isBrutal) {
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                    contentDescription = null,
                    tint = c.textMuted,
                    modifier = Modifier.size(16.dp)
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun VoiceSearchBottomSheet(
    app: ZunifyApp,
    onDismiss: () -> Unit,
    onResult: (String) -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    val voice by app.voiceSearch.state.collectAsState()
    var lang by remember { mutableStateOf("auto") }

    LaunchedEffect(lang) {
        app.voiceSearch.start(lang, ctx)
    }
    LaunchedEffect(voice.finalResult) {
        val r = voice.finalResult
        if (!r.isNullOrBlank()) {
            app.voiceSearch.consumeResult()
            onResult(r)
        }
    }
    DisposableEffect(Unit) {
        onDispose { app.voiceSearch.stop() }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = c.sheetBg
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .padding(bottom = 30.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            // Header row matching Flutter search_screen.dart:774-820
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Rounded.GraphicEq, null, tint = c.uiAccentText, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Text(
                    "Pencarian Suara",
                    color = c.textPrimary,
                    fontSize = 17.sp,
                    fontWeight = FontWeight.Black,
                    modifier = Modifier.weight(1f)
                )
                ZunifyIconButton(icon = Icons.Rounded.Close, onClick = onDismiss, size = 32.dp, iconSize = 16.dp)
            }
            Spacer(Modifier.height(12.dp))
            // All 5 language chips: Otomatis, ID, EN, JP, KR
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf("auto" to "Otomatis", "id-ID" to "ID", "en-US" to "EN", "ja-JP" to "JP", "ko-KR" to "KR").forEach { (code, lbl) ->
                    ZunifyPillButton(label = lbl, active = lang == code, onClick = { lang = code })
                }
            }
            Spacer(Modifier.height(22.dp))

            // 9-Bar Live RMS Soundwave Visualizer (fixed-height Box -> ZERO layout jitter!)
            val rmsNorm = (voice.rmsDb / 10f).coerceIn(0f, 1f)
            val weights = listOf(0.32f, 0.56f, 0.80f, 0.96f, 1.0f, 0.96f, 0.80f, 0.56f, 0.32f)
            Row(
                modifier = Modifier.height(44.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                weights.forEachIndexed { idx, w ->
                    val targetH = if (voice.isListening) {
                        10f + (32f * w * (0.28f + rmsNorm * 0.72f))
                    } else 8f
                    val animH by animateFloatAsState(targetH, tween(90 + idx * 12), label = "rms_$idx")
                    Box(
                        modifier = Modifier
                            .width(5.dp)
                            .height(animH.dp)
                            .clip(RoundedCornerShape(99.dp))
                            .background(
                                Brush.verticalGradient(listOf(c.uiAccent, c.secondaryAccent))
                            )
                    )
                }
            }

            Spacer(Modifier.height(18.dp))

            // Fixed 96dp container so pulse ring NEVER causes vertical layout jitter!
            val ringScale by animateFloatAsState(
                if (voice.isListening) 1f + rmsNorm * 0.24f else 1f,
                tween(100),
                label = "mic_ring"
            )
            Box(modifier = Modifier.size(96.dp), contentAlignment = Alignment.Center) {
                Box(
                    modifier = Modifier
                        .size((72f * ringScale).dp)
                        .clip(CircleShape)
                        .background(c.uiAccent.copy(alpha = 0.20f))
                )
                Box(
                    modifier = Modifier
                        .size(66.dp)
                        .clip(CircleShape)
                        .background(c.uiAccent)
                        .clickable {
                            if (voice.isListening && voice.partialText.isNotBlank()) {
                                app.voiceSearch.submitCurrentOrStop()
                            } else {
                                app.voiceSearch.start(lang, ctx)
                            }
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Mic, contentDescription = null, tint = c.onAccent, modifier = Modifier.size(30.dp))
                }
            }

            Spacer(Modifier.height(16.dp))
            Text(
                text = when {
                    voice.errorMessage != null -> voice.errorMessage!!
                    voice.partialText.isNotBlank() -> voice.partialText
                    voice.isProcessing -> "Memproses suara..."
                    else -> "Mendengarkan... ucapkan judul lagu atau lirik"
                },
                color = if (voice.partialText.isNotBlank()) c.textPrimary else c.textSecondary,
                fontSize = if (voice.partialText.isNotBlank()) 17.sp else 13.5.sp,
                fontWeight = if (voice.partialText.isNotBlank()) FontWeight.ExtraBold else FontWeight.SemiBold,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "Mendukung judul Indonesia, Inggris, Jepang & Korea",
                color = c.textMuted,
                fontSize = 11.2.sp,
                textAlign = TextAlign.Center
            )
        }
    }
}
