package com.fannz.zunify.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.tween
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
import androidx.compose.foundation.layout.statusBarsPadding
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
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.ui.components.ZunifyArtwork
import com.fannz.zunify.ui.screens.TasteOnboardingScreen
import com.fannz.zunify.ui.screens.WelcomeOnboardingScreen
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop

/**
 * Root Navigation Shell for Zunify v3.0.0 Native:
 * - Seamless Onboarding -> Selera Musik -> Main 4-Tab Shell
 * - Lazy Tab Rendering (tabs mount only when first opened -> faster cold start & lower RAM!)
 * - Unified Floating Capsule Dock (Live Mini-Player + Slim 4-Tab Bar)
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

    ZunifyBackdrop {
        Box(modifier = Modifier.fillMaxSize()) {
            // Active tab with smooth lightweight fade transition
            AnimatedContent(
                targetState = selectedTab,
                transitionSpec = { fadeIn(tween(160)) togetherWith fadeOut(tween(120)) },
                label = "main_tabs",
                modifier = Modifier.fillMaxSize()
            ) { tab ->
                when (tab) {
                    0 -> Phase2PlaceholderTab("Beranda", "Halo ${lib.username} — Tahap 3 akan mengisi Beranda lengkap")
                    1 -> Phase2PlaceholderTab("Cari", "Tahap 3 akan mengisi Pencarian Lagu, Lirik & Suara")
                    2 -> Phase2PlaceholderTab("Koleksi", "${lib.favorites.size} Disukai • ${lib.playlists.size} Playlist")
                    else -> Phase2PlaceholderTab("Pengaturan", "Tahap 5 akan mengisi Tampilan & Personalisasi rombakan baru")
                }
            }

            // Unified Floating Dynamic Capsule Dock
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
                    onSelectTab = { selectedTab = it },
                    onOpenNowPlaying = { showNowPlaying = true }
                )
            }
        }
    }
}

@Composable
private fun Phase2PlaceholderTab(title: String, subtitle: String) {
    val c = LocalZunifyColors.current
    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding()
            .padding(horizontal = 20.dp, vertical = 16.dp)
    ) {
        Text(
            text = title,
            color = c.textPrimary,
            fontSize = 28.sp,
            fontWeight = FontWeight.Black,
            letterSpacing = (-0.7).sp
        )
        Spacer(Modifier.height(6.dp))
        Text(text = subtitle, color = c.textMuted, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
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
    val posMs by app.playback.positionMs.collectAsState()
    val song = pb.currentSong ?: return
    val ratio = if (pb.durationMs > 0L) (posMs.toFloat() / pb.durationMs.toFloat()).coerceIn(0f, 1f) else 0f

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
        LinearProgressIndicator(
            progress = { ratio },
            color = c.uiAccent,
            trackColor = c.divider.copy(alpha = 0.35f),
            modifier = Modifier.fillMaxWidth().height(2.dp)
        )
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
