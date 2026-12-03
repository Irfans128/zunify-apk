package com.fannz.zunify.ui.screens

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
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
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface
import com.fannz.zunify.ui.theme.brutalHardShadow

/**
 * Pixel-faithful Flutter v3.0.0 Theme Studio:
 * - 3 live Light/Dark-adaptive showcase cards (72x102 mini mockups with prev/play/next, brutal hard shadows,
 *   vertical iPod gradient & "layar Cover Flow 3D")
 * - Clean RETRO badge on Classic iPod (ZERO "BARU" label!)
 * - Adaptive 1-tap Dark/OLED toggle with per-theme subtitle & haptic feedback
 */
@Composable
fun ThemeStudioScreen(
    app: ZunifyApp,
    onBack: () -> Unit
) {
    val c = LocalZunifyColors.current
    val haptic = LocalHapticFeedback.current
    val ts by app.themeController.state.collectAsState()

    ZunifyBackdrop {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding(),
            contentPadding = PaddingValues(horizontal = 18.dp, vertical = 14.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            item(key = "ts_header") {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    ZunifyIconButton(icon = Icons.AutoMirrored.Rounded.ArrowBack, onClick = onBack, size = 38.dp)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Studio Tema", color = c.textPrimary, fontSize = 22.sp, fontWeight = FontWeight.Black)
                        Text("Pilih tampilan visual utama Zunify", color = c.textSecondary, fontSize = 12.2.sp)
                    }
                }
            }

            // 1. Liquid Glass
            item(key = "card_liquid") {
                ThemeShowcaseCard(
                    title = "Liquid Glass",
                    badge = "DEFAULT",
                    subtitle = "Kaca modern transparan dengan cahaya aurora halus mengikuti sampul album.",
                    selected = ts.themeMode == UiThemeMode.LIQUID_GLASS,
                    gradientColors = if (ts.oledDarkMode) listOf(Color(0xFF000000), Color(0xFF0C1220)) else listOf(Color(0xFF0D1426), Color(0xFF17243D)),
                    isVerticalGradient = false,
                    hardShadow = false,
                    accentColor = Color(0xFF38BDF8),
                    textColor = Color.White,
                    subTextColor = Color(0xFFB8C4DC),
                    borderColor = Color(0x38FFFFFF),
                    onClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        app.themeController.setThemeMode(UiThemeMode.LIQUID_GLASS)
                    },
                    preview = { LiquidMiniMockup(oled = ts.oledDarkMode) }
                )
            }

            // 2. Neo-Brutalism
            item(key = "card_brutal") {
                val darkBrutal = ts.oledDarkMode
                ThemeShowcaseCard(
                    title = "Neo-Brutalism",
                    badge = "TEGAS",
                    subtitle = if (darkBrutal) "Mode gelap kontras tinggi dengan garis tegas & aksen kuning amber." else "Kanvas krem retro-modern, garis bingkai tegas, & bayangan keras 3D.",
                    selected = ts.themeMode == UiThemeMode.NEO_BRUTALISM,
                    gradientColors = if (darkBrutal) listOf(Color(0xFF151822), Color(0xFF0E1017)) else listOf(Color(0xFFFAF4E6), Color(0xFFF3E8D0)),
                    isVerticalGradient = false,
                    hardShadow = true,
                    accentColor = Color(0xFFFAAE2B),
                    textColor = if (darkBrutal) Color.White else Color(0xFF111111),
                    subTextColor = if (darkBrutal) Color(0xFFB8BECD) else Color(0xFF42424C),
                    borderColor = if (darkBrutal) Color(0xFF3B4152) else Color(0xFF111111),
                    onClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        app.themeController.setThemeMode(UiThemeMode.NEO_BRUTALISM)
                    },
                    preview = { BrutalMiniMockup(dark = darkBrutal) }
                )
            }

            // 3. Classic iPod (RETRO only — ZERO "BARU" label!)
            item(key = "card_ipod") {
                val darkIpod = ts.oledDarkMode
                ThemeShowcaseCard(
                    title = "Classic iPod",
                    badge = "RETRO",
                    subtitle = if (darkIpod) "Bodi hitam matte legendaris, layar Cover Flow 3D & Click Wheel presisi." else "Bodi aluminium perak ikonik, layar Cover Flow 3D, lirik retro putih & Click Wheel.",
                    selected = ts.themeMode == UiThemeMode.CLASSIC_IPOD,
                    gradientColors = if (darkIpod) listOf(Color(0xFF1D212A), Color(0xFF0E1016)) else listOf(Color(0xFFF1F4F8), Color(0xFFD9DFE7)),
                    isVerticalGradient = true,
                    hardShadow = false,
                    accentColor = if (darkIpod) Color(0xFF60A5FA) else Color(0xFF2563EB),
                    textColor = if (darkIpod) Color.White else Color(0xFF111827),
                    subTextColor = if (darkIpod) Color(0xFFA9B2C5) else Color(0xFF4B5563),
                    borderColor = if (darkIpod) Color(0xFF333949) else Color(0xFFB8C2CE),
                    onClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        app.themeController.setThemeMode(UiThemeMode.CLASSIC_IPOD)
                    },
                    preview = { IpodMiniMockup(dark = darkIpod) }
                )
            }

            // 1-Tap Dark / OLED Toggle with theme-adaptive subtitle
            item(key = "dark_toggle") {
                val darkTitle = when (ts.themeMode) {
                    UiThemeMode.CLASSIC_IPOD -> "Classic iPod Hitam Matte"
                    UiThemeMode.NEO_BRUTALISM -> "Neo-Brutalism Mode Gelap"
                    UiThemeMode.LIQUID_GLASS -> "Mode OLED Hitam Pekat"
                }
                val darkSub = when (ts.themeMode) {
                    UiThemeMode.CLASSIC_IPOD -> "Bodi grafit gelap dengan layar kontras tinggi"
                    UiThemeMode.NEO_BRUTALISM -> "Ubah kanvas krem menjadi gelap pekat"
                    UiThemeMode.LIQUID_GLASS -> "Latar hitam murni, hemat baterai & lebih ringan"
                }
                ZunifySurface(cornerRadius = 18.dp) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .size(38.dp)
                                .clip(RoundedCornerShape(11.dp))
                                .background(c.uiAccent.copy(alpha = 0.16f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Rounded.DarkMode, null, tint = c.uiAccentText, modifier = Modifier.size(20.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(darkTitle, color = c.textPrimary, fontSize = 14.sp, fontWeight = FontWeight.ExtraBold)
                            Text(darkSub, color = c.textMuted, fontSize = 11.5.sp)
                        }
                        Switch(
                            checked = ts.oledDarkMode,
                            onCheckedChange = {
                                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                app.themeController.setOledDarkMode(it)
                            }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ThemeShowcaseCard(
    title: String,
    badge: String,
    subtitle: String,
    selected: Boolean,
    gradientColors: List<Color>,
    isVerticalGradient: Boolean,
    hardShadow: Boolean,
    accentColor: Color,
    textColor: Color,
    subTextColor: Color,
    borderColor: Color,
    onClick: () -> Unit,
    preview: @Composable () -> Unit
) {
    val r = if (hardShadow) 16.dp else 22.dp
    val shape = RoundedCornerShape(r)
    val animBorder by animateColorAsState(if (selected) accentColor else borderColor, tween(200), label = "ts_bdr")
    val borderW = when {
        selected -> 2.4.dp
        hardShadow -> 1.8.dp
        else -> 1.1.dp
    }
    val outerMod = when {
        hardShadow -> Modifier.brutalHardShadow(if (selected) 4.dp else 2.5.dp, r, Color(0xEB111111))
        else -> Modifier.shadow(if (selected) 16.dp else 8.dp, shape, ambientColor = accentColor, spotColor = accentColor)
    }
    val bgBrush = if (isVerticalGradient) Brush.verticalGradient(gradientColors) else Brush.linearGradient(gradientColors)

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .then(outerMod)
            .clip(shape)
            .background(bgBrush)
            .border(BorderStroke(borderW, animBorder), shape)
            .clickable(onClick = onClick)
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        preview()
        Spacer(Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(title, color = textColor, fontSize = 17.sp, fontWeight = FontWeight.Black)
                Spacer(Modifier.width(8.dp))
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(6.dp))
                        .background(accentColor.copy(alpha = 0.22f))
                        .padding(horizontal = 6.dp, vertical = 2.dp)
                ) {
                    Text(badge, color = accentColor, fontSize = 9.sp, fontWeight = FontWeight.Black, letterSpacing = 0.7.sp)
                }
            }
            Spacer(Modifier.height(6.dp))
            Text(subtitle, color = subTextColor, fontSize = 12.sp, lineHeight = 17.sp)
            if (selected) {
                Spacer(Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.CheckCircle, null, tint = accentColor, modifier = Modifier.size(15.dp))
                    Spacer(Modifier.width(5.dp))
                    Text("Aktif Digunakan", color = accentColor, fontSize = 11.5.sp, fontWeight = FontWeight.Black)
                }
            }
        }
    }
}

