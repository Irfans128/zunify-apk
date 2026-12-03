package com.fannz.zunify.ui.theme

import android.content.Context
import android.graphics.Bitmap
import android.graphics.drawable.BitmapDrawable
import android.os.Build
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
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.core.graphics.ColorUtils
import androidx.palette.graphics.Palette
import coil.compose.AsyncImage
import coil.imageLoader
import coil.request.ImageRequest
import coil.request.SuccessResult
import com.fannz.zunify.R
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

val PlusJakartaSans = FontFamily(
    Font(R.font.plus_jakarta_sans_regular, FontWeight.Normal),
    Font(R.font.plus_jakarta_sans_medium, FontWeight.Medium),
    Font(R.font.plus_jakarta_sans_semibold, FontWeight.SemiBold),
    Font(R.font.plus_jakarta_sans_bold, FontWeight.Bold),
    Font(R.font.plus_jakarta_sans_extrabold, FontWeight.ExtraBold),
    Font(R.font.plus_jakarta_sans_extrabold, FontWeight.Black)
)

private val BaseTypo = Typography()
val ZunifyTypography = Typography(
    displayLarge = BaseTypo.displayLarge.copy(fontFamily = PlusJakartaSans),
    displayMedium = BaseTypo.displayMedium.copy(fontFamily = PlusJakartaSans),
    displaySmall = BaseTypo.displaySmall.copy(fontFamily = PlusJakartaSans),
    headlineLarge = BaseTypo.headlineLarge.copy(fontFamily = PlusJakartaSans),
    headlineMedium = BaseTypo.headlineMedium.copy(fontFamily = PlusJakartaSans),
    headlineSmall = BaseTypo.headlineSmall.copy(fontFamily = PlusJakartaSans),
    titleLarge = BaseTypo.titleLarge.copy(fontFamily = PlusJakartaSans),
    titleMedium = BaseTypo.titleMedium.copy(fontFamily = PlusJakartaSans),
    titleSmall = BaseTypo.titleSmall.copy(fontFamily = PlusJakartaSans),
    bodyLarge = BaseTypo.bodyLarge.copy(fontFamily = PlusJakartaSans),
    bodyMedium = BaseTypo.bodyMedium.copy(fontFamily = PlusJakartaSans),
    bodySmall = BaseTypo.bodySmall.copy(fontFamily = PlusJakartaSans),
    labelLarge = BaseTypo.labelLarge.copy(fontFamily = PlusJakartaSans),
    labelMedium = BaseTypo.labelMedium.copy(fontFamily = PlusJakartaSans),
    labelSmall = BaseTypo.labelSmall.copy(fontFamily = PlusJakartaSans)
)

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

/**
 * Zero-blur Neo-Brutalism 3D hard offset shadow modifier (exact match to Flutter BoxShadow blurRadius: 0).
 */
fun Modifier.brutalHardShadow(
    offsetDp: Dp = 3.dp,
    cornerRadius: Dp = 14.dp,
    shadowColor: Color = Color(0xEB111111)
): Modifier = this.drawBehind {
    val off = offsetDp.toPx()
    val r = cornerRadius.toPx()
    drawRoundRect(
        color = shadowColor,
        topLeft = Offset(off, off),
        size = size,
        cornerRadius = CornerRadius(r, r)
    )
}

/**
 * Liquid Glass optical `-135°` specular rim + top convex lens sheen + bottom caustic edge.
 */
