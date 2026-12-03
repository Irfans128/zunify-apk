package com.fannz.zunify.ui.screens

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FormatQuote
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.LocalFireDepartment
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.NorthWest
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.WbTwilight
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.ArtistSummary
import com.fannz.zunify.model.Song
import com.fannz.zunify.ui.components.ImportSpotifySheet
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifySurface
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private data class MoodCategory(
    val title: String,
    val subtitle: String,
    val query: String,
    val color: Color,
    val icon: ImageVector
)

private val MOOD_CATEGORIES = listOf(
    MoodCategory("Pop Indonesia", "Hits Tanah Air", "Lagu Pop Indonesia Hits", Color(0xFF10B981), Icons.Rounded.MusicNote),
    MoodCategory("Hits Global", "Chart Dunia", "Top Global Hits", Color(0xFF6366F1), Icons.Rounded.Public),
    MoodCategory("Indie & Senja", "Syahdu & Santai", "Lagu Indie Indonesia Senja", Color(0xFFF59E0B), Icons.Rounded.WbTwilight),
    MoodCategory("R&B & Chill", "Groove Malam", "R&B Chill Vibes", Color(0xFFEC4899), Icons.Rounded.NightsStay),
    MoodCategory("Galau Malam", "Lirik Menyentuh", "Lagu Galau Indonesia Terbaik", Color(0xFFF43F5E), Icons.Rounded.Favorite),
    MoodCategory("J-Pop & Anime", "Hits Jepang", "J-Pop Anime Hits", Color(0xFF0EA5E9), Icons.Rounded.LocalFireDepartment),
    MoodCategory("K-Pop Hits", "Populer Korea", "K-Pop Top Hits", Color(0xFFA855F7), Icons.Rounded.MusicNote),
    MoodCategory("Fokus & Lo-Fi", "Belajar & Kerja", "Lo-Fi Study Chill Beats", Color(0xFF14B8A6), Icons.Rounded.Headphones)
)

