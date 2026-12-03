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
import androidx.compose.material.icons.rounded.Album
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fannz.zunify.ZunifyApp
import com.fannz.zunify.model.UiThemeMode
import com.fannz.zunify.ui.components.ZunifyIconButton
import com.fannz.zunify.ui.theme.LocalZunifyColors
import com.fannz.zunify.ui.theme.ZunifyBackdrop
import com.fannz.zunify.ui.theme.ZunifySurface

/**
 * Full-Screen Visual Theme Preview ("Pratinjau Tema") — Live Light/Dark adaptive mockups,
 * clean RETRO badge on Classic iPod (no "BARU"), zero redundant color swatch clutter.
 */
@Composable
fun ThemeStudioScreen(
    app: ZunifyApp,
    onBack: () -> Unit
) {
    val c = LocalZunifyColors.current
    val ts by app.themeController.state.collectAsState()
    val isDark = ts.oledDarkMode

    ZunifyBackdrop {
        Column(modifier = Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding()) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                ZunifyIconButton(icon = Icons.AutoMirrored.Rounded.ArrowBack, onClick = onBack)
                Spacer(Modifier.width(14.dp))
                Column {
                    Text("Pratinjau Tema", color = c.textPrimary, fontSize = 21.sp, fontWeight = FontWeight.Black)
                    Text("Pilih identitas visual utama Zunify", color = c.textMuted, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
            }

            LazyColumn(
                contentPadding = PaddingValues(horizontal = 18.dp, vertical = 8.dp).let {
                    PaddingValues(start = 18.dp, end = 18.dp, top = 8.dp, bottom = 36.dp)
                },
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                item {
                    ThemeShowcaseCard(
                        selected = ts.themeMode == UiThemeMode.LIQUID_GLASS,
                        title = "Liquid Glass",
                        subtitle = "Kaca transparan elegan, gradasi warna sampul lembut & lirik bersih ala Apple Music.",
                        badge = "SINEMATIK",
                        accent = Color(0xFF38BDF8),
                        bgColors = if (isDark) listOf(Color(0xFF0A0D14), Color(0xFF000000))
                        else listOf(Color(0xFF131C34), Color(0xFF0A0E1A)),
                        titleCol = Color.White,
                        subCol = Color(0xB8FFFFFF),
                        borderCol = if (ts.themeMode == UiThemeMode.LIQUID_GLASS) Color(0xFF38BDF8) else Color(0x38FFFFFF),
                        onClick = { app.themeController.setThemeMode(UiThemeMode.LIQUID_GLASS) }
                    ) {
                        LiquidMiniMockup(isDark)
                    }
                }
                item {
                    ThemeShowcaseCard(
                        selected = ts.themeMode == UiThemeMode.NEO_BRUTALISM,
                        title = "Neo-Brutalism",
                        subtitle = "Gaya editorial kontras tinggi dengan garis tegas, daftar lagu lega & tombol responsif.",
                        badge = "EDITORIAL",
                        accent = Color(0xFFFAAE2B),
                        bgColors = if (isDark) listOf(Color(0xFF1A1E28), Color(0xFF10131A))
                        else listOf(Color(0xFFFAF4E6), Color(0xFFF3E8D0)),
                        titleCol = if (isDark) Color(0xFFF6F7FB) else Color(0xFF111111),
                        subCol = if (isDark) Color(0xFFB4BAC9) else Color(0xFF3F3D38),
                        borderCol = if (isDark) Color(0xFF3B4152) else Color(0xFF111111),
                        badgeTextCol = if (isDark) Color(0xFFFAAE2B) else Color(0xFF111111),
                        onClick = { app.themeController.setThemeMode(UiThemeMode.NEO_BRUTALISM) }
                    ) {
                        BrutalMiniMockup(isDark)
                    }
                }
                item {
                    ThemeShowcaseCard(
                        selected = ts.themeMode == UiThemeMode.CLASSIC_IPOD,
                        title = "Classic iPod",
                        subtitle = "Bodi metalik iPod Gen 6, layar Cover Flow, Click Wheel putar & tampilan lirik retro.",
                        badge = "RETRO",
                        accent = if (isDark) Color(0xFF60A5FA) else Color(0xFF2563EB),
                        bgColors = if (isDark) listOf(Color(0xFF1D212B), Color(0xFF11131A))
                        else listOf(Color(0xFFF4F6F9), Color(0xFFDDE2E8)),
                        titleCol = if (isDark) Color(0xFFF6F7FB) else Color(0xFF0F172A),
                        subCol = if (isDark) Color(0xFFA8B0C2) else Color(0xFF475569),
                        borderCol = if (ts.themeMode == UiThemeMode.CLASSIC_IPOD) {
                            if (isDark) Color(0xFF60A5FA) else Color(0xFF2563EB)
                        } else {
                            if (isDark) Color(0xFF2D3240) else Color(0xFFCBD5E1)
                        },
                        onClick = { app.themeController.setThemeMode(UiThemeMode.CLASSIC_IPOD) }
                    ) {
                        IpodMiniMockup(isDark)
                    }
                }
                item {
                    Spacer(Modifier.height(4.dp))
                    ZunifySurface(cornerRadius = 18.dp) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = when (ts.themeMode) {
                                        UiThemeMode.CLASSIC_IPOD -> "iPod Hitam Matte"
                                        UiThemeMode.NEO_BRUTALISM -> "Mode Gelap Editorial"
                                        UiThemeMode.LIQUID_GLASS -> "Hitam Pekat AMOLED"
                                    },
                                    color = c.textPrimary,
                                    fontSize = 14.5.sp,
                                    fontWeight = FontWeight.ExtraBold
                                )
                                Text(
                                    text = "Pratinjau langsung tampilan gelap pekat",
                                    color = c.textMuted,
                                    fontSize = 11.5.sp
                                )
                            }
                            Switch(
                                checked = ts.oledDarkMode,
                                onCheckedChange = { app.themeController.setOledDarkMode(it) }
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ThemeShowcaseCard(
    selected: Boolean,
    title: String,
    subtitle: String,
    badge: String,
    accent: Color,
    bgColors: List<Color>,
    titleCol: Color,
    subCol: Color,
    borderCol: Color,
    badgeTextCol: Color? = null,
    onClick: () -> Unit,
    mockup: @Composable () -> Unit
) {
    val shape = RoundedCornerShape(20.dp)
    val onCheck = if (accent.luminance() > 0.45f) Color(0xFF111111) else Color.White
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(shape)
            .background(Brush.linearGradient(bgColors))
            .border(BorderStroke(if (selected) 2.3.dp else 1.2.dp, if (selected) accent else borderCol), shape)
            .clickable(onClick = onClick)
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        mockup()
        Spacer(Modifier.width(16.dp))
        Column(modifier = Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .background(accent.copy(alpha = 0.18f))
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                ) {
                    Text(badge, color = badgeTextCol ?: accent, fontSize = 9.5.sp, fontWeight = FontWeight.Black, letterSpacing = 0.5.sp)
                }
                Spacer(Modifier.weight(1f))
                if (selected) {
                    Box(
                        modifier = Modifier.size(24.dp).clip(CircleShape).background(accent),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.Check, null, tint = onCheck, modifier = Modifier.size(15.dp))
                    }
                }
            }
            Spacer(Modifier.height(8.dp))
            Text(title, color = titleCol, fontSize = 18.sp, fontWeight = FontWeight.Black)
            Spacer(Modifier.height(4.dp))
            Text(subtitle, color = subCol, fontSize = 12.sp, lineHeight = 16.5.sp)
        }
    }
}

