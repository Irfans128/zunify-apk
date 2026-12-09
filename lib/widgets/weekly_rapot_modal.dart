import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/weekly_rapot_model.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import 'liquid_background_widget.dart';

/// Zunify 3.0 "Zunify Wrapped & Poster Studio"
/// Mode 0: Interactive Replay Dashboard (100% contrast-safe across Liquid Glass, Neo-Brutalism & Classic iPod)
/// Mode 1: 3-Slide Editorial Poster Studio (340x520 FittedBox -> 1088x1664 HD PNG export)
///         with authentic Liquid Glass Aurora, Neo-Brutalism Zine, Classic iPod Retro LCD & 4 jewel presets.
class WeeklyRapotModal extends StatefulWidget {
  final WeeklyRapot rapot;

  const WeeklyRapotModal({super.key, required this.rapot});

  @override
  State<WeeklyRapotModal> createState() => _WeeklyRapotModalState();
}

class _WeeklyRapotModalState extends State<WeeklyRapotModal> {
  final GlobalKey _slide1CaptureKey = GlobalKey();
  final GlobalKey _slide2CaptureKey = GlobalKey();
  final GlobalKey _slide3CaptureKey = GlobalKey();
  late final PageController _pageController;

  int _viewMode = 0; // 0 = Statistik Dashboard, 1 = Poster HD Studio
  bool _isSharing = false;
  int _currentSlide = 0; // 0 = Ringkasan, 1 = Top 5 Lagu, 2 = Top Artis & Aura
  // 0: Liquid Glass, 1: Neo-Brutalism, 2: Classic iPod, 3: Rose Quartz, 4: Lavender, 5: Matcha, 6: Champagne
  int _selectedThemeIndex = 0;
  bool _didInitPosterTheme = false;

