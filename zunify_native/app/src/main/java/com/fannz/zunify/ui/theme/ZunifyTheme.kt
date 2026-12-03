package com.fannz.zunify.ui.theme

import android.content.Context
import android.graphics.Bitmap
import android.graphics.drawable.BitmapDrawable
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.palette.graphics.Palette
import coil.ImageLoader
import coil.request.ImageRequest
import coil.request.SuccessResult
import com.fannz.zunify.data.ZunifyPrefs
import com.fannz.zunify.model.AccentPresets
import com.fannz.zunify.model.UiThemeMode
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.util.concurrent.ConcurrentHashMap

@Immutable
data class ZunifyColors(
    val themeMode: UiThemeMode,
    val oledDarkMode: Boolean,
    val isLightCanvas: Boolean,
    val scaffoldBg: Color,
    val cardBg: Color,
    val sheetBg: Color,
    val subtleFill: Color,
    val divider: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val textMuted: Color,
    val accent: Color,
    val accentText: Color,
    val onAccent: Color,
    val secondaryAccent: Color,
    val ambient: Color,
    val ipodAccent: Color,
    val ipodWheelBg: Color,
    val ipodWheelBorder: Color,
    val ipodCenterBg: Color,
    val ipodCardTop: Color,
    val ipodCardBottom: Color,
    val brutalBorder: Color,
    val brutalShadow: Color
) {
    val isLiquid: Boolean get() = themeMode == UiThemeMode.LIQUID_GLASS
    val isBrutal: Boolean get() = themeMode == UiThemeMode.NEO_BRUTALISM
    val isIpod: Boolean get() = themeMode == UiThemeMode.CLASSIC_IPOD
    val uiAccent: Color get() = if (isIpod) ipodAccent else accent
    val uiAccentText: Color get() = if (isIpod) ipodAccent else accentText
}

val LocalZunifyColors = staticCompositionLocalOf<ZunifyColors> {
    error("LocalZunifyColors not provided")
}