fun Modifier.liquidOpticalRim(
    cornerRadius: Dp = 20.dp,
    oled: Boolean = false
): Modifier = this.drawWithContent {
    drawContent()
    val r = cornerRadius.toPx()
    val strokeW = 1.05.dp.toPx()
    val rimBrush = Brush.linearGradient(
        colors = if (oled) {
            listOf(Color(0x38FFFFFF), Color(0x10FFFFFF), Color(0x06FFFFFF), Color(0x20FFFFFF))
        } else {
            listOf(Color(0x56FFFFFF), Color(0x1AFFFFFF), Color(0x0AFFFFFF), Color(0x2EFFFFFF))
        },
        start = Offset(0f, 0f),
        end = Offset(size.width, size.height)
    )
    // Top subtle convex highlight
    drawRoundRect(
        brush = Brush.verticalGradient(
            colors = listOf(Color(if (oled) 0x10FFFFFF else 0x18FFFFFF), Color.Transparent),
            startY = 0f,
            endY = size.height * 0.42f
        ),
        cornerRadius = CornerRadius(r, r)
    )
    // Outer specular rim
    drawRoundRect(
        brush = rimBrush,
        topLeft = Offset(strokeW / 2f, strokeW / 2f),
        size = Size(size.width - strokeW, size.height - strokeW),
        cornerRadius = CornerRadius(r, r),
        style = Stroke(width = strokeW)
    )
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
                // Reuse shared Coil singleton ImageLoader (zero resource leaks!)
                val res = context.imageLoader.execute(req)
                val bmp: Bitmap = ((res as? SuccessResult)?.drawable as? BitmapDrawable)?.bitmap
                    ?: return@launch
                val p = Palette.from(bmp).maximumColorCount(12).generate()
                val rawAmbInt = p.vibrantSwatch?.rgb ?: p.dominantSwatch?.rgb ?: p.mutedSwatch?.rgb ?: 0xFF38BDF8.toInt()
                val rawSecInt = p.lightVibrantSwatch?.rgb ?: p.darkVibrantSwatch?.rgb ?: rawAmbInt

                // HSL-space boosting matching Flutter theme_provider.dart!
                val amb = boostHsl(rawAmbInt, minSat = 0.62f, maxSat = 0.90f, minLight = 0.44f, maxLight = 0.56f)
                val acc = boostHsl(rawAmbInt, minSat = 0.66f, maxSat = 0.95f, minLight = 0.62f, maxLight = 0.74f)
                val sec = boostSecondaryHsl(rawAmbInt, rawSecInt)

                if (paletteCache.size > 40) paletteCache.clear()
                paletteCache[imageUrl] = Triple(amb, acc, sec)
                _state.value = _state.value.copy(dynamicAmbient = amb, dynamicAccent = acc, dynamicSecondary = sec)
            }
        }
    }

    private fun boostHsl(argb: Int, minSat: Float, maxSat: Float, minLight: Float, maxLight: Float): Color {
        val hsl = FloatArray(3)
        ColorUtils.colorToHSL(argb, hsl)
        hsl[1] = hsl[1].coerceIn(minSat, maxSat)
        hsl[2] = hsl[2].coerceIn(minLight, maxLight)
        return Color(ColorUtils.HSLToColor(hsl))
    }

    private fun boostSecondaryHsl(primaryArgb: Int, secArgb: Int): Color {
        val pHsl = FloatArray(3)
        val sHsl = FloatArray(3)
        ColorUtils.colorToHSL(primaryArgb, pHsl)
        ColorUtils.colorToHSL(secArgb, sHsl)
        val diff = kotlin.math.abs(pHsl[0] - sHsl[0])
        if (diff < 18f || diff > 342f) {
            sHsl[0] = (pHsl[0] + 34f) % 360f
        }
        sHsl[1] = sHsl[1].coerceIn(0.62f, 0.92f)
        sHsl[2] = sHsl[2].coerceIn(0.60f, 0.75f)
        return Color(ColorUtils.HSLToColor(sHsl))
    }

    private fun adjustAccentTextHsl(raw: Color, isLightCanvas: Boolean): Color {
        val hsl = FloatArray(3)
        ColorUtils.colorToHSL(raw.toArgb(), hsl)
        if (isLightCanvas) {
            if (hsl[2] > 0.40f) hsl[2] = 0.34f
            hsl[1] = hsl[1].coerceAtLeast(0.62f)
        } else {
            if (hsl[2] < 0.60f) hsl[2] = 0.66f
            hsl[1] = hsl[1].coerceAtLeast(0.60f)
        }
        return Color(ColorUtils.HSLToColor(hsl))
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

        val accentText = adjustAccentTextHsl(rawAccent, isLight)

        val scaffoldBg = when (st.themeMode) {
            UiThemeMode.CLASSIC_IPOD -> if (st.oledDarkMode) Color(0xFF0A0B0F) else Color(0xFFE7EAEE)
            UiThemeMode.NEO_BRUTALISM -> if (st.oledDarkMode) Color(0xFF0D0F14) else Color(0xFFFAF4E6)
            UiThemeMode.LIQUID_GLASS -> if (st.oledDarkMode) Color(0xFF000000) else Color(0xFF07090F)
        }
        val cardBg = when (st.themeMode) {
            UiThemeMode.CLASSIC_IPOD -> if (st.oledDarkMode) Color(0xFF14171F) else Color(0xFFF7F9FC)
            UiThemeMode.NEO_BRUTALISM -> if (isLight) Color(0xFFFFFDF8) else Color(0xFF171A22)
            UiThemeMode.LIQUID_GLASS -> if (st.oledDarkMode) Color(0xFF0C0E13) else Color(0xFF111520)
        }
        val sheetBg = when (st.themeMode) {
            UiThemeMode.CLASSIC_IPOD -> if (st.oledDarkMode) Color(0xFF11131A) else Color(0xFFECEFF3)
            UiThemeMode.NEO_BRUTALISM -> if (isLight) Color(0xFFFAF4E6) else Color(0xFF13161E)
            UiThemeMode.LIQUID_GLASS -> if (st.oledDarkMode) Color(0xFF090B0F) else Color(0xFF0E121D)
        }

        val ipodAccent = if (isLight) Color(0xFF2563EB) else Color(0xFF60A5FA)
        val effectiveUiAccent = if (st.themeMode == UiThemeMode.CLASSIC_IPOD) ipodAccent else rawAccent
        // CRITICAL FIX: Always derive onAccent from effectiveUiAccent (fixes black-on-blue iPod Light bug & boosts iPod Dark contrast!)
        val onAccent = when {
            st.themeMode == UiThemeMode.CLASSIC_IPOD && isLight -> Color.White
            st.themeMode == UiThemeMode.CLASSIC_IPOD && !isLight -> Color(0xFF0D1117)
            effectiveUiAccent.luminance() > 0.44f -> Color(0xFF111111)
            else -> Color.White
        }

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
            ipodAccent = ipodAccent,
            ipodWheelBg = if (isLight) Color(0xFFFFFFFF) else Color(0xFF1B1E27),
            ipodWheelBorder = if (isLight) Color(0xFFD0D5DD) else Color(0xFF2D3240),
            ipodCenterBg = if (isLight) Color(0xFFE2E6EC) else Color(0xFF101218),
            ipodCardTop = if (isLight) Color(0xFFF9FBFC) else Color(0xFF1B1F2A),
            ipodCardBottom = if (isLight) Color(0xFFEAEEF3) else Color(0xFF13161F),
            brutalBorder = if (isLight) Color(0xFF111111) else Color(0xFF3B4152),
            brutalShadow = if (isLight) Color(0xEB111111) else Color(0xEB030406)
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
        MaterialTheme(colorScheme = scheme, typography = ZunifyTypography, content = content)
    }
}