private val POPULAR_SEARCHES = listOf(
    Triple("Untungnya, Hidup Harus Tetap Berjalan", "Bernadya", "Bernadya Untungnya Hidup Harus Tetap Berjalan"),
    Triple("Evaluasi", "Hindia", "Hindia Evaluasi"),
    Triple("Hati-Hati di Jalan", "Tulus", "Tulus Hati-Hati di Jalan"),
    Triple("One Dance", "Drake", "Drake One Dance"),
    Triple("Dan...", "Sheila On 7", "Sheila On 7 Dan"),
    Triple("Die For You", "The Weeknd", "The Weeknd Die For You")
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
    val focus = LocalFocusManager.current
    val scope = rememberCoroutineScope()
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()

    var query by remember { mutableStateOf("") }
    var lyricMode by remember { mutableStateOf(false) }
    var isSearching by remember { mutableStateOf(false) }
    var showingSuggestions by remember { mutableStateOf(false) }
    var suggestions by remember { mutableStateOf<List<String>>(emptyList()) }
    var results by remember { mutableStateOf<List<Song>>(emptyList()) }
    var lyricSnippets by remember { mutableStateOf<Map<String, String>>(emptyMap()) }
    var matchedArtist by remember { mutableStateOf<ArtistSummary?>(null) }
    var expandHistory by remember { mutableStateOf(false) }
    var showImportSheet by remember { mutableStateOf(false) }
    var showVoiceSheet by remember { mutableStateOf(false) }

    fun performSearch(raw: String, allowArtistCard: Boolean = true) {
        val q = raw.trim()
        if (q.isEmpty()) return
        focus.clearFocus()
        query = q
        showingSuggestions = false
        suggestions = emptyList()
        isSearching = true
        app.library.addSearchHistory(q)

        scope.launch {
            if (lyricMode) {
                matchedArtist = null
                val pairs = app.ytMusic.searchSongsByLyrics(q)
                results = pairs.map { it.first }
                lyricSnippets = pairs.associate { it.first.videoId to it.second }
            } else {
                lyricSnippets = emptyMap()
                val songs = app.ytMusic.searchSongs(q, 24)
                val artist = if (allowArtistCard) {
                    app.ytMusic.searchArtists(q, 2).firstOrNull {
                        it.name.equals(q, true) || it.name.lowercase().contains(q.lowercase())
                    }
                } else null
                matchedArtist = artist
                results = songs
            }
            isSearching = false
        }
    }

    val micPermLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted) showVoiceSheet = true
    }

    LaunchedEffect(query, lyricMode) {
        val q = query.trim()
        if (q.isEmpty()) {
            showingSuggestions = false
            suggestions = emptyList()
            results = emptyList()
            matchedArtist = null
            lyricSnippets = emptyMap()
            return@LaunchedEffect
        }
        if (lyricMode || !showingSuggestions) return@LaunchedEffect
        delay(240L)
        suggestions = app.ytMusic.getSuggestions(q)
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding()
            .padding(horizontal = 18.dp)
    ) {
        Spacer(Modifier.height(12.dp))
        // Header Row
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "Cari",
                color = c.textPrimary,
                fontSize = 28.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = (-0.8).sp,
                modifier = Modifier.weight(1f)
            )
            ZunifyPillButton(
                label = "Import",
                icon = Icons.Rounded.AddLink,
                active = true,
                onClick = { showImportSheet = true }
            )
        }
        Spacer(Modifier.height(12.dp))

        // Crisp Lightweight Search Capsule (Zero BackdropFilter scroll jank, 100% iPod Dark-safe)
        ZunifySurface(
            cornerRadius = if (c.isBrutal) 14.dp else 24.dp,
            paddingHorizontal = 12.dp,
            paddingVertical = 6.dp,
            modifier = Modifier.fillMaxWidth()
        ) {
            Row(
                modifier = Modifier.fillMaxWidth().height(36.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    imageVector = if (lyricMode) Icons.Rounded.Lyrics else Icons.Rounded.Search,
                    contentDescription = null,
                    tint = if (lyricMode) c.uiAccentText else c.textMuted,
                    modifier = Modifier.size(20.dp)
                )
                Spacer(Modifier.width(10.dp))
                Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
                    if (query.isEmpty()) {
                        Text(
                            text = if (lyricMode) "Ketik potongan lirik..." else "Lagu, artis, atau album...",
                            color = c.textMuted,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Medium
                        )
                    }
                    BasicTextField(
                        value = query,
                        onValueChange = {
                            query = it
                            showingSuggestions = !lyricMode && it.isNotBlank()
                        },
                        singleLine = true,
                        textStyle = TextStyle(
                            color = c.textPrimary,
                            fontSize = 14.5.sp,
                            fontWeight = FontWeight.SemiBold
                        ),
                        cursorBrush = SolidColor(c.uiAccent),
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                        keyboardActions = KeyboardActions(onSearch = { performSearch(query) }),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                if (query.isNotEmpty()) {
                    Icon(
                        imageVector = Icons.Rounded.Cancel,
                        contentDescription = "Hapus",
                        tint = c.textMuted,
                        modifier = Modifier
                            .size(20.dp)
                            .clickable {
                                query = ""
                                results = emptyList()
                                matchedArtist = null
                                lyricSnippets = emptyMap()
                                suggestions = emptyList()
                                showingSuggestions = false
                            }
                    )
                    Spacer(Modifier.width(8.dp))
                }
                // Voice Search Button
                Box(
                    modifier = Modifier
                        .size(34.dp)
                        .clip(CircleShape)
                        .background(if (c.isBrutal) c.accent else c.uiAccent.copy(alpha = 0.16f))
                        .clickable {
                            val hasPerm = ContextCompat.checkSelfPermission(
                                ctx, Manifest.permission.RECORD_AUDIO
                            ) == PackageManager.PERMISSION_GRANTED
                            if (hasPerm) showVoiceSheet = true
                            else micPermLauncher.launch(Manifest.permission.RECORD_AUDIO)
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Mic,
                        contentDescription = "Cari suara",
                        tint = if (c.isBrutal) c.onAccent else c.uiAccentText,
                        modifier = Modifier.size(18.dp)
                    )
                }
            }
        }
        Spacer(Modifier.height(10.dp))

        // Search Mode Switcher: Lagu & Artis vs Cari via Lirik
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            ZunifyPillButton(
                label = "Lagu & Artis",
                icon = Icons.Rounded.MusicNote,
                active = !lyricMode,
                activeColor = if (c.isIpod) Color(0xFF2563EB) else c.accent,
                onClick = {
                    if (lyricMode) {
                        lyricMode = false
                        lyricSnippets = emptyMap()
                        if (query.isNotBlank()) performSearch(query)
                    }
                }
            )
            ZunifyPillButton(
                label = "Cari via Lirik",
                icon = Icons.Rounded.Lyrics,
                active = lyricMode,
                activeColor = if (c.isIpod) Color(0xFF2563EB) else c.accent,
                onClick = {
                    if (!lyricMode) {
                        lyricMode = true
                        showingSuggestions = false
                        suggestions = emptyList()
                        if (query.isNotBlank()) performSearch(query)
                    }
                }
            )
        }
        Spacer(Modifier.height(12.dp))

        // Main Area
        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
            when {
                isSearching -> {
                    CircularProgressIndicator(
                        color = c.uiAccent,
                        modifier = Modifier.align(Alignment.Center)
                    )
                }

                showingSuggestions && suggestions.isNotEmpty() -> {
                    LazyColumn(contentPadding = PaddingValues(bottom = 176.dp)) {
                        items(suggestions) { sug ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(10.dp))
                                    .clickable { performSearch(sug) }
                                    .padding(horizontal = 4.dp, vertical = 11.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Rounded.Search, null, tint = c.uiAccentText, modifier = Modifier.size(18.dp))
                                Spacer(Modifier.width(12.dp))
                                Text(
                                    text = sug,
                                    color = c.textPrimary,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                                Icon(
                                    imageVector = Icons.Rounded.NorthWest,
                                    contentDescription = null,
                                    tint = c.textMuted,
                                    modifier = Modifier
                                        .size(18.dp)
                                        .clickable {
                                            query = sug
                                            showingSuggestions = true
                                        }
                                )
                            }
                        }
                    }
                }

                results.isNotEmpty() -> {
                    LazyColumn(contentPadding = PaddingValues(bottom = 176.dp)) {
                        matchedArtist?.let { artist ->
                            item(key = "matched_artist") {
                                ZunifySurface(
                                    cornerRadius = 18.dp,
                                    tint = c.uiAccent,
                                    onClick = { onOpenArtist(artist.name, artist.browseId) },
                                    modifier = Modifier.fillMaxWidth().padding(bottom = 12.dp)
                                ) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Box(
                                            modifier = Modifier.size(50.dp).clip(CircleShape).background(c.subtleFill),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Icon(Icons.Rounded.Person, null, tint = c.uiAccentText)
                                            if (artist.avatarUrl.isNotBlank()) {
                                                AsyncImage(
                                                    model = artist.avatarUrl,
                                                    contentDescription = artist.name,
                                                    contentScale = ContentScale.Crop,
                                                    modifier = Modifier.matchParentSize()
                                                )
                                            }
                                        }
                                        Spacer(Modifier.width(12.dp))
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(artist.name, color = c.textPrimary, fontSize = 16.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                            Text(artist.subtitle, color = c.uiAccentText, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                        }
                                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.uiAccentText)
                                    }
                                }
                            }
                        }

                        items(results, key = { "res_${it.videoId}" }) { song ->
                            Column {
                                ZunifySongRow(
                                    song = song,
                                    isCurrent = pb.currentSong?.videoId == song.videoId,
                                    isFavorite = lib.isFavorite(song.videoId),
                                    isDownloaded = lib.isDownloaded(song.videoId),
                                    downloadProgress = lib.activeDownloads[song.videoId],
                                    onClick = { app.playback.playSong(song, emptyList(), "Radio ${song.title}") },
                                    onMoreClick = { onOpenSongActions(song) }
                                )
                                lyricSnippets[song.videoId]?.let { quote ->
                                    Row(
                                        modifier = Modifier
                                            .padding(start = 60.dp, end = 8.dp, bottom = 8.dp)
                                            .clip(RoundedCornerShape(10.dp))
                                            .background(c.uiAccent.copy(alpha = 0.14f))
                                            .border(0.8.dp, c.uiAccent.copy(alpha = 0.36f), RoundedCornerShape(10.dp))
                                            .padding(horizontal = 10.dp, vertical = 5.dp),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Icon(Icons.Rounded.FormatQuote, null, tint = c.uiAccentText, modifier = Modifier.size(14.dp))
                                        Spacer(Modifier.width(5.dp))
                                        Text(
                                            text = "“$quote”",
                                            color = c.textSecondary,
                                            fontSize = 11.2.sp,
                                            fontWeight = FontWeight.Bold,
                                            fontStyle = FontStyle.Italic,
                                            maxLines = 2,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                    }
                                }
                            }
                        }
                    }
                }

                else -> {
                    // Browse: History Capsules (100% iPod Dark-safe!) + Mood Grid + Popular Ranked
                    LazyColumn(contentPadding = PaddingValues(bottom = 176.dp)) {
                        if (lib.searchHistory.isNotEmpty()) {
                            item(key = "history") {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text("Terakhir Dicari", color = c.textPrimary, fontSize = 16.sp, fontWeight = FontWeight.ExtraBold)
                                    Spacer(Modifier.width(7.dp))
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(99.dp))
                                            .background(c.subtleFill)
                                            .border(0.8.dp, c.divider, RoundedCornerShape(99.dp))
                                            .padding(horizontal = 7.dp, vertical = 2.dp)
                                    ) {
                                        Text("${lib.searchHistory.size}", color = c.textMuted, fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold)
                                    }
                                    Spacer(Modifier.weight(1f))
                                    Text(
                                        text = "Hapus Semua",
                                        color = c.uiAccentText,
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(99.dp))
                                            .background(c.uiAccent.copy(alpha = 0.14f))
                                            .border(0.8.dp, c.uiAccent.copy(alpha = 0.36f), RoundedCornerShape(99.dp))
                                            .clickable { app.library.clearSearchHistory() }
                                            .padding(horizontal = 10.dp, vertical = 4.dp)
                                    )
                                }
                                Spacer(Modifier.height(10.dp))
                                val visible = if (expandHistory) lib.searchHistory else lib.searchHistory.take(8)
                                val hidden = lib.searchHistory.size - visible.size
                                FlowRow(
                                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    visible.forEach { hq ->
                                        HistoryCapsule(
                                            text = hq,
                                            onTap = { performSearch(hq) },
                                            onRemove = { app.library.removeSearchHistory(hq) }
                                        )
                                    }
                                    if (lib.searchHistory.size > 8) {
                                        Text(
                                            text = if (expandHistory) "Ringkas" else "+$hidden lainnya",
                                            color = c.uiAccentText,
                                            fontSize = 11.8.sp,
                                            fontWeight = FontWeight.ExtraBold,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(99.dp))
                                                .background(c.uiAccent.copy(alpha = 0.14f))
                                                .border(0.9.dp, c.uiAccent.copy(alpha = 0.42f), RoundedCornerShape(99.dp))
                                                .clickable { expandHistory = !expandHistory }
                                                .padding(horizontal = 11.dp, vertical = 7.dp)
                                        )
                                    }
                                }
                                Spacer(Modifier.height(22.dp))
                            }
                        }

                        // Mood & Genre 2-Column Grid (100% iPod Dark-safe!)
                        item(key = "moods") {
                            Text("Jelajahi Mood & Genre", color = c.textPrimary, fontSize = 16.5.sp, fontWeight = FontWeight.ExtraBold)
                            Spacer(Modifier.height(11.dp))
                            MOOD_CATEGORIES.chunked(2).forEach { pair ->
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(bottom = 10.dp),
                                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    pair.forEach { cat ->
                                        MoodCategoryCard(
                                            cat = cat,
                                            onClick = { performSearch(cat.query, allowArtistCard = false) },
                                            modifier = Modifier.weight(1f)
                                        )
                                    }
                                }
                            }
                            Spacer(Modifier.height(16.dp))
                        }

                        // Populer Dicari
                        item(key = "popular_header") {
                            Text("Populer Dicari", color = c.textPrimary, fontSize = 16.5.sp, fontWeight = FontWeight.ExtraBold)
                            Spacer(Modifier.height(8.dp))
                        }
                        items(POPULAR_SEARCHES.withIndex().toList(), key = { it.value.third }) { (idx, entry) ->
                            val rank = (idx + 1).toString().padStart(2, '0')
                            val isTop3 = idx < 3
                            Column {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(10.dp))
                                        .clickable { performSearch(entry.third) }
                                        .padding(vertical = 10.dp, horizontal = 2.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text(
                                        text = rank,
                                        color = if (isTop3) c.uiAccentText else c.textMuted,
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.Black,
                                        modifier = Modifier.width(28.dp)
                                    )
                                    Spacer(Modifier.width(6.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(entry.first, color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                        Text(entry.second, color = c.textMuted, fontSize = 12.sp, fontWeight = FontWeight.Medium)
                                    }
                                    Icon(Icons.Rounded.NorthWest, null, tint = if (isTop3) c.uiAccentText else c.textMuted, modifier = Modifier.size(16.dp))
                                }
                                if (idx < POPULAR_SEARCHES.lastIndex) {
                                    HorizontalDivider(color = c.divider.copy(alpha = 0.55f), thickness = 0.6.dp, modifier = Modifier.padding(start = 34.dp))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showImportSheet) {
        ImportSpotifySheet(
            onDismiss = { showImportSheet = false },
            onImport = { u, cb -> app.library.importSpotifyPlaylist(u, cb) }
        )
    }

    if (showVoiceSheet) {
        VoiceSearchBottomSheet(
            app = app,
            onDismiss = { showVoiceSheet = false },
            onRecognized = { text ->
                showVoiceSheet = false
                performSearch(text)
            }
        )
    }
}

@Composable
private fun HistoryCapsule(
    text: String,
    onTap: () -> Unit,
    onRemove: () -> Unit
) {
    val c = LocalZunifyColors.current
    val shape = RoundedCornerShape(if (c.isBrutal) 11.dp else 99.dp)
    val bgMod = when {
        c.isBrutal -> Modifier.background(c.cardBg).border(1.6.dp, c.brutalBorder, shape)
        c.isIpod -> Modifier
            .background(Brush.verticalGradient(listOf(c.ipodCardTop, c.ipodCardBottom)))
            .border(1.dp, c.ipodWheelBorder, shape)
        else -> Modifier.background(c.subtleFill).border(0.9.dp, c.divider, shape)
    }

    Row(
        modifier = Modifier.clip(shape).then(bgMod),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Row(
            modifier = Modifier.clickable(onClick = onTap).padding(start = 11.dp, top = 7.dp, bottom = 7.dp, end = 7.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(
                Icons.Rounded.History,
                null,
                tint = if (c.isIpod) c.ipodAccent else c.textMuted,
                modifier = Modifier.size(14.dp)
            )
            Spacer(Modifier.width(6.dp))
            Text(
                text = text,
                color = c.textPrimary,
                fontSize = 12.2.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Box(modifier = Modifier.width(0.7.dp).height(14.dp).background(c.divider))
        Icon(
            Icons.Rounded.Close,
            contentDescription = "Hapus",
            tint = c.textMuted,
            modifier = Modifier
                .clickable(onClick = onRemove)
                .padding(start = 7.dp, end = 9.dp, top = 7.dp, bottom = 7.dp)
                .size(14.dp)
        )
    }
}

@Composable
private fun MoodCategoryCard(
    cat: MoodCategory,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalZunifyColors.current
    if (c.isBrutal) {
        val shape = RoundedCornerShape(13.dp)
        Box(
            modifier = modifier
                .height(74.dp)
                .clip(shape)
                .background(cat.color)
                .border(2.dp, c.brutalBorder, shape)
                .clickable(onClick = onClick)
                .padding(12.dp)
        ) {
            Column(verticalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxSize()) {
                Text(cat.title, color = Color.White, fontSize = 13.8.sp, fontWeight = FontWeight.Black, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(cat.subtitle, color = Color.White.copy(alpha = 0.85f), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
            }
        }
        return
    }

    val shape = RoundedCornerShape(if (c.isIpod) 14.dp else 18.dp)
    val iconTint = if (c.isLightCanvas) cat.color else lerp(cat.color, Color.White, 0.30f)
    val bgMod = if (c.isIpod) {
        Modifier
            .background(Brush.verticalGradient(listOf(c.ipodCardTop, c.ipodCardBottom)))
            .border(1.dp, c.ipodWheelBorder, shape)
    } else {
        Modifier
            .background(cat.color.copy(alpha = if (c.oledDarkMode) 0.13f else 0.16f))
            .border(0.9.dp, iconTint.copy(alpha = 0.28f), shape)
    }

    Row(
        modifier = modifier
            .height(66.dp)
            .clip(shape)
            .then(bgMod)
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(36.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(cat.color.copy(alpha = if (c.isLightCanvas) 0.14f else 0.22f))
                .border(0.9.dp, iconTint.copy(alpha = 0.34f), RoundedCornerShape(10.dp)),
            contentAlignment = Alignment.Center
        ) {
            Icon(cat.icon, null, tint = iconTint, modifier = Modifier.size(18.dp))
        }
        Spacer(Modifier.width(9.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(cat.title, color = c.textPrimary, fontSize = 12.8.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(cat.subtitle, color = c.textMuted, fontSize = 10.4.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun VoiceSearchBottomSheet(
    app: ZunifyApp,
    onDismiss: () -> Unit,
    onRecognized: (String) -> Unit
) {
    val c = LocalZunifyColors.current
    val voice by app.voiceSearch.state.collectAsState()
    var lang by remember { mutableStateOf("auto") }

    LaunchedEffect(lang) {
        app.voiceSearch.start(lang)
    }
    LaunchedEffect(voice.finalResult) {
        voice.finalResult?.let { text ->
            app.voiceSearch.consumeResult()
            onRecognized(text)
        }
    }
    DisposableEffect(Unit) {
        onDispose { app.voiceSearch.stop() }
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = c.sheetBg) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 8.dp).padding(bottom = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text("Cari Lagu dengan Suara", color = c.textPrimary, fontSize = 17.5.sp, fontWeight = FontWeight.Black)
            Spacer(Modifier.height(10.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("auto" to "Auto", "id-ID" to "ID", "en-US" to "EN", "ja-JP" to "JP").forEach { (code, lbl) ->
                    ZunifyPillButton(label = lbl, active = lang == code, onClick = { lang = code })
                }
            }
            Spacer(Modifier.height(22.dp))
            val pulseScale = (1f + (voice.rmsDb / 24f)).coerceIn(1f, 1.32f)
            Box(
                modifier = Modifier
                    .size((76 * pulseScale).dp)
                    .clip(CircleShape)
                    .background(c.uiAccent.copy(alpha = 0.22f))
                    .clickable { app.voiceSearch.start(lang) },
                contentAlignment = Alignment.Center
            ) {
                Box(
                    modifier = Modifier.size(60.dp).clip(CircleShape).background(c.uiAccent),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Mic, null, tint = c.onAccent, modifier = Modifier.size(28.dp))
                }
            }
            Spacer(Modifier.height(16.dp))
            Text(
                text = when {
                    voice.errorMessage != null -> voice.errorMessage!!
                    voice.partialText.isNotBlank() -> "“${voice.partialText}”"
                    voice.isProcessing -> "Memproses suara..."
                    else -> "Ucapkan judul lagu, artis, atau potongan lirik..."
                },
                color = if (voice.errorMessage != null) Color(0xFFEF4444) else c.textSecondary,
                fontSize = 13.5.sp,
                fontWeight = FontWeight.SemiBold
            )
        }
    }
}
