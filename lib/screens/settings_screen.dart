import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../app_version.dart';
import '../providers/library_provider.dart';
import '../providers/pet_provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import '../services/audio_cache_service.dart';
import '../services/update_service.dart';
import '../services/ytmusic_service.dart';
import '../widgets/equalizer_sheet.dart';
import '../widgets/liquid_background_widget.dart';
import '../widgets/pet_widgets.dart';
import '../widgets/qris_donation_sheet.dart';
import '../widgets/update_sheet.dart';
import '../widgets/whats_new_v3_sheet.dart';
import 'taste_onboarding_screen.dart';
import 'theme_studio_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _showEditProfileDialog(
    BuildContext context,
    LibraryProvider library,
    ThemeProvider theme,
    Color accent,
  ) {
    final nameCtrl = TextEditingController(text: library.profile.username);
    final isBrutal = theme.isNeoBrutalism;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.sheetBgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(isBrutal ? 15 : 22),
          side: isBrutal
              ? BorderSide(color: theme.brutalBorderColor, width: 2.4)
              : BorderSide(color: theme.dividerColor),
        ),
        title: Text(
          'Ubah Nama',
          style: TextStyle(
            color: theme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          style: TextStyle(color: theme.textPrimary),
          decoration: InputDecoration(
            hintText: 'Nama kamu...',
            hintStyle: TextStyle(color: theme.textMuted),
            filled: true,
            fillColor: isBrutal ? theme.cardBgColor : theme.subtleFill,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(isBrutal ? 10 : 12),
              borderSide: isBrutal
                  ? BorderSide(color: theme.brutalBorderColor, width: 1.8)
                  : BorderSide(color: theme.dividerColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(isBrutal ? 10 : 12),
              borderSide: BorderSide(
                color: isBrutal ? theme.brutalBorderColor : accent,
                width: isBrutal ? 2.2 : 1.4,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: TextStyle(
                color: theme.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF111111),
              elevation: 0,
              side: isBrutal
                  ? BorderSide(color: theme.brutalBorderColor, width: 2.0)
                  : BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(isBrutal ? 10 : 12),
              ),
            ),
            onPressed: () {
              final next = nameCtrl.text.trim();
              if (next.isNotEmpty) {
                library.updateUserProfile(username: next);
              }
              Navigator.pop(ctx);
            },
            child: const Text(
              'Simpan',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 350), nameCtrl.dispose);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final library = context.watch<LibraryProvider>();
    // Subscribe ONLY to settings-relevant PlayerProvider fields so SettingsScreen
    // never rebuilds offscreen during track switches, play/pause, or lyric ticks.
    context.select<PlayerProvider,
        (String, String, String, bool, int, bool, bool, String, double)>(
      (p) => (
        p.audioQualityTier,
        p.effectiveQualityTier,
        p.networkQualityLabel,
        p.waveformSeekbarEnabled,
        p.crossfadeSeconds,
        p.skipSilenceEnabled,
        p.eqEnabled,
        p.selectedEqPresetName,
        p.stereoBalance,
      ),
    );
    final player = context.read<PlayerProvider>();
    final accent = theme.accentColor;
    final isBrutal = theme.isNeoBrutalism;

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 196),
          children: [
            Text(
              'PREFERENSI',
              style: TextStyle(
                color: theme.isClassicIpod ? theme.ipodAccent : theme.accentText,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              'Pengaturan',
              style: GoogleFonts.plusJakartaSans(
                color: theme.textPrimary,
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.8,
                height: 1.08,
              ),
            ),
            const SizedBox(height: 14),

            // 1. Clean Profile Header Card
            _settingsSurface(
              theme: theme,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
              onTap: () =>
                  _showEditProfileDialog(context, library, theme, accent),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: isBrutal
                        ? BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.brutalBorderColor,
                              width: 2.0,
                            ),
                          )
                        : BoxDecoration(
                            shape: BoxShape.circle,
                            color: (theme.isClassicIpod
                                    ? theme.ipodAccent
                                    : accent)
                                .withOpacity(0.18),
                            border: Border.all(
                              color: (theme.isClassicIpod
                                      ? theme.ipodAccent
                                      : accent)
                                  .withOpacity(0.50),
                              width: 1.3,
                            ),
                          ),
                    alignment: Alignment.center,
                    child: Text(
                      library.profile.username.isNotEmpty
                          ? library.profile.username[0].toUpperCase()
                          : 'Z',
                      style: GoogleFonts.plusJakartaSans(
                        color: isBrutal
                            ? const Color(0xFF111111)
                            : (theme.isClassicIpod
                                ? theme.ipodAccent
                                : accent),
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          library.profile.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            color: theme.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${library.favorites.length} Disukai • ${library.playlists.length} Playlist',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 11.6,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.subtleFill,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: isBrutal
                            ? theme.brutalBorderColor
                            : theme.dividerColor,
                        width: isBrutal ? 1.4 : 0.8,
                      ),
                    ),
                    child: Text(
                      'Ubah',
                      style: TextStyle(
                        color: theme.isClassicIpod
                            ? theme.ipodAccent
                            : theme.accentText,
                        fontSize: 11.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // 2. Group 1 — Tampilan & Personalisasi (Clean, Direct, Zero Redundancy)
            _sectionLabel('Tampilan & Personalisasi', theme),
            const SizedBox(height: 8),
            _settingsSurface(
              theme: theme,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header + Pratinjau Full-Screen link
                  Row(
                    children: [
                      Text(
                        'Gaya Tema',
                        style: GoogleFonts.plusJakartaSans(
                          color: theme.textPrimary,
                          fontSize: 13.6,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      IosSpringButton(
                        borderRadius: 99,
                        enableBloom: false,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ThemeStudioScreen(),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Pratinjau',
                                style: TextStyle(
                                  color: theme.isClassicIpod
                                      ? theme.ipodAccent
                                      : theme.accentText,
                                  fontSize: 11.6,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: theme.isClassicIpod
                                    ? theme.ipodAccent
                                    : theme.accentText,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 3-Column Instant Visual Theme Switcher (No "BARU" tag!)
                  Row(
                    children: [
                      _buildThemeQuickTile(
                        title: 'Liquid Glass',
                        subtitle: 'Kaca Modern',
                        selected: !theme.isNeoBrutalism && !theme.isClassicIpod,
                        theme: theme,
                        accent: theme.isClassicIpod ? theme.ipodAccent : accent,
                        preview: _miniThemeBadge(
                          colors: const [Color(0xFF1A2542), Color(0xFF0A0E1A)],
                          dotColor: const Color(0xFF38BDF8),
                          icon: Icons.blur_on_rounded,
                          iconColor: Colors.white,
                          borderColor: Colors.white24,
                        ),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          theme.setUiThemeMode('liquid_glass');
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildThemeQuickTile(
                        title: 'Neo-Brutal',
                        subtitle: 'Editorial',
                        selected: theme.isNeoBrutalism,
                        theme: theme,
                        accent: theme.isClassicIpod ? theme.ipodAccent : accent,
                        preview: _miniThemeBadge(
                          colors: theme.oledPureBlack
                              ? const [Color(0xFF1F232F), Color(0xFF12151E)]
                              : const [Color(0xFFFAF4E6), Color(0xFFF1E3C6)],
                          dotColor: const Color(0xFFFAAE2B),
                          icon: Icons.grid_view_rounded,
                          iconColor: theme.oledPureBlack
                              ? const Color(0xFFFAAE2B)
                              : const Color(0xFF111111),
                          borderColor: theme.oledPureBlack
                              ? const Color(0xFF3B4152)
                              : const Color(0xFF111111),
                        ),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          theme.setUiThemeMode('neo_brutalism');
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildThemeQuickTile(
                        title: 'Classic iPod',
                        subtitle: 'Retro',
                        selected: theme.isClassicIpod,
                        theme: theme,
                        accent: theme.isClassicIpod ? theme.ipodAccent : accent,
                        preview: _miniThemeBadge(
                          colors: theme.oledPureBlack
                              ? const [Color(0xFF282D38), Color(0xFF13161F)]
                              : const [Color(0xFFF3F6FA), Color(0xFFD9E0E8)],
                          dotColor: const Color(0xFF2563EB),
                          icon: Icons.radio_button_checked_rounded,
                          iconColor: theme.oledPureBlack
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF1E293B),
                          borderColor: theme.oledPureBlack
                              ? const Color(0xFF3E4658)
                              : const Color(0xFFB8C2CE),
                        ),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          theme.setUiThemeMode('classic_ipod');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, thickness: 0.7, color: theme.dividerColor),

                  // 1-Tap Inline Dark / OLED Switch (No hunting in sub-menus!)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isBrutal
                                ? const Color(0xFF1E293B)
                                : const Color(0xFF64748B).withOpacity(
                                    theme.isLightCanvas ? 0.14 : 0.20,
                                  ),
                            borderRadius: BorderRadius.circular(
                              isBrutal ? 9 : 11,
                            ),
                            border: isBrutal
                                ? Border.all(
                                    color: theme.brutalBorderColor,
                                    width: 1.6,
                                  )
                                : null,
                          ),
                          child: Icon(
                            Icons.dark_mode_rounded,
                            color: isBrutal
                                ? Colors.white
                                : (theme.isLightCanvas
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFCBD5E1)),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                theme.isClassicIpod
                                    ? 'iPod Hitam Matte'
                                    : (isBrutal
                                        ? 'Mode Gelap Editorial'
                                        : 'Hitam Pekat AMOLED'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.textPrimary,
                                  fontSize: 13.8,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.15,
                                ),
                              ),
                              const SizedBox(height: 1.5),
                              Text(
                                theme.isClassicIpod
                                    ? 'Bodi grafit gelap dengan kontras tinggi'
                                    : (isBrutal
                                        ? 'Ubah kanvas krem menjadi gelap pekat'
                                        : 'Latar hitam murni, hemat daya & ringan'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.textMuted,
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: theme.oledPureBlack,
                          activeColor: theme.isClassicIpod
                              ? theme.ipodAccent
                              : theme.accentText,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            theme.setOledPureBlack(v);
                          },
                        ),
                      ],
                    ),
                  ),
                  _menuDivider(theme),

                  // Warna & Aksen (Accent swatches + Dynamic Cover Color only)
                  _menuTile(
                    icon: Icons.palette_rounded,
                    iconBg: const Color(0xFFEC4899),
                    title: 'Warna & Aksen',
                    subtitle: 'Palet tombol & warna sampul dinamis',
                    valueText: theme.dynamicFullAccentEnabled
                        ? 'Otomatis'
                        : theme.activePreset.name,
                    theme: theme,
                    onTap: () => _openColorMenuSheet(context),
                  ),
                  _menuDivider(theme),

                  // Pemutar & Lirik (Cover style, Seekbar style, Lyric align & size)
                  _menuTile(
                    icon: Icons.lyrics_rounded,
                    iconBg: const Color(0xFF8B5CF6),
                    title: 'Pemutar & Lirik',
                    subtitle:
                        '${theme.playerCoverStyle == 'vinyl' ? 'Vinyl Berputar' : 'Sampul 3D'} • ${player.waveformSeekbarEnabled ? 'Waveform' : 'Garis Minimal'}',
                    valueText: 'Atur',
                    theme: theme,
                    onTap: () => _openPlayerLyricsMenuSheet(context),
                  ),
                  _menuDivider(theme),

                  // Selera Musik & Algoritma
                  _menuTile(
                    icon: Icons.auto_awesome_rounded,
                    iconBg: const Color(0xFFF43F5E),
                    title: 'Selera Musik',
                    subtitle: library.hasTasteSeeds
                        ? '${library.tasteSeedArtists.length} artis & ${library.tasteSeedSongs.length} lagu pilihan'
                        : 'Sesuaikan rekomendasi beranda & radio',
                    valueText: library.hasTasteSeeds ? 'Ubah' : 'Atur',
                    theme: theme,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TasteOnboardingScreen(
                            ytMusicService: YTMusicService(),
                            isEditingFromSettings: true,
                          ),
                        ),
                      );
                    },
                  ),
                  _menuDivider(theme),

                  // Zunify Music Pet (always accessible even when Home/Dock badges are hidden!)
                  _menuTile(
                    icon: Icons.pets_rounded,
                    iconBg: const Color(0xFFF59E0B),
                    title: 'Zunify Music Pet',
                    subtitle: context.select<PetProvider, String>(
                      (p) =>
                          '${p.state.name} • Lv.${p.state.level} • ♪ ${p.state.notes}',
                    ),
                    valueText: 'Buka',
                    theme: theme,
                    onTap: () => showPetStudioSheet(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // 3. Group 2 — Audio & Penyimpanan
            _sectionLabel('Audio & Penyimpanan', theme),
            const SizedBox(height: 8),
            _settingsSurface(
              theme: theme,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Kualitas Streaming',
                        style: GoogleFonts.plusJakartaSans(
                          color: theme.textPrimary,
                          fontSize: 13.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (theme.isClassicIpod
                                  ? theme.ipodAccent
                                  : accent)
                              .withOpacity(0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          player.audioQualityTier == 'auto'
                              ? player.autoQualitySummaryLabel
                              : (player.audioQualityTier == 'lossless'
                                  ? 'FLAC Hi-Fi'
                                  : (player.audioQualityTier == 'high'
                                      ? 'Tinggi • Opus+'
                                      : (player.audioQualityTier == 'standard'
                                          ? 'Standar'
                                          : 'Hemat Data'))),
                          style: TextStyle(
                            color: theme.isClassicIpod
                                ? theme.ipodAccent
                                : theme.accentText,
                            fontSize: 10.6,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Featured Auto Adaptive Network Quality Pill (Capped at Tinggi AAC+, Lossless manual)
                  Builder(
                    builder: (_) {
                      final isAuto = player.audioQualityTier == 'auto';
                      final qAccent = theme.isClassicIpod
                          ? const Color(0xFF2563EB)
                          : accent;
                      final onQAccent = qAccent.computeLuminance() > 0.45
                          ? const Color(0xFF111111)
                          : Colors.white;
                      return IosSpringButton(
                        borderRadius: isBrutal ? 10 : 14,
                        onTap: () => player.setAudioQualityTier('auto'),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: isBrutal
                              ? BoxDecoration(
                                  color: isAuto ? qAccent : theme.cardBgColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.brutalBorderColor,
                                    width: isAuto ? 2.2 : 1.7,
                                  ),
                                  boxShadow: isAuto
                                      ? [
                                          BoxShadow(
                                            color: theme.brutalShadowColor,
                                            blurRadius: 0,
                                            offset: const Offset(2.5, 2.5),
                                          ),
                                        ]
                                      : null,
                                )
                              : BoxDecoration(
                                  color: isAuto
                                      ? qAccent
                                      : (theme.isLightCanvas
                                          ? const Color(0xFFE3E9F0)
                                          : theme.subtleFill),
                                  borderRadius: BorderRadius.circular(
                                    theme.isClassicIpod ? 11 : 14,
                                  ),
                                  border: Border.all(
                                    color: isAuto
                                        ? qAccent
                                        : theme.dividerColor,
                                    width: 1.0,
                                  ),
                                ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 17,
                                color: isAuto ? onQAccent : qAccent,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Otomatis (Sesuai Jaringan)',
                                      style: TextStyle(
                                        color: isAuto
                                            ? onQAccent
                                            : theme.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.6,
                                      ),
                                    ),
                                    Text(
                                      isAuto
                                          ? 'Aktif: ${player.networkQualityLabel} → ${player.effectiveQualityTier == 'high' ? 'Tinggi (Opus+)' : (player.effectiveQualityTier == 'standard' ? 'Standar (~128k)' : 'Rendah (~64k)')}'
                                          : 'Sesuaikan kualitas audio otomatis mengikuti sinyal',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isAuto
                                            ? onQAccent.withOpacity(0.82)
                                            : theme.textMuted,
                                        fontSize: 10.6,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isAuto)
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                  color: onQAccent,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildQualityOption(
                        label: 'Rendah',
                        sub: '~64k',
                        selected: player.audioQualityTier == 'low',
                        theme: theme,
                        accent: theme.isClassicIpod
                            ? const Color(0xFF2563EB)
                            : accent,
                        onTap: () => player.setAudioQualityTier('low'),
                      ),
                      const SizedBox(width: 7),
                      _buildQualityOption(
                        label: 'Standar',
                        sub: '~128k',
                        selected: player.audioQualityTier == 'standard',
                        theme: theme,
                        accent: theme.isClassicIpod
                            ? const Color(0xFF2563EB)
                            : accent,
                        onTap: () => player.setAudioQualityTier('standard'),
                      ),
                      const SizedBox(width: 7),
                      _buildQualityOption(
                        label: 'Tinggi',
                        sub: 'Opus+',
                        selected: player.audioQualityTier == 'high',
                        theme: theme,
                        accent: theme.isClassicIpod
                            ? const Color(0xFF2563EB)
                            : accent,
                        onTap: () => player.setAudioQualityTier('high'),
                      ),
                      const SizedBox(width: 7),
                      _buildQualityOption(
                        label: 'Lossless',
                        sub: 'FLAC',
                        selected: player.audioQualityTier == 'lossless',
                        theme: theme,
                        accent: theme.isClassicIpod
                            ? const Color(0xFF2563EB)
                            : accent,
                        onTap: () => player.setAudioQualityTier('lossless'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(
                    player.audioQualityTier == 'auto'
                        ? 'Adaptif hingga Tinggi (Opus+) di Wi-Fi/5G & hemat kuota saat sinyal lemah. Mode Lossless dipilih manual.'
                        : (player.audioQualityTier == 'lossless'
                            ? 'Mengutamakan FLAC 16/24-bit dan otomatis beralih ke YT Music Tinggi jika lagu belum tersedia dalam FLAC.'
                            : 'Unduhan offline selalu mengambil kualitas tinggi terbaik yang tersedia.'),
                    style: TextStyle(
                      color: theme.textMuted,
                      fontSize: 11.0,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, thickness: 0.7, color: theme.dividerColor),
                  _menuTile(
                    icon: Icons.tune_rounded,
                    iconBg: const Color(0xFF10B981),
                    title: 'Pemutaran & Audio Pro',
                    subtitle: 'Crossfade, lewati hening, Auto-Gain & USB DAC',
                    valueText: player.crossfadeSeconds == 0
                        ? (player.skipSilenceEnabled ? 'Hening Off' : 'Normal')
                        : 'Mix ${player.crossfadeSeconds}d',
                    theme: theme,
                    onTap: () => _openPlaybackMenuSheet(context),
                  ),
                  _menuDivider(theme),
                  _menuTile(
                    icon: Icons.equalizer_rounded,
                    iconBg: const Color(0xFFF59E0B),
                    title: 'Equalizer',
                    subtitle: 'Preset suara, Bass Boost & limiter anti-clip',
                    valueText: player.eqEnabled
                        ? player.selectedEqPresetName
                        : (player.stereoBalance.abs() >= 0.04
                            ? 'Seimbang L/R'
                            : 'Mati'),
                    theme: theme,
                    onTap: () {
                      player.refreshDspStatus();
                      player.refreshSystemMonoAudio();
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const EqualizerSheet(),
                      );
                    },
                  ),
                  _menuDivider(theme),
                  ValueListenableBuilder<AudioCacheStats>(
                    valueListenable: AudioCacheService.instance.stats,
                    builder: (_, cacheStats, __) {
                      return _menuTile(
                        icon: Icons.bolt_rounded,
                        iconBg: const Color(0xFF0EA5E9),
                        title: 'Smart Audio Cache',
                        subtitle: 'Putar ulang instan & lebih hemat kuota',
                        valueText: cacheStats.enabled
                            ? '${cacheStats.formattedUsage} / ${cacheStats.maxMb} MB'
                            : 'Mati',
                        theme: theme,
                        onTap: () => _openSmartCacheSheet(context),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // 4. Group 3 — Aplikasi & Dukungan
            _sectionLabel('Aplikasi & Dukungan', theme),
            const SizedBox(height: 8),
            _settingsSurface(
              theme: theme,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  _menuTile(
                    icon: Icons.new_releases_rounded,
                    iconBg: const Color(0xFF8B5CF6),
                    title: 'Apa yang Baru di v$kAppVersion',
                    subtitle: 'Ringkasan fitur & pembaruan terbaru',
                    valueText: 'Lihat',
                    theme: theme,
                    onTap: () => showWhatsNewV3Sheet(context),
                  ),
                  _menuDivider(theme),
                  _menuTile(
                    icon: Icons.system_update_rounded,
                    iconBg: const Color(0xFF14B8A6),
                    title: 'Pembaruan Aplikasi',
                    subtitle: 'Periksa versi terbaru Zunify',
                    valueText: 'v$kAppVersion',
                    theme: theme,
                    onTap: () => runManualUpdateCheck(context),
                  ),
                  _menuDivider(theme),
                  _menuTile(
                    icon: Icons.flash_on_rounded,
                    iconBg: const Color(0xFF22C55E),
                    title: 'ZunifyG (Ultra-Lite)',
                    subtitle: 'Versi super ringan untuk HP spek rendah',
                    valueText: 'Unduh',
                    theme: theme,
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      messenger.showSnackBar(
                        const SnackBar(
                          duration: Duration(seconds: 1),
                          content: Text('Mengambil tautan ZunifyG...'),
                        ),
                      );
                      final info =
                          await UpdateService().fetchLatestReleaseInfo();
                      if (!context.mounted) return;
                      messenger.hideCurrentSnackBar();
                      if (info == null || !info.hasZunifyG) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'ZunifyG belum tersedia atau koneksi sedang bermasalah.',
                            ),
                          ),
                        );
                        return;
                      }
                      await showUpdateSheet(context, info.asZunifyGDownload());
                    },
                  ),
                  _menuDivider(theme),
                  _menuTile(
                    icon: Icons.qr_code_2_rounded,
                    iconBg: const Color(0xFFF43F5E),
                    title: 'Donasi QRIS',
                    subtitle: 'Bantu dukung pengembangan Zunify',
                    valueText: 'Dukung',
                    theme: theme,
                    onTap: () => showQrisDonationSheet(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Minimal Clean Creator Signature (Zero Box Clutter)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.asset(
                          'assets/images/zunify_logo.png',
                          width: 20,
                          height: 20,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Zunify v$kAppVersion • Dibuat oleh Fannz (Irfan)',
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _contactChip(
                        context: context,
                        label: 'WA: +62 831-2201-3652',
                        copyValue: '+6283122013652',
                        theme: theme,
                      ),
                      _contactChip(
                        context: context,
                        label: 'TikTok: @fannnamikaze_',
                        copyValue: '@fannnamikaze_',
                        theme: theme,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeQuickTile({
    required String title,
    required String subtitle,
    required bool selected,
    required ThemeProvider theme,
    required Color accent,
    required Widget preview,
    required VoidCallback onTap,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    final isLightIpod = theme.isClassicIpod && theme.isLightCanvas;
    return Expanded(
      child: IosSpringButton(
        onTap: onTap,
        scaleDown: 0.96,
        borderRadius: isBrutal ? 11 : 14,
        enableBloom: false,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 9),
          decoration: isBrutal
              ? BoxDecoration(
                  color: selected
                      ? Color.lerp(theme.cardBgColor, accent, 0.28)
                      : theme.cardBgColor,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: theme.brutalBorderColor,
                    width: selected ? 2.2 : 1.6,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: theme.brutalShadowColor,
                            blurRadius: 0,
                            offset: const Offset(2.2, 2.2),
                          ),
                        ]
                      : null,
                )
              : BoxDecoration(
                  color: selected
                      ? accent.withOpacity(theme.isLightCanvas ? 0.14 : 0.18)
                      : (isLightIpod
                          ? const Color(0xFFE7ECF2)
                          : theme.subtleFill),
                  borderRadius: BorderRadius.circular(
                    theme.isClassicIpod ? 12 : 14,
                  ),
                  border: Border.all(
                    color: selected ? accent : theme.dividerColor,
                    width: selected ? 1.6 : 0.9,
                  ),
                ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  preview,
                  if (selected)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.cardBgColor,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 10,
                          color: accent.computeLuminance() > 0.45
                              ? const Color(0xFF111111)
                              : Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  color: theme.textPrimary,
                  fontSize: 11.8,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? (isBrutal ? theme.textPrimary : accent)
                      : theme.textMuted,
                  fontSize: 9.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniThemeBadge({
    required List<Color> colors,
    required Color dotColor,
    required IconData icon,
    required Color iconColor,
    required Color borderColor,
  }) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, size: 19, color: iconColor),
          Positioned(
            right: 4,
            bottom: 4,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQualityOption({
    required String label,
    required String sub,
    required bool selected,
    required ThemeProvider theme,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    return Expanded(
      child: IosSpringButton(
        onTap: onTap,
        borderRadius: isBrutal ? 10 : 14,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: isBrutal
              ? BoxDecoration(
                  color: selected ? accent : theme.cardBgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.brutalBorderColor,
                    width: selected ? 2.2 : 1.7,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: theme.brutalShadowColor,
                            blurRadius: 0,
                            offset: const Offset(2.5, 2.5),
                          ),
                        ]
                      : null,
                )
              : BoxDecoration(
                  color: selected
                      ? accent
                      : (theme.isLightCanvas
                          ? const Color(0xFFE3E9F0)
                          : theme.subtleFill),
                  borderRadius: BorderRadius.circular(theme.isClassicIpod ? 11 : 14),
                  border: Border.all(
                    color: selected ? accent : theme.dividerColor,
                    width: 1.0,
                  ),
                ),
          child: Column(
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? (accent.computeLuminance() > 0.45
                          ? const Color(0xFF111111)
                          : Colors.white)
                      : theme.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? (accent.computeLuminance() > 0.45
                              ? const Color(0xFF111111)
                              : Colors.white)
                          .withOpacity(0.76)
                      : theme.textMuted,
                  fontWeight: FontWeight.w700,
                  fontSize: 9.8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _contactChip({
    required BuildContext context,
    required String label,
    required String copyValue,
    required ThemeProvider theme,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        Clipboard.setData(ClipboardData(text: copyValue));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 1),
            content: Text('Disalin: $copyValue'),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: theme.subtleFill,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: theme.isNeoBrutalism
                ? theme.brutalBorderColor
                : theme.dividerColor,
            width: theme.isNeoBrutalism ? 1.2 : 0.7,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: theme.textMuted,
            fontSize: 10.6,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _menuTile({
    required IconData icon,
    required Color iconBg,
    required String title,
    String? subtitle,
    required String valueText,
    required ThemeProvider theme,
    required VoidCallback onTap,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    return IosSpringButton(
      scaleDown: 0.98,
      borderRadius: 12,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: subtitle != null ? 9.5 : 11),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isBrutal
                    ? iconBg
                    : iconBg.withOpacity(theme.isLightCanvas ? 0.14 : 0.18),
                borderRadius: BorderRadius.circular(isBrutal ? 9 : 11),
                border: isBrutal
                    ? Border.all(color: theme.brutalBorderColor, width: 1.6)
                    : null,
              ),
              child: Icon(
                icon,
                color: isBrutal ? Colors.white : iconBg,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 13.8,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.15,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 1.5),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.textMuted,
                        fontSize: 11.2,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 116),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: theme.subtleFill,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  valueText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: theme.textSecondary,
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.textMuted.withOpacity(0.75),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuDivider(ThemeProvider theme) {
    return Divider(
      color: theme.dividerColor,
      height: 1,
      thickness: 0.7,
      indent: 48,
    );
  }

  Widget _sheetHeader(
    BuildContext context, {
    required String title,
    required ThemeProvider theme,
    Widget? badge,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              color: theme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (badge != null) ...[
          badge,
          const SizedBox(width: 8),
        ],
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).pop();
          },
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: theme.subtleFill,
              shape: BoxShape.circle,
              border: Border.all(
                color: theme.isNeoBrutalism
                    ? theme.brutalBorderColor
                    : theme.dividerColor,
                width: theme.isNeoBrutalism ? 1.5 : 0.8,
              ),
            ),
            child: Icon(
              Icons.close_rounded,
              color: theme.textSecondary,
              size: 17,
            ),
          ),
        ),
      ],
    );
  }

  void _openColorMenuSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Consumer<ThemeProvider>(
        builder: (context, theme, _) {
          final isBrutal = theme.isNeoBrutalism;
          final isLiquid = !isBrutal && !theme.isClassicIpod;
          final switchAccent = theme.isClassicIpod
              ? theme.ipodAccent
              : theme.accentText;
          return ZunifySheetContainer(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sheetHandle(theme),
                  const SizedBox(height: 14),
                  _sheetHeader(context, title: 'Warna & Aksen', theme: theme),
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Ikuti Warna Sampul Lagu',
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Warna tombol otomatis mengikuti sampul lagu yang diputar',
                      style: TextStyle(
                        color: theme.textMuted,
                        fontSize: 11.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    value: theme.dynamicFullAccentEnabled,
                    activeColor: switchAccent,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      theme.setDynamicFullAccentEnabled(v);
                    },
                  ),
                  if (isLiquid)
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Cahaya Latar Sampul',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Pantulan lembut warna sampul di latar belakang',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 11.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      value: theme.dynamicAlbumColorEnabled,
                      activeColor: switchAccent,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        theme.setDynamicAlbumColorEnabled(v);
                      },
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Pilihan Warna Manual',
                    style: TextStyle(
                      color: theme.textSecondary,
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: ThemeProvider.accentPresets.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 46,
                    ),
                    itemBuilder: (context, idx) {
                      final preset = ThemeProvider.accentPresets[idx];
                      final selected = theme.selectedPresetId == preset.id &&
                          !theme.dynamicFullAccentEnabled;
                      final onPreset = preset.primary.computeLuminance() > 0.45
                          ? const Color(0xFF111111)
                          : Colors.white;
                      return IosSpringButton(
                        enableBloom: false,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          if (theme.dynamicFullAccentEnabled) {
                            theme.setDynamicFullAccentEnabled(false);
                          }
                          theme.setAccentPreset(preset.id);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: isBrutal
                              ? BoxDecoration(
                                  color: selected
                                      ? Color.lerp(
                                          theme.cardBgColor,
                                          preset.primary,
                                          0.35,
                                        )
                                      : theme.cardBgColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.brutalBorderColor,
                                    width: selected ? 2.2 : 1.7,
                                  ),
                                  boxShadow: selected
                                      ? [
                                          BoxShadow(
                                            color: theme.brutalShadowColor,
                                            blurRadius: 0,
                                            offset: const Offset(2.5, 2.5),
                                          ),
                                        ]
                                      : null,
                                )
                              : BoxDecoration(
                                  color: selected
                                      ? preset.primary.withOpacity(0.18)
                                      : theme.subtleFill,
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(
                                    color: selected
                                        ? preset.primary
                                        : theme.dividerColor,
                                    width: selected ? 1.5 : 0.9,
                                  ),
                                ),
                          child: Row(
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [preset.primary, preset.secondary],
                                  ),
                                  border: isBrutal
                                      ? Border.all(
                                          color: theme.brutalBorderColor,
                                          width: 1.5,
                                        )
                                      : null,
                                ),
                                child: selected
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: 13,
                                        color: onPreset,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  preset.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: theme.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openPlayerLyricsMenuSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Consumer2<ThemeProvider, PlayerProvider>(
        builder: (context, theme, player, _) {
          final accent = theme.isClassicIpod
              ? const Color(0xFF2563EB)
              : theme.accentColor;
          final align = theme.lyricsCenterAligned
              ? TextAlign.center
              : TextAlign.left;
          final crossAlign = theme.lyricsCenterAligned
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start;
          return ZunifySheetContainer(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sheetHandle(theme),
                    const SizedBox(height: 14),
                    _sheetHeader(
                      context,
                      title: 'Pemutar & Lirik',
                      theme: theme,
                    ),
                    const SizedBox(height: 16),

                    // 1. Gaya Sampul Pemutar
                    _sheetSubLabel('Gaya Sampul Pemutar', theme),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _optionSegmentButton(
                          label: 'Sampul 3D',
                          icon: Icons.album_rounded,
                          selected: theme.playerCoverStyle != 'vinyl',
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            theme.setPlayerCoverStyle('artwork');
                          },
                        ),
                        const SizedBox(width: 8),
                        _optionSegmentButton(
                          label: 'Vinyl Berputar',
                          icon: Icons.radio_button_checked_rounded,
                          selected: theme.playerCoverStyle == 'vinyl',
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            theme.setPlayerCoverStyle('vinyl');
                          },
                        ),
                      ],
                    ),
                    if (theme.isClassicIpod) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Tema Classic iPod memakai tampilan Cover Flow bawaan.',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 11.0,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // 2. Gaya Bar Durasi (Waveform vs Garis Minimalis)
                    _sheetSubLabel('Gaya Bar Durasi', theme),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _optionSegmentButton(
                          label: 'Waveform',
                          icon: Icons.graphic_eq_rounded,
                          selected: player.waveformSeekbarEnabled,
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            player.setWaveformSeekbarEnabled(true);
                          },
                        ),
                        const SizedBox(width: 8),
                        _optionSegmentButton(
                          label: 'Garis Minimal',
                          icon: Icons.horizontal_rule_rounded,
                          selected: !player.waveformSeekbarEnabled,
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            player.setWaveformSeekbarEnabled(false);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 3. Posisi & Ukuran Teks Lirik + Live Preview
                    _sheetSubLabel('Posisi & Ukuran Lirik', theme),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _optionSegmentButton(
                          label: 'Rata Kiri',
                          icon: Icons.format_align_left_rounded,
                          selected: !theme.lyricsCenterAligned,
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            theme.setLyricsCenterAligned(false);
                          },
                        ),
                        const SizedBox(width: 8),
                        _optionSegmentButton(
                          label: 'Rata Tengah',
                          icon: Icons.format_align_center_rounded,
                          selected: theme.lyricsCenterAligned,
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            theme.setLyricsCenterAligned(true);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _optionSegmentButton(
                          label: 'Kecil',
                          selected: theme.lyricsFontScale < 0.95,
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            theme.setLyricsFontScale(0.90);
                          },
                        ),
                        const SizedBox(width: 8),
                        _optionSegmentButton(
                          label: 'Normal',
                          selected: theme.lyricsFontScale >= 0.95 &&
                              theme.lyricsFontScale <= 1.07,
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            theme.setLyricsFontScale(1.0);
                          },
                        ),
                        const SizedBox(width: 8),
                        _optionSegmentButton(
                          label: 'Besar',
                          selected: theme.lyricsFontScale > 1.07,
                          theme: theme,
                          accent: accent,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            theme.setLyricsFontScale(1.14);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Compact Live Lyric Preview Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: theme.subtleFill,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.isNeoBrutalism
                              ? theme.brutalBorderColor
                              : theme.dividerColor,
                          width: theme.isNeoBrutalism ? 1.6 : 0.9,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: crossAlign,
                        children: [
                          Text(
                            'Setiap nada terasa lebih dekat',
                            textAlign: align,
                            style: GoogleFonts.plusJakartaSans(
                              color: theme.textPrimary,
                              fontSize: 15.5 * theme.lyricsFontScale,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Mengalir halus mengikuti irama',
                            textAlign: align,
                            style: GoogleFonts.plusJakartaSans(
                              color: theme.textMuted.withOpacity(0.72),
                              fontSize: 13.5 * theme.lyricsFontScale,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              height: 1.25,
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
        },
      ),
    );
  }

  Widget _settingsSurface({
    required ThemeProvider theme,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(14),
    VoidCallback? onTap,
  }) {
    if (theme.isClassicIpod) {
      final isLight = theme.isLightCanvas;
      final box = Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isLight
                ? const [Color(0xFFF9FBFC), Color(0xFFEAEEF3)]
                : const [Color(0xFF181B24), Color(0xFF12141B)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.ipodWheelBorder, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isLight ? 0.045 : 0.28),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: child,
      );
      if (onTap != null) {
        return IosSpringButton(borderRadius: 16, onTap: onTap, child: box);
      }
      return box;
    }

    return LiquidGlassBox(
      borderRadius: theme.isNeoBrutalism ? 15 : 22,
      padding: padding,
      tintOpacity: 0.08,
      rimIntensity: 0.36,
      onTap: onTap,
      child: child,
    );
  }

  void _openSmartCacheSheet(BuildContext context) {
    AudioCacheService.instance.init();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Consumer<ThemeProvider>(
        builder: (ctx, theme, __) {
          final isBrutal = theme.isNeoBrutalism;
          final isIpod = theme.isClassicIpod;
          final accent = isIpod ? theme.ipodAccent : theme.accentColor;
          final onAccent = accent.computeLuminance() > 0.45
              ? const Color(0xFF111111)
              : Colors.white;

          return ZunifySheetContainer(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: SafeArea(
              top: false,
              child: ValueListenableBuilder<AudioCacheStats>(
                valueListenable: AudioCacheService.instance.stats,
                builder: (_, cs, ___) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sheetHandle(theme),
                      const SizedBox(height: 14),
                      _sheetHeader(
                        ctx,
                        title: 'Smart Audio Cache',
                        theme: theme,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Simpan lagu yang baru diputar sementara agar putar ulang instan 0 detik dan lebih hemat kuota.',
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12.2,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.subtleFill,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isBrutal
                                ? theme.brutalBorderColor
                                : theme.dividerColor,
                            width: isBrutal ? 1.8 : 0.9,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  cs.formattedUsage,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: theme.textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  cs.enabled
                                      ? '  /  ${cs.maxMb} MB'
                                      : '  •  Nonaktif',
                                  style: TextStyle(
                                    color: theme.textMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${cs.trackCount} lagu',
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: cs.fillRatio,
                                minHeight: 7,
                                backgroundColor:
                                    theme.dividerColor.withOpacity(0.5),
                                valueColor: AlwaysStoppedAnimation(accent),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      _sheetSubLabel('Batas Penyimpanan Cache', theme),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (final opt in const [
                            (0, 'Mati'),
                            (150, '150 MB'),
                            (300, '300 MB'),
                            (500, '500 MB'),
                            (1024, '1 GB'),
                          ]) ...[
                            _optionSegmentButton(
                              label: opt.$2,
                              selected: cs.maxMb == opt.$1,
                              theme: theme,
                              accent: accent,
                              onTap: () =>
                                  AudioCacheService.instance.setMaxMb(opt.$1),
                            ),
                            if (opt.$1 != 1024) const SizedBox(width: 6),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      IosSpringButton(
                        borderRadius: isBrutal ? 12 : 16,
                        onTap: cs.usedBytes > 0
                            ? () async {
                                await AudioCacheService.instance.clearAll();
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      backgroundColor: accent,
                                      content: Text(
                                        'Smart Audio Cache berhasil dibersihkan!',
                                        style: TextStyle(
                                          color: onAccent,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  );
                                }
                              }
                            : null,
                        child: Container(
                          width: double.infinity,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cs.usedBytes > 0
                                ? Colors.redAccent.withOpacity(0.16)
                                : theme.subtleFill,
                            borderRadius: BorderRadius.circular(
                              isBrutal ? 12 : 16,
                            ),
                            border: Border.all(
                              color: cs.usedBytes > 0
                                  ? Colors.redAccent.withOpacity(0.55)
                                  : theme.dividerColor,
                            ),
                          ),
                          child: Text(
                            cs.usedBytes > 0
                                ? 'Bersihkan Semua Cache (${cs.formattedUsage})'
                                : 'Cache Sudah Bersih',
                            style: TextStyle(
                              color: cs.usedBytes > 0
                                  ? Colors.redAccent
                                  : theme.textMuted,
                              fontSize: 13.0,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  void _openPlaybackMenuSheet(BuildContext context) {
    context.read<PlayerProvider>().refreshUsbDacStatus();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Consumer2<PlayerProvider, ThemeProvider>(
        builder: (context, player, theme, _) {
          final accent = theme.isClassicIpod
              ? theme.ipodAccent
              : theme.accentColor;
          final switchAccent = theme.isClassicIpod
              ? theme.ipodAccent
              : theme.accentText;
          final dac = player.usbDacStatus;
          final bool api34Ok = dac['supportedApi'] == true;
          final bool usbConnected = dac['usbConnected'] == true;
          final bool bpSupported = dac['bitPerfectSupported'] == true;
          final bool bpActive = dac['bitPerfectActive'] == true;
          final String dacName = (dac['dacName'] ?? '').toString();
          final int maxRate = (dac['maxSampleRate'] as num?)?.toInt() ?? 48000;
          final String maxRateKhz = maxRate >= 1000
              ? (maxRate % 1000 == 0
                  ? '${maxRate ~/ 1000} kHz'
                  : '${(maxRate / 1000.0).toStringAsFixed(1)} kHz')
              : '$maxRate Hz';

          String dacSubtitle;
          if (!api34Ok) {
            dacSubtitle = 'Memerlukan Android 14+ (API 34) & USB Audio DAC';
          } else if (!usbConnected) {
            dacSubtitle =
                'Colokkan USB DAC eksternal untuk bypass mixer Android (48kHz)';
          } else if (bpActive) {
            dacSubtitle = 'Aktif di $dacName • hingga $maxRateKhz Bit-Perfect';
          } else if (bpSupported) {
            dacSubtitle =
                '$dacName terdeteksi • siap Bit-Perfect hingga $maxRateKhz';
          } else {
            dacSubtitle =
                '$dacName terdeteksi (DAC tidak melaporkan mode Bit-Perfect)';
          }

          return ZunifySheetContainer(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sheetHandle(theme),
                    const SizedBox(height: 14),
                    _sheetHeader(
                      context,
                      title: 'Pemutaran & Audio Pro',
                      theme: theme,
                      badge: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Dual-Deck',
                          style: TextStyle(
                            color: switchAccent,
                            fontSize: 10.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _sheetSubLabel(
                      'Automix Crossfade (Transisi Halus Antar Lagu)',
                      theme,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [0, 3, 4, 6, 8].map((sec) {
                        final selected = player.crossfadeSeconds == sec;
                        return _optionSegmentButton(
                          label: sec == 0 ? 'Mati' : '${sec} dtk',
                          selected: selected,
                          theme: theme,
                          accent: accent,
                          onTap: () => player.setCrossfadeSeconds(sec),
                        );
                      }).expand((w) => [w, const SizedBox(width: 6)]).toList()
                        ..removeLast(),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Lewati Jeda Hening',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Pangkas otomatis bagian senyap di awal & akhir lagu',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 11.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      value: player.skipSilenceEnabled,
                      activeColor: switchAccent,
                      onChanged: (v) => player.setSkipSilenceEnabled(v),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Normalisasi Volume',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Jaga volume lagu FLAC & lama tetap seimbang',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 11.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      value: player.loudnessNormEnabled,
                      activeColor: switchAccent,
                      onChanged: (v) => player.setLoudnessNormEnabled(v),
                    ),
                    if (player.loudnessNormEnabled) ...[
                      Row(
                        children: [
                          _optionSegmentButton(
                            label: 'Lembut +2.5dB',
                            selected: player.loudnessGainMb <= 280,
                            theme: theme,
                            accent: accent,
                            onTap: () => player.setLoudnessGainMb(250),
                          ),
                          const SizedBox(width: 6),
                          _optionSegmentButton(
                            label: 'Normal +3.5dB',
                            selected: player.loudnessGainMb > 280 &&
                                player.loudnessGainMb < 480,
                            theme: theme,
                            accent: accent,
                            onTap: () => player.setLoudnessGainMb(350),
                          ),
                          const SizedBox(width: 6),
                          _optionSegmentButton(
                            label: 'Kuat +5.5dB',
                            selected: player.loudnessGainMb >= 480,
                            theme: theme,
                            accent: accent,
                            onTap: () => player.setLoudnessGainMb(550),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Prioritas Hi-Res 24-bit',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Utamakan FLAC 24-bit (96–192 kHz) saat mode Lossless aktif',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 11.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      value: player.hiRes24BitEnabled,
                      activeColor: switchAccent,
                      onChanged: (v) => player.setHiRes24BitEnabled(v),
                    ),
                    const SizedBox(height: 6),
                    LiquidGlassBox(
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      tintColor: bpActive ? const Color(0xFF10B981) : accent,
                      tintOpacity: 0.09,
                      rimIntensity: 0.30,
                      child: Row(
                        children: [
                          Icon(
                            Icons.usb_rounded,
                            color: bpActive
                                ? const Color(0xFF10B981)
                                : theme.accentText,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'USB DAC Bit-Perfect',
                                      style: TextStyle(
                                        color: theme.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () =>
                                          player.refreshUsbDacStatus(),
                                      child: Icon(
                                        Icons.refresh_rounded,
                                        size: 15,
                                        color: theme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dacSubtitle,
                                  style: TextStyle(
                                    color: theme.textSecondary,
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: player.bitPerfectDacEnabled,
                            activeColor: accent,
                            onChanged: api34Ok
                                ? (v) => player.setBitPerfectDacEnabled(v)
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Putar Otomatis (Radio)',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Lanjutkan lagu serupa saat antrean selesai',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 11.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      value: player.autoplayEnabled,
                      activeColor: switchAccent,
                      onChanged: (v) => player.setAutoplayEnabled(v),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sheetHandle(ThemeProvider theme) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(
          color: theme.dividerColor,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  Widget _sheetSubLabel(String text, ThemeProvider theme) {
    return Text(
      text,
      style: TextStyle(
        color: theme.textSecondary,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _optionSegmentButton({
    required String label,
    required bool selected,
    required ThemeProvider theme,
    required Color accent,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    final onSelectedColor = accent.computeLuminance() > 0.45
        ? const Color(0xFF111111)
        : Colors.white;
    return Expanded(
      child: IosSpringButton(
        onTap: onTap,
        borderRadius: isBrutal ? 10 : 13,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9.5, horizontal: 6),
          decoration: isBrutal
              ? BoxDecoration(
                  color: selected ? accent : theme.cardBgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.brutalBorderColor,
                    width: selected ? 2.0 : 1.6,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: theme.brutalShadowColor,
                            blurRadius: 0,
                            offset: const Offset(2.2, 2.2),
                          ),
                        ]
                      : null,
                )
              : BoxDecoration(
                  color: selected ? accent : theme.subtleFill,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: selected ? accent : theme.dividerColor,
                  ),
                ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? onSelectedColor : theme.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: selected ? onSelectedColor : theme.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String title, ThemeProvider theme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: theme.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}
