package com.fannz.zunify.ui

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.core.content.ContextCompat
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.system.ZunifyFcmHelper
import com.fannz.zunify.ui.theme.ZunifyTheme

class MainActivity : ComponentActivity() {
    private val notifPermLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { /* optional notification permission */ }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val app = ZunifyApp.get(this)
        ZunifyFcmHelper.initAndSubscribe(this)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            notifPermLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
        }

        setContent {
            val themeState by app.themeController.state.collectAsState()
            val colors = app.themeController.resolveColors(themeState)
            val currentSong by rememberCurrentSong(app)

            // Dynamically switch system bar icons (dark icons on light silver/cream canvas, light icons on dark canvas)
            LaunchedEffect(colors.isLightCanvas) {
                if (colors.isLightCanvas) {
                    enableEdgeToEdge(
                        statusBarStyle = SystemBarStyle.light(
                            android.graphics.Color.TRANSPARENT,
                            android.graphics.Color.TRANSPARENT
                        ),
                        navigationBarStyle = SystemBarStyle.light(
                            android.graphics.Color.TRANSPARENT,
                            android.graphics.Color.TRANSPARENT
                        )
                    )
                } else {
                    enableEdgeToEdge(
                        statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
                        navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
                    )
                }
            }

            // Auto-extract dynamic album artwork palette & load synced lyrics when song changes
            LaunchedEffect(currentSong?.videoId) {
                val song = currentSong
                if (song != null) {
                    app.themeController.extractPaletteFromUrl(song.highResArtUrl)
                    app.lyricsEngine.loadForSong(song)
                }
            }

            // Collect positionMs directly in a coroutine (ZERO root UI recomposition on 160ms ticks!)
            LaunchedEffect(Unit) {
                app.playback.positionMs.collect { ms ->
                    app.lyricsEngine.updatePlaybackPosition(ms)
                }
            }

            ZunifyTheme(colors = colors) {
                ZunifyRootShell(app = app)
            }
        }
    }

    override fun onResume() {
        super.onResume()
        val app = ZunifyApp.get(this)
        app.audioOutput.refresh()
        app.networkMonitor.refresh()
        app.dspEngine.refreshStatus()
    }
}

@androidx.compose.runtime.Composable
private fun rememberCurrentSong(app: ZunifyApp): androidx.compose.runtime.State<com.fannz.zunify.model.Song?> {
    val pb by app.playback.state.collectAsState()
    return androidx.compose.runtime.rememberUpdatedState(pb.currentSong)
}
