package com.fannz.zunify.ui.screens

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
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
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.CloudOff
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material.icons.rounded.Wifi
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.ArtistSummary
import com.fannz.zunify.model.Song
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySectionHeader
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import java.util.Calendar

private data class HomeMoodTab(val label: String, val query: String?)

private val HOME_MOOD_TABS = listOf(
    HomeMoodTab("Untukmu", null),
    HomeMoodTab("Pop Indo", "Pop Indonesia Hits Terbaru"),
    HomeMoodTab("Barat", "Top Global Pop Hits 2025"),
    HomeMoodTab("Galau", "Lagu Galau Indonesia Terbaik"),
    HomeMoodTab("Chill", "Chill Acoustic R&B Indie"),
    HomeMoodTab("K-Pop", "K-Pop Hits Terbaru 2025"),
    HomeMoodTab("Anime", "J-Pop Anime Opening Hits"),
    HomeMoodTab("Workout", "Workout Gym Energy EDM Hits"),
    HomeMoodTab("Fokus", "Lo-Fi Study Focus Beats")
)

private data class HomeHeroCardData(
    val badge: String,
    val title: String,
    val subtitle: String,
    val artUrl: String,
    val primarySong: Song,
    val queue: List<Song>
)

private data class CachedMoodFeed(
    val forYouSongs: List<Song> = emptyList(),
    val popularSongs: List<Song> = emptyList(),
    val featuredArtists: List<ArtistSummary> = emptyList(),
    val tasteVersion: Int = -1
)

private object HomeFeedCache {
    val byMood = HashMap<String, CachedMoodFeed>()
}

