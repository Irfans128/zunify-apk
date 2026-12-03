package com.fannz.zunify.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.CircularProgressIndicator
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.ArtistProfile
import com.fannz.zunify.model.Song
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.components.ZunifySongRow
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop

@Composable
fun ArtistProfileScreen(
    app: ZunifyApp,
    artistName: String,
    browseId: String?,
    onBack: () -> Unit,
    onOpenSongActions: (Song) -> Unit
) {
    val c = LocalZunifyColors.current
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()

    var profile by remember { mutableStateOf<ArtistProfile?>(null) }
    var isLoading by remember { mutableStateOf(true) }

    LaunchedEffect(artistName, browseId) {
        isLoading = true
        profile = app.ytMusic.getArtistProfile(artistName, browseId)
        isLoading = false
    }

    ZunifyBackdrop {
        if (isLoading && profile == null) {
            Box(Modifier.fillMaxSize()) {
                ZunifyIconButton(
                    icon = Icons.AutoMirrored.Rounded.ArrowBack,
                    onClick = onBack,
                    modifier = Modifier.statusBarsPadding().padding(16.dp)
                )
                CircularProgressIndicator(color = c.uiAccent, modifier = Modifier.align(Alignment.Center))
            }
        } else {
            val p = profile ?: ArtistProfile(name = artistName)
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(bottom = 176.dp)
            ) {
                item(key = "hero") {
                    Box(modifier = Modifier.fillMaxWidth().height(250.dp)) {
                        if (p.bannerUrl.isNotBlank()) {
                            AsyncImage(
                                model = p.bannerUrl,
                                contentDescription = p.name,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.matchParentSize()
                            )
                        }
                        Box(
                            modifier = Modifier
                                .matchParentSize()
                                .background(
                                    Brush.verticalGradient(
                                        listOf(Color(0x55000000), c.scaffoldBg.copy(alpha = 0.72f), c.scaffoldBg)
                                    )
                                )
                        )
                        ZunifyIconButton(
                            icon = Icons.AutoMirrored.Rounded.ArrowBack,
                            onClick = onBack,
                            modifier = Modifier.statusBarsPadding().padding(16.dp)
                        )
                        Row(
                            modifier = Modifier
                                .align(Alignment.BottomStart)
                                .fillMaxWidth()
                                .padding(horizontal = 20.dp, vertical = 14.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            if (p.avatarUrl.isNotBlank()) {
                                AsyncImage(
                                    model = p.avatarUrl,
                                    contentDescription = p.name,
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier
                                        .size(66.dp)
                                        .clip(CircleShape)
                                        .border(2.dp, c.uiAccent, CircleShape)
                                )
                                Spacer(Modifier.width(14.dp))
                            }
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = p.name,
                                    color = c.textPrimary,
                                    fontSize = 24.sp,
                                    fontWeight = FontWeight.Black,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis
                                )
                                if (p.monthlyListeners.isNotBlank()) {
                                    Text(
                                        text = p.monthlyListeners,
                                        color = c.textMuted,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.SemiBold
                                    )
                                }
                            }
                        }
                    }
                }

                if (p.topSongs.isNotEmpty()) {
                    item(key = "controls") {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 10.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            ZunifyPillButton(
                                label = "Putar Semua",
                                icon = Icons.Rounded.PlayArrow,
                                active = true,
                                onClick = { app.playback.playSong(p.topSongs.first(), p.topSongs, p.name) },
                                modifier = Modifier.weight(1f).height(42.dp)
                            )
                            ZunifyPillButton(
                                label = "Acak",
                                icon = Icons.Rounded.Shuffle,
                                active = false,
                                onClick = {
                                    val shuffled = p.topSongs.shuffled()
                                    app.playback.playSong(shuffled.first(), shuffled, p.name)
                                },
                                modifier = Modifier.weight(1f).height(42.dp)
                            )
                        }
                        Spacer(Modifier.height(8.dp))
                        Text(
                            text = "Lagu Populer",
                            color = c.textPrimary,
                            fontSize = 17.sp,
                            fontWeight = FontWeight.ExtraBold,
                            modifier = Modifier.padding(horizontal = 20.dp, vertical = 6.dp)
                        )
                    }

                    itemsIndexed(p.topSongs, key = { _, s -> "art_${s.videoId}" }) { idx, song ->
                        Box(modifier = Modifier.padding(horizontal = 16.dp)) {
                            ZunifySongRow(
                                song = song,
                                isCurrent = pb.currentSong?.videoId == song.videoId,
                                isFavorite = lib.isFavorite(song.videoId),
                                isDownloaded = lib.isDownloaded(song.videoId),
                                downloadProgress = lib.activeDownloads[song.videoId],
                                rank = idx + 1,
                                onClick = { app.playback.playSong(song, p.topSongs, p.name) },
                                onMoreClick = { onOpenSongActions(song) }
                            )
                        }
                    }
                }
            }
        }
    }
}