@Composable
private fun LiquidMiniMockup(isDark: Boolean) {
    Column(
        modifier = Modifier
            .width(68.dp).height(96.dp)
            .clip(RoundedCornerShape(14.dp))
            .background(
                Brush.linearGradient(
                    if (isDark) listOf(Color(0xFF16253A), Color(0xFF04060A))
                    else listOf(Color(0xFF38BDF8), Color(0xFF1E1B4B))
                )
            )
            .border(1.dp, Color(0x40FFFFFF), RoundedCornerShape(14.dp))
            .padding(7.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Box(
            modifier = Modifier.fillMaxWidth().height(42.dp).clip(RoundedCornerShape(8.dp)).background(Color(0x36FFFFFF)),
            contentAlignment = Alignment.Center
        ) { Icon(Icons.Rounded.Album, null, tint = Color.White, modifier = Modifier.size(20.dp)) }
        Box(modifier = Modifier.width(42.dp).height(4.dp).clip(RoundedCornerShape(4.dp)).background(Color(0xAAFFFFFF)))
        Box(
            modifier = Modifier.size(20.dp).clip(CircleShape).background(Color.White),
            contentAlignment = Alignment.Center
        ) { Icon(Icons.Rounded.PlayArrow, null, tint = Color(0xFF0F172A), modifier = Modifier.size(13.dp)) }
    }
}

@Composable
private fun BrutalMiniMockup(isDark: Boolean) {
    Column(
        modifier = Modifier
            .width(68.dp).height(96.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(if (isDark) Color(0xFF151820) else Color(0xFFFFFDF8))
            .border(1.8.dp, if (isDark) Color(0xFF3B4152) else Color(0xFF111111), RoundedCornerShape(12.dp))
            .padding(7.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Box(
            modifier = Modifier.fillMaxWidth().height(42.dp).clip(RoundedCornerShape(6.dp))
                .background(Color(0xFFFAAE2B)).border(1.4.dp, Color(0xFF111111), RoundedCornerShape(6.dp)),
            contentAlignment = Alignment.Center
        ) { Icon(Icons.Rounded.MusicNote, null, tint = Color(0xFF111111), modifier = Modifier.size(20.dp)) }
        Box(modifier = Modifier.width(42.dp).height(4.dp).background(if (isDark) Color(0xFFF6F7FB) else Color(0xFF111111)))
        Box(
            modifier = Modifier.fillMaxWidth().height(18.dp).clip(RoundedCornerShape(5.dp))
                .background(if (isDark) Color(0xFFFAAE2B) else Color(0xFF111111)),
            contentAlignment = Alignment.Center
        ) { Icon(Icons.Rounded.PlayArrow, null, tint = if (isDark) Color(0xFF111111) else Color(0xFFFAAE2B), modifier = Modifier.size(13.dp)) }
    }
}

@Composable
private fun IpodMiniMockup(isDark: Boolean) {
    Column(
        modifier = Modifier
            .width(68.dp).height(96.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(
                Brush.verticalGradient(
                    if (isDark) listOf(Color(0xFF2B303C), Color(0xFF151820))
                    else listOf(Color(0xFFECEFF4), Color(0xFFCFD6DF))
                )
            )
            .border(1.2.dp, if (isDark) Color(0xFF475066) else Color(0xFF94A3B8), RoundedCornerShape(12.dp))
            .padding(6.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().height(36.dp).clip(RoundedCornerShape(4.dp))
                .background(Color.White).border(1.3.dp, Color(0xFF1E293B), RoundedCornerShape(4.dp))
                .padding(4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(modifier = Modifier.size(18.dp).clip(RoundedCornerShape(3.dp)).background(Color(0xFF2563EB)))
            Spacer(Modifier.width(4.dp))
            Column {
                Box(modifier = Modifier.width(24.dp).height(3.dp).background(Color(0xFF0F172A)))
                Spacer(Modifier.height(3.dp))
                Box(modifier = Modifier.width(16.dp).height(2.5.dp).background(Color(0xFF94A3B8)))
            }
        }
        Box(
            modifier = Modifier.size(40.dp).clip(CircleShape)
                .background(if (isDark) Color(0xFF1B1F29) else Color.White)
                .border(1.dp, if (isDark) Color(0xFF3A4152) else Color(0xFF94A3B8), CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Box(
                modifier = Modifier.size(14.dp).clip(CircleShape)
                    .background(if (isDark) Color(0xFF101218) else Color(0xFFDDE2E8))
                    .border(0.8.dp, if (isDark) Color(0xFF3A4152) else Color(0xFF94A3B8), CircleShape)
            )
        }
    }
}