class ThemeStateController(
    private val context: Context,
    private val prefs: ZunifyPrefs
) {
    data class ThemeUiState(
        val themeMode: UiThemeMode = UiThemeMode.LIQUID_GLASS,
        val oledDarkMode: Boolean = false,
        val accentPresetId: String = "ios_liquid",
        val dynamicAlbumColorEnabled: Boolean = true,
        val dynamicFullAccentEnabled: Boolean = true,
        val playerCoverStyle: String = "artwork",
        val waveformSeekbarEnabled: Boolean = true,
        val lyricsCenterAligned: Boolean = false,
        val lyricsFontScale: Float = 1.0f,
        val dynamicAmbient: Color? = null,
        val dynamicAccent: Color? = null,
        val dynamicSecondary: Color? = null
    )

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val paletteCache = ConcurrentHashMap<String, Triple<Color, Color, Color>>()

    private val _state = MutableStateFlow(
        ThemeUiState(
            themeMode = prefs.uiThemeMode,
            oledDarkMode = prefs.oledDarkMode,
            accentPresetId = prefs.accentPresetId,
            dynamicAlbumColorEnabled = prefs.dynamicAlbumColorEnabled,
            dynamicFullAccentEnabled = prefs.dynamicFullAccentEnabled,
            playerCoverStyle = prefs.playerCoverStyle,
            waveformSeekbarEnabled = prefs.waveformSeekbarEnabled,
            lyricsCenterAligned = prefs.lyricsCenterAligned,
            lyricsFontScale = prefs.lyricsFontScale
        )
    )
    val state: StateFlow<ThemeUiState> = _state.asStateFlow()

    fun setThemeMode(mode: UiThemeMode) {
        var dark = _state.value.oledDarkMode
        var preset = _state.value.accentPresetId
        when (mode) {
            UiThemeMode.NEO_BRUTALISM -> {
                dark = false
                if (preset == "ios_liquid" || preset == "ipod_steel") preset = "brutal_amber"
            }
            UiThemeMode.CLASSIC_IPOD -> {
                dark = false
                preset = "ipod_steel"
            }
            UiThemeMode.LIQUID_GLASS -> {
                if (preset == "brutal_amber" || preset == "ipod_steel") preset = "ios_liquid"
            }
        }
        prefs.uiThemeMode = mode
        prefs.oledDarkMode = dark
        prefs.accentPresetId = preset
        _state.value = _state.value.copy(themeMode = mode, oledDarkMode = dark, accentPresetId = preset)
    }

    fun setOledDarkMode(enabled: Boolean) {
        prefs.oledDarkMode = enabled
        _state.value = _state.value.copy(oledDarkMode = enabled)
    }

    fun setAccentPreset(id: String) {
        prefs.accentPresetId = id
        prefs.dynamicFullAccentEnabled = false
        _state.value = _state.value.copy(accentPresetId = id, dynamicFullAccentEnabled = false)
    }

    fun setDynamicAlbumColor(enabled: Boolean) {
        prefs.dynamicAlbumColorEnabled = enabled
        _state.value = _state.value.copy(dynamicAlbumColorEnabled = enabled)
    }

    fun setDynamicFullAccent(enabled: Boolean) {
        prefs.dynamicFullAccentEnabled = enabled
        if (enabled && !_state.value.dynamicAlbumColorEnabled) {
            prefs.dynamicAlbumColorEnabled = true
        }
        _state.value = _state.value.copy(
            dynamicFullAccentEnabled = enabled,
            dynamicAlbumColorEnabled = if (enabled) true else _state.value.dynamicAlbumColorEnabled
        )
    }

    fun setPlayerCoverStyle(style: String) {
        prefs.playerCoverStyle = style
        _state.value = _state.value.copy(playerCoverStyle = style)
    }

    fun setWaveformSeekbarEnabled(enabled: Boolean) {
        prefs.waveformSeekbarEnabled = enabled
        _state.value = _state.value.copy(waveformSeekbarEnabled = enabled)
    }

    fun setLyricsCenterAligned(center: Boolean) {
        prefs.lyricsCenterAligned = center
        _state.value = _state.value.copy(lyricsCenterAligned = center)
    }

    fun setLyricsFontScale(scale: Float) {
        prefs.lyricsFontScale = scale
        _state.value = _state.value.copy(lyricsFontScale = scale.coerceIn(0.85f, 1.25f))
    }

    fun extractPaletteFromUrl(imageUrl: String?) {
        if (imageUrl.isNullOrBlank() || !_state.value.dynamicAlbumColorEnabled) return
        paletteCache[imageUrl]?.let { (amb, acc, sec) ->
            _state.value = _state.value.copy(dynamicAmbient = amb, dynamicAccent = acc, dynamicSecondary = sec)
            return
        }
        scope.launch {
            runCatching {
                val req = ImageRequest.Builder(context)
                    .data(imageUrl)
                    .size(64, 64)
                    .allowHardware(false)
                    .build()
                val res = ImageLoader(context).execute(req)
                val bmp: Bitmap = ((res as? SuccessResult)?.drawable as? BitmapDrawable)?.bitmap
                    ?: return@launch
                val p = Palette.from(bmp).maximumColorCount(12).generate()
                val rawAmb = p.vibrantSwatch?.rgb ?: p.dominantSwatch?.rgb ?: p.mutedSwatch?.rgb ?: 0xFF38BDF8.toInt()
                val rawSec = p.lightVibrantSwatch?.rgb ?: p.darkVibrantSwatch?.rgb ?: rawAmb
                val amb = Color(rawAmb)
                val acc = liftForReadability(amb)
                val sec = liftForReadability(Color(rawSec))
                if (paletteCache.size > 40) paletteCache.clear()
                paletteCache[imageUrl] = Triple(amb, acc, sec)
                _state.value = _state.value.copy(dynamicAmbient = amb, dynamicAccent = acc, dynamicSecondary = sec)
            }
        }
    }

    private fun liftForReadability(raw: Color): Color {
        val lum = raw.luminance()
        return when {
            lum < 0.16f -> Color(
                red = (raw.red + 0.34f).coerceIn(0f, 1f),
                green = (raw.green + 0.34f).coerceIn(0f, 1f),
                blue = (raw.blue + 0.34f).coerceIn(0f, 1f),
                alpha = 1f
            )
            lum > 0.85f -> Color(
                red = (raw.red * 0.82f).coerceIn(0f, 1f),
                green = (raw.green * 0.82f).coerceIn(0f, 1f),
                blue = (raw.blue * 0.82f).coerceIn(0f, 1f),
                alpha = 1f
            )
            else -> raw
        }
    }

    fun resolveColors(st: ThemeUiState): ZunifyColors {
        val preset = AccentPresets.byId(st.accentPresetId)
        val isLight = (st.themeMode == UiThemeMode.NEO_BRUTALISM || st.themeMode == UiThemeMode.CLASSIC_IPOD) &&
            !st.oledDarkMode

        val rawAccent = if (st.dynamicAlbumColorEnabled && st.dynamicFullAccentEnabled && st.dynamicAccent != null) {
            st.dynamicAccent
        } else Color(preset.primaryArgb)

        val secondary = if (st.dynamicAlbumColorEnabled && st.dynamicFullAccentEnabled && st.dynamicSecondary != null) {
            st.dynamicSecondary
        } else Color(preset.secondaryArgb)

        val ambient = if (st.dynamicAlbumColorEnabled && st.dynamicAmbient != null) {
            st.dynamicAmbient
        } else Color(preset.primaryArgb)

        val accentText = if (isLight) {
            if (rawAccent.luminance() > 0.38f) {
                Color(
                    red = (rawAccent.red * 0.62f).coerceIn(0f, 1f),
                    green = (rawAccent.green * 0.62f).coerceIn(0f, 1f),
                    blue = (rawAccent.blue * 0.62f).coerceIn(0f, 1f),
                    alpha = 1f
                )
            } else rawAccent
        } else {
            if (rawAccent.luminance() < 0.25f) {
                Color(
                    red = (rawAccent.red + 0.28f).coerceIn(0f, 1f),
                    green = (rawAccent.green + 0.28f).coerceIn(0f, 1f),
                    blue = (rawAccent.blue + 0.28f).coerceIn(0f, 1f),
                    alpha = 1f
                )
            } else rawAccent
        }

        val scaffoldBg = when (st.themeMode) {
            UiThemeMode.CLASSIC_IPOD -> if (st.oledDarkMode) Color(0xFF0A0B0F) else Color(0xFFE7EAEE)
            UiThemeMode.NEO_BRUTALISM -> if (st.oledDarkMode) Color(0xFF0D0F14) else Color(0xFFFAF4E6)
            UiThemeMode.LIQUID_GLASS -> if (st.oledDarkMode) Color(0xFF000000) else Color(0xFF07090F)
        }
        val cardBg = when (st.themeMode) {
            UiThemeMode.CLASSIC_IPOD -> if (st.oledDarkMode) Color(0xFF14171F) else Color(0xFFF7F9FC)
            UiThemeMode.NEO_BRUTALISM -> if (isLight) Color(0xFFFFFDF8) else Color(0xFF171A22)
            UiThemeMode.LIQUID_GLASS -> if (st.oledDarkMode) Color(0xFF0D1017) else Color(0xFF121726)
        }
        val sheetBg = when (st.themeMode) {
            UiThemeMode.CLASSIC_IPOD -> if (st.oledDarkMode) Color(0xFF11131A) else Color(0xFFECEFF3)
            UiThemeMode.NEO_BRUTALISM -> if (isLight) Color(0xFFFAF4E6) else Color(0xFF13161E)
            UiThemeMode.LIQUID_GLASS -> if (st.oledDarkMode) Color(0xFF090B0F) else Color(0xFF0E1320)
        }

        val onAccent = if (rawAccent.luminance() > 0.45f) Color(0xFF111111) else Color.White

        return ZunifyColors(
            themeMode = st.themeMode,
            oledDarkMode = st.oledDarkMode,
            isLightCanvas = isLight,
            scaffoldBg = scaffoldBg,
            cardBg = cardBg,
            sheetBg = sheetBg,
            subtleFill = if (isLight) Color(0x10111111) else Color(0x14FFFFFF),
            divider = if (isLight) Color(0x22111111) else Color(0x1AFFFFFF),
            textPrimary = if (isLight) Color(0xFF111111) else Color(0xFFF6F7FB),
            textSecondary = if (isLight) Color(0xFF3A3A44) else Color(0xFFB8BECD),
            textMuted = if (isLight) Color(0xFF6B6B76) else Color(0xFF838A9C),
            accent = rawAccent,
            accentText = accentText,
            onAccent = onAccent,
            secondaryAccent = secondary,
            ambient = ambient,
            ipodAccent = if (isLight) Color(0xFF2563EB) else Color(0xFF60A5FA),
            ipodWheelBg = if (isLight) Color(0xFFFFFFFF) else Color(0xFF1B1E27),
            ipodWheelBorder = if (isLight) Color(0xFFC8CFD9) else Color(0xFF2D3240),
            ipodCenterBg = if (isLight) Color(0xFFE2E6EC) else Color(0xFF101218),
            ipodCardTop = if (isLight) Color(0xFFF9FBFC) else Color(0xFF1B1F2A),
            ipodCardBottom = if (isLight) Color(0xFFEAEEF3) else Color(0xFF13161F),
            brutalBorder = if (isLight) Color(0xFF111111) else Color(0xFF3B4152),
            brutalShadow = if (isLight) Color(0xFF111111) else Color(0xFF030406)
        )
    }
}

