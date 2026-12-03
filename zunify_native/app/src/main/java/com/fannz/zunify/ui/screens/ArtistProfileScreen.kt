package com.fannz.zunify.ui.screens

import androidx.activity.compose.BackHandler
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
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Radio
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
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
import com.fannz.zunify.model.AlbumItem
import com.fannz.zunify.model.ArtistAlbumDetail
import com.fannz.zunify.model.ArtistProfile
import com.fannz.zunify.model.Song
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySectionHeader
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow

/**
 * Full-Featured Artist Profile Screen matching Flutter `artist_profile_screen.dart`:
 * - Pinned collapsing top header bar (Back button stays anchored while scrolling!)
 * - Putar Populer + Radio Artis buttons
 * - Lagu Populer (shows 5 initially + "Lihat Semua (N)" / "Tampilkan Sedikit" toggle)
 * - Album & Single horizontal carousel -> full inline AlbumDetailScreen!
 * - Artis Serupa horizontal circular carousel (navigates to related artist)
 * - Tentang Artis expandable biography card
 */
@Composable
fun ArtistProfileScreen(
    app: ZunifyApp,
    artistName: String,
    browseId: String?,
    onBack: () -> Unit,
    onOpenArtist: (String, String?) -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()

    var profile by remember(artistName, browseId) { mutableStateOf<ArtistProfile?>(null) }
    var loading by remember(artistName, browseId) { mutableStateOf(true) }
    var showAllSongs by remember(artistName, browseId) { mutableStateOf(false) }
    var bioExpanded by remember(artistName, browseId) { mutableStateOf(false) }
    var selectedAlbum by remember(artistName, browseId) { mutableStateOf<AlbumItem?>(null) }

    LaunchedEffect(artistName, browseId) {
        loading = true
        profile = app.ytMusic.getArtistProfile(artistName, browseId)
        loading = false
    }

    selectedAlbum?.let { album ->
        BackHandler { selectedAlbum = null }
        AlbumDetailOverlay(
            app = app,
            album = album,
            artistName = profile?.name ?: artistName,
            onBack = { selectedAlbum = null },
            onOpenSongActions = onOpenSongActions
        )
        return
    }

    val listState = rememberLazyListState()
    val showCollapsedBar by remember {
        derivedStateOf { listState.firstVisibleItemIndex > 0 || listState.firstVisibleItemScrollOffset > 380 }
    }

    ZunifyBackdrop(imageUrl = profile?.bannerUrl ?: profile?.avatarUrl) {
        Box(modifier = Modifier.fillMaxSize()) {
            if (loading) {
                Column(
                    modifier = Modifier.align(Alignment.Center),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    CircularProgressIndicator(color = c.uiAccent)
                    Spacer(Modifier.height(12.dp))
                    Text("Memuat profil $artistName...", color = c.textMuted, fontSize = 13.sp)
                }
            } else {
                val p = profile ?: ArtistProfile(artistName, browseId)
                val visibleSongs = if (showAllSongs) p.topSongs else p.topSongs.take(5)

                LazyColumn(
                    state = listState,
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(bottom = 120.dp)
                ) {
                    // 1. Immersive Banner Hero (276dp)
                    item(key = "banner") {
                        Box(modifier = Modifier.fillMaxWidth().height(276.dp)) {
                            if (p.bannerUrl.isNotBlank()) {
                                AsyncImage(
                                    model = p.bannerUrl,
                                    contentDescription = p.name,
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier.fillMaxSize()
                                )
                            } else {
                                Box(modifier = Modifier.fillMaxSize().background(c.cardBg))
                            }
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(
                                        Brush.verticalGradient(
                                            listOf(Color(0x55000000), Color(0x22000000), c.scaffoldBg)
                                        )
                                    )
                            )
                            Column(
                                modifier = Modifier
                                    .align(Alignment.BottomStart)
                                    .padding(horizontal = 20.dp, vertical = 14.dp)
                            ) {
                                Text(
                                    text = p.name,
                                    color = c.textPrimary,
                                    fontSize = 30.sp,
                                    fontWeight = FontWeight.Black,
                                    letterSpacing = (-0.6).sp,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis
                                )
                                if (p.monthlyListeners.isNotBlank()) {
                                    Text(
                                        text = p.monthlyListeners,
                                        color = c.textSecondary,
                                        fontSize = 12.5.sp,
                                        fontWeight = FontWeight.SemiBold
                                    )
                                }
                            }
                        }
                    }

                    // 2. Action Row: Putar Populer + Radio Artis
                    item(key = "actions") {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 20.dp, vertical = 10.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            ZunifyPillButton(
                                label = "Putar Populer",
                                icon = Icons.Rounded.PlayArrow,
                                active = true,
                                onClick = {
                                    p.topSongs.firstOrNull()?.let { first ->
                                        app.playback.playSong(first, p.topSongs, p.name)
                                    }
                                },
                                modifier = Modifier.weight(1f).height(42.dp)
                            )
                            ZunifyPillButton(
                                label = "Radio Artis",
                                icon = Icons.Rounded.Radio,
                                onClick = {
                                    p.topSongs.firstOrNull()?.let { seed ->
                                        // Empty queue triggers full Spotify-style endless artist radio!
                                        app.playback.playSong(seed, emptyList(), "Radio ${p.name}")
                                    }
                                },
                                modifier = Modifier.weight(1f).height(42.dp)
                            )
                        }
                    }

                    // 3. Top Songs with "Lihat Semua (N)" / "Tampilkan Sedikit" toggle
                    if (p.topSongs.isNotEmpty()) {
                        item(key = "songs_header") {
                            ZunifySectionHeader(
                                title = "Lagu Populer",
                                actionLabel = if (p.topSongs.size > 5) {
                                    if (showAllSongs) "Tampilkan Sedikit" else "Lihat Semua (${p.topSongs.size})"
                                } else null,
                                onAction = { showAllSongs = !showAllSongs },
                                modifier = Modifier.padding(horizontal = 20.dp, vertical = 10.dp)
                            )
                        }
                        itemsIndexed(visibleSongs, key = { _, s -> "top_${s.videoId}" }) { idx, song ->
                            ZunifySongRow(
                                song = song,
                                isCurrent = pb.currentSong?.videoId == song.videoId,
                                isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                                isFavorite = lib.isFavorite(song.videoId),
                                isDownloaded = lib.isDownloaded(song.videoId),
                                downloadProgress = lib.activeDownloads[song.videoId],
                                rank = idx + 1,
                                onClick = { app.playback.playSong(song, p.topSongs, p.name) },
                                onMoreClick = { onOpenSongActions(song) },
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)
                            )
                        }
                    }

                    // 4. Album & Single Carousel -> opens AlbumDetailOverlay!
                    if (p.albums.isNotEmpty()) {
                        item(key = "albums_header") {
                            ZunifySectionHeader(
                                title = "Album & Single",
                                subtitle = "Diskografi resmi ${p.name}",
                                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 24.dp, bottom = 10.dp)
                            )
                        }
                        item(key = "albums_row") {
                            LazyRow(
                                contentPadding = PaddingValues(horizontal = 20.dp),
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                items(p.albums, key = { "alb_${it.browseId}" }) { alb ->
                                    val artR = if (c.isBrutal) 12.dp else 14.dp
                                    val outer = if (c.isBrutal) Modifier.brutalHardShadow(2.5.dp, artR, c.brutalShadow) else Modifier
                                    Column(
                                        modifier = Modifier
                                            .width(136.dp)
                                            .clip(RoundedCornerShape(14.dp))
                                            .clickable { selectedAlbum = alb }
                                    ) {
                                        Box(modifier = outer) {
                                            ZunifyArtwork(url = alb.thumbnailUrl, size = 136.dp, cornerRadius = artR)
                                        }
                                        Spacer(Modifier.height(6.dp))
                                        Text(
                                            text = alb.title,
                                            color = c.textPrimary,
                                            fontSize = 13.sp,
                                            fontWeight = FontWeight.ExtraBold,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                        Text(
                                            text = alb.subtitle.ifBlank { alb.year.ifBlank { "Album" } },
                                            color = c.textMuted,
                                            fontSize = 11.2.sp,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // 5. Artis Serupa (Related Artists Carousel)
                    if (p.relatedArtists.isNotEmpty()) {
                        item(key = "related_header") {
                            ZunifySectionHeader(
                                title = "Artis Serupa",
                                subtitle = "Penggemar ${p.name} juga mendengarkan",
                                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 24.dp, bottom = 10.dp)
                            )
                        }
                        item(key = "related_row") {
                            LazyRow(
                                contentPadding = PaddingValues(horizontal = 20.dp),
                                horizontalArrangement = Arrangement.spacedBy(14.dp)
                            ) {
                                items(p.relatedArtists, key = { "rel_${it.name}" }) { rel ->
                                    Column(
                                        modifier = Modifier
                                            .width(78.dp)
                                            .clip(RoundedCornerShape(14.dp))
                                            .clickable { onOpenArtist(rel.name, rel.browseId) }
                                            .padding(vertical = 4.dp),
                                        horizontalAlignment = Alignment.CenterHorizontally
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(68.dp)
                                                .clip(CircleShape)
                                                .background(c.subtleFill)
                                                .border(1.2.dp, c.uiAccent.copy(alpha = 0.4f), CircleShape)
                                        ) {
                                            if (rel.avatarUrl.isNotBlank()) {
                                                AsyncImage(
                                                    model = rel.avatarUrl,
                                                    contentDescription = rel.name,
                                                    contentScale = ContentScale.Crop,
                                                    modifier = Modifier.fillMaxSize()
                                                )
                                            }
                                        }
                                        Spacer(Modifier.height(6.dp))
                                        Text(
                                            text = rel.name,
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

                    // 6. Tentang Artis (Expandable Bio Card)
                    if (p.description.isNotBlank()) {
                        item(key = "bio") {
                            ZunifySurface(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 20.dp, vertical = 22.dp),
                                cornerRadius = 18.dp,
                                onClick = { bioExpanded = !bioExpanded }
                            ) {
                                Column {
                                    Text("Tentang ${p.name}", color = c.textPrimary, fontSize = 15.5.sp, fontWeight = FontWeight.ExtraBold)
                                    Spacer(Modifier.height(8.dp))
                                    Text(
                                        text = p.description,
                                        color = c.textSecondary,
                                        fontSize = 12.6.sp,
                                        lineHeight = 19.sp,
                                        maxLines = if (bioExpanded) 40 else 4,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    Spacer(Modifier.height(6.dp))
                                    Text(
                                        text = if (bioExpanded) "Ringkas" else "Baca Selengkapnya",
                                        color = c.uiAccentText,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Bold
                                    )
                                }
                            }
                        }
                    }
                }
            }

            // Pinned Collapsing Top Bar (Back button ALWAYS stays accessible!)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (showCollapsedBar) c.scaffoldBg.copy(alpha = 0.94f) else Color.Transparent)
                    .statusBarsPadding()
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                ZunifyIconButton(
                    icon = Icons.AutoMirrored.Rounded.ArrowBack,
                    onClick = onBack,
                    size = 38.dp
                )
                if (showCollapsedBar) {
                    Spacer(Modifier.width(12.dp))
                    Text(
                        text = profile?.name ?: artistName,
                        color = c.textPrimary,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Black,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
        }
    }
}

@Composable
private fun AlbumDetailOverlay(
    app: ZunifyApp,
    album: AlbumItem,
    artistName: String,
    onBack: () -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()
    var detail by remember(album.browseId) { mutableStateOf<ArtistAlbumDetail?>(null) }
    var loading by remember(album.browseId) { mutableStateOf(true) }

    LaunchedEffect(album.browseId) {
        loading = true
        detail = app.ytMusic.getAlbumDetail(album, artistName)
        loading = false
    }

    ZunifyBackdrop(imageUrl = album.thumbnailUrl) {
        LazyColumn(
            modifier = Modifier.fillMaxSize().statusBarsPadding(),
            contentPadding = PaddingValues(bottom = 120.dp)
        ) {
            item(key = "alb_top") {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 12.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        ZunifyIconButton(icon = Icons.AutoMirrored.Rounded.ArrowBack, onClick = onBack, size = 38.dp)
                        Spacer(Modifier.width(12.dp))
                        Text("Album & Single", color = c.textSecondary, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    }
                    Spacer(Modifier.height(18.dp))
                    ZunifyArtwork(url = album.thumbnailUrl, size = 190.dp, cornerRadius = 20.dp)
                    Spacer(Modifier.height(14.dp))
                    Text(
                        text = album.title,
                        color = c.textPrimary,
                        fontSize = 21.sp,
                        fontWeight = FontWeight.Black,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = "$artistName${if (album.year.isNotBlank()) " • ${album.year}" else ""}",
                        color = c.textMuted,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                    Spacer(Modifier.height(14.dp))
                    val tracks = detail?.songs.orEmpty()
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                        ZunifyPillButton(
                            label = "Putar Album",
                            icon = Icons.Rounded.PlayArrow,
                            active = true,
                            onClick = { tracks.firstOrNull()?.let { app.playback.playSong(it, tracks, album.title) } },
                            modifier = Modifier.weight(1f).height(42.dp)
                        )
                        ZunifyPillButton(
                            label = "Acak",
                            icon = Icons.Rounded.Shuffle,
                            onClick = {
                                val s = tracks.shuffled()
                                s.firstOrNull()?.let { app.playback.playSong(it, s, album.title) }
                            },
                            modifier = Modifier.weight(1f).height(42.dp)
                        )
                    }
                }
            }

            if (loading) {
                item(key = "alb_loading") {
                    Box(modifier = Modifier.fillMaxWidth().height(180.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(color = c.uiAccent)
                    }
                }
            } else {
                val tracks = detail?.songs.orEmpty()
                itemsIndexed(tracks, key = { _, s -> "as_${s.videoId}" }) { idx, song ->
                    ZunifySongRow(
                        song = song,
                        isCurrent = pb.currentSong?.videoId == song.videoId,
                        isPlaying = pb.isPlaying && pb.currentSong?.videoId == song.videoId,
                        isFavorite = lib.isFavorite(song.videoId),
                        isDownloaded = lib.isDownloaded(song.videoId),
                        downloadProgress = lib.activeDownloads[song.videoId],
                        rank = idx + 1,
                        onClick = { app.playback.playSong(song, tracks, album.title) },
                        onMoreClick = { onOpenSongActions(song) },
                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)
                    )
                }
            }
        }
    }
}
