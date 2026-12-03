package com.fannz.zunify.ui.screens

import android.graphics.BitmapFactory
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
import androidx.compose.foundation.layout.imePadding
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
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.fannz.zunify.data.YtMusicClient
import com.fannz.zunify.data.ZunifyPrefs
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.TasteArtistSeed
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.components.ZunifyPillButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private val STARTER_ARTISTS = listOf(
    "Hindia", "Tulus", "Nadin Amizah", "Bernadya", "Sheila On 7", "Dewa 19",
    "Mahalini", "Tiara Andini", "Lyodra", "Fiersa Besari", "Juicy Luicy", "Pamungkas",
    "The Weeknd", "Taylor Swift", "Bruno Mars", "Billie Eilish", "Coldplay", "Arctic Monkeys",
    "One Direction", "Ed Sheeran", "YOASOBI", "BTS", "BLACKPINK", "NewJeans"
)

/**
 * Welcome Onboarding matching Flutter `onboarding_screen.dart`:
 * - 128x128 official `assets/images/zunify_logo.png` with glow/brutal framing
 * - Clean 36sp "Zunify" title, Person prefix icon, IME Done submit, & "Masuk" CTA
 */
@Composable
fun WelcomeOnboardingScreen(
    initialName: String,
    onComplete: (String) -> Unit
) {
    val c = LocalZunifyColors.current
    val ctx = LocalContext.current
    var name by remember { mutableStateOf(if (initialName == "Fannz") "" else initialName) }
    val logoBmp = remember {
        runCatching { ctx.assets.open("images/zunify_logo.png").use { BitmapFactory.decodeStream(it) } }.getOrNull()
    }

    ZunifyBackdrop(intensity = 0.56f) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .imePadding()
                .padding(horizontal = 24.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            val logoShape = RoundedCornerShape(28.dp)
            val logoMod = if (c.isBrutal) {
                Modifier
                    .size(128.dp)
                    .brutalHardShadow(4.dp, 28.dp, c.brutalShadow)
                    .clip(logoShape)
                    .border(2.2.dp, c.brutalBorder, logoShape)
            } else {
                Modifier
                    .size(128.dp)
                    .shadow(22.dp, logoShape, ambientColor = c.uiAccent, spotColor = c.uiAccent)
                    .clip(logoShape)
            }
            Box(modifier = logoMod.background(c.cardBg), contentAlignment = Alignment.Center) {
                if (logoBmp != null) {
                    Image(
                        bitmap = logoBmp.asImageBitmap(),
                        contentDescription = "Zunify",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize()
                    )
                }
            }

            Spacer(Modifier.height(22.dp))
            Text(
                text = "Zunify",
                color = c.textPrimary,
                fontSize = 36.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = (-0.8).sp
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = "Musik lossless, lirik sinkron & personalisasi tanpa batas.",
                color = c.textSecondary,
                fontSize = 13.5.sp,
                textAlign = TextAlign.Center
            )

            Spacer(Modifier.height(28.dp))
            ZunifySurface(cornerRadius = 28.dp, paddingHorizontal = 22.dp, paddingVertical = 22.dp) {
                Column(modifier = Modifier.fillMaxWidth()) {
                    Text(
                        text = "Siapa nama panggilan kamu?",
                        color = c.textPrimary,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Spacer(Modifier.height(10.dp))
                    OutlinedTextField(
                        value = name,
                        onValueChange = { if (it.length <= 24) name = it },
                        placeholder = { Text("Masukkan namamu...") },
                        leadingIcon = { Icon(Icons.Rounded.Person, null, tint = c.uiAccentText) },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(
                            capitalization = KeyboardCapitalization.Words,
                            imeAction = ImeAction.Done
                        ),
                        keyboardActions = KeyboardActions(
                            onDone = { if (name.trim().isNotEmpty()) onComplete(name.trim()) }
                        ),
                        shape = RoundedCornerShape(16.dp),
                        modifier = Modifier.fillMaxWidth()
                    )
                    Spacer(Modifier.height(16.dp))
                    ZunifyPillButton(
                        label = "Masuk",
                        active = true,
                        onClick = {
                            val clean = name.trim()
                            if (clean.isNotEmpty()) onComplete(clean)
                        },
                        modifier = Modifier.fillMaxWidth().height(46.dp)
                    )
                }
            }
        }
    }
}

