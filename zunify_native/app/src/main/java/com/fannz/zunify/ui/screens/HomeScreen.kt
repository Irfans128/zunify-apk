package com.fannz.zunify.ui.screens

import androidx.compose.foundation.BorderStroke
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
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoGraph
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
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
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import java.util.Calendar

data class HomeFeedData(
    val heroItems: List<Pair<String, Song>> = emptyList(),
    val forYouSongs: List<Song> = emptyList(),
    val popularSongs: List<Song> = emptyList(),
    val recommendedArtists: List<ArtistSummary> = emptyList(),
    val loadedTasteVersion: Int = -1
)

object HomeFeedCache {
    var cached: HomeFeedData = HomeFeedData()
}

@Composable
fun HomeScreen(
    app: ZunifyApp,
    onOpenRapot: () -> Unit,
    onOpenArtist: (String, String?) -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    val recent by app.recentlyPlayed.collectAsState()
    val scope = rememberCoroutineScope()

    var feed by remember { mutableStateOf(HomeFeedCache.cached) }
    var isLoading by remember { mutableStateOf(feed.forYouSongs.isEmpty()) }

    suspend fun loadHomeFeed(force: Boolean = false) {
        if (!force && feed.forYouSongs.isNotEmpty() && feed.loadedTasteVersion == lib.tasteVersion) {
            isLoading = false
            return
        }
        isLoading = true
        val topHistoryArtists = app.rapotDb.getTopArtists(daysBack = 30, limit = 4)
        val seedArtists = (lib.tasteSeedArtists.map { it.name } + topHistoryArtists)
            .distinctBy { it.lowercase() }
            .take(4)

        val loaded = coroutineScope {
            val forYouJob = async {
                val map = LinkedHashMap<String, Song>()
                lib.tasteSeedSongs.forEach { map.putIfAbsent(it.videoId, it) }
                if (seedArtists.isNotEmpty()) {
                    for (artist in seedArtists.take(3)) {
                        app.ytMusic.searchSongs(artist, 5).forEach { map.putIfAbsent(it.videoId, it) }
                    }
                }
                if (map.size < 8) {
                    app.ytMusic.searchSongs("Lagu Pop Indonesia Hits Terbaru", 10)
                        .forEach { map.putIfAbsent(it.videoId, it) }
                }
                map.values.take(12)
            }
            val popularJob = async {
                app.ytMusic.searchSongs("Top Global Hits Indonesia Pop", 10)
            }
            val artistJob = async {
                val names = seedArtists.ifEmpty { listOf("Tulus", "Bernadya", "Hindia", "The Weeknd") }
                val out = ArrayList<ArtistSummary>()
                for (a in names.take(4)) {
                    val found = app.ytMusic.searchArtists(a, 1).firstOrNull()
                    if (found != null) out.add(found)
                }
                out
            }

            val fy = forYouJob.await()
            val pop = popularJob.await()
            val arts = artistJob.await()

            val heroes = ArrayList<Pair<String, Song>>()
            recent.firstOrNull()?.let { heroes.add("PUTAR LAGI" to it) }
            fy.firstOrNull { s -> heroes.none { it.second.videoId == s.videoId } }?.let { heroes.add("UNTUK KAMU" to it) }
            pop.firstOrNull { s -> heroes.none { it.second.videoId == s.videoId } }?.let { heroes.add("HITS POPULER" to it) }
            fy.getOrNull(2)?.takeIf { s -> heroes.none { it.second.videoId == s.videoId } }
                ?.let { heroes.add("REKOMENDASI" to it) }

            HomeFeedData(
                heroItems = heroes,
                forYouSongs = fy,
                popularSongs = pop,
                recommendedArtists = arts,
                loadedTasteVersion = lib.tasteVersion
            )
        }
        HomeFeedCache.cached = loaded
        feed = loaded
        isLoading = false
    }

    LaunchedEffect(lib.tasteVersion) {
        loadHomeFeed(force = false)
    }

    val greeting = remember {
        when (Calendar.getInstance().get(Calendar.HOUR_OF_DAY)) {
            in 5..10 -> "Selamat Pagi"
            in 11..14 -> "Selamat Siang"
            in 15..18 -> "Selamat Sore"
            else -> "Selamat Malam"
        }
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize().statusBarsPadding(),
        contentPadding = PaddingValues(top = 12.dp, bottom = 178.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp)
    ) {
        // 1. Editorial Header
        item(key = "header") {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = greeting.uppercase(),
                        color = c.textMuted,
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        letterSpacing = 1.sp
                    )
                    Text(
                        text = lib.username,
                        color = c.textPrimary,
                        fontSize = 27.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = (-0.7).sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                ZunifyPillButton(
                    label = "Rapot",
                    icon = Icons.Rounded.AutoGraph,
                    active = c.isIpod || c.isBrutal,
                    onClick = onOpenRapot
                )
                Spacer(Modifier.width(8.dp))
                ZunifyIconButton(
                    icon = Icons.Rounded.Refresh,
                    size = 36.dp,
                    iconSize = 18.dp,
                    onClick = { scope.launch { loadHomeFeed(force = true) } }
                )
            }
        }

        if (isLoading && feed.forYouSongs.isEmpty()) {
            item(key = "loading") {
                Box(
                    modifier = Modifier.fillMaxWidth().height(260.dp),
                    contentAlignment = Alignment.Center
                ) {
                    CircularProgressIndicator(color = c.uiAccent)
                }
            }
        } else {
            // 2. Hero Editorial Cards
            if (feed.heroItems.isNotEmpty()) {
                item(key = "hero") {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        items(feed.heroItems, key = { "${it.first}_${it.second.videoId}" }) { (kicker, song) ->
                            val isPlayingThis = pb.currentSong?.videoId == song.videoId && pb.isPlaying
                            HeroEditorialCard(
                                kicker = kicker,
                                song = song,
                                isPlaying = isPlayingThis,
                                onClick = {
                                    app.playback.playSong(
                                        song = song,
                                        queue = feed.forYouSongs,
                                        contextName = kicker
                                    )
                                }
                            )
                        }
                    }
                }
            }

            // 3. Recently Played Strip
            if (recent.isNotEmpty()) {
                item(key = "recent") {
                    Column {
                        ZunifySectionHeader(
                            title = "Baru Diputar",
                            modifier = Modifier.padding(horizontal = 20.dp)
                        )
                        Spacer(Modifier.height(10.dp))
                        LazyRow(
                            contentPadding = PaddingValues(horizontal = 20.dp),
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            items(recent.take(12), key = { "rec_${it.videoId}" }) { song ->
                                AlbumMiniCard(
                                    song = song,
                                    isActive = pb.currentSong?.videoId == song.videoId,
                                    onClick = { app.playback.playSong(song, recent, "Baru Diputar") }
                                )
                            }
                        }
                    }
                }
            }

            // 4. Recommended Artists
            if (feed.recommendedArtists.isNotEmpty()) {
                item(key = "artists") {
                    Column {
                        ZunifySectionHeader(
                            title = "Artis Pilihan",
                            modifier = Modifier.padding(horizontal = 20.dp)
                        )
                        Spacer(Modifier.height(10.dp))
                        LazyRow(
                            contentPadding = PaddingValues(horizontal = 20.dp),
                            horizontalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            items(feed.recommendedArtists, key = { it.name }) { artist ->
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    modifier = Modifier
                                        .width(86.dp)
                                        .clickable { onOpenArtist(artist.name, artist.browseId) }
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(76.dp)
                                            .clip(CircleShape)
                                            .background(c.subtleFill)
                                            .border(
                                                width = if (c.isBrutal) 1.8.dp else 1.dp,
                                                color = if (c.isBrutal) c.brutalBorder else c.divider,
                                                shape = CircleShape
                                            )
                                    ) {
                                        if (artist.avatarUrl.isNotBlank()) {
                                            AsyncImage(
                                                model = artist.avatarUrl,
                                                contentDescription = artist.name,
                                                contentScale = ContentScale.Crop,
                                                modifier = Modifier.matchParentSize()
                                            )
                                        }
                                    }
                                    Spacer(Modifier.height(6.dp))
                                    Text(
                                        text = artist.name,
                                        color = c.textPrimary,
                                        fontSize = 11.8.sp,
                                        fontWeight = FontWeight.Bold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        textAlign = TextAlign.Center
                                    )
                                }
                            }
                        }
                    }
                }
            }

            // 5. Diracik Untuk Kamu
            if (feed.forYouSongs.isNotEmpty()) {
                item(key = "foryou_header") {
                    ZunifySectionHeader(
                        title = "Diracik Untuk Kamu",
                        actionLabel = "Putar Semua",
                        onAction = {
                            app.playback.playSong(feed.forYouSongs.first(), feed.forYouSongs, "Diracik Untuk Kamu")
                        },
                        modifier = Modifier.padding(horizontal = 20.dp)
                    )
                }
                items(feed.forYouSongs.take(8), key = { "fy_${it.videoId}" }) { song ->
                    Box(modifier = Modifier.padding(horizontal = 16.dp)) {
                        ZunifySongRow(
                            song = song,
                            isCurrent = pb.currentSong?.videoId == song.videoId,
                            isFavorite = lib.isFavorite(song.videoId),
                            isDownloaded = lib.isDownloaded(song.videoId),
                            downloadProgress = lib.activeDownloads[song.videoId],
                            onClick = { app.playback.playSong(song, feed.forYouSongs, "Diracik Untuk Kamu") },
                            onMoreClick = { onOpenSongActions(song) }
                        )
                    }
                }
            }

            // 6. Populer Hari Ini
            if (feed.popularSongs.isNotEmpty()) {
                item(key = "pop_header") {
                    ZunifySectionHeader(
                        title = "Populer Hari Ini",
                        actionLabel = "Putar Semua",
                        onAction = {
                            app.playback.playSong(feed.popularSongs.first(), feed.popularSongs, "Populer Hari Ini")
                        },
                        modifier = Modifier.padding(horizontal = 20.dp)
                    )
                }
                itemsIndexed(feed.popularSongs.take(8), key = { _, s -> "pop_${s.videoId}" }) { idx, song ->
                    Box(modifier = Modifier.padding(horizontal = 16.dp)) {
                        ZunifySongRow(
                            song = song,
                            isCurrent = pb.currentSong?.videoId == song.videoId,
                            isFavorite = lib.isFavorite(song.videoId),
                            isDownloaded = lib.isDownloaded(song.videoId),
                            downloadProgress = lib.activeDownloads[song.videoId],
                            rank = idx + 1,
                            onClick = { app.playback.playSong(song, feed.popularSongs, "Populer Hari Ini") },
                            onMoreClick = { onOpenSongActions(song) }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun HeroEditorialCard(
    kicker: String,
    song: Song,
    isPlaying: Boolean,
    onClick: () -> Unit
) {
    val c = LocalZunifyColors.current
    val shape = RoundedCornerShape(if (c.isBrutal || c.isIpod) 18.dp else 24.dp)

    Box(
        modifier = Modifier
            .width(284.dp)
            .height(176.dp)
            .clip(shape)
            .border(
                BorderStroke(if (c.isBrutal) 2.dp else 1.dp, if (c.isBrutal) c.brutalBorder else Color(0x2EFFFFFF)),
                shape
            )
            .clickable(onClick = onClick)
    ) {
        AsyncImage(
            model = song.highResArtUrl,
            contentDescription = song.title,
            contentScale = ContentScale.Crop,
            modifier = Modifier.matchParentSize()
        )
        Box(
            modifier = Modifier
                .matchParentSize()
                .background(
                    Brush.verticalGradient(
                        listOf(Color(0x24000000), Color(0x66000000), Color(0xDC000000))
                    )
                )
        )
        Column(
            modifier = Modifier.fillMaxSize().padding(16.dp),
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .background(if (c.isBrutal) c.accent else Color(0x75000000))
                    .border(
                        width = 1.dp,
                        color = if (c.isBrutal) Color(0xFF111111) else Color(0x3DFFFFFF),
                        shape = RoundedCornerShape(8.dp)
                    )
                    .padding(horizontal = 9.dp, vertical = 4.dp)
            ) {
                Text(
                    text = kicker,
                    color = if (c.isBrutal) Color(0xFF111111) else Color.White,
                    fontSize = 9.5.sp,
                    fontWeight = FontWeight.Black,
                    letterSpacing = 0.8.sp
                )
            }
            Row(verticalAlignment = Alignment.Bottom) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = song.title,
                        color = Color.White,
                        fontSize = 19.sp,
                        fontWeight = FontWeight.Black,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                        lineHeight = 22.sp
                    )
                    Spacer(Modifier.height(3.dp))
                    Text(
                        text = song.artist,
                        color = Color.White.copy(alpha = 0.80f),
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Spacer(Modifier.width(10.dp))
                Box(
                    modifier = Modifier
                        .size(44.dp)
                        .clip(CircleShape)
                        .background(c.uiAccent),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                        contentDescription = null,
                        tint = c.onAccent,
                        modifier = Modifier.size(26.dp)
                    )
                }
            }
        }
    }
}

@Composable
private fun AlbumMiniCard(
    song: Song,
    isActive: Boolean,
    onClick: () -> Unit
) {
    val c = LocalZunifyColors.current
    Column(
        modifier = Modifier.width(126.dp).clickable(onClick = onClick)
    ) {
        ZunifyArtwork(
            url = song.highResArtUrl,
            size = 126.dp,
            cornerRadius = if (c.isIpod) 10.dp else 16.dp,
            modifier = if (c.isBrutal) Modifier.border(1.6.dp, c.brutalBorder, RoundedCornerShape(16.dp))
            else Modifier
        )
        Spacer(Modifier.height(7.dp))
        Text(
            text = song.title,
            color = if (isActive) c.uiAccentText else c.textPrimary,
            fontSize = 12.8.sp,
            fontWeight = FontWeight.ExtraBold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        Text(
            text = song.artist,
            color = c.textMuted,
            fontSize = 11.2.sp,
            fontWeight = FontWeight.Medium,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}
