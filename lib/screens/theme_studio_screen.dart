import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/liquid_background_widget.dart';

/// Dedicated Full-Screen "Studio Tema" for Zunify v3.0.0.
/// Displays 3 full-width live-preview theme showcases (adapting to Dark/Light)
/// plus a single direct Dark/OLED preview toggle — zero duplicate color clutter.
class ThemeStudioScreen extends StatelessWidget {
  const ThemeStudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final isDarkMode = theme.oledPureBlack;
    final uiAccent = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;

    return Scaffold(
      backgroundColor: theme.scaffoldBgColor,
      body: LiquidBackgroundWidget(
        primaryColor: theme.playerAmbientColor,
        secondaryColor: theme.secondaryAccentColor,
        baseColor: theme.scaffoldBgColor,
        intensity: 0.34,
        child: SafeArea(
          child: Column(
            children: [
              // Clean Editorial Top Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    IosGlassIconButton(
                      icon: Icons.arrow_back_rounded,
                      size: 40,
                      iconSize: 20,
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pratinjau Tema',
                            style: GoogleFonts.plusJakartaSans(
                              color: theme.textPrimary,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.4,
                            ),
                          ),
                          Text(
                            'Pilih tampilan visual utama Zunify',
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
                  children: [
                    // 1. LIQUID GLASS FULL-WIDTH SHOWCASE
                    _buildThemeShowcaseCard(
                      selected: !theme.isNeoBrutalism && !theme.isClassicIpod,
                      title: 'Liquid Glass',
                      subtitle:
                          'Kaca transparan elegan, gradasi warna sampul lembut & lirik bersih ala Apple Music.',
                      badge: 'SINEMATIK',
                      accentColor: const Color(0xFF38BDF8),
                      cardBgGradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDarkMode
                            ? const [Color(0xFF0A0D14), Color(0xFF000000)]
                            : const [Color(0xFF131C34), Color(0xFF0A0E1A)],
                      ),
                      textColor: Colors.white,
                      subColor: Colors.white70,
                      borderColor: !theme.isNeoBrutalism && !theme.isClassicIpod
                          ? const Color(0xFF38BDF8)
                          : Colors.white24,
                      mockup: _liquidGlassMiniMockup(isDarkMode),
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        theme.setUiThemeMode('liquid_glass');
                      },
                    ),
                    const SizedBox(height: 14),

                    // 2. NEO-BRUTALISM FULL-WIDTH SHOWCASE
                    _buildThemeShowcaseCard(
                      selected: theme.isNeoBrutalism,
                      title: 'Neo-Brutalism',
                      subtitle:
                          'Gaya editorial kontras tinggi dengan garis tegas, daftar lagu lega & tombol responsif.',
                      badge: 'EDITORIAL',
                      accentColor: const Color(0xFFFAAE2B),
                      cardBgGradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDarkMode
                            ? const [Color(0xFF1A1E28), Color(0xFF10131A)]
                            : const [Color(0xFFFAF4E6), Color(0xFFF3E8D0)],
                      ),
                      textColor: isDarkMode
                          ? const Color(0xFFF6F7FB)
                          : const Color(0xFF111111),
                      subColor: isDarkMode
                          ? const Color(0xFFB4BAC9)
                          : const Color(0xFF3F3D38),
                      borderColor: isDarkMode
                          ? const Color(0xFF3B4152)
                          : const Color(0xFF111111),
                      hardShadow: true,
                      hardShadowColor: isDarkMode
                          ? const Color(0xFF030406)
                          : const Color(0xFF111111),
                      badgeTextColor: isDarkMode
                          ? const Color(0xFFFAAE2B)
                          : const Color(0xFF111111),
                      mockup: _neoBrutalMiniMockup(isDarkMode),
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        theme.setUiThemeMode('neo_brutalism');
                      },
                    ),
                    const SizedBox(height: 14),

                    // 3. CLASSIC IPOD FULL-WIDTH SHOWCASE (Clean RETRO badge — no "BARU")
                    _buildThemeShowcaseCard(
                      selected: theme.isClassicIpod,
                      title: 'Classic iPod',
                      subtitle:
                          'Bodi metalik iPod Gen 6, layar Cover Flow 3D, Click Wheel putar & tampilan lirik retro.',
                      badge: 'RETRO',
                      accentColor: isDarkMode
                          ? const Color(0xFF60A5FA)
                          : const Color(0xFF2563EB),
                      cardBgGradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDarkMode
                            ? const [Color(0xFF1D212B), Color(0xFF11131A)]
                            : const [Color(0xFFF4F6F9), Color(0xFFDDE2E8)],
                      ),
                      textColor: isDarkMode
                          ? const Color(0xFFF6F7FB)
                          : const Color(0xFF0F172A),
                      subColor: isDarkMode
                          ? const Color(0xFFA8B0C2)
                          : const Color(0xFF475569),
                      borderColor: theme.isClassicIpod
                          ? (isDarkMode
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF2563EB))
                          : (isDarkMode
                              ? const Color(0xFF2D3240)
                              : const Color(0xFFCBD5E1)),
                      mockup: _classicIpodMiniMockup(isDarkMode),
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        theme.setUiThemeMode('classic_ipod');
                      },
                    ),

                    const SizedBox(height: 20),

                    // Single Clean Dark/Light Preview Switch
                    LiquidGlassBox(
                      borderRadius: 18,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: uiAccent,
                        title: Text(
                          theme.isClassicIpod
                              ? 'iPod Hitam Matte'
                              : (theme.isNeoBrutalism
                                  ? 'Mode Gelap Editorial'
                                  : 'Hitam Pekat AMOLED'),
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          theme.isClassicIpod
                              ? 'Bodi grafit gelap dengan layar kontras tinggi'
                              : (theme.isNeoBrutalism
                                  ? 'Ubah kanvas krem menjadi gelap pekat'
                                  : 'Latar hitam murni, hemat baterai & lebih ringan'),
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: theme.oledPureBlack,
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          theme.setOledPureBlack(v);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeShowcaseCard({
    required bool selected,
    required String title,
    required String subtitle,
    required String badge,
    required Color accentColor,
    required Gradient cardBgGradient,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
    required Widget mockup,
    required VoidCallback onTap,
    bool hardShadow = false,
    Color? hardShadowColor,
    Color? badgeTextColor,
  }) {
    final onCheck = accentColor.computeLuminance() > 0.45
        ? const Color(0xFF111111)
        : Colors.white;
    return IosSpringButton(
      onTap: onTap,
      scaleDown: 0.97,
      borderRadius: 20,
      enableBloom: false,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: cardBgGradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? accentColor : borderColor,
            width: selected ? 2.3 : (hardShadow ? 1.8 : 1.1),
          ),
          boxShadow: [
            if (hardShadow)
              BoxShadow(
                color: hardShadowColor ?? const Color(0xFF111111),
                blurRadius: 0,
                offset: Offset(selected ? 4 : 2.5, selected ? 4 : 2.5),
              )
            else
              BoxShadow(
                color: (selected ? accentColor : Colors.black).withOpacity(
                  selected ? 0.20 : 0.14,
                ),
                blurRadius: selected ? 18 : 10,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        child: Row(
          children: [
            mockup,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            color: badgeTextColor ?? accentColor,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (selected)
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: accentColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            color: onCheck,
                            size: 15,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      color: textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: subColor,
                      fontSize: 12,
                      height: 1.38,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _liquidGlassMiniMockup(bool isDark) {
    return Container(
      width: 72,
      height: 102,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF16253A), Color(0xFF04060A)]
              : const [Color(0xFF38BDF8), Color(0xFF1E1B4B)],
        ),
        border: Border.all(color: Colors.white30, width: 1),
      ),
      child: Column(
        children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Center(
              child: Icon(Icons.album_rounded, color: Colors.white, size: 22),
            ),
          ),
          const Spacer(),
          Container(
            height: 5,
            width: 44,
            decoration: BoxDecoration(
              color: Colors.white70,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.skip_previous, color: Colors.white70, size: 13),
              const SizedBox(width: 4),
              Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Color(0xFF0F172A),
                  size: 14,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.skip_next, color: Colors.white70, size: 13),
            ],
          ),
        ],
      ),
    );
  }

  Widget _neoBrutalMiniMockup(bool isDark) {
    final ink = isDark ? const Color(0xFF3B4152) : const Color(0xFF111111);
    return Container(
      width: 72,
      height: 102,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151820) : const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ink, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0xFF030406) : const Color(0xFF111111),
            offset: const Offset(2.5, 2.5),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFAAE2B),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF111111), width: 1.5),
            ),
            child: const Center(
              child: Icon(
                Icons.music_note_rounded,
                color: Color(0xFF111111),
                size: 22,
              ),
            ),
          ),
          const Spacer(),
          Container(
            height: 5,
            width: 46,
            color: isDark ? const Color(0xFFF6F7FB) : const Color(0xFF111111),
          ),
          const SizedBox(height: 7),
          Container(
            height: 18,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFFFAAE2B) : const Color(0xFF111111),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Center(
              child: Icon(
                Icons.play_arrow,
                color: isDark ? const Color(0xFF111111) : const Color(0xFFFAAE2B),
                size: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _classicIpodMiniMockup(bool isDark) {
    return Container(
      width: 72,
      height: 102,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF2B303C), Color(0xFF151820)]
              : const [Color(0xFFECEFF4), Color(0xFFCFD6DF)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF475066) : const Color(0xFF94A3B8),
          width: 1.3,
        ),
      ),
      child: Column(
        children: [
          // Mini LCD Screen
          Container(
            height: 40,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 3.5, color: const Color(0xFF0F172A)),
                      const SizedBox(height: 3),
                      Container(
                        height: 2.5,
                        width: 18,
                        color: const Color(0xFF94A3B8),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          // Mini Click Wheel
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1B1F29) : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark
                    ? const Color(0xFF3A4152)
                    : const Color(0xFF94A3B8),
                width: 1,
              ),
            ),
            child: Center(
              child: Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF101218)
                      : const Color(0xFFDDE2E8),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF3A4152)
                        : const Color(0xFF94A3B8),
                    width: 0.8,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