@Composable
private fun LiquidMiniMockup(oled: Boolean) {
    Column(
        modifier = Modifier
            .width(72.dp)
            .height(102.dp)
            .clip(RoundedCornerShape(14.dp))
            .background(Brush.verticalGradient(if (oled) listOf(Color(0xFF0A1020), Color(0xFF000000)) else listOf(Color(0xFF1A2844), Color(0xFF090D18))))
            .border(1.dp, Color(0x38FFFFFF), RoundedCornerShape(14.dp))
            .padding(8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Box(
            modifier = Modifier
                .size(44.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(Brush.linearGradient(listOf(Color(0xFF38BDF8), Color(0xFFC084FC))))
        )
        Box(Modifier.fillMaxWidth(0.84f).height(4.dp).clip(RoundedCornerShape(99.dp)).background(Color(0x55FFFFFF)))
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceEvenly,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(Icons.Rounded.SkipPrevious, null, tint = Color(0xB8FFFFFF), modifier = Modifier.size(11.dp))
            Box(
                modifier = Modifier.size(18.dp).clip(CircleShape).background(Color.White),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Rounded.PlayArrow, null, tint = Color(0xFF111111), modifier = Modifier.size(12.dp))
            }
            Icon(Icons.Rounded.SkipNext, null, tint = Color(0xB8FFFFFF), modifier = Modifier.size(11.dp))
        }
    }
}