  bool get _isBrutalPoster => _selectedThemeIndex == 1;
  bool get _isIpodPoster => _selectedThemeIndex == 2;
  bool get _isLightPoster => _isBrutalPoster || _isIpodPoster;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitPosterTheme) {
      _didInitPosterTheme = true;
      final t = context.read<ThemeProvider>();
      if (t.isNeoBrutalism) {
        _selectedThemeIndex = 1;
      } else if (t.isClassicIpod) {
        _selectedThemeIndex = 2;
      } else {
        _selectedThemeIndex = 0;
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  GlobalKey get _activeCaptureKey {
    if (_currentSlide == 1) return _slide2CaptureKey;
    if (_currentSlide == 2) return _slide3CaptureKey;
    return _slide1CaptureKey;
  }

  Future<void> _shareActiveSlide() async {
    setState(() => _isSharing = true);
    try {
      await Future.delayed(const Duration(milliseconds: 60));
      final boundary = _activeCaptureKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;

      final ui.Image image = await boundary.toImage(pixelRatio: 3.2);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/zunify_wrapped_slide${_currentSlide + 1}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(pngBytes);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text:
            '🎧 Zunify Wrapped (${widget.rapot.formattedListenTime} • ${widget.rapot.vibePersonaTitle})',
      );
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  List<Color> _getPosterGradient(Color dynamicAccent) {
    switch (_selectedThemeIndex) {
      case 1: // Neo-Brutalism Zine Paper
        return const [
          Color(0xFFFAF4E6),
          Color(0xFFF6ECDA),
          Color(0xFFF2E4CA),
        ];
      case 2: // Classic iPod Anodized Brushed Silver
        return const [
          Color(0xFFF2F5F9),
          Color(0xFFE3E8EF),
          Color(0xFFD5DCE6),
        ];
      case 3: // Rose Quartz
        return const [
          Color(0xFF4C142C),
          Color(0xFF1F0B19),
          Color(0xFF0A070F),
        ];
      case 4: // Lavender Dream
        return const [
          Color(0xFF2D194A),
          Color(0xFF141129),
          Color(0xFF070712),
        ];
      case 5: // Matcha Sage
        return const [
          Color(0xFF0E3A2B),
          Color(0xFF0A1E1A),
          Color(0xFF060C0C),
        ];
      case 6: // Champagne Gold
        return const [
          Color(0xFF422C12),
          Color(0xFF1C140C),
          Color(0xFF090807),
        ];
      default: // Liquid Glass Aurora
        return [
          Color.lerp(const Color(0xFF13192C), dynamicAccent, 0.24)!,
          const Color(0xFF0D1220),
          const Color(0xFF060810),
        ];
    }
  }

  Color _getPosterPrimaryAccent(Color dynamicAccent) {
    switch (_selectedThemeIndex) {
      case 1:
        return const Color(0xFFFAAE2B);
      case 2:
        return const Color(0xFF2563EB);
      case 3:
        return const Color(0xFFF48FB1);
      case 4:
        return const Color(0xFFB39DDB);
      case 5:
        return const Color(0xFF66BB6A);
      case 6:
        return const Color(0xFFFFD54F);
      default:
        return dynamicAccent;
    }
  }

  Color _getPosterSecondaryAccent(Color dynamicSecondary) {
    switch (_selectedThemeIndex) {
      case 1:
        return const Color(0xFFFF7A59);
      case 2:
        return const Color(0xFF60A5FA);
      case 3:
        return const Color(0xFFCE93D8);
      case 4:
        return const Color(0xFF90CAF9);
      case 5:
        return const Color(0xFF26A69A);
      case 6:
        return const Color(0xFFFFAB91);
      default:
        return dynamicSecondary;
    }
  }

  String _mostActiveDayLabel(WeeklyRapot rapot) {
    const names = ['', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    int bestDay = 0;
    int bestMins = 0;
    rapot.minutesPerWeekday.forEach((d, m) {
      if (m > bestMins) {
        bestMins = m;
        bestDay = d;
      }
    });
    if (bestDay <= 0 || bestDay > 7 || bestMins <= 0) return 'Baru Mulai';
    return '${names[bestDay]} (${bestMins}m)';
  }

  Color _contrastOn(Color bg) =>
      bg.computeLuminance() > 0.45 ? const Color(0xFF111111) : Colors.white;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final library = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final topRadius = isBrutal ? 18.0 : (isIpod ? 22.0 : 32.0);
    final posterPrimaryAccent = _getPosterPrimaryAccent(theme.accentColor);
    final posterSecondaryAccent =
        _getPosterSecondaryAccent(theme.secondaryAccentColor);
    final primaryAccent = _viewMode == 0
        ? (isIpod ? const Color(0xFF2563EB) : theme.accentColor)
        : posterPrimaryAccent;
    final secondaryAccent = _viewMode == 0
        ? (isIpod ? const Color(0xFF60A5FA) : theme.secondaryAccentColor)
        : posterSecondaryAccent;
    final gradientColors = _getPosterGradient(theme.accentColor);
    final rapot = widget.rapot;
    final topCoverUrl = rapot.topSongs.isNotEmpty
        ? rapot.topSongs.first.song.highResArtUrl
        : null;

    return Container(
      height: MediaQuery.of(context).size.height * 0.93,
      decoration: BoxDecoration(
        color: theme.scaffoldBgColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
        border: Border(
          top: BorderSide(
            color: isBrutal ? theme.brutalBorderColor : theme.dividerColor,
            width: isBrutal ? 2.0 : 1.0,
          ),
          left: isBrutal
              ? BorderSide(color: theme.brutalBorderColor, width: 1.8)
              : BorderSide.none,
          right: isBrutal
              ? BorderSide(color: theme.brutalBorderColor, width: 1.8)
              : BorderSide.none,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
        child: LiquidBackgroundWidget(
          primaryColor: primaryAccent,
          secondaryColor: secondaryAccent,
          baseColor: theme.scaffoldBgColor,
          imageUrl: topCoverUrl,
          intensity: isIpod ? 0.16 : 0.56,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                children: [
                  // Top Drag Handle
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.textMuted.withOpacity(0.38),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Top Header + Segmented Mode Switcher ("Statistik" | "Poster HD")
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'REPLAY • ${rapot.weekId.toUpperCase()}',
                              style: TextStyle(
                                color: isIpod
                                    ? const Color(0xFF2563EB)
                                    : theme.accentText,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.25,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Zunify Wrapped',
                              style: GoogleFonts.plusJakartaSans(
                                color: theme.textPrimary,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6,
                                height: 1.08,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildTopModeRail(
                        theme: theme,
                        accent: primaryAccent,
                      ),
                      const SizedBox(width: 8),
                      IosGlassIconButton(
                        icon: Icons.close_rounded,
                        size: 36,
                        iconSize: 18,
                        onTap: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Body: Interactive Replay Dashboard OR Poster HD Studio
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _viewMode == 0
                          ? _buildReplayDashboard(
                              theme: theme,
                              username: library.profile.username,
                              rapot: rapot,
                              player: player,
                              primaryAccent: primaryAccent,
                              secondaryAccent: secondaryAccent,
                            )
                          : _buildPosterStudio(
                              theme: theme,
                              username: library.profile.username,
                              rapot: rapot,
                              primaryAccent: primaryAccent,
                              secondaryAccent: secondaryAccent,
                              gradientColors: gradientColors,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopModeRail({
    required ThemeProvider theme,
    required Color accent,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;

    final inner = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _topModePill(
          theme: theme,
          label: 'Statistik',
          selected: _viewMode == 0,
          accent: accent,
          onTap: () => setState(() => _viewMode = 0),
        ),
        _topModePill(
          theme: theme,
          label: 'Poster HD',
          selected: _viewMode == 1,
          accent: accent,
          onTap: () => setState(() => _viewMode = 1),
        ),
      ],
    );

    if (isIpod) {
      return Container(
        height: 36,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFFDCE2EA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBDC6D2), width: 1.0),
        ),
        child: inner,
      );
    }

    return LiquidGlassBox(
      height: 36,
      borderRadius: isBrutal ? 11 : 18,
      padding: const EdgeInsets.all(3),
      tintOpacity: 0.10,
      rimIntensity: 0.38,
      child: inner,
    );
  }

  Widget _topModePill({
    required ThemeProvider theme,
    required String label,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final Color textColor;
    if (isBrutal) {
      textColor = selected ? const Color(0xFF111111) : theme.textSecondary;
    } else if (isIpod) {
      textColor = selected ? Colors.white : const Color(0xFF334155);
    } else {
      textColor = selected ? Colors.white : Colors.white60;
    }

    return IosSpringButton(
      scaleDown: 0.90,
      borderRadius: isBrutal ? 8 : (isIpod ? 9 : 15),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 190),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: (isBrutal || isIpod) && selected
              ? (isIpod ? const Color(0xFF2563EB) : accent)
              : null,
          gradient: (!isBrutal && !isIpod && selected)
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withOpacity(0.24),
                    accent.withOpacity(0.26),
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(isBrutal ? 8 : (isIpod ? 9 : 15)),
          border: Border.all(
            color: selected
                ? (isBrutal
                    ? theme.brutalBorderColor
                    : (isIpod
                        ? const Color(0xFF1D4ED8)
                        : Colors.white.withOpacity(0.36)))
                : Colors.transparent,
            width: isBrutal ? 1.8 : 0.9,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: 11.2,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
            height: 1.1,
          ),
        ),
      ),
    );
  }

  /// Helper for dashboard cards so Classic iPod gets crisp brushed aluminum too
  Widget _dashboardCard({
    required ThemeProvider theme,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    double borderRadius = 22,
    Color? tintColor,
    double tintOpacity = 0.08,
    double rimIntensity = 0.34,
    double? width,
    VoidCallback? onTap,
  }) {
    if (theme.isClassicIpod) {
      final box = Container(
        width: width,
        padding: padding,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF9FBFC), Color(0xFFEAEEF3)],
          ),
          borderRadius: BorderRadius.circular(borderRadius > 18 ? 16 : 13),
          border: Border.all(color: const Color(0xFFC3CCD6), width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.045),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: child,
      );
      if (onTap != null) {
        return IosSpringButton(
          borderRadius: borderRadius > 18 ? 16 : 13,
          onTap: onTap,
          child: box,
        );
      }
      return box;
    }

    return LiquidGlassBox(
      width: width,
      borderRadius: borderRadius,
      padding: padding,
      tintColor: tintColor,
      tintOpacity: tintOpacity,
      rimIntensity: rimIntensity,
      onTap: onTap,
      child: child,
    );
  }

  /// Mode 0: Interactive Replay Dashboard (Liquid Glass, Neo-Brutalism, Classic iPod)
  Widget _buildReplayDashboard({
    required ThemeProvider theme,
    required String username,
    required WeeklyRapot rapot,
    required PlayerProvider player,
    required Color primaryAccent,
    required Color secondaryAccent,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final accentReadable = isIpod
        ? const Color(0xFF2563EB)
        : (theme.isLightCanvas ? theme.accentText : primaryAccent);
    const weekdayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    int maxDayMins = 1;
    for (final v in rapot.minutesPerWeekday.values) {
      if (v > maxDayMins) maxDayMins = v;
    }

    return ListView(
      key: const ValueKey('replay_dashboard_view'),
      physics: const BouncingScrollPhysics(),
      children: [
        // 1. Hero Replay Summary Card
        _dashboardCard(
          theme: theme,
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          tintColor: primaryAccent,
          tintOpacity: 0.12,
          rimIntensity: 0.45,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isBrutal
                          ? primaryAccent
                          : accentReadable.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(isBrutal ? 8 : 12),
                      border: Border.all(
                        color: isBrutal
                            ? theme.brutalBorderColor
                            : accentReadable.withOpacity(0.40),
                        width: isBrutal ? 1.8 : 1.0,
                      ),
                    ),
                    child: Text(
                      'REPLAY MINGGUAN • $username',
                      style: TextStyle(
                        color: isBrutal
                            ? const Color(0xFF111111)
                            : accentReadable,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.graphic_eq_rounded,
                    color: accentReadable,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${rapot.totalMinutes}',
                    style: GoogleFonts.plusJakartaSans(
                      color: theme.textPrimary,
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                      letterSpacing: -1.2,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        'menit waktu dengar (${rapot.formattedListenTime})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3 Mini Stat Pills inside Hero Card
              Row(
                children: [
                  Expanded(
                    child: _miniStatPill(
                      theme: theme,
                      label: 'Total Putar',
                      value: '${rapot.totalTracksPlayed}x',
                      valueColor: accentReadable,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniStatPill(
                      theme: theme,
                      label: 'Lagu Teratas',
                      value: '${rapot.topSongs.length} Lagu',
                      valueColor: theme.isLightCanvas
                          ? theme.textPrimary
                          : secondaryAccent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniStatPill(
                      theme: theme,
                      label: 'Artis',
                      value: '${rapot.topArtists.length} Artis',
                      valueColor: theme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isIpod
                      ? const Color(0xFFEBF2FF)
                      : theme.subtleFill,
                  borderRadius: BorderRadius.circular(isBrutal ? 10 : 14),
                  border: Border.all(
                    color: isBrutal
                        ? theme.brutalBorderColor
                        : (isIpod
                            ? const Color(0xFFBFDBFE)
                            : theme.dividerColor),
                    width: isBrutal ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: accentReadable,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rapot.vibePersonaTitle,
                            style: TextStyle(
                              color: theme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            rapot.vibePersonaSubtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Daily Listening Activity Bar Chart (Senin - Minggu)
        _dashboardCard(
          theme: theme,
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Aktivitas Hari ke Hari',
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Menit / Hari',
                    style: TextStyle(
                      color: accentReadable,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 92,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(7, (idx) {
                    final dayNum = idx + 1;
                    final mins = rapot.minutesPerWeekday[dayNum] ?? 0;
                    final ratio = (mins / maxDayMins).clamp(0.12, 1.0);
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          mins > 0 ? '${mins}m' : '-',
                          style: TextStyle(
                            color: mins > 0
                                ? theme.textSecondary
                                : theme.textMuted.withOpacity(0.55),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 22,
                          height: 52 * ratio,
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(isBrutal ? 6 : 8),
                            color: isBrutal
                                ? (mins > 0 ? primaryAccent : theme.subtleFill)
                                : (mins == 0 && isIpod
                                    ? const Color(0xFFD5DCE6)
                                    : null),
                            border: isBrutal
                                ? Border.all(
                                    color: theme.brutalBorderColor,
                                    width: 1.6,
                                  )
                                : null,
                            gradient: (isBrutal || (mins == 0 && isIpod))
                                ? null
                                : LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: mins > 0
                                        ? [primaryAccent, secondaryAccent]
                                        : [
                                            Colors.white.withOpacity(0.12),
                                            Colors.white.withOpacity(0.05),
                                          ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          weekdayLabels[idx],
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Top Artists Carousel
        if (rapot.topArtists.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Artis Teratas Minggu Ini',
              style: TextStyle(
                color: theme.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          SizedBox(
            height: 124,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: rapot.topArtists.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, idx) {
                final artist = rapot.topArtists[idx];
                return _dashboardCard(
                  theme: theme,
                  borderRadius: 20,
                  width: 114,
                  padding: const EdgeInsets.all(10),
                  tintOpacity: idx == 0 ? 0.14 : 0.07,
                  rimIntensity: idx == 0 ? 0.44 : 0.30,
                  tintColor: idx == 0 ? primaryAccent : Colors.white,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: isBrutal
                              ? Border.all(
                                  color: theme.brutalBorderColor,
                                  width: 1.8,
                                )
                              : (isIpod
                                  ? Border.all(
                                      color: const Color(0xFFBFC8D4),
                                      width: 1.2,
                                    )
                                  : null),
                        ),
                        child: ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: artist.sampleThumbnailUrl,
                            width: 48,
                            height: 48,
                            memCacheWidth: 140,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) =>
                                _fallbackThumb(48, primaryAccent),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '#${idx + 1} ${artist.artistName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${artist.playCount}x • ${artist.totalMinutes} mnt',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: idx == 0 ? accentReadable : theme.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 4. Top Songs Ranked List
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            'Lagu Paling Sering Diputar',
            style: TextStyle(
              color: theme.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (rapot.topSongs.isEmpty)
          _dashboardCard(
            theme: theme,
            borderRadius: 20,
            padding: const EdgeInsets.all(20),
            child: Text(
              'Belum ada riwayat pemutaran minggu ini. Putar lagu favoritmu untuk mengisi Wrapped!',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.textSecondary, fontSize: 12.5),
            ),
          )
        else
          ...List.generate(rapot.topSongs.length, (i) {
            final item = rapot.topSongs[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _dashboardCard(
                theme: theme,
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                tintColor: i == 0 ? primaryAccent : Colors.white,
                tintOpacity: i == 0 ? 0.14 : 0.06,
                rimIntensity: i == 0 ? 0.44 : 0.28,
                onTap: () {
                  final songs = rapot.topSongs.map((e) => e.song).toList();
                  player.playSong(
                    songs[i],
                    customQueue: songs,
                    contextName: 'Replay Mingguan',
                  );
                },
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '#${i + 1}',
                        style: TextStyle(
                          color: i == 0 ? accentReadable : theme.textSecondary,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: isBrutal
                            ? Border.all(
                                color: theme.brutalBorderColor,
                                width: 1.6,
                              )
                            : null,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8.5),
                        child: CachedNetworkImage(
                          imageUrl: item.song.thumbnailUrl,
                          width: 44,
                          height: 44,
                          memCacheWidth: 132,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              _fallbackThumb(44, primaryAccent),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            item.song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isBrutal
                            ? primaryAccent
                            : accentReadable.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(isBrutal ? 8 : 10),
                        border: isBrutal
                            ? Border.all(
                                color: theme.brutalBorderColor,
                                width: 1.5,
                              )
                            : null,
                      ),
                      child: Text(
                        '${item.playCount}x',
                        style: TextStyle(
                          color: isBrutal
                              ? const Color(0xFF111111)
                              : accentReadable,
                          fontWeight: FontWeight.w900,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 12),

        // CTA to open Poster Studio
        IosSpringButton(
          borderRadius: isBrutal ? 12 : (isIpod ? 14 : 23),
          onTap: () => setState(() => _viewMode = 1),
          child: Container(
            width: double.infinity,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primaryAccent,
              borderRadius: BorderRadius.circular(
                isBrutal ? 12 : (isIpod ? 14 : 23),
              ),
              border: isBrutal
                  ? Border.all(color: theme.brutalBorderColor, width: 2.2)
                  : null,
              boxShadow: [
                isBrutal
                    ? BoxShadow(
                        color: theme.brutalShadowColor,
                        blurRadius: 0,
                        offset: const Offset(3.5, 3.5),
                      )
                    : BoxShadow(
                        color: primaryAccent.withOpacity(0.32),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.auto_awesome_motion_rounded,
                  size: 18,
                  color: _contrastOn(primaryAccent),
                ),
                const SizedBox(width: 8),
                Text(
                  'Buka Poster Studio Wrapped HD',
                  style: TextStyle(
                    color: _contrastOn(primaryAccent),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _miniStatPill({
    required ThemeProvider theme,
    required String label,
    required String value,
    required Color valueColor,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.isClassicIpod
            ? const Color(0xFFE6ECF3)
            : theme.subtleFill,
        borderRadius: BorderRadius.circular(isBrutal ? 10 : 12),
        border: Border.all(
          color: isBrutal ? theme.brutalBorderColor : theme.dividerColor,
          width: isBrutal ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontSize: 13.4,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  /// Mode 1: Streamlined Zunify Wrapped 3-Slide Editorial Poster Studio
  Widget _buildPosterStudio({
    required ThemeProvider theme,
    required String username,
    required WeeklyRapot rapot,
    required Color primaryAccent,
    required Color secondaryAccent,
    required List<Color> gradientColors,
  }) {
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    const styleSpecs = <(String, Color)>[
      ('Liquid Glass', Color(0xFF38BDF8)),
      ('Neo-Brutalism', Color(0xFFFAAE2B)),
      ('Classic iPod', Color(0xFF2563EB)),
      ('Rose Quartz', Color(0xFFF48FB1)),
      ('Lavender', Color(0xFFB39DDB)),
      ('Matcha', Color(0xFF66BB6A)),
      ('Champagne', Color(0xFFFFD54F)),
    ];
    const slideTabs = ['Ringkasan', 'Top 5 Lagu', 'Artis & Aura'];
    final topCoverUrl = rapot.topSongs.isNotEmpty
        ? rapot.topSongs.first.song.highResArtUrl
        : null;

    return Column(
      key: const ValueKey('poster_studio_view'),
      children: [
        // Compact 3-segment Slide Switcher (Full width, clean, takes only 32px)
        Container(
          height: 33,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: isIpod ? const Color(0xFFDCE2EA) : theme.subtleFill,
            borderRadius: BorderRadius.circular(isBrutal ? 10 : 12),
            border: Border.all(
              color: isBrutal ? theme.brutalBorderColor : theme.dividerColor,
              width: isBrutal ? 1.6 : 0.9,
            ),
          ),
          child: Row(
            children: List.generate(3, (idx) {
              final active = _currentSlide == idx;
              final activeBg = isIpod
                  ? const Color(0xFF2563EB)
                  : (isBrutal ? primaryAccent : primaryAccent.withOpacity(0.24));
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _pageController.animateToPage(
                      idx,
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                    );
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 170),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(isBrutal ? 7 : 9),
                      border: active && isBrutal
                          ? Border.all(
                              color: theme.brutalBorderColor,
                              width: 1.4,
                            )
                          : null,
                    ),
                    child: Text(
                      slideTabs[idx],
                      style: TextStyle(
                        color: active
                            ? (isIpod
                                ? Colors.white
                                : (isBrutal
                                    ? const Color(0xFF111111)
                                    : Colors.white))
                            : theme.textSecondary,
                        fontSize: 11.4,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 8),

        // Sleek Swatch Style Bar (height: 29px — maximizes poster preview height!)
        SizedBox(
          height: 29,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: styleSpecs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, idx) {
              final spec = styleSpecs[idx];
              final selected = _selectedThemeIndex == idx;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedThemeIndex = idx);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? (isIpod
                            ? const Color(0xFF2563EB)
                            : spec.$2.withOpacity(isBrutal ? 1.0 : 0.22))
                        : (isIpod ? const Color(0xFFE7ECF2) : theme.subtleFill),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: selected
                          ? (isBrutal
                              ? theme.brutalBorderColor
                              : (isIpod
                                  ? const Color(0xFF1D4ED8)
                                  : spec.$2.withOpacity(0.75)))
                          : theme.dividerColor,
                      width: selected && isBrutal ? 1.6 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: selected && isBrutal
                              ? const Color(0xFF111111)
                              : (selected && isIpod ? Colors.white : spec.$2),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        spec.$1,
                        style: TextStyle(
                          color: selected
                              ? (isBrutal
                                  ? const Color(0xFF111111)
                                  : Colors.white)
                              : theme.textSecondary,
                          fontSize: 10.8,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // 3-Slide Editorial Poster Canvas (Always 340x520 fitted cleanly on ANY phone!)
        Expanded(
          child: PageView(
            controller: _pageController,
            onPageChanged: (idx) => setState(() => _currentSlide = idx),
            children: [
              _buildFittedPosterFrame(
                captureKey: _slide1CaptureKey,
                primaryAccent: primaryAccent,
                secondaryAccent: secondaryAccent,
                gradientColors: gradientColors,
                coverUrl: topCoverUrl,
                child: _buildSlide1Content(
                  username: username,
                  rapot: rapot,
                  primaryAccent: primaryAccent,
                  secondaryAccent: secondaryAccent,
                ),
              ),
              _buildFittedPosterFrame(
                captureKey: _slide2CaptureKey,
                primaryAccent: primaryAccent,
                secondaryAccent: secondaryAccent,
                gradientColors: gradientColors,
                coverUrl: topCoverUrl,
                child: _buildSlide2Content(
                  username: username,
                  rapot: rapot,
                  primaryAccent: primaryAccent,
                ),
              ),
              _buildFittedPosterFrame(
                captureKey: _slide3CaptureKey,
                primaryAccent: primaryAccent,
                secondaryAccent: secondaryAccent,
                gradientColors: gradientColors,
                coverUrl: topCoverUrl,
                child: _buildSlide3Content(
                  username: username,
                  rapot: rapot,
                  primaryAccent: primaryAccent,
                  secondaryAccent: secondaryAccent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Minimal Dots + Share Action
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _dot(_currentSlide == 0, primaryAccent, theme.dividerColor),
            const SizedBox(width: 5),
            _dot(_currentSlide == 1, primaryAccent, theme.dividerColor),
            const SizedBox(width: 5),
            _dot(_currentSlide == 2, primaryAccent, theme.dividerColor),
            const SizedBox(width: 8),
            Text(
              'Geser untuk pindah slide',
              style: TextStyle(
                color: theme.textMuted,
                fontSize: 10.6,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        IosSpringButton(
          borderRadius: isBrutal ? 12 : (isIpod ? 14 : 23),
          onTap: _isSharing ? null : _shareActiveSlide,
          child: Container(
            width: double.infinity,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primaryAccent,
              borderRadius: BorderRadius.circular(
                isBrutal ? 12 : (isIpod ? 14 : 23),
              ),
              border: isBrutal
                  ? Border.all(color: theme.brutalBorderColor, width: 2.2)
                  : null,
              boxShadow: [
                isBrutal
                    ? BoxShadow(
                        color: theme.brutalShadowColor,
                        blurRadius: 0,
                        offset: const Offset(3.5, 3.5),
                      )
                    : BoxShadow(
                        color: primaryAccent.withOpacity(0.32),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isSharing)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: _contrastOn(primaryAccent),
                    ),
                  )
                else
                  Icon(
                    Icons.ios_share_rounded,
                    size: 18,
                    color: _contrastOn(primaryAccent),
                  ),
                const SizedBox(width: 8),
                Text(
                  _isSharing
                      ? 'Menyiapkan Poster HD...'
                      : 'Bagikan Poster ${_currentSlide + 1} (HD PNG)',
                  style: TextStyle(
                    color: _contrastOn(primaryAccent),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Fits a guaranteed 340x520 editorial poster canvas into any viewport cleanly (zero overflow!)
  Widget _buildFittedPosterFrame({
    required GlobalKey captureKey,
    required Color primaryAccent,
    required Color secondaryAccent,
    required List<Color> gradientColors,
    required String? coverUrl,
    required Widget child,
  }) {
    return Center(
      child: FittedBox(
        fit: BoxFit.contain,
        child: RepaintBoundary(
          key: captureKey,
          child: SizedBox(
            width: 340,
            height: 520,
            child: _buildStoryContainer(
              primaryAccent: primaryAccent,
              secondaryAccent: secondaryAccent,
              gradientColors: gradientColors,
              coverUrl: coverUrl,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget _dot(bool active, Color accent, Color inactiveColor) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: active ? 18 : 6,
      height: 6,
      decoration: BoxDecoration(
        color: active ? accent : inactiveColor,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  /// 3 Authentic Poster Canvases: Neo-Brutalism Zine, Classic iPod Retro LCD, Liquid Glass Aurora
  Widget _buildStoryContainer({
    required Color primaryAccent,
    required Color secondaryAccent,
    required List<Color> gradientColors,
    required String? coverUrl,
    required Widget child,
  }) {
    // 1. Neo-Brutalism Zine Poster
    if (_isBrutalPoster) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          border: Border.all(color: const Color(0xFF111111), width: 2.6),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFF111111),
              blurRadius: 0,
              offset: Offset(4.0, 4.0),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15.4),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Subtle archival zine dot-grid texture
              CustomPaint(
                painter: _PosterDotGridPainter(
                  color: const Color(0xFF111111).withOpacity(0.08),
                ),
              ),
              Positioned(
                top: -36,
                right: -28,
                child: Container(
                  width: 118,
                  height: 118,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primaryAccent.withOpacity(0.32),
                    border: Border.all(
                      color: const Color(0xFF111111).withOpacity(0.18),
                      width: 2.0,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -44,
                left: -30,
                child: Container(
                  width: 126,
                  height: 126,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: secondaryAccent.withOpacity(0.24),
                    border: Border.all(
                      color: const Color(0xFF111111).withOpacity(0.15),
                      width: 2.0,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 15),
                child: child,
              ),
            ],
          ),
        ),
      );
    }

    // 2. Classic iPod Retro LCD Aluminum Poster
    if (_isIpodPoster) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          border: Border.all(color: const Color(0xFFA8B3C1), width: 2.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.16),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              // Authentic iPod LCD Screen Bezel Frame
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FBFD),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF94A3B8),
                      width: 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      // Classic iPod Metallic Status Bar
                      Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFEFF3F8), Color(0xFFD3DCE6)],
                          ),
                          border: Border(
                            bottom: BorderSide(
                              color: Color(0xFFB3BECB),
                              width: 1.0,
                            ),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.play_arrow_rounded,
                              size: 13,
                              color: Color(0xFF1E293B),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Zunify iPod',
                              style: TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 10.2,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.1,
                              ),
                            ),
                            Spacer(),
                            Icon(
                              Icons.battery_full_rounded,
                              size: 14,
                              color: Color(0xFF16A34A),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                          child: child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Subtle Click Wheel Branding Strip on Bottom Aluminum Chin
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFF94A3B8),
                        width: 1.2,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 5.5,
                        height: 5.5,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'CLASSIC EDITION • ZUNIFY 3.0',
                    style: TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 9.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    // 3. Liquid Glass Aurora & Jewel Dark Editorial Posters
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        border: Border.all(
          color: Colors.white.withOpacity(0.18),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryAccent.withOpacity(0.24),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.7),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft blurred cover art atmosphere at top of poster
            if (coverUrl != null && coverUrl.isNotEmpty)
              Positioned(
                top: -40,
                left: -30,
                right: -30,
                height: 240,
                child: Opacity(
                  opacity: 0.22,
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 34, sigmaY: 34),
                    child: CachedNetworkImage(
                      imageUrl: coverUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 160,
                      errorWidget: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            // Aurora radial mesh orbs
            Positioned(
              top: -55,
              right: -45,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      primaryAccent.withOpacity(0.38),
                      primaryAccent.withOpacity(0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -60,
              left: -40,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      secondaryAccent.withOpacity(0.28),
                      secondaryAccent.withOpacity(0.0),
                    ],
                  ),
                ),
              ),
            ),
            // Top subtle specular glass sheen
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 90,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withOpacity(0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
              child: child,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPosterHeaderBadge({
    required String label,
    required String slideCounter,
    required Color primaryAccent,
  }) {
    final brutal = _isBrutalPoster;
    final ipod = _isIpodPoster;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
          decoration: brutal
              ? BoxDecoration(
                  color: primaryAccent,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: const Color(0xFF111111),
                    width: 1.7,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xFF111111),
                      blurRadius: 0,
                      offset: Offset(2.0, 2.0),
                    ),
                  ],
                )
              : ipod
                  ? BoxDecoration(
                      color: const Color(0xFF2563EB),
                      borderRadius: BorderRadius.circular(6),
                    )
                  : BoxDecoration(
                      color: primaryAccent.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: primaryAccent.withOpacity(0.45),
                        width: 0.9,
                      ),
                    ),
          child: Text(
            label,
            style: TextStyle(
              color: brutal
                  ? const Color(0xFF111111)
                  : (ipod ? Colors.white : primaryAccent),
              fontSize: 9.4,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.75,
            ),
          ),
        ),
        const Spacer(),
        Text(
          slideCounter,
          style: TextStyle(
            color: brutal
                ? const Color(0xFF5C5449)
                : (ipod ? const Color(0xFF64748B) : Colors.white38),
            fontSize: 9.8,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // SLIDE 1: Editorial Overview Poster
  // ---------------------------------------------------------------------------
  Widget _buildSlide1Content({
    required String username,
    required WeeklyRapot rapot,
    required Color primaryAccent,
    required Color secondaryAccent,
  }) {
    final brutal = _isBrutalPoster;
    final ipod = _isIpodPoster;
    final textMain = _isLightPoster ? const Color(0xFF0F172A) : Colors.white;
    final textSub = brutal
        ? const Color(0xFF4B453C)
        : (ipod ? const Color(0xFF475569) : Colors.white.withOpacity(0.70));
    final topOne = rapot.topSongs.isNotEmpty ? rapot.topSongs.first : null;
    final topArtist = topOne != null ? topOne.song.artist : 'Eksplorasi Baru';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPosterHeaderBadge(
          label: 'WRAPPED • ${rapot.weekId.toUpperCase()}',
          slideCounter: '01 / 03',
          primaryAccent: primaryAccent,
        ),
        const SizedBox(height: 10),
        // Editorial Big Display Header
        Text(
          'Replay $username',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            color: textMain,
            fontSize: 21,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.6,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '${rapot.totalMinutes}',
              style: GoogleFonts.plusJakartaSans(
                color: brutal
                    ? const Color(0xFF111111)
                    : (ipod ? const Color(0xFF2563EB) : primaryAccent),
                fontSize: 38,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.4,
                height: 0.95,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MENIT MENDENGARKAN',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textMain,
                      fontSize: 9.8,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                  Text(
                    rapot.formattedListenTime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textSub,
                      fontSize: 10.6,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // #1 Hero Track Spotlight Card
        Container(
          padding: const EdgeInsets.all(11),
          decoration: brutal
              ? BoxDecoration(
                  color: const Color(0xFFFFFDF7),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFF111111), width: 2.0),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xFF111111),
                      blurRadius: 0,
                      offset: Offset(3.0, 3.0),
                    ),
                  ],
                )
              : ipod
                  ? BoxDecoration(
                      color: const Color(0xFFEFF4FB),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: const Color(0xFFBFDBFE),
                        width: 1.2,
                      ),
                    )
                  : BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.16),
                        width: 1.0,
                      ),
                    ),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(brutal ? 9 : 12),
                  border: brutal
                      ? Border.all(color: const Color(0xFF111111), width: 1.8)
                      : (ipod
                          ? Border.all(
                              color: const Color(0xFF94A3B8),
                              width: 1.0,
                            )
                          : null),
                  boxShadow: (!_isLightPoster)
                      ? [
                          BoxShadow(
                            color: primaryAccent.withOpacity(0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(brutal ? 7.2 : 11),
                  child: topOne != null
                      ? CachedNetworkImage(
                          imageUrl: topOne.song.highResArtUrl,
                          width: 64,
                          height: 64,
                          memCacheWidth: 200,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              _fallbackThumb(64, primaryAccent),
                        )
                      : _fallbackThumb(64, primaryAccent),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: primaryAccent,
                        borderRadius: BorderRadius.circular(6),
                        border: brutal
                            ? Border.all(
                                color: const Color(0xFF111111),
                                width: 1.3,
                              )
                            : null,
                      ),
                      child: Text(
                        '#1 LAGU TERATAS',
                        style: TextStyle(
                          color: _contrastOn(primaryAccent),
                          fontSize: 8.6,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.55,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      topOne?.song.title ?? 'Belum Ada Lagu Diputar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        color: textMain,
                        fontSize: 13.8,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      topOne != null
                          ? '${topOne.song.artist} • ${topOne.playCount}x diputar'
                          : 'Putar musik favoritmu minggu ini!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: brutal
                            ? const Color(0xFF9A5B00)
                            : (ipod
                                ? const Color(0xFF2563EB)
                                : primaryAccent),
                        fontSize: 10.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 2x2 Editorial Bento Metrics
        Expanded(
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _bentoBox(
                        icon: Icons.bolt_rounded,
                        label: 'TOTAL PUTAR',
                        value: '${rapot.totalTracksPlayed} Lagu',
                        color: primaryAccent,
                        tinted: true,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _bentoBox(
                        icon: Icons.calendar_today_rounded,
                        label: 'HARI TERAKTIF',
                        value: _mostActiveDayLabel(rapot),
                        color: secondaryAccent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _bentoBox(
                        icon: Icons.mic_external_on_rounded,
                        label: 'ARTIS TERATAS',
                        value: topArtist,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _bentoBox(
                        icon: Icons.auto_awesome_rounded,
                        label: 'AURA MUSIK',
                        value: rapot.vibePersonaTitle
                            .replaceAll(RegExp(r'[^\w\s]'), '')
                            .trim(),
                        color: primaryAccent,
                        tinted: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _buildWatermarkFooter(primaryAccent, 'WEEKLY WRAPPED'),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // SLIDE 2: Top 5 Lagu Editorial Chart (with relative play-count bars!)
  // ---------------------------------------------------------------------------
  Widget _buildSlide2Content({
    required String username,
    required WeeklyRapot rapot,
    required Color primaryAccent,
  }) {
    final brutal = _isBrutalPoster;
    final ipod = _isIpodPoster;
    final textMain = _isLightPoster ? const Color(0xFF0F172A) : Colors.white;
    final textSub = brutal
        ? const Color(0xFF575046)
        : (ipod ? const Color(0xFF475569) : Colors.white.withOpacity(0.66));
    final maxPlays = rapot.topSongs.isNotEmpty
        ? rapot.topSongs.first.playCount.clamp(1, 99999)
        : 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPosterHeaderBadge(
          label: 'TOP CHARTS • ${rapot.weekId.toUpperCase()}',
          slideCounter: '02 / 03',
          primaryAccent: primaryAccent,
        ),
        const SizedBox(height: 9),
        Text(
          'Top 5 Lagu $username',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            color: textMain,
            fontSize: 19.5,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Soundtrack utama yang paling sering diputar minggu ini',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textSub,
            fontSize: 10.6,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: rapot.topSongs.isEmpty
              ? Center(
                  child: Text(
                    'Belum ada lagu yang diputar minggu ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: textSub, fontSize: 12),
                  ),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    rapot.topSongs.length.clamp(0, 5),
                    (i) {
                      final item = rapot.topSongs[i];
                      final isTop = i == 0;
                      final ratio = (item.playCount / maxPlays).clamp(0.18, 1.0);
                      return Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: isTop ? 8.5 : 6.5,
                        ),
                        decoration: brutal
                            ? BoxDecoration(
                                color: isTop
                                    ? const Color(0xFFFFE59D)
                                    : const Color(0xFFFFFDF7),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: const Color(0xFF111111),
                                  width: 1.8,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0xFF111111),
                                    blurRadius: 0,
                                    offset: Offset(2.2, 2.2),
                                  ),
                                ],
                              )
                            : ipod
                                ? BoxDecoration(
                                    color: isTop
                                        ? const Color(0xFFEBF3FF)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: isTop
                                          ? const Color(0xFF93C5FD)
                                          : const Color(0xFFDCE3EC),
                                      width: 1.0,
                                    ),
                                  )
                                : BoxDecoration(
                                    color: isTop
                                        ? primaryAccent.withOpacity(0.18)
                                        : Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isTop
                                          ? primaryAccent.withOpacity(0.50)
                                          : Colors.white.withOpacity(0.09),
                                    ),
                                  ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              child: Text(
                                '${i + 1}'.padLeft(2, '0'),
                                style: GoogleFonts.plusJakartaSans(
                                  color: brutal
                                      ? const Color(0xFF111111)
                                      : (isTop
                                          ? primaryAccent
                                          : textSub),
                                  fontWeight: FontWeight.w900,
                                  fontSize: isTop ? 14 : 12.5,
                                ),
                              ),
                            ),
                            Container(
                              decoration: brutal
                                  ? BoxDecoration(
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color: const Color(0xFF111111),
                                        width: 1.4,
                                      ),
                                    )
                                  : null,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  brutal ? 5.6 : 8,
                                ),
                                child: CachedNetworkImage(
                                  imageUrl: item.song.thumbnailUrl,
                                  width: isTop ? 40 : 35,
                                  height: isTop ? 40 : 35,
                                  memCacheWidth: 120,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => _fallbackThumb(
                                    isTop ? 40 : 35,
                                    primaryAccent,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: textMain,
                                      fontWeight: FontWeight.w800,
                                      fontSize: isTop ? 12.6 : 12.0,
                                    ),
                                  ),
                                  Text(
                                    item.song.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: textSub,
                                      fontSize: 10.2,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  // Relative play-count dominance bar
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: ratio,
                                      minHeight: 3.2,
                                      backgroundColor: _isLightPoster
                                          ? const Color(0xFF111111)
                                              .withOpacity(0.10)
                                          : Colors.white.withOpacity(0.10),
                                      valueColor: AlwaysStoppedAnimation(
                                        brutal
                                            ? const Color(0xFF111111)
                                            : primaryAccent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7.5,
                                vertical: 3,
                              ),
                              decoration: brutal
                                  ? BoxDecoration(
                                      color: primaryAccent,
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color: const Color(0xFF111111),
                                        width: 1.4,
                                      ),
                                    )
                                  : BoxDecoration(
                                      color: primaryAccent.withOpacity(
                                        ipod ? 0.14 : 0.18,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                              child: Text(
                                '${item.playCount}x',
                                style: TextStyle(
                                  color: brutal
                                      ? const Color(0xFF111111)
                                      : primaryAccent,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
        const SizedBox(height: 10),
        _buildWatermarkFooter(primaryAccent, 'TOP CHARTS'),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // SLIDE 3: Top Artists + 7-Day Listening Sparkline
  // ---------------------------------------------------------------------------
  Widget _buildSlide3Content({
    required String username,
    required WeeklyRapot rapot,
    required Color primaryAccent,
    required Color secondaryAccent,
  }) {
    final brutal = _isBrutalPoster;
    final ipod = _isIpodPoster;
    final textMain = _isLightPoster ? const Color(0xFF0F172A) : Colors.white;
    final textSub = brutal
        ? const Color(0xFF575046)
        : (ipod ? const Color(0xFF475569) : Colors.white.withOpacity(0.66));
    const days = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];
    int maxDay = 1;
    for (final v in rapot.minutesPerWeekday.values) {
      if (v > maxDay) maxDay = v;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPosterHeaderBadge(
          label: 'ARTIST AURA • ${rapot.weekId.toUpperCase()}',
          slideCounter: '03 / 03',
          primaryAccent: primaryAccent,
        ),
        const SizedBox(height: 9),
        Text(
          'Artis Favorit $username',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            color: textMain,
            fontSize: 19.5,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          rapot.vibePersonaTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: brutal
                ? const Color(0xFF9A5B00)
                : (ipod ? const Color(0xFF2563EB) : primaryAccent),
            fontSize: 11.0,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: rapot.topArtists.isEmpty
              ? Center(
                  child: Text(
                    'Belum ada statistik artis minggu ini.',
                    style: TextStyle(color: textSub, fontSize: 12),
                  ),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    rapot.topArtists.length.clamp(0, 4),
                    (i) {
                      final artist = rapot.topArtists[i];
                      final isTop = i == 0;
                      return Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: isTop ? 8.5 : 6.5,
                        ),
                        decoration: brutal
                            ? BoxDecoration(
                                color: isTop
                                    ? const Color(0xFFFFE59D)
                                    : const Color(0xFFFFFDF7),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: const Color(0xFF111111),
                                  width: 1.8,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0xFF111111),
                                    blurRadius: 0,
                                    offset: Offset(2.2, 2.2),
                                  ),
                                ],
                              )
                            : ipod
                                ? BoxDecoration(
                                    color: isTop
                                        ? const Color(0xFFEBF3FF)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: isTop
                                          ? const Color(0xFF93C5FD)
                                          : const Color(0xFFDCE3EC),
                                      width: 1.0,
                                    ),
                                  )
                                : BoxDecoration(
                                    color: isTop
                                        ? primaryAccent.withOpacity(0.18)
                                        : Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isTop
                                          ? primaryAccent.withOpacity(0.48)
                                          : Colors.white.withOpacity(0.09),
                                    ),
                                  ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              child: Text(
                                '${i + 1}'.padLeft(2, '0'),
                                style: TextStyle(
                                  color: brutal
                                      ? const Color(0xFF111111)
                                      : (isTop ? primaryAccent : textSub),
                                  fontWeight: FontWeight.w900,
                                  fontSize: isTop ? 13.5 : 12.2,
                                ),
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: brutal
                                    ? Border.all(
                                        color: const Color(0xFF111111),
                                        width: 1.5,
                                      )
                                    : (ipod
                                        ? Border.all(
                                            color: const Color(0xFFCBD5E1),
                                            width: 1.0,
                                          )
                                        : null),
                              ),
                              child: ClipOval(
                                child: CachedNetworkImage(
                                  imageUrl: artist.sampleThumbnailUrl,
                                  width: isTop ? 38 : 32,
                                  height: isTop ? 38 : 32,
                                  memCacheWidth: 120,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => _fallbackThumb(
                                    isTop ? 38 : 32,
                                    primaryAccent,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                artist.artistName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: textMain,
                                  fontWeight: FontWeight.w800,
                                  fontSize: isTop ? 13.0 : 12.2,
                                ),
                              ),
                            ),
                            Text(
                              '${artist.playCount}x • ${artist.totalMinutes}m',
                              style: TextStyle(
                                color: brutal
                                    ? const Color(0xFF111111)
                                    : (isTop ? primaryAccent : textSub),
                                fontWeight: FontWeight.w800,
                                fontSize: 10.6,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
        const SizedBox(height: 10),

        // Compact 7-Day Listening Rhythm Mini-Chart on Poster!
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
          decoration: brutal
              ? BoxDecoration(
                  color: const Color(0xFFFFFDF7),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: const Color(0xFF111111),
                    width: 1.8,
                  ),
                )
              : ipod
                  ? BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: const Color(0xFFCBD5E1),
                        width: 1.0,
                      ),
                    )
                  : BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.10),
                      ),
                    ),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'RITME 7 HARI',
                    style: TextStyle(
                      color: textSub,
                      fontSize: 8.6,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${rapot.totalMinutes} mnt',
                    style: TextStyle(
                      color: textMain,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(7, (idx) {
                      final mins = rapot.minutesPerWeekday[idx + 1] ?? 0;
                      final ratio = (mins / maxDay).clamp(0.16, 1.0);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: 13,
                            height: 22 * ratio,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3.5),
                              color: mins > 0
                                  ? primaryAccent
                                  : (_isLightPoster
                                      ? const Color(0xFFCBD5E1)
                                      : Colors.white.withOpacity(0.12)),
                              border: brutal && mins > 0
                                  ? Border.all(
                                      color: const Color(0xFF111111),
                                      width: 1.1,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            days[idx],
                            style: TextStyle(
                              color: textSub,
                              fontSize: 8.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),
        _buildWatermarkFooter(primaryAccent, 'ARTIST AURA'),
      ],
    );
  }

  Widget _bentoBox({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    bool tinted = false,
  }) {
    final brutal = _isBrutalPoster;
    final ipod = _isIpodPoster;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: brutal
          ? BoxDecoration(
              color: tinted
                  ? const Color(0xFFFFF2CC)
                  : const Color(0xFFFFFDF7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF111111), width: 1.9),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xFF111111),
                  blurRadius: 0,
                  offset: Offset(2.4, 2.4),
                ),
              ],
            )
          : ipod
              ? BoxDecoration(
                  color: tinted ? const Color(0xFFEFF4FB) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: tinted
                        ? const Color(0xFFBFDBFE)
                        : const Color(0xFFDCE3EC),
                    width: 1.0,
                  ),
                )
              : BoxDecoration(
                  color: tinted
                      ? color.withOpacity(0.11)
                      : Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: tinted
                        ? color.withOpacity(0.30)
                        : Colors.white.withOpacity(0.10),
                  ),
                ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: brutal
                    ? const Color(0xFF111111)
                    : (ipod ? const Color(0xFF2563EB) : color),
                size: 12.5,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: brutal
                        ? const Color(0xFF5C5449)
                        : (ipod ? const Color(0xFF64748B) : Colors.white54),
                    fontSize: 8.6,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              color: _isLightPoster ? const Color(0xFF0F172A) : Colors.white,
              fontSize: 13.4,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWatermarkFooter(Color accent, String tag) {
    final brutal = _isBrutalPoster;
    final ipod = _isIpodPoster;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(
              Icons.graphic_eq_rounded,
              color: brutal
                  ? const Color(0xFF111111)
                  : (ipod ? const Color(0xFF2563EB) : accent),
              size: 14,
            ),
            const SizedBox(width: 5),
            Text(
              'ZUNIFY 3.0',
              style: TextStyle(
                color: _isLightPoster ? const Color(0xFF0F172A) : Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 10.4,
                letterSpacing: 1.15,
              ),
            ),
          ],
        ),
        if (brutal)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF111111), width: 1.4),
            ),
            child: Text(
              tag,
              style: const TextStyle(
                color: Color(0xFF111111),
                fontSize: 8.8,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          )
        else
          Text(
            tag,
            style: TextStyle(
              color: ipod ? const Color(0xFF2563EB) : accent,
              fontSize: 9.4,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
      ],
    );
  }

  Widget _fallbackThumb(double size, Color accent) {
    return Container(
      width: size,
      height: size,
      color: _isBrutalPoster
          ? const Color(0xFFF2E8D5)
          : (_isIpodPoster ? const Color(0xFFE2E8F0) : Colors.white10),
      child: Icon(
        Icons.music_note_rounded,
        color: _isBrutalPoster ? const Color(0xFF111111) : accent,
        size: size * 0.45,
      ),
    );
  }
}

class _PosterDotGridPainter extends CustomPainter {
  final Color color;

  const _PosterDotGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const step = 16.0;
    for (double y = 10; y < size.height; y += step) {
      for (double x = 10; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PosterDotGridPainter oldDelegate) =>
      oldDelegate.color != color;
}
