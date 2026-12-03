package com.fannz.zunify.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.AppInfo
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.model.UpdateInfo
import com.fannz.zunify.ui.components.SongActionBottomSheet
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.player.NowPlayingScreen
import com.fannz.zunify.ui.screens.ArtistProfileScreen
import com.fannz.zunify.ui.screens.HomeScreen
import com.fannz.zunify.ui.screens.LibraryScreen
import com.fannz.zunify.ui.screens.SearchScreen
import com.fannz.zunify.ui.screens.SettingsScreen
import com.fannz.zunify.ui.screens.TasteOnboardingScreen
import com.fannz.zunify.ui.screens.ThemeStudioScreen
import com.fannz.zunify.ui.screens.WelcomeOnboardingScreen
import com.fannz.zunify.ui.sheets.QrisDonationSheet
import com.fannz.zunify.ui.sheets.ShareCardSheet
import com.fannz.zunify.ui.sheets.UpdateBottomSheet
import com.fannz.zunify.ui.sheets.WeeklyRapotSheet
import com.fannz.zunify.ui.sheets.WhatsNewV3Sheet
import com.fannz.zunify.ui.sheets.ZidnyBirthdayDialog
import com.fannz.zunify.ui.sheets.shouldShowZidnyBirthdayGreeting
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import kotlinx.coroutines.delay

/**
 * Complete Root Shell for Zunify v3.0.0 Native (Kotlin + Jetpack Compose + Media3):
 * - Welcome Onboarding -> Selera Musik -> 4-Tab Lazy Shell + Unified Floating Capsule Dock
 * - Smooth slide-up Now Playing (3 Themes including Classic iPod), Artist Profile, Theme Studio,
 *   Weekly Rapot, Share Card, Zidny Birthday Greeting (10 Dec 2026, cutoff > 13 Dec), What's New, QRIS & Updater.
 */