/**
 * Pixel-faithful Flutter v3.0.0 HomeScreen:
 * - Editorial header with accent time-of-day kicker + 3 action buttons (Theme Studio, Wrapped/Rapot, Offline Mode)
 * - Typographic Mood Filter Tabs with animated underline
 * - Snapping 214dp HorizontalPager Hero Editorial Carousel + animated pill page indicators
 * - Artis Pilihanmu with subtitle, "Ubah" pill, 66dp accented circles & initials monogram fallback
 * - Racikan Untukmu 138x138 horizontal cover gallery with personalized subtitle
 * - Sedang Ramai / Lagu Senada vertical list + full Offline Vault Mode
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun HomeScreen(
    app: ZunifyApp,
    onOpenRapot: () -> Unit,
    onOpenThemeStudio: () -> Unit,
    onOpenTasteEditor: () -> Unit,
    onOpenArtist: (String, String?) -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    val recent by app.recentlyPlayed.collectAsState()
    val scope = rememberCoroutineScope()

    var selectedMoodIdx by remember { mutableIntStateOf(0) }
    val activeMood = HOME_MOOD_TABS[selectedMoodIdx]
    var feed by remember(selectedMoodIdx) {
        mutableStateOf(HomeFeedCache.byMood[activeMood.label] ?: CachedMoodFeed())
    }
    var loading by remember { mutableStateOf(feed.forYouSongs.isEmpty()) }

    suspend fun loadHome(mood: HomeMoodTab, force: Boolean = false) {
        val cached = HomeFeedCache.byMood[mood.label]
        if (!force && cached != null && cached.forYouSongs.isNotEmpty() &&
            (mood.query != null || cached.tasteVersion == lib.tasteVersion)
        ) {
            feed = cached
            loading = false
            return
        }
        loading = true
        runCatching {
            coroutineScope {
                val seedArtists = lib.tasteSeedArtists
                val topArtistNames = if (seedArtists.isNotEmpty()) {
                    seedArtists.map { it.name }.take(8)
                } else {
                    app.rapotDb.getTopArtists(30, 6).ifEmpty {
                        listOf("Hindia", "Tulus", "Nadin Amizah", "Bernadya", "The Weeknd", "Taylor Swift")
                    }
                }

                val forYouTask = async {
                    if (mood.query != null) {
                        app.ytMusic.searchSongs(mood.query, 14)
                    } else {
                        val picks = ArrayList<Song>()
                        val queries = topArtistNames.take(3)
                        val batches = queries.map { artist ->
                            async { app.ytMusic.searchSongs(artist, 5) }
                        }.awaitAll()
                        for (b in batches) picks.addAll(b)
                        if (picks.size < 8) picks.addAll(app.ytMusic.searchSongs("Lagu Pop Indonesia Hits Terbaru", 10))
                        picks.distinctBy { it.videoId }.take(14)
                    }
                }

                val popularTask = async {
                    val q = if (mood.query != null) "${mood.query} terbaik" else "Top Global Hits Indonesia Pop"
                    app.ytMusic.searchSongs(q, 12)
                }

                val artistsTask = async {
                    if (seedArtists.isNotEmpty()) {
                        seedArtists.take(10).map { seed ->
                            ArtistSummary(seed.name, seed.browseId, seed.thumbnailUrl, "Artis Pilihanmu")
                        }
                    } else {
                        topArtistNames.take(6).map { a ->
                            async {
                                app.ytMusic.searchArtists(a, 1).firstOrNull()
                                    ?: ArtistSummary(a, null, "", "Artis")
                            }
                        }.awaitAll()
                    }
                }

                val forYou = forYouTask.await()
                val popular = popularTask.await()
                val artists = artistsTask.await()

                val fresh = CachedMoodFeed(
                    forYouSongs = forYou,
                    popularSongs = popular,
                    featuredArtists = artists,
                    tasteVersion = lib.tasteVersion
                )
                HomeFeedCache.byMood[mood.label] = fresh
                feed = fresh
            }
        }
        loading = false
    }

    LaunchedEffect(selectedMoodIdx, lib.tasteVersion) {
        if (!pb.offlineMode) loadHome(activeMood, force = false)
    }

    // Build dynamic Hero cards (Card #1 ALWAYS tracks latest recentlyPlayed — never stale!)
    val heroCards = remember(recent.firstOrNull()?.videoId, feed.forYouSongs, feed.popularSongs, activeMood.label) {
        val list = ArrayList<HomeHeroCardData>()
        if (activeMood.query == null) {
            recent.firstOrNull()?.let { r ->
                list.add(
                    HomeHeroCardData(
                        badge = "LANJUTKAN DENGAR",
                        title = r.title,
                        subtitle = r.artist,
                        artUrl = r.highResArtUrl,
                        primarySong = r,
                        queue = recent
                    )
                )
            }
        }
        feed.forYouSongs.firstOrNull()?.let { s ->
            list.add(
                HomeHeroCardData(
                    badge = if (activeMood.query == null) "RACIKAN UNTUKMU" else "PILIHAN ${activeMood.label.uppercase()}",
                    title = s.title,
                    subtitle = s.artist,
                    artUrl = s.highResArtUrl,
                    primarySong = s,
                    queue = feed.forYouSongs
                )
            )
        }
        feed.popularSongs.firstOrNull()?.let { p ->
            list.add(
                HomeHeroCardData(
                    badge = "SEDANG RAMAI",
                    title = p.title,
                    subtitle = p.artist,
                    artUrl = p.highResArtUrl,
                    primarySong = p,
                    queue = feed.popularSongs
                )
            )
        }
        list
    }

    val hour = remember { Calendar.getInstance().get(Calendar.HOUR_OF_DAY) }
    val greeting = when (hour) {
        in 4..10 -> "SELAMAT PAGI"
        in 11..14 -> "SELAMAT SIANG"
        in 15..17 -> "SELAMAT SORE"
        else -> "SELAMAT MALAM"
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = PaddingValues(bottom = 148.dp)
    ) {
        // 1. Editorial Header (Accent greeting + 3 compact circular/brutalist action buttons)
        item(key = "header") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = greeting,
                        color = c.uiAccentText,
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = 1.4.sp
                    )
                    Spacer(Modifier.height(1.dp))
                    Text(
                        text = lib.username,
                        color = c.textPrimary,
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = (-0.5).sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ZunifyIconButton(
                        icon = Icons.Rounded.Palette,
                        onClick = onOpenThemeStudio,
                        size = 38.dp,
                        iconSize = 19.dp,
                        contentDescription = "Studio Tema"
                    )
                    ZunifyIconButton(
                        icon = Icons.Rounded.AutoAwesome,
                        onClick = onOpenRapot,
                        size = 38.dp,
                        iconSize = 19.dp,
                        contentDescription = "Zunify Wrapped"
                    )
                    ZunifyIconButton(
                        icon = if (pb.offlineMode) Icons.Rounded.CloudOff else Icons.Rounded.Wifi,
                        active = pb.offlineMode,
                        activeColor = if (pb.offlineMode) Color(0xFFF59E0B) else null,
                        onClick = { app.playback.setOfflineMode(!pb.offlineMode) },
                        size = 38.dp,
                        iconSize = 19.dp,
                        contentDescription = "Mode Offline"
                    )
                }
            }
        }

        // Offline Vault Mode (matches Flutter home_screen.dart:1080-1137!)
        if (pb.offlineMode) {
            item(key = "offline_banner") {
                ZunifySurface(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 6.dp),
                    cornerRadius = 18.dp,
                    tint = Color(0xFFF59E0B)
                ) {
                    Column {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Rounded.CloudOff, null, tint = Color(0xFFF59E0B), modifier = Modifier.size(20.dp))
                            Spacer(Modifier.width(8.dp))
                            Text("Mode Offline Aktif", color = c.textPrimary, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        }
                        Spacer(Modifier.height(4.dp))
                        Text(
                            "Menampilkan ${lib.downloadedSongs.size} lagu tersimpan di perangkat tanpa kuota internet.",
                            color = c.textSecondary,
                            fontSize = 12.sp
                        )
                        Spacer(Modifier.height(10.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            if (lib.downloadedSongs.isNotEmpty()) {
                                ZunifyPillButton(
                                    label = "Putar Semua",
                                    icon = Icons.Rounded.PlayArrow,
                                    active = true,
                                    onClick = { app.playback.playSong(lib.downloadedSongs.first(), lib.downloadedSongs, "Vault Offline") }
                                )
                                ZunifyPillButton(
                                    label = "Acak",
                                    icon = Icons.Rounded.Shuffle,
                                    onClick = {
                                        val s = lib.downloadedSongs.shuffled()
                                        app.playback.playSong(s.first(), s, "Vault Offline")
                                    }
                                )
                            }
                            ZunifyPillButton(
                                label = "Kembali Online",
                                onClick = { app.playback.setOfflineMode(false) }
                            )
                        }
                    }
                }
            }
            if (lib.downloadedSongs.isEmpty()) {
                item(key = "offline_empty") {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 48.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Icon(Icons.Rounded.DownloadDone, null, tint = c.textMuted, modifier = Modifier.size(44.dp))
                        Spacer(Modifier.height(10.dp))
                        Text("Belum ada lagu offline", color = c.textPrimary, fontSize = 15.sp, fontWeight = FontWeight.ExtraBold)
                        Spacer(Modifier.height(4.dp))
                        Text("Unduh lagu favoritmu agar bisa diputar kapan saja tanpa sinyal.", color = c.textMuted, fontSize = 12.5.sp)
                    }
                }
            } else {
                items(lib.downloadedSongs, key = { "off_${it.videoId}" }) { song ->
                    ZunifySongRow(
                        song = song,
                        isCurrent = pb.currentSong?.videoId == song.videoId,
                        isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                        isFavorite = lib.isFavorite(song.videoId),
                        isDownloaded = true,
                        onClick = { app.playback.playSong(song, lib.downloadedSongs, "Vault Offline") },
                        onMoreClick = { onOpenSongActions(song) },
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 2.dp)
                    )
                }
            }
            return@LazyColumn
        }

        // 2. Typographic Mood Filter Tabs with animated underline (exact Flutter home_screen.dart:388-434!)
        item(key = "mood_tabs") {
            LazyRow(
                contentPadding = PaddingValues(horizontal = 20.dp),
                horizontalArrangement = Arrangement.spacedBy(18.dp),
                modifier = Modifier.padding(bottom = 12.dp)
            ) {
                items(HOME_MOOD_TABS.indices.toList(), key = { "mood_$it" }) { idx ->
                    val selected = idx == selectedMoodIdx
                    val txtCol by animateColorAsState(
                        if (selected) c.textPrimary else c.textMuted,
                        tween(180),
                        label = "mood_col"
                    )
                    val barW by animateDpAsState(
                        if (selected) 20.dp else 0.dp,
                        tween(200),
                        label = "mood_bar"
                    )
                    Column(
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .clickable {
                                if (selectedMoodIdx != idx) {
                                    selectedMoodIdx = idx
                                    scope.launch { loadHome(HOME_MOOD_TABS[idx], force = false) }
                                }
                            }
                            .padding(vertical = 4.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Text(
                            text = HOME_MOOD_TABS[idx].label,
                            color = txtCol,
                            fontSize = 13.5.sp,
                            fontWeight = if (selected) FontWeight.Black else FontWeight.SemiBold
                        )
                        Spacer(Modifier.height(4.dp))
                        Box(
                            modifier = Modifier
                                .width(barW)
                                .height(2.5.dp)
                                .clip(RoundedCornerShape(99.dp))
                                .background(c.uiAccent)
                        )
                    }
                }
            }
        }

        if (loading && feed.forYouSongs.isEmpty()) {
            item(key = "loader") {
                Box(
                    modifier = Modifier.fillMaxWidth().height(260.dp),
                    contentAlignment = Alignment.Center
                ) {
                    CircularProgressIndicator(color = c.uiAccent)
                }
            }
            return@LazyColumn
        }

        // 3. Snapping 214dp Full-Bleed Hero Editorial Carousel + Animated Pill Page Dots
        if (heroCards.isNotEmpty()) {
            item(key = "hero_pager") {
                val pagerState = rememberPagerState(pageCount = { heroCards.size })
                Column {
                    HorizontalPager(
                        state = pagerState,
                        contentPadding = PaddingValues(horizontal = 18.dp),
                        pageSpacing = 12.dp,
                        modifier = Modifier.fillMaxWidth()
                    ) { page ->
                        val card = heroCards[page]
                        val isPlayingThis = pb.currentSong?.videoId == card.primarySong.videoId && pb.isPlaying
                        HomeHeroEditorialCard(
                            card = card,
                            isPlaying = isPlayingThis,
                            onPlayClick = {
                                if (pb.currentSong?.videoId == card.primarySong.videoId) {
                                    app.playback.togglePlayPause()
                                } else {
                                    app.playback.playSong(card.primarySong, card.queue, card.badge)
                                }
                            }
                        )
                    }
                    if (heroCards.size > 1) {
                        Spacer(Modifier.height(10.dp))
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.Center,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            repeat(heroCards.size) { idx ->
                                val active = pagerState.currentPage == idx
                                val dotW by animateDpAsState(if (active) 18.dp else 5.dp, tween(200), label = "dot_w")
                                Box(
                                    modifier = Modifier
                                        .padding(horizontal = 3.dp)
                                        .width(dotW)
                                        .height(5.dp)
                                        .clip(RoundedCornerShape(99.dp))
                                        .background(if (active) c.uiAccent else c.divider)
                                )
                            }
                        }
                    }
                }
            }
        }

        // 4. Artis Pilihanmu (subtitle + "Ubah" pill + 66dp accented circles + monogram fallback)
        if (feed.featuredArtists.isNotEmpty() && activeMood.query == null) {
            item(key = "artists_header") {
                ZunifySectionHeader(
                    title = "Artis Pilihanmu",
                    subtitle = "Tap artis untuk jelajahi lagu & albumnya",
                    actionLabel = "Ubah",
                    onAction = onOpenTasteEditor,
                    modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 22.dp, bottom = 10.dp)
                )
            }
            item(key = "artists_row") {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    items(feed.featuredArtists, key = { "art_${it.name}" }) { artist ->
                        val initials = artist.name.split(" ")
                            .filter { it.isNotBlank() }
                            .take(2)
                            .joinToString("") { it.first().uppercase() }
                            .ifEmpty { "?" }
                        Column(
                            modifier = Modifier
                                .width(72.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .clickable { onOpenArtist(artist.name, artist.browseId) }
                                .padding(vertical = 4.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(66.dp)
                                    .clip(CircleShape)
                                    .background(c.uiAccent.copy(alpha = 0.16f))
                                    .border(1.5.dp, c.uiAccent.copy(alpha = 0.45f), CircleShape),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(
                                    text = initials,
                                    color = c.uiAccentText,
                                    fontSize = 18.sp,
                                    fontWeight = FontWeight.Black
                                )
                                if (artist.avatarUrl.isNotBlank()) {
                                    AsyncImage(
                                        model = artist.avatarUrl,
                                        contentDescription = artist.name,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                            }
                            Spacer(Modifier.height(6.dp))
                            Text(
                                text = artist.name,
                                color = c.textPrimary,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }
                }
            }
        }

        // 5. Racikan Untukmu — 138x138 Horizontal Cover Art Gallery (exact Flutter home_screen.dart:659-711!)
        if (feed.forYouSongs.isNotEmpty()) {
            val seedNames = lib.tasteSeedArtists.take(2).map { it.name }
            val subText = when {
                activeMood.query != null -> "Kurasi terbaik untuk suasana ${activeMood.label}"
                seedNames.isNotEmpty() -> "Diracik dari ${seedNames.joinToString(", ")} & selera kamu"
                else -> "Dipilih khusus dari kebiasaan mendengarmu"
            }
            item(key = "foryou_header") {
                ZunifySectionHeader(
                    title = if (activeMood.query == null) "Racikan Untukmu" else "Pilihan ${activeMood.label}",
                    subtitle = subText,
                    actionLabel = "Putar Semua",
                    onAction = {
                        app.playback.playSong(feed.forYouSongs.first(), feed.forYouSongs, "Racikan Untukmu")
                    },
                    modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 22.dp, bottom = 10.dp)
                )
            }
            item(key = "foryou_gallery") {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    items(feed.forYouSongs.take(12), key = { "fy_${it.videoId}" }) { song ->
                        val isCur = pb.currentSong?.videoId == song.videoId
                        Column(
                            modifier = Modifier
                                .width(138.dp)
                                .clip(RoundedCornerShape(16.dp))
                                .clickable {
                                    app.playback.playSong(song, feed.forYouSongs, "Racikan Untukmu")
                                }
                        ) {
                            val artR = if (c.isBrutal) 12.dp else if (c.isIpod) 10.dp else 16.dp
                            val artMod = if (c.isBrutal) {
                                Modifier
                                    .brutalHardShadow(2.6.dp, artR, c.brutalShadow)
                                    .border(1.8.dp, c.brutalBorder, RoundedCornerShape(artR))
                            } else Modifier
                            Box(modifier = artMod) {
                                ZunifyArtwork(url = song.highResArtUrl, size = 138.dp, cornerRadius = artR)
                            }
                            Spacer(Modifier.height(7.dp))
                            Text(
                                text = song.title,
                                color = if (isCur) c.uiAccentText else c.textPrimary,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.ExtraBold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Text(
                                text = song.artist,
                                color = c.textMuted,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Medium,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }
                }
            }
        }

        // 6. Sedang Ramai / Lagu Senada Untukmu (Vertical List with subtitle)
        if (feed.popularSongs.isNotEmpty()) {
            item(key = "popular_header") {
                ZunifySectionHeader(
                    title = if (activeMood.query == null) "Sedang Ramai" else "Lagu Senada",
                    subtitle = "Lagu populer yang sedang banyak diputar hari ini",
                    actionLabel = "Putar Semua",
                    onAction = {
                        app.playback.playSong(feed.popularSongs.first(), feed.popularSongs, "Sedang Ramai")
                    },
                    modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 24.dp, bottom = 8.dp)
                )
            }
            items(feed.popularSongs.take(10), key = { "pop_${it.videoId}" }) { song ->
                ZunifySongRow(
                    song = song,
                    isCurrent = pb.currentSong?.videoId == song.videoId,
                    isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                    isFavorite = lib.isFavorite(song.videoId),
                    isDownloaded = lib.isDownloaded(song.videoId),
                    downloadProgress = lib.activeDownloads[song.videoId],
                    onClick = { app.playback.playSong(song, feed.popularSongs, "Sedang Ramai") },
                    onMoreClick = { onOpenSongActions(song) },
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)
                )
            }
        }
    }
}

@Composable
private fun HomeHeroEditorialCard(
    card: HomeHeroCardData,
    isPlaying: Boolean,
    onPlayClick: () -> Unit
) {
    val c = LocalZunifyColors.current
    val r = if (c.isBrutal) 16.dp else if (c.isIpod) 14.dp else 26.dp
    val shape = RoundedCornerShape(r)
    val outerMod = if (c.isBrutal) {
        Modifier.brutalHardShadow(3.5.dp, r, c.brutalShadow)
    } else Modifier

    Box(
        modifier = outerMod
            .fillMaxWidth()
            .height(214.dp)
            .clip(shape)
            .background(c.cardBg)
            .border(
                BorderStroke(if (c.isBrutal) 2.2.dp else 1.dp, if (c.isBrutal) c.brutalBorder else Color(0x2EFFFFFF)),
                shape
            )
            .clickable(onClick = onPlayClick)
    ) {
        AsyncImage(
            model = card.artUrl,
            contentDescription = card.title,
            contentScale = ContentScale.Crop,
            modifier = Modifier.fillMaxSize()
        )
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        colors = listOf(Color(0x2A000000), Color(0x70000000), Color(0xEB07090F))
                    )
                )
        )
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(18.dp),
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(99.dp))
                    .background(Color(0x66000000))
                    .border(0.8.dp, Color(0x44FFFFFF), RoundedCornerShape(99.dp))
                    .padding(horizontal = 11.dp, vertical = 4.dp)
            ) {
                Text(
                    text = card.badge,
                    color = Color.White,
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Black,
                    letterSpacing = 1.sp
                )
            }
            Row(verticalAlignment = Alignment.Bottom) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = card.title,
                        color = Color.White,
                        fontSize = 21.sp,
                        fontWeight = FontWeight.Black,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = card.subtitle,
                        color = Color(0xCCFFFFFF),
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Spacer(Modifier.width(12.dp))
                val playMod = if (c.isBrutal) {
                    Modifier.border(1.8.dp, c.brutalBorder, CircleShape)
                } else Modifier
                Box(
                    modifier = Modifier
                        .size(46.dp)
                        .clip(CircleShape)
                        .background(c.uiAccent)
                        .then(playMod),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                        contentDescription = "Putar",
                        tint = c.onAccent,
                        modifier = Modifier.size(28.dp)
                    )
                }
            }
        }
    }
}