@Composable
fun ZunifyTheme(
    colors: ZunifyColors,
    content: @Composable () -> Unit
) {
    val scheme = if (colors.isLightCanvas) {
        lightColorScheme(
            primary = colors.uiAccent,
            onPrimary = colors.onAccent,
            background = colors.scaffoldBg,
            surface = colors.cardBg,
            onBackground = colors.textPrimary,
            onSurface = colors.textPrimary
        )
    } else {
        darkColorScheme(
            primary = colors.uiAccent,
            onPrimary = colors.onAccent,
            background = colors.scaffoldBg,
            surface = colors.cardBg,
            onBackground = colors.textPrimary,
            onSurface = colors.textPrimary
        )
    }

    CompositionLocalProvider(LocalZunifyColors provides colors) {
        MaterialTheme(colorScheme = scheme, content = content)
    }
}

/**
 * Zero-Idle-GPU Theme-Adaptive Full-Bleed Backdrop:
 * - Liquid Glass: Smoothly crossfades ambient aurora radial mesh ONLY when track/theme color changes
 * - Neo-Brutalism: Architectural dot-grid cached once via drawWithCache
 * - Classic iPod: Brushed silver / deep matte obsidian gradient
 */
@Composable
fun ZunifyBackdrop(
    modifier: Modifier = Modifier,
    intensity: Float = 0.44f,
    content: @Composable BoxScope.() -> Unit
) {
    val c = LocalZunifyColors.current
    val animPrimary by animateColorAsState(
        targetValue = c.ambient,
        animationSpec = tween(520),
        label = "bg_primary"
    )
    val animSecondary by animateColorAsState(
        targetValue = c.secondaryAccent,
        animationSpec = tween(520),
        label = "bg_secondary"
    )

    val bgModifier = when (c.themeMode) {
        UiThemeMode.CLASSIC_IPOD -> Modifier.background(
            Brush.verticalGradient(
                if (c.isLightCanvas) {
                    listOf(Color(0xFFF1F4F8), Color(0xFFE7EAEE), Color(0xFFDCE1E7))
                } else {
                    listOf(Color(0xFF12141B), Color(0xFF0B0C10), Color(0xFF06070A))
                }
            )
        )

        UiThemeMode.NEO_BRUTALISM -> Modifier.drawWithCache {
            val wash = Brush.radialGradient(
                colors = listOf(
                    animPrimary.copy(alpha = if (c.isLightCanvas) 0.16f else 0.08f),
                    Color.Transparent
                ),
                center = Offset(size.width * 0.88f, size.height * 0.08f),
                radius = size.width * 0.9f
            )
            val dotColor = if (c.isLightCanvas) Color(0x1B111111) else Color(0x0BFFFFFF)
            val stepPx = 22.dp.toPx()
            val dotR = 1.15.dp.toPx()
            onDrawBehind {
                drawRect(c.scaffoldBg)
                drawRect(wash)
                var y = stepPx * 0.6f
                while (y < size.height) {
                    var x = stepPx * 0.6f
                    while (x < size.width) {
                        drawCircle(dotColor, radius = dotR, center = Offset(x, y))
                        x += stepPx
                    }
                    y += stepPx
                }
            }
        }

        UiThemeMode.LIQUID_GLASS -> Modifier.drawBehind {
            drawRect(c.scaffoldBg)
            val orbAlpha = if (c.oledDarkMode) intensity * 0.24f else intensity * 0.56f
            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(animPrimary.copy(alpha = orbAlpha), Color.Transparent),
                    center = Offset(size.width * 0.28f, size.height * 0.18f),
                    radius = size.width * 0.82f
                ),
                radius = size.width * 0.82f,
                center = Offset(size.width * 0.28f, size.height * 0.18f)
            )
            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(animSecondary.copy(alpha = orbAlpha * 0.8f), Color.Transparent),
                    center = Offset(size.width * 0.82f, size.height * 0.42f),
                    radius = size.width * 0.72f
                ),
                radius = size.width * 0.72f,
                center = Offset(size.width * 0.82f, size.height * 0.42f)
            )
            drawRect(
                Brush.verticalGradient(
                    colors = if (c.oledDarkMode) {
                        listOf(c.scaffoldBg.copy(alpha = 0.55f), c.scaffoldBg.copy(alpha = 0.94f))
                    } else {
                        listOf(c.scaffoldBg.copy(alpha = 0.28f), c.scaffoldBg.copy(alpha = 0.82f))
                    }
                )
            )
        }
    }

    Box(modifier = modifier.fillMaxSize().then(bgModifier), content = content)
}