/**
 * Theme-Adaptive Full-Bleed Backdrop matching Flutter's LiquidBackgroundWidget:
 * - Liquid Glass: Optional blurred album artwork bokeh (API 31+ RenderEffect blur) + 3 radial aurora orbs + 3-stop vignette
 * - Neo-Brutalism: Architectural dot-grid cached via drawWithCache
 * - Classic iPod: Brushed silver / deep matte obsidian chassis gradient
 */
@Composable
fun ZunifyBackdrop(
    modifier: Modifier = Modifier,
    intensity: Float = 0.44f,
    imageUrl: String? = null,
    content: @Composable BoxScope.() -> Unit
) {
    val c = LocalZunifyColors.current
    val animPrimary by animateColorAsState(c.ambient, tween(520), label = "bg_primary")
    val animSecondary by animateColorAsState(c.secondaryAccent, tween(520), label = "bg_secondary")

    Box(modifier = modifier.fillMaxSize()) {
        // Optional blurred album artwork bokeh for Liquid Glass (Now Playing / Rapot / Main Shell)
        if (c.isLiquid && !c.oledDarkMode && !imageUrl.isNullOrBlank()) {
            val bokehMod = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        scaleX = 1.18f
                        scaleY = 1.18f
                        alpha = (intensity * 0.62f).coerceIn(0.16f, 0.44f)
                    }
                    .blur(26.dp)
            } else {
                Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        scaleX = 1.18f
                        scaleY = 1.18f
                        alpha = 0.14f
                    }
            }
            AsyncImage(
                model = imageUrl,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = bokehMod
            )
        }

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
                val hasBokeh = !c.oledDarkMode && !imageUrl.isNullOrBlank()
                drawRect(c.scaffoldBg.copy(alpha = if (hasBokeh) 0.62f else 1f))
                val orbAlpha = if (c.oledDarkMode) intensity * 0.24f else intensity * 0.58f
                // Orb 1: Top-left primary aurora
                drawCircle(
                    brush = Brush.radialGradient(
                        colors = listOf(animPrimary.copy(alpha = orbAlpha), Color.Transparent),
                        center = Offset(size.width * 0.24f, size.height * 0.16f),
                        radius = size.width * 0.84f
                    ),
                    radius = size.width * 0.84f,
                    center = Offset(size.width * 0.24f, size.height * 0.16f)
                )
                // Orb 2: Mid-right secondary aurora
                drawCircle(
                    brush = Brush.radialGradient(
                        colors = listOf(animSecondary.copy(alpha = orbAlpha * 0.82f), Color.Transparent),
                        center = Offset(size.width * 0.84f, size.height * 0.42f),
                        radius = size.width * 0.74f
                    ),
                    radius = size.width * 0.74f,
                    center = Offset(size.width * 0.84f, size.height * 0.42f)
                )
                // Orb 3: Bottom-left warm reflection
                drawCircle(
                    brush = Brush.radialGradient(
                        colors = listOf(animPrimary.copy(alpha = orbAlpha * 0.48f), Color.Transparent),
                        center = Offset(size.width * 0.18f, size.height * 0.84f),
                        radius = size.width * 0.68f
                    ),
                    radius = size.width * 0.68f,
                    center = Offset(size.width * 0.18f, size.height * 0.84f)
                )
                // 3-stop vertical vignette matching Flutter LiquidBackgroundWidget
                drawRect(
                    Brush.verticalGradient(
                        colors = if (c.oledDarkMode) {
                            listOf(
                                c.scaffoldBg.copy(alpha = 0.58f),
                                c.scaffoldBg.copy(alpha = 0.80f),
                                c.scaffoldBg.copy(alpha = 0.96f)
                            )
                        } else {
                            listOf(
                                c.scaffoldBg.copy(alpha = 0.30f),
                                c.scaffoldBg.copy(alpha = 0.54f),
                                c.scaffoldBg.copy(alpha = 0.86f)
                            )
                        }
                    )
                )
            }
        }

        Box(modifier = Modifier.fillMaxSize().then(bgModifier), content = content)
    }
}