@Composable
fun ZunifyRootShell(app: ZunifyApp) {
    val lib by app.library.state.collectAsState()
    val pb by app.playback.state.collectAsState()

    if (!lib.hasCompletedOnboarding) {
        WelcomeOnboardingScreen(
            initialName = lib.username,
            onComplete = { app.library.completeOnboarding(it) }
        )
        return
    }

    if (!lib.hasCompletedTasteSetup) {
        TasteOnboardingScreen(
            ytMusic = app.ytMusic,
            initialArtists = lib.tasteSeedArtists,
            initialSongs = lib.tasteSeedSongs,
            isEditingFromSettings = false,
            onSave = { a, s -> app.library.saveTastePreferences(a, s) },
            onSkipOrBack = { app.library.skipTasteSetup() }
        )
        return
    }

    var selectedTab by remember { mutableIntStateOf(0) }
    var showNowPlaying by remember { mutableStateOf(false) }
    var openArtist by remember { mutableStateOf<Pair<String, String?>?>(null) }
    var showThemeStudio by remember { mutableStateOf(false) }
    var showTasteEditor by remember { mutableStateOf(false) }
    var showRapot by remember { mutableStateOf(false) }
    var showWhatsNew by remember { mutableStateOf(false) }
    var showQris by remember { mutableStateOf(false) }
    var showZidnyDialog by remember { mutableStateOf(false) }
    var shareCardSong by remember { mutableStateOf<Song?>(null) }
    var actionSheetTarget by remember { mutableStateOf<Pair<Song, String?>?>(null) }
    var pendingUpdate by remember { mutableStateOf<UpdateInfo?>(null) }

    // Startup sequence: Zidny Birthday (<= 13 Dec 2026) -> What's New v3.0.0 -> Silent Update Check
    LaunchedEffect(Unit) {
        delay(1200L)
        if (shouldShowZidnyBirthdayGreeting(app)) {
            showZidnyDialog = true
        } else if (app.prefs.seenWhatsNewVersion != AppInfo.VERSION) {
            app.prefs.seenWhatsNewVersion = AppInfo.VERSION
            showWhatsNew = true
        }
        val upd = app.updateService.checkForUpdate(manual = false)
        if (upd != null) pendingUpdate = upd
    }

    // Intercept system back button cleanly for full-screen overlays
    BackHandler(
        enabled = showNowPlaying || openArtist != null || showThemeStudio || showTasteEditor || selectedTab != 0
    ) {
        when {
            showNowPlaying -> showNowPlaying = false
            showThemeStudio -> showThemeStudio = false
            showTasteEditor -> showTasteEditor = false
            openArtist != null -> openArtist = null
            selectedTab != 0 -> selectedTab = 0
        }
    }

    ZunifyBackdrop {
        Box(modifier = Modifier.fillMaxSize()) {
            // 1. Primary 4-Tab Content (Lazy mount per tab for fast cold start & minimal RAM!)
            AnimatedContent(
                targetState = selectedTab,
                transitionSpec = { fadeIn(tween(150)) togetherWith fadeOut(tween(110)) },
                label = "main_tabs",
                modifier = Modifier.fillMaxSize()
            ) { tab ->
                when (tab) {
                    0 -> HomeScreen(
                        app = app,
                        onOpenRapot = { showRapot = true },
                        onOpenArtist = { name, bid -> openArtist = name to bid },
                        onOpenSongActions = { song -> actionSheetTarget = song to null }
                    )
                    1 -> SearchScreen(
                        app = app,
                        onOpenArtist = { name, bid -> openArtist = name to bid },
                        onOpenSongActions = { song -> actionSheetTarget = song to null }
                    )
                    2 -> LibraryScreen(
                        app = app,
                        onOpenSongActions = { song, plId -> actionSheetTarget = song to plId }
                    )
                    else -> SettingsScreen(
                        app = app,
                        onOpenThemeStudio = { showThemeStudio = true },
                        onOpenTasteEditor = { showTasteEditor = true },
                        onOpenWhatsNew = { showWhatsNew = true },
                        onOpenQris = { showQris = true }
                    )
                }
            }

            // 2. Full-Screen Artist Profile Overlay (still shows floating dock below!)
            openArtist?.let { (name, bid) ->
                ArtistProfileScreen(
                    app = app,
                    artistName = name,
                    browseId = bid,
                    onBack = { openArtist = null },
                    onOpenSongActions = { song -> actionSheetTarget = song to null }
                )
            }

            // 3. Unified Floating Dynamic Capsule Dock
            if (!showThemeStudio && !showTasteEditor) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .fillMaxWidth()
                        .navigationBarsPadding()
                        .padding(horizontal = 12.dp, vertical = 8.dp)
                ) {
                    UnifiedFloatingDock(
                        app = app,
                        selectedTab = selectedTab,
                        hasCurrentSong = pb.currentSong != null,
                        onSelectTab = {
                            openArtist = null
                            selectedTab = it
                        },
                        onOpenNowPlaying = { showNowPlaying = true }
                    )
                }
            }

            // 4. Full-Screen Theme Studio Overlay
            AnimatedVisibility(
                visible = showThemeStudio,
                enter = fadeIn(tween(180)),
                exit = fadeOut(tween(140))
            ) {
                ThemeStudioScreen(app = app, onBack = { showThemeStudio = false })
            }

            // 5. Full-Screen Taste Editor Overlay
            AnimatedVisibility(
                visible = showTasteEditor,
                enter = fadeIn(tween(180)),
                exit = fadeOut(tween(140))
            ) {
                TasteOnboardingScreen(
                    ytMusic = app.ytMusic,
                    initialArtists = lib.tasteSeedArtists,
                    initialSongs = lib.tasteSeedSongs,
                    isEditingFromSettings = true,
                    onSave = { a, s ->
                        app.library.saveTastePreferences(a, s)
                        showTasteEditor = false
                    },
                    onSkipOrBack = { showTasteEditor = false }
                )
            }

            // 6. Full-Screen Slide-Up Now Playing Overlay (Liquid Glass / Neo-Brutalism / Classic iPod)
            AnimatedVisibility(
                visible = showNowPlaying && pb.currentSong != null,
                enter = slideInVertically(tween(260)) { it } + fadeIn(tween(180)),
                exit = slideOutVertically(tween(220)) { it } + fadeOut(tween(140))
            ) {
                NowPlayingScreen(
                    app = app,
                    onDismiss = { showNowPlaying = false },
                    onOpenArtist = { name, bid ->
                        showNowPlaying = false
                        openArtist = name to bid
                    },
                    onOpenShareCard = { song -> shareCardSong = song }
                )
            }
        }
    }

    // --- Global Modals & Bottom Sheets ---
    actionSheetTarget?.let { (song, plId) ->
        SongActionBottomSheet(
            song = song,
            isFavorite = lib.isFavorite(song.videoId),
            isDownloaded = lib.isDownloaded(song.videoId),
            playlists = lib.playlists,
            canRemoveFromPlaylist = plId != null,
            onDismiss = { actionSheetTarget = null },
            onPlayNext = { app.playback.playNextInQueue(song) },
            onAddToQueue = { app.playback.addToQueue(song) },
            onToggleFavorite = { app.library.toggleFavorite(song) },
            onDownloadToggle = {
                if (lib.isDownloaded(song.videoId)) app.library.deleteDownload(song.videoId)
                else app.library.downloadSong(song)
            },
            onAddToPlaylist = { targetId -> app.library.addSongToPlaylist(targetId, song) },
            onCreatePlaylistWithSong = { name -> app.library.createPlaylist(name, song) },
            onOpenArtist = { openArtist = song.artist to song.browseId },
            onRemoveFromPlaylist = plId?.let { id -> { app.library.removeSongFromPlaylist(id, song.videoId) } }
        )
    }

    if (showRapot) WeeklyRapotSheet(app = app, onDismiss = { showRapot = false })
    if (showWhatsNew) WhatsNewV3Sheet(onDismiss = { showWhatsNew = false })
    if (showQris) QrisDonationSheet(onDismiss = { showQris = false })
    shareCardSong?.let { s -> ShareCardSheet(app = app, song = s, onDismiss = { shareCardSong = null }) }
    pendingUpdate?.let { u -> UpdateBottomSheet(app = app, info = u, onDismiss = { pendingUpdate = null }) }
    if (showZidnyDialog) {
        ZidnyBirthdayDialog(
            onDismiss = {
                app.prefs.seenZidnyBirthday2026 = true
                showZidnyDialog = false
                if (app.prefs.seenWhatsNewVersion != AppInfo.VERSION) {
                    app.prefs.seenWhatsNewVersion = AppInfo.VERSION
                    showWhatsNew = true
                }
            }
        )
    }
}