/**
 * Unified Theme-Adaptive Card Surface (Liquid Glass | Neo-Brutalism | Classic iPod Light/Dark).
 */
@Composable
fun ZunifySurface(
    modifier: Modifier = Modifier,
    cornerRadius: Dp = 20.dp,
    paddingHorizontal: Dp = 14.dp,
    paddingVertical: Dp = 14.dp,
    tint: Color? = null,
    onClick: (() -> Unit)? = null,
    content: @Composable BoxScope.() -> Unit
) {
    val c = LocalZunifyColors.current
    val effRadius = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> cornerRadius.coerceIn(12.dp, 16.dp)
        UiThemeMode.CLASSIC_IPOD -> cornerRadius.coerceIn(10.dp, 16.dp)
        UiThemeMode.LIQUID_GLASS -> cornerRadius
    }
    val shape = RoundedCornerShape(effRadius)

    val decoMod = when (c.themeMode) {
        UiThemeMode.NEO_BRUTALISM -> {
            val fill = tint?.copy(alpha = if (c.isLightCanvas) 0.22f else 0.18f) ?: c.cardBg
            Modifier
                .shadow(0.dp, shape)
                .clip(shape)
                .background(fill)
                .border(BorderStroke(1.8.dp, c.brutalBorder), shape)
        }

        UiThemeMode.CLASSIC_IPOD -> {
            Modifier
                .clip(shape)
                .background(
                    Brush.verticalGradient(listOf(c.ipodCardTop, c.ipodCardBottom))
                )
                .border(BorderStroke(1.dp, c.ipodWheelBorder), shape)
        }

        UiThemeMode.LIQUID_GLASS -> {
            val topTint = tint?.copy(alpha = if (c.oledDarkMode) 0.14f else 0.20f)
                ?: if (c.oledDarkMode) Color(0xEB10131C) else Color(0xCC171E30)
            val botTint = if (c.oledDarkMode) Color(0xF5090B10) else Color(0xDD0D121F)
            val rim = if (c.oledDarkMode) Color(0x22FFFFFF) else Color(0x2EFFFFFF)
            Modifier
                .clip(shape)
                .background(Brush.linearGradient(listOf(topTint, botTint)))
                .border(BorderStroke(0.9.dp, rim), shape)
        }
    }

    val clickMod = if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier
    Box(
        modifier = modifier
            .then(decoMod)
            .then(clickMod)
            .padding(horizontal = paddingHorizontal, vertical = paddingVertical),
        content = content
    )
}