/**
 * Unified Theme-Adaptive Card Surface:
 * - Liquid Glass: Smoked obsidian diagonal gradient + `-135°` optical specular rim
 * - Neo-Brutalism: Opaque lerp fill (no dot-grid bleed!), 1.8dp ink border, 3.0dp zero-blur hard 3D shadow
 * - Classic iPod: Brushed aluminum / obsidian vertical gradient + crisp precision border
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
            // Opaque blended tint so background dot-grid NEVER bleeds through!
            val fill = if (tint != null) lerp(c.cardBg, tint, if (c.isLightCanvas) 0.24f else 0.20f) else c.cardBg
            Modifier
                .brutalHardShadow(offsetDp = 3.dp, cornerRadius = effRadius, shadowColor = c.brutalShadow)
                .clip(shape)
                .background(fill)
                .border(BorderStroke(1.9.dp, c.brutalBorder), shape)
        }

        UiThemeMode.CLASSIC_IPOD -> {
            val top = if (tint != null) lerp(c.ipodCardTop, tint, 0.14f) else c.ipodCardTop
            val bot = if (tint != null) lerp(c.ipodCardBottom, tint, 0.12f) else c.ipodCardBottom
            Modifier
                .clip(shape)
                .background(Brush.verticalGradient(listOf(top, bot)))
                .border(BorderStroke(1.dp, c.ipodWheelBorder), shape)
        }

        UiThemeMode.LIQUID_GLASS -> {
            val baseTop = if (c.oledDarkMode) Color(0xDC0F131D) else Color(0x9E171F33)
            val baseMid = if (c.oledDarkMode) Color(0xE80A0C12) else Color(0xAD111726)
            val baseBot = if (c.oledDarkMode) Color(0xF007090D) else Color(0xBD0B0F1A)
            val topTint = if (tint != null) lerp(baseTop, tint, if (c.oledDarkMode) 0.22f else 0.30f) else baseTop
            val botTint = if (tint != null) lerp(baseBot, tint, 0.10f) else baseBot
            Modifier
                .clip(shape)
                .background(Brush.linearGradient(listOf(topTint, baseMid, botTint)))
                .liquidOpticalRim(cornerRadius = effRadius, oled = c.oledDarkMode)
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