@Composable
fun UnifiedFloatingDock(
    app: ZunifyApp,
    selectedTab: Int,
    hasCurrentSong: Boolean,
    onSelectTab: (Int) -> Unit,
    onOpenNowPlaying: () -> Unit
) {
    val c = LocalZunifyColors.current
    val dockShape = RoundedCornerShape(
        when (c.themeMode) {
            UiThemeMode.NEO_BRUTALISM -> 16.dp
            UiThemeMode.CLASSIC_IPOD -> 18.dp
            UiThemeMode.LIQUID_GLASS -> 26.dp
        }
    )
    val dockBg = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> c.cardBg
        UiThemeMode.CLASSIC_IPOD -> c.cardBg
        UiThemeMode.LIQUID_GLASS -> if (c.oledDarkMode) Color(0xF20C0F16) else Color(0xE8121828)
    }
    val dockBorder = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> c.brutalBorder
        UiThemeMode.CLASSIC_IPOD -> c.ipodWheelBorder
        UiThemeMode.LIQUID_GLASS -> Color(0x28FFFFFF)
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(dockShape)
            .background(dockBg)
            .border(BorderStroke(if (c.isBrutal) 1.8.dp else 1.dp, dockBorder), dockShape)
    ) {
        if (hasCurrentSong) {
            MiniPlayerBar(app = app, onOpenNowPlaying = onOpenNowPlaying)
            HorizontalDivider(color = c.divider, thickness = if (c.isBrutal) 1.4.dp else 0.7.dp)
        }
        SlimNavBarRow(selectedTab = selectedTab, onSelectTab = onSelectTab)
    }
}

