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
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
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
import com.fannz.zunify.data.YtMusicClient
import com.fannz.zunify.model.AppInfo
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.TasteArtistSeed
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable
fun WelcomeOnboardingScreen(
    initialName: String,
    onComplete: (String) -> Unit
) {
    val c = LocalZunifyColors.current
    var name by remember { mutableStateOf(if (initialName == "Fannz") "" else initialName) }

    ZunifyBackdrop {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Box(
                modifier = Modifier
                    .size(76.dp)
                    .clip(RoundedCornerShape(22.dp))
                    .background(c.uiAccent.copy(alpha = 0.16f))
                    .border(1.5.dp, c.uiAccent.copy(alpha = 0.55f), RoundedCornerShape(22.dp)),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Rounded.MusicNote, null, tint = c.uiAccent, modifier = Modifier.size(38.dp))
            }
            Spacer(Modifier.height(22.dp))
            Text(
                text = "Selamat Datang di Zunify",
                color = c.textPrimary,
                fontSize = 25.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = (-0.5).sp,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = "v${AppInfo.VERSION} Native • Ringan, jernih & bebas iklan",
                color = c.textMuted,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(28.dp))
            ZunifySurface(modifier = Modifier.fillMaxWidth()) {
                Column {
                    Text(
                        text = "Siapa nama panggilanmu?",
                        color = c.textPrimary,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Spacer(Modifier.height(10.dp))
                    OutlinedTextField(
                        value = name,
                        onValueChange = { name = it },
                        placeholder = { Text("Masukkan namamu...", color = c.textMuted) },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Spacer(Modifier.height(16.dp))
                    ZunifyPillButton(
                        label = "Mulai Dengarkan",
                        active = true,
                        onClick = { onComplete(name.trim().ifEmpty { "Fannz" }) },
                        modifier = Modifier.fillMaxWidth().height(46.dp)
                    )
                }
            }
        }
    }
}

private val STARTER_ARTISTS = listOf(
    "Tulus", "Bernadya", "Hindia", "Nadin Amizah", "Sheila On 7", "Mahalini",
    "Dewa 19", "Pamungkas", "Tiara Andini", "Feby Putri", "Sal Priadi", "Juicy Luicy",
    "The Weeknd", "Bruno Mars", "Taylor Swift", "Billie Eilish", "Drake", "Coldplay",
    "SZA", "Arctic Monkeys", "YOASOBI", "Fujii Kaze", "NewJeans", "BTS"
)

