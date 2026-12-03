package com.fannz.zunify.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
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
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.AppInfo
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.model.UpdateInfo
import com.fannz.zunify.system.ZunifyFcmHelper
import com.fannz.zunify.ui.components.MiniAudioSpectrumBars
import com.fannz.zunify.ui.components.SongActionBottomSheet
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.components.extractPrimaryArtistName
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
import com.fannz.zunify.ui.theme.brutalHardShadow
import com.fannz.zunify.ui.theme.liquidOpticalRim
import kotlinx.coroutines.delay
import java.util.Calendar

/**
 * Complete Root Shell matching Flutter v3.0.0's MainShell:
 * - Preserves all 4 tab states alive (IndexedStack-equivalent — switching tabs NEVER wipes Search/Library/scroll!)
 * - Unified Floating Dynamic Capsule Dock with sliding active pill, borderless play button, live 4-bar spectrum,
 *   horizontal swipe left/right skip, and zero-dot progress bar
 * - Full startup flow: Zidny Birthday Push Banner + Dialog (<= 13 Dec 2026) -> What's New v3.0.0 -> Sunday Rapot -> Update Check
 */
@Composable
fun ZunifyRootShell(app: ZunifyApp) {
    val ctx = LocalContext.current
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
            prefs = app.prefs,
            initialArtists = lib.tasteSeedArtists,
            initialSongs = lib.tasteSeedSongs,
            isEditingFromSettings = false,
            onSave = { a, s -> app.library.saveTastePreferences(a, s) },
            onSkipOrBack = { a, s ->
                if (a.isNotEmpty() || s.isNotEmpty()) app.library.saveTastePreferences(a, s)
                else app.library.skipTasteSetup()
            }
        )
        return
    }

    var selectedTab by remember { mutableIntStateOf(0) }
    var visitedTabs by remember { mutableStateOf(setOf(0)) }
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

    // Startup sequence: Zidny Birthday (<= 13 Dec 2026) + BigPicture Notif -> What's New -> Sunday Rapot -> Silent Update Check
    LaunchedEffect(Unit) {
        delay(1000L)
        if (shouldShowZidnyBirthdayGreeting(app)) {
            if (!app.prefs.seenZidnyNotif2026) {
                app.prefs.seenZidnyNotif2026 = true
                ZunifyFcmHelper.postZidnyBirthdayNotification(ctx)
            }
            showZidnyDialog = true
        } else if (app.prefs.seenWhatsNewVersion != AppInfo.VERSION) {
            app.prefs.seenWhatsNewVersion = AppInfo.VERSION
            showWhatsNew = true
        } else {
            // Sunday >= 18:00 automatic Weekly Rapot popup (once per week)
            val cal = Calendar.getInstance()
            val weekId = "${cal.get(Calendar.YEAR)}-W${cal.get(Calendar.WEEK_OF_YEAR)}"
            if (cal.get(Calendar.DAY_OF_WEEK) == Calendar.SUNDAY &&
                cal.get(Calendar.HOUR_OF_DAY) >= 18 &&
                app.prefs.lastRapotPopupWeek != weekId
            ) {
                app.prefs.lastRapotPopupWeek = weekId
                showRapot = true
            }
        }
        val upd = app.updateService.checkForUpdate(manual = false)
        if (upd != null) pendingUpdate = upd
    }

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

    ZunifyBackdrop(imageUrl = pb.currentSong?.highResArtUrl) {
        Box(modifier = Modifier.fillMaxSize()) {
            // 1. Keep-Alive 4-Tab Stack (lazy first mount, then stays alive like Flutter's IndexedStack!)
            TabKeepAliveSlot(active = selectedTab == 0, mounted = 0 in visitedTabs) {
                HomeScreen(
                    app = app,
                    onOpenRapot = { showRapot = true },
                    onOpenThemeStudio = { showThemeStudio = true },
                    onOpenTasteEditor = { showTasteEditor = true },
                    onOpenArtist = { name, bid -> openArtist = name to bid },
                    onOpenSongActions = { song -> actionSheetTarget = song to null }
                )
            }
            TabKeepAliveSlot(active = selectedTab == 1, mounted = 1 in visitedTabs) {
                SearchScreen(
                    app = app,
                    onOpenArtist = { name, bid -> openArtist = name to bid },
                    onOpenSongActions = { song -> actionSheetTarget = song to null }
                )
            }
            TabKeepAliveSlot(active = selectedTab == 2, mounted = 2 in visitedTabs) {
                LibraryScreen(
                    app = app,
                    onOpenSongActions = { song, plId -> actionSheetTarget = song to plId }
                )
            }
            TabKeepAliveSlot(active = selectedTab == 3, mounted = 3 in visitedTabs) {
                SettingsScreen(
                    app = app,
                    onOpenThemeStudio = { showThemeStudio = true },
                    onOpenTasteEditor = { showTasteEditor = true },
                    onOpenWhatsNew = { showWhatsNew = true },
                    onOpenQris = { showQris = true }
                )
            }

            // 2. Unified Floating Dynamic Capsule Dock
            if (!showThemeStudio && !showTasteEditor && openArtist == null) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .fillMaxWidth()
                        .zIndex(5f)
                        .navigationBarsPadding()
                        .padding(horizontal = 12.dp, vertical = 8.dp)
                ) {
                    UnifiedFloatingDock(
                        app = app,
                        selectedTab = selectedTab,
                        hasCurrentSong = pb.currentSong != null,
                        onSelectTab = { tab ->
                            visitedTabs = visitedTabs + tab
                            selectedTab = tab
                        },
                        onOpenNowPlaying = { showNowPlaying = true }
                    )
                }
            }

            // 3. Full-Screen Artist Profile Overlay (pushed cleanly over dock like Flutter Navigator.push)
            openArtist?.let { (name, bid) ->
                Box(modifier = Modifier.fillMaxSize().zIndex(8f)) {
                    ArtistProfileScreen(
                        app = app,
                        artistName = name,
                        browseId = bid,
                        onBack = { openArtist = null },
                        onOpenArtist = { nextName, nextBid -> openArtist = nextName to nextBid },
                        onOpenSongActions = { song -> actionSheetTarget = song to null }
                    )
                }
            }

            // 4. Full-Screen Theme Studio Overlay
            AnimatedVisibility(
                visible = showThemeStudio,
                enter = fadeIn(tween(180)),
                exit = fadeOut(tween(140)),
                modifier = Modifier.zIndex(10f)
            ) {
                ThemeStudioScreen(app = app, onBack = { showThemeStudio = false })
            }

            // 5. Full-Screen Taste Editor Overlay
            AnimatedVisibility(
                visible = showTasteEditor,
                enter = fadeIn(tween(180)),
                exit = fadeOut(tween(140)),
                modifier = Modifier.zIndex(10f)
            ) {
                TasteOnboardingScreen(
                    ytMusic = app.ytMusic,
                    prefs = app.prefs,
                    initialArtists = lib.tasteSeedArtists,
                    initialSongs = lib.tasteSeedSongs,
                    isEditingFromSettings = true,
                    onSave = { a, s ->
                        app.library.saveTastePreferences(a, s)
                        showTasteEditor = false
                    },
                    onSkipOrBack = { _, _ -> showTasteEditor = false }
                )
            }

            // 6. Full-Screen Now Playing Overlay (subtle slide + scale + fade like Flutter)
            AnimatedVisibility(
                visible = showNowPlaying && pb.currentSong != null,
                enter = slideInVertically(tween(240)) { it / 10 } + scaleIn(tween(240), initialScale = 0.97f) + fadeIn(tween(180)),
                exit = slideOutVertically(tween(200)) { it / 8 } + fadeOut(tween(150)),
                modifier = Modifier.zIndex(12f)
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
            onOpenArtist = { openArtist = extractPrimaryArtistName(song.artist) to song.browseId },
            onShareCard = { shareCardSong = song },
            onRemoveFromPlaylist = plId?.let { id -> { app.library.removeSongFromPlaylist(id, song.videoId) } }
        )
    }

    if (showRapot) WeeklyRapotSheet(app = app, onDismiss = { showRapot = false })
    if (showWhatsNew) {
        WhatsNewV3Sheet(
            onOpenThemeStudio = {
                showWhatsNew = false
                showThemeStudio = true
            },
            onDismiss = { showWhatsNew = false }
        )
    }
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
private fun TabKeepAliveSlot(
    active: Boolean,
    mounted: Boolean,
    content: @Composable () -> Unit
) {
    if (!mounted) return
    Box(
        modifier = if (active) {
            Modifier.fillMaxSize().zIndex(1f)
        } else {
            // Keeps composition & scroll/search state 100% alive with ZERO GPU overdraw and ZERO touch bleed!
            Modifier.zIndex(0f).layout { measurable, constraints ->
                measurable.measure(constraints)
                layout(0, 0) {}
            }
        }
    ) {
        content()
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
    val r = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> 16.dp
        UiThemeMode.CLASSIC_IPOD -> 18.dp
        UiThemeMode.LIQUID_GLASS -> 28.dp
    }
    val dockShape = RoundedCornerShape(r)

    val deco = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> Modifier
            .brutalHardShadow(offsetDp = 3.4.dp, cornerRadius = r, shadowColor = c.brutalShadow)
            .clip(dockShape)
            .background(c.cardBg)
            .border(BorderStroke(2.dp, c.brutalBorder), dockShape)

        UiThemeMode.CLASSIC_IPOD -> Modifier
            .clip(dockShape)
            .background(Brush.verticalGradient(listOf(c.ipodCardTop, c.ipodCardBottom)))
            .border(BorderStroke(1.dp, c.ipodWheelBorder), dockShape)

        UiThemeMode.LIQUID_GLASS -> {
            val base = if (c.oledDarkMode) Color(0xEC0A0D14) else Color(0xDC111626)
            val tinted = lerp(base, c.ambient, if (c.oledDarkMode) 0.10f else 0.15f)
            Modifier
                .clip(dockShape)
                .background(Brush.linearGradient(listOf(tinted, base)))
                .liquidOpticalRim(cornerRadius = r, oled = c.oledDarkMode)
        }
    }

    Column(modifier = Modifier.fillMaxWidth().then(deco)) {
        if (hasCurrentSong) {
            MiniPlayerBar(app = app, onOpenNowPlaying = onOpenNowPlaying)
            HorizontalDivider(color = c.divider, thickness = if (c.isBrutal) 1.5.dp else 0.7.dp)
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
    val haptic = LocalHapticFeedback.current
    val pb by app.playback.state.collectAsState()
    val song = pb.currentSong ?: return
    var dragAccum by remember { mutableFloatStateOf(0f) }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onOpenNowPlaying)
            .pointerInput(song.videoId) {
                detectHorizontalDragGestures(
                    onDragStart = { dragAccum = 0f },
                    onHorizontalDrag = { _, delta -> dragAccum += delta },
                    onDragEnd = {
                        if (dragAccum < -65f) {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            app.playback.skipNext(manual = true)
                        } else if (dragAccum > 65f) {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            app.playback.skipPrevious()
                        }
                        dragAccum = 0f
                    }
                )
            }
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 9.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            ZunifyArtwork(
                url = song.compactThumbUrl,
                size = 40.dp,
                cornerRadius = if (c.isBrutal) 8.dp else 11.dp
            )
            Spacer(Modifier.width(10.dp))
            Column(modifier = Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (pb.isPlaying) {
                        MiniAudioSpectrumBars(
                            isPlaying = true,
                            color = c.uiAccentText,
                            height = 10.dp
                        )
                        Spacer(Modifier.width(6.dp))
                    }
                    Text(
                        text = song.title,
                        color = c.textPrimary,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Text(
                    text = song.artist,
                    color = c.textMuted,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }

            Spacer(Modifier.width(4.dp))
            if (pb.isLoading) {
                CircularProgressIndicator(
                    color = c.uiAccent,
                    strokeWidth = 2.dp,
                    modifier = Modifier.padding(horizontal = 8.dp).size(22.dp)
                )
            } else {
                // Clean borderless Play/Pause icon matching Flutter main_shell.dart:532-553!
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            app.playback.togglePlayPause()
                        }
                        .padding(7.dp),
                    contentAlignment = Alignment.Center
                ) {
                    AnimatedContent(
                        targetState = pb.isPlaying,
                        transitionSpec = {
                            (scaleIn(tween(140), initialScale = 0.72f) + fadeIn(tween(140))) togetherWith
                                (scaleOut(tween(120), targetScale = 0.72f) + fadeOut(tween(120)))
                        },
                        label = "mini_play_icon"
                    ) { playing ->
                        Icon(
                            imageVector = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                            contentDescription = "Play/Pause",
                            tint = c.textPrimary,
                            modifier = Modifier.size(25.dp)
                        )
                    }
                }
            }
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(10.dp))
                    .clickable {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        app.playback.skipNext(manual = true)
                    }
                    .padding(7.dp),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Rounded.SkipNext,
                    contentDescription = "Berikutnya",
                    tint = c.textSecondary,
                    modifier = Modifier.size(22.dp)
                )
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
    // Pure Canvas bar: transparent track + ZERO Material3 stop-dot artifact!
    Canvas(modifier = Modifier.fillMaxWidth().height(2.dp)) {
        if (ratio > 0f) {
            drawLine(
                color = c.uiAccent,
                start = Offset(0f, size.height / 2f),
                end = Offset(size.width * ratio, size.height / 2f),
                strokeWidth = size.height
            )
        }
    }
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
    val haptic = LocalHapticFeedback.current
    val pillRadius = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> 12.dp
        UiThemeMode.CLASSIC_IPOD -> 12.dp
        UiThemeMode.LIQUID_GLASS -> 22.dp
    }

    BoxWithConstraints(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 6.dp, vertical = 5.dp)
            .height(48.dp)
    ) {
        val tabW = maxWidth / NAV_TABS.size
        val pillX by animateDpAsState(
            targetValue = tabW * selectedTab,
            animationSpec = spring(dampingRatio = 0.72f, stiffness = Spring.StiffnessMedium),
            label = "nav_pill_slide"
        )

        // Gliding Active Pill Indicator (matching Flutter's AnimatedPositioned easeOutBack!)
        val pillShape = RoundedCornerShape(pillRadius)
        val pillMod = when (c.themeMode) {
            UiThemeMode.NEO_BRUTALISM -> Modifier
                .clip(pillShape)
                .background(c.uiAccent)
                .border(1.5.dp, c.brutalBorder, pillShape)
            UiThemeMode.CLASSIC_IPOD -> Modifier
                .clip(pillShape)
                .background(c.ipodAccent)
            UiThemeMode.LIQUID_GLASS -> Modifier
                .clip(pillShape)
                .background(
                    Brush.linearGradient(
                        listOf(Color(0x1FFFFFFF), c.uiAccent.copy(alpha = 0.22f))
                    )
                )
                .border(
                    1.dp,
                    if (c.oledDarkMode) c.uiAccent.copy(alpha = 0.34f) else Color(0x36FFFFFF),
                    pillShape
                )
        }
        Box(
            modifier = Modifier
                .offset(x = pillX)
                .width(tabW)
                .fillMaxHeight()
                .padding(horizontal = 2.dp)
                .then(pillMod)
        )

        Row(modifier = Modifier.fillMaxSize()) {
            NAV_TABS.forEachIndexed { idx, tab ->
                val selected = selectedTab == idx
                val fg = when {
                    selected && (c.isBrutal || c.isIpod) -> c.onAccent
                    selected -> Color.White
                    else -> c.textMuted
                }
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .clip(pillShape)
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onSelectTab(idx)
                        },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center
                ) {
                    Icon(
                        imageVector = tab.icon,
                        contentDescription = tab.label,
                        tint = fg,
                        modifier = Modifier.size(19.dp)
                    )
                    Spacer(Modifier.height(1.dp))
                    Text(
                        text = tab.label,
                        color = fg,
                        fontSize = 10.sp,
                        fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.SemiBold,
                        maxLines = 1
                    )
                }
            }
        }
    }
}