@Composable
private fun MiniPlayerBar(
    app: ZunifyApp,
    onOpenNowPlaying: () -> Unit
) {
    val c = LocalZunifyColors.current
    val pb by app.playback.state.collectAsState()
    val song = pb.currentSong ?: return

    Column(modifier = Modifier.fillMaxWidth().clickable(onClick = onOpenNowPlaying)) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            ZunifyArtwork(url = song.compactThumbUrl, size = 42.dp, cornerRadius = 10.dp)
            Spacer(Modifier.width(10.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = song.title,
                    color = c.textPrimary,
                    fontSize = 13.5.sp,
                    fontWeight = FontWeight.ExtraBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = song.artist,
                    color = c.textMuted,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (pb.isLoading) {
                CircularProgressIndicator(
                    color = c.uiAccent,
                    strokeWidth = 2.dp,
                    modifier = Modifier.padding(end = 8.dp).size(22.dp)
                )
            } else {
                IconButton(onClick = { app.playback.togglePlayPause() }) {
                    Box(
                        modifier = Modifier
                            .size(34.dp)
                            .clip(CircleShape)
                            .background(c.uiAccent),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = if (pb.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                            contentDescription = "Play/Pause",
                            tint = c.onAccent,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                }
            }
            IconButton(onClick = { app.playback.skipNext(manual = true) }) {
                Icon(Icons.Rounded.SkipNext, contentDescription = "Berikutnya", tint = c.textPrimary, modifier = Modifier.size(22.dp))
            }
        }
        MiniPlayerProgressBar(app = app, durationMs = pb.durationMs)
    }
}

@Composable
private fun MiniPlayerProgressBar(app: ZunifyApp, durationMs: Long) {
    val c = LocalZunifyColors.current
    val posMs by app.playback.positionMs.collectAsState()
    val ratio = if (durationMs > 0L) (posMs.toFloat() / durationMs.toFloat()).coerceIn(0f, 1f) else 0f
    LinearProgressIndicator(
        progress = { ratio },
        color = c.uiAccent,
        trackColor = c.divider.copy(alpha = 0.35f),
        modifier = Modifier.fillMaxWidth().height(2.dp)
    )
}

private data class NavTabDef(val icon: ImageVector, val label: String)

private val NAV_TABS = listOf(
    NavTabDef(Icons.Rounded.Home, "Beranda"),
    NavTabDef(Icons.Rounded.Search, "Cari"),
    NavTabDef(Icons.Rounded.LibraryMusic, "Koleksi"),
    NavTabDef(Icons.Rounded.Tune, "Pengaturan")
)

@Composable
private fun SlimNavBarRow(
    selectedTab: Int,
    onSelectTab: (Int) -> Unit
) {
    val c = LocalZunifyColors.current
    Row(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 5.dp),
        horizontalArrangement = Arrangement.SpaceEvenly
    ) {
        NAV_TABS.forEachIndexed { idx, tab ->
            val selected = selectedTab == idx
            val pillShape = RoundedCornerShape(if (c.isBrutal) 11.dp else 18.dp)
            val pillBg = when {
                !selected -> Color.Transparent
                c.isBrutal -> c.accent
                else -> c.uiAccent.copy(alpha = 0.16f)
            }
            val iconFg = when {
                selected && c.isBrutal -> c.onAccent
                selected -> c.uiAccent
                else -> c.textSecondary
            }
            val labelFg = when {
                selected && c.isBrutal -> c.onAccent
                selected -> c.textPrimary
                else -> c.textMuted
            }
            Column(
                modifier = Modifier
                    .weight(1f)
                    .clip(pillShape)
                    .background(pillBg)
                    .then(
                        if (selected && c.isBrutal) Modifier.border(1.5.dp, c.brutalBorder, pillShape)
                        else if (selected && c.isIpod) Modifier.border(1.dp, c.uiAccent.copy(alpha = 0.45f), pillShape)
                        else Modifier
                    )
                    .clickable { onSelectTab(idx) }
                    .padding(vertical = 6.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Icon(tab.icon, contentDescription = tab.label, tint = iconFg, modifier = Modifier.size(20.dp))
                Spacer(Modifier.height(2.dp))
                Text(
                    text = tab.label,
                    color = labelFg,
                    fontSize = 10.sp,
                    fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
    }
}