@Composable
fun TasteOnboardingScreen(
    ytMusic: YtMusicClient,
    initialArtists: List<TasteArtistSeed>,
    initialSongs: List<Song>,
    isEditingFromSettings: Boolean,
    onSave: (List<TasteArtistSeed>, List<Song>) -> Unit,
    onSkipOrBack: () -> Unit
) {
    val c = LocalZunifyColors.current
    val scope = rememberCoroutineScope()

    var step by remember { mutableIntStateOf(0) } // 0 = Artis, 1 = Lagu
    var query by remember { mutableStateOf("") }
    val selectedArtists = remember { mutableStateListOf<TasteArtistSeed>().apply { addAll(initialArtists) } }
    val selectedSongs = remember { mutableStateListOf<Song>().apply { addAll(initialSongs) } }

    var artistResults by remember { mutableStateOf<List<TasteArtistSeed>>(emptyList()) }
    var songResults by remember { mutableStateOf<List<Song>>(emptyList()) }
    var suggestedSongs by remember { mutableStateOf<List<Song>>(emptyList()) }
    var isLoading by remember { mutableStateOf(false) }

    LaunchedEffect(query, step) {
        val q = query.trim()
        if (q.isEmpty()) {
            artistResults = emptyList()
            songResults = emptyList()
            return@LaunchedEffect
        }
        delay(320L)
        isLoading = true
        if (step == 0) {
            artistResults = ytMusic.searchArtists(q, 12).map {
                TasteArtistSeed(it.name, it.avatarUrl, it.browseId)
            }
        } else {
            songResults = ytMusic.searchSongs(q, 16)
        }
        isLoading = false
    }

    LaunchedEffect(step) {
        if (step == 1 && suggestedSongs.isEmpty()) {
            isLoading = true
            val seeds = selectedArtists.take(3).map { it.name }.ifEmpty { listOf("Pop Indonesia Hits") }
            val collected = LinkedHashMap<String, Song>()
            for (a in seeds) {
                ytMusic.searchSongs(a, 6).forEach { collected.putIfAbsent(it.videoId, it) }
            }
            suggestedSongs = collected.values.toList()
            isLoading = false
        }
    }

    val minRequired = 3
    val count = if (step == 0) selectedArtists.size else selectedSongs.size
    val canProceed = count >= minRequired

    ZunifyBackdrop {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
        ) {
            // Top bar
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                if (step == 1 || isEditingFromSettings) {
                    ZunifyIconButton(
                        icon = Icons.AutoMirrored.Rounded.ArrowBack,
                        size = 38.dp,
                        onClick = {
                            if (step == 1) {
                                step = 0
                                query = ""
                            } else onSkipOrBack()
                        }
                    )
                    Spacer(Modifier.width(10.dp))
                }
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = if (step == 0) "Pilih Artis Favorit" else "Pilih Lagu Favorit",
                        color = c.textPrimary,
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Black
                    )
                    Text(
                        text = "Minimal $minRequired pilihan agar rekomendasi Beranda makin akurat",
                        color = c.textMuted,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                Text(
                    text = if (isEditingFromSettings) "Tutup" else "Lewati",
                    color = c.uiAccentText,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.ExtraBold,
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .clickable { onSkipOrBack() }
                        .padding(horizontal = 8.dp, vertical = 6.dp)
                )
            }

            // Search bar
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                placeholder = {
                    Text(
                        if (step == 0) "Cari artis favorit..." else "Cari judul lagu favorit...",
                        color = c.textMuted
                    )
                },
                leadingIcon = { Icon(Icons.Rounded.Search, null, tint = c.textMuted) },
                trailingIcon = if (query.isNotEmpty()) {
                    {
                        Icon(
                            Icons.Rounded.Close,
                            null,
                            tint = c.textMuted,
                            modifier = Modifier.clickable { query = "" }
                        )
                    }
                } else null,
                singleLine = true,
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp)
            )

            // Selected chips strip
            val hasChips = (step == 0 && selectedArtists.isNotEmpty()) || (step == 1 && selectedSongs.isNotEmpty())
            if (hasChips) {
                Spacer(Modifier.height(10.dp))
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 16.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (step == 0) {
                        items(selectedArtists, key = { it.name }) { a ->
                            ZunifyPillButton(
                                label = a.name,
                                icon = Icons.Rounded.Close,
                                active = true,
                                onClick = { selectedArtists.removeAll { it.name.equals(a.name, true) } }
                            )
                        }
                    } else {
                        items(selectedSongs, key = { it.videoId }) { s ->
                            ZunifyPillButton(
                                label = s.title,
                                icon = Icons.Rounded.Close,
                                active = true,
                                onClick = { selectedSongs.removeAll { it.videoId == s.videoId } }
                            )
                        }
                    }
                }
            }

            Spacer(Modifier.height(12.dp))

            // Main grid/list
            Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                if (isLoading && ((step == 0 && query.isNotBlank()) || (step == 1 && suggestedSongs.isEmpty() && songResults.isEmpty()))) {
                    CircularProgressIndicator(
                        color = c.uiAccent,
                        modifier = Modifier.align(Alignment.Center)
                    )
                } else if (step == 0) {
                    val items = if (query.isNotBlank()) artistResults else STARTER_ARTISTS.map { TasteArtistSeed(it) }
                    LazyVerticalGrid(
                        columns = GridCells.Fixed(3),
                        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 4.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalArrangement = Arrangement.spacedBy(14.dp)
                    ) {
                        items(items, key = { it.name }) { artist ->
                            val isSel = selectedArtists.any { it.name.equals(artist.name, true) }
                            val initials = artist.name.split(" ").take(2)
                                .mapNotNull { it.firstOrNull()?.uppercaseChar() }.joinToString("")
                            val hashCol = Color(
                                listOf(0xFFE57373, 0xFF64B5F6, 0xFF81C784, 0xFFFFB74D, 0xFFBA68C8, 0xFF4DB6AC)
                                    [kotlin.math.abs(artist.name.hashCode()) % 6]
                            )
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier.clickable {
                                    if (isSel) selectedArtists.removeAll { it.name.equals(artist.name, true) }
                                    else selectedArtists.add(artist)
                                }
                            ) {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .aspectRatio(1f)
                                        .clip(CircleShape)
                                        .border(
                                            width = if (isSel) 2.6.dp else 1.dp,
                                            color = if (isSel) c.uiAccent else c.divider,
                                            shape = CircleShape
                                        )
                                        .background(
                                            Brush.linearGradient(listOf(hashCol, hashCol.copy(alpha = 0.65f)))
                                        ),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(initials, color = Color.White, fontSize = 20.sp, fontWeight = FontWeight.Black)
                                    if (artist.thumbnailUrl.isNotBlank()) {
                                        AsyncImage(
                                            model = artist.thumbnailUrl,
                                            contentDescription = artist.name,
                                            contentScale = ContentScale.Crop,
                                            modifier = Modifier.matchParentSize()
                                        )
                                    }
                                    if (isSel) {
                                        Box(
                                            modifier = Modifier
                                                .align(Alignment.BottomEnd)
                                                .padding(4.dp)
                                                .size(22.dp)
                                                .clip(CircleShape)
                                                .background(c.uiAccent),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Icon(Icons.Rounded.Check, null, tint = c.onAccent, modifier = Modifier.size(14.dp))
                                        }
                                    }
                                }
                                Spacer(Modifier.height(6.dp))
                                Text(
                                    text = artist.name,
                                    color = if (isSel) c.uiAccentText else c.textPrimary,
                                    fontSize = 11.8.sp,
                                    fontWeight = if (isSel) FontWeight.ExtraBold else FontWeight.SemiBold,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                    textAlign = TextAlign.Center
                                )
                            }
                        }
                    }
                } else {
                    val list = if (query.isNotBlank()) songResults else suggestedSongs
                    LazyColumn(
                        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 4.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(list, key = { it.videoId }) { song ->
                            val isSel = selectedSongs.any { it.videoId == song.videoId }
                            val shape = RoundedCornerShape(14.dp)
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(shape)
                                    .background(if (isSel) c.uiAccent.copy(alpha = 0.16f) else c.cardBg)
                                    .border(
                                        BorderStroke(if (isSel) 1.5.dp else 0.9.dp, if (isSel) c.uiAccent else c.divider),
                                        shape
                                    )
                                    .clickable {
                                        if (isSel) selectedSongs.removeAll { it.videoId == song.videoId }
                                        else selectedSongs.add(song)
                                    }
                                    .padding(10.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                ZunifyArtwork(url = song.compactThumbUrl, size = 46.dp, cornerRadius = 10.dp)
                                Spacer(Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(song.title, color = c.textPrimary, fontWeight = FontWeight.Bold, fontSize = 14.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text(song.artist, color = c.textMuted, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                                if (isSel) {
                                    Icon(Icons.Rounded.Check, null, tint = c.uiAccent, modifier = Modifier.size(20.dp))
                                }
                            }
                        }
                    }
                }
            }

            // Bottom sticky CTA bar
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(c.scaffoldBg.copy(alpha = 0.94f))
                    .border(BorderStroke(0.8.dp, c.divider))
                    .padding(horizontal = 18.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text(
                        text = if (step == 0) "$count / $minRequired Artis" else "$count / $minRequired Lagu",
                        color = if (canProceed) c.uiAccentText else c.textPrimary,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Black
                    )
                    Text(
                        text = if (canProceed) "Siap lanjut!" else "Pilih ${(minRequired - count).coerceAtLeast(0)} lagi",
                        color = c.textMuted,
                        fontSize = 11.sp
                    )
                }
                Spacer(Modifier.width(14.dp))
                ZunifyPillButton(
                    label = if (step == 0) "Lanjut Pilih Lagu" else "Simpan & Racik Beranda",
                    active = canProceed,
                    onClick = {
                        if (!canProceed) return@ZunifyPillButton
                        if (step == 0) {
                            step = 1
                            query = ""
                            suggestedSongs = emptyList()
                        } else {
                            scope.launch {
                                onSave(selectedArtists.toList(), selectedSongs.toList())
                            }
                        }
                    },
                    modifier = Modifier.weight(1f).height(46.dp)
                )
            }
        }
    }
}