/**
 * 2-Step Selera Musik Onboarding matching Flutter `taste_onboarding_screen.dart`:
 * - Step progress bar + "TAHAP 1 DARI 2" / "TAHAP 2 DARI 2"
 * - Parallel hydration + disk caching of ALL 24 starter artist real photos!
 * - Unclipped selection checkmark outside CircleShape with 2dp cutout border!
 * - Selected chips with 22dp mini circular thumbnails + Skip preserves already-selected artists!
 */
@Composable
fun TasteOnboardingScreen(
    ytMusic: YtMusicClient,
    prefs: ZunifyPrefs,
    initialArtists: List<TasteArtistSeed>,
    initialSongs: List<Song>,
    isEditingFromSettings: Boolean,
    onSave: (List<TasteArtistSeed>, List<Song>) -> Unit,
    onSkipOrBack: (List<TasteArtistSeed>, List<Song>) -> Unit
) {
    val c = LocalZunifyColors.current
    val scope = rememberCoroutineScope()

    var step by remember { mutableIntStateOf(0) }
    var selectedArtists by remember { mutableStateOf(initialArtists) }
    var selectedSongs by remember { mutableStateOf(initialSongs) }

    var artistQuery by remember { mutableStateOf("") }
    var starterThumbs by remember { mutableStateOf(prefs.loadStarterArtistThumbs()) }
    var artistResults by remember { mutableStateOf<List<TasteArtistSeed>>(emptyList()) }
    var artistLoading by remember { mutableStateOf(false) }

    var songQuery by remember { mutableStateOf("") }
    var songResults by remember { mutableStateOf<List<Song>>(emptyList()) }
    var songLoading by remember { mutableStateOf(false) }

    // Hydrate real starter artist photos in parallel + cache to prefs (matching Flutter!)
    LaunchedEffect(Unit) {
        val missing = STARTER_ARTISTS.filter { starterThumbs[it].isNullOrBlank() }
        if (missing.isNotEmpty()) {
            val updated = HashMap(starterThumbs)
            for (batch in missing.chunked(6)) {
                val res = coroutineScope {
                    batch.map { name ->
                        async { name to ytMusic.searchArtists(name, 1).firstOrNull()?.avatarUrl.orEmpty() }
                    }.awaitAll()
                }
                for ((n, url) in res) {
                    if (url.isNotBlank()) updated[n] = url
                }
                starterThumbs = HashMap(updated)
            }
            prefs.saveStarterArtistThumbs(updated)
        }
    }

    LaunchedEffect(artistQuery) {
        if (artistQuery.trim().length < 2) {
            artistResults = emptyList()
            return@LaunchedEffect
        }
        delay(280)
        artistLoading = true
        artistResults = ytMusic.searchArtists(artistQuery.trim(), 12).map {
            TasteArtistSeed(it.name, it.avatarUrl, it.browseId)
        }
        artistLoading = false
    }

    LaunchedEffect(step, songQuery) {
        if (step != 1) return@LaunchedEffect
        val q = songQuery.trim()
        if (q.length >= 2) delay(280)
        songLoading = true
        val effectiveQuery = if (q.length >= 2) q else {
            selectedArtists.firstOrNull()?.name ?: "Lagu Hits Indonesia Pop"
        }
        songResults = ytMusic.searchSongs(effectiveQuery, 18)
        songLoading = false
    }

    val displayedArtists = remember(artistQuery, artistResults, starterThumbs) {
        if (artistQuery.trim().length >= 2) artistResults
        else STARTER_ARTISTS.map { TasteArtistSeed(it, starterThumbs[it].orEmpty()) }
    }

    ZunifyBackdrop {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
        ) {
            // Top bar with Back / Step Label / Skip
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                if (step == 1 || isEditingFromSettings) {
                    ZunifyIconButton(
                        icon = Icons.AutoMirrored.Rounded.ArrowBack,
                        onClick = { if (step == 1) step = 0 else onSkipOrBack(selectedArtists, selectedSongs) },
                        size = 38.dp
                    )
                    Spacer(Modifier.width(12.dp))
                }
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = if (step == 0) "TAHAP 1 DARI 2" else "TAHAP 2 DARI 2",
                        color = c.uiAccentText,
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Black,
                        letterSpacing = 1.2.sp
                    )
                    Text(
                        text = if (step == 0) "Pilih Artis Favoritmu" else "Pilih Lagu Favoritmu",
                        color = c.textPrimary,
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Black
                    )
                }
                if (!isEditingFromSettings) {
                    TextButton(onClick = { onSkipOrBack(selectedArtists, selectedSongs) }) {
                        Text(
                            text = if (step == 1 && selectedArtists.isNotEmpty()) "Lewati & Selesai" else "Lewati",
                            color = c.textMuted,
                            fontWeight = FontWeight.Bold,
                            fontSize = 12.5.sp
                        )
                    }
                }
            }

            // 2-Step Progress Bar
            LinearProgressIndicator(
                progress = { if (step == 0) 0.5f else 1.0f },
                color = c.uiAccent,
                trackColor = c.divider,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .height(3.5.dp)
                    .clip(RoundedCornerShape(99.dp))
            )

            Spacer(Modifier.height(10.dp))

            // Search input
            OutlinedTextField(
                value = if (step == 0) artistQuery else songQuery,
                onValueChange = { if (step == 0) artistQuery = it else songQuery = it },
                placeholder = {
                    Text(if (step == 0) "Cari artis favoritmu..." else "Cari judul lagu favorit...")
                },
                leadingIcon = { Icon(Icons.Rounded.Search, null, tint = c.textMuted) },
                singleLine = true,
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
            )

            // Selected Chips with 22dp Mini Circular Thumbnails!
            if (step == 0 && selectedArtists.isNotEmpty()) {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    items(selectedArtists, key = { it.name }) { seed ->
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(99.dp))
                                .background(c.uiAccent.copy(alpha = 0.18f))
                                .border(1.dp, c.uiAccent.copy(alpha = 0.5f), RoundedCornerShape(99.dp))
                                .clickable { selectedArtists = selectedArtists.filterNot { it.name.equals(seed.name, true) } }
                                .padding(start = 5.dp, end = 9.dp, top = 4.dp, bottom = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Box(
                                modifier = Modifier.size(22.dp).clip(CircleShape).background(c.uiAccent),
                                contentAlignment = Alignment.Center
                            ) {
                                val thumb = seed.thumbnailUrl.ifBlank { starterThumbs[seed.name].orEmpty() }
                                if (thumb.isNotBlank()) {
                                    AsyncImage(thumb, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                                } else {
                                    Text(seed.name.take(1).uppercase(), color = c.onAccent, fontSize = 10.sp, fontWeight = FontWeight.Black)
                                }
                            }
                            Spacer(Modifier.width(6.dp))
                            Text(seed.name, color = c.textPrimary, fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                            Spacer(Modifier.width(5.dp))
                            Icon(Icons.Rounded.Close, null, tint = c.textMuted, modifier = Modifier.size(13.dp))
                        }
                    }
                }
            }

            // Main Grid / List
            Box(modifier = Modifier.weight(1f)) {
                if (step == 0) {
                    if (artistLoading) {
                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            CircularProgressIndicator(color = c.uiAccent)
                        }
                    } else {
                        LazyVerticalGrid(
                            columns = GridCells.Fixed(3),
                            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 10.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            items(displayedArtists, key = { it.name }) { seed ->
                                val isSel = selectedArtists.any { it.name.equals(seed.name, true) }
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(14.dp))
                                        .clickable {
                                            selectedArtists = if (isSel) {
                                                selectedArtists.filterNot { it.name.equals(seed.name, true) }
                                            } else {
                                                selectedArtists + seed
                                            }
                                        }
                                        .padding(4.dp)
                                ) {
                                    // UNCLIPPED Stack so selection checkmark sits cleanly outside avatar with 2dp cutout!
                                    Box(modifier = Modifier.size(78.dp), contentAlignment = Alignment.Center) {
                                        Box(
                                            modifier = Modifier
                                                .size(74.dp)
                                                .clip(CircleShape)
                                                .background(c.uiAccent.copy(alpha = 0.16f))
                                                .border(
                                                    BorderStroke(if (isSel) 2.5.dp else 1.2.dp, if (isSel) c.uiAccent else c.divider),
                                                    CircleShape
                                                ),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Text(
                                                text = seed.name.take(2).uppercase(),
                                                color = c.uiAccentText,
                                                fontSize = 18.sp,
                                                fontWeight = FontWeight.Black
                                            )
                                            if (seed.thumbnailUrl.isNotBlank()) {
                                                AsyncImage(
                                                    model = seed.thumbnailUrl,
                                                    contentDescription = seed.name,
                                                    contentScale = ContentScale.Crop,
                                                    modifier = Modifier.fillMaxSize()
                                                )
                                            }
                                        }
                                        if (isSel) {
                                            Box(
                                                modifier = Modifier
                                                    .align(Alignment.BottomEnd)
                                                    .size(24.dp)
                                                    .clip(CircleShape)
                                                    .background(c.uiAccent)
                                                    .border(2.dp, c.scaffoldBg, CircleShape),
                                                contentAlignment = Alignment.Center
                                            ) {
                                                Icon(Icons.Rounded.Check, null, tint = c.onAccent, modifier = Modifier.size(13.dp))
                                            }
                                        }
                                    }
                                    Spacer(Modifier.height(6.dp))
                                    Text(
                                        text = seed.name,
                                        color = if (isSel) c.uiAccentText else c.textPrimary,
                                        fontSize = 11.8.sp,
                                        fontWeight = if (isSel) FontWeight.ExtraBold else FontWeight.SemiBold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                            }
                        }
                    }
                } else {
                    if (songLoading) {
                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            CircularProgressIndicator(color = c.uiAccent)
                        }
                    } else {
                        LazyColumn(
                            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            items(songResults, key = { it.videoId }) { song ->
                                val isSel = selectedSongs.any { it.videoId == song.videoId }
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(if (isSel) c.uiAccent.copy(alpha = 0.14f) else c.subtleFill)
                                        .border(
                                            1.dp,
                                            if (isSel) c.uiAccent else c.divider,
                                            RoundedCornerShape(14.dp)
                                        )
                                        .clickable {
                                            selectedSongs = if (isSel) {
                                                selectedSongs.filterNot { it.videoId == song.videoId }
                                            } else {
                                                selectedSongs + song
                                            }
                                        }
                                        .padding(10.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    ZunifyArtwork(url = song.compactThumbUrl, size = 46.dp, cornerRadius = 10.dp)
                                    Spacer(Modifier.width(12.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(song.title, color = c.textPrimary, fontSize = 13.8.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                        Text(song.artist, color = c.textMuted, fontSize = 11.8.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    }
                                    Box(
                                        modifier = Modifier
                                            .size(24.dp)
                                            .clip(CircleShape)
                                            .background(if (isSel) c.uiAccent else Color.Transparent)
                                            .border(1.5.dp, if (isSel) c.uiAccent else c.textMuted, CircleShape),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        if (isSel) Icon(Icons.Rounded.Check, null, tint = c.onAccent, modifier = Modifier.size(14.dp))
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Sticky Bottom Bar with top-only divider (no 4-sided box!)
            HorizontalDivider(color = c.divider, thickness = 0.8.dp)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(c.scaffoldBg.copy(alpha = 0.94f))
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = if (step == 0) "${selectedArtists.size} artis dipilih" else "${selectedSongs.size} lagu dipilih",
                    color = c.textSecondary,
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f)
                )
                ZunifyPillButton(
                    label = if (step == 0) "Lanjut" else "Simpan & Mulai",
                    active = true,
                    onClick = {
                        if (step == 0) step = 1 else onSave(selectedArtists, selectedSongs)
                    },
                    modifier = Modifier.height(42.dp)
                )
            }
        }
    }
}