@Composable
private fun BrutalMiniMockup(dark: Boolean) {
    val bg = if (dark) Color(0xFF181C26) else Color(0xFFFFFDF8)
    val ink = if (dark) Color(0xFF475066) else Color(0xFF111111)
    Column(
        modifier = Modifier
            .width(72.dp)
            .height(102.dp)
            .brutalHardShadow(2.5.dp, 11.dp, Color(0xEB111111))
            .clip(RoundedCornerShape(11.dp))
            .background(bg)
            .border(1.8.dp, ink, RoundedCornerShape(11.dp))
            .padding(8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Box(
            modifier = Modifier
                .size(44.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(Color(0xFFFAAE2B))
                .border(1.5.dp, ink, RoundedCornerShape(8.dp))
        )
        Box(Modifier.fillMaxWidth(0.84f).height(5.dp).clip(RoundedCornerShape(3.dp)).background(ink))
        Box(Modifier.fillMaxWidth(0.55f).height(14.dp).clip(RoundedCornerShape(5.dp)).background(Color(0xFFFAAE2B)).border(1.2.dp, ink, RoundedCornerShape(5.dp)))
    }
}

@Composable
private fun IpodMiniMockup(dark: Boolean) {
    val body = if (dark) Color(0xFF1A1D26) else Color(0xFFE7EAEE)
    val wheel = if (dark) Color(0xFF101218) else Color.White
    val bdr = if (dark) Color(0xFF33394A) else Color(0xFFB5BFC9)
    Column(
        modifier = Modifier
            .width(72.dp)
            .height(102.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(body)
            .border(1.2.dp, bdr, RoundedCornerShape(12.dp))
            .padding(6.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(40.dp)
                .clip(RoundedCornerShape(6.dp))
                .background(Color.White)
                .border(1.dp, Color(0xFF1F2937), RoundedCornerShape(6.dp)),
            contentAlignment = Alignment.Center
        ) {
            Box(Modifier.size(19.dp).clip(RoundedCornerShape(3.dp)).background(Color(0xFF2563EB)))
        }
        Box(
            modifier = Modifier
                .size(42.dp)
                .clip(CircleShape)
                .background(wheel)
                .border(1.dp, bdr, CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Box(
                modifier = Modifier
                    .size(15.dp)
                    .clip(CircleShape)
                    .background(body)
                    .border(0.8.dp, bdr, CircleShape)
            )
        }
    }
}
