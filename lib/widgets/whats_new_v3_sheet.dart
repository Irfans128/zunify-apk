import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_version.dart';
import '../providers/theme_provider.dart';
import '../screens/theme_studio_screen.dart';
import 'liquid_background_widget.dart';

const String _kWhatsNewV300ShownKey = 'whats_new_v3_0_0_release_shown';

/// Shows the one-time "Apa yang Baru" sheet after updating to v3.0.0.
Future<void> showWhatsNewV3IfNeeded(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final alreadyShown = prefs.getBool(_kWhatsNewV300ShownKey) ?? false;
  if (alreadyShown) return;
  await prefs.setBool(_kWhatsNewV300ShownKey, true);
  if (!context.mounted) return;
  await showWhatsNewV3Sheet(context);
}

/// Opens the "Apa yang Baru" sheet manually from Settings.
Future<void> showWhatsNewV3Sheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _WhatsNewV3Sheet(),
  );
}

class _ReleaseEntry {
  final IconData icon;
  final String title;
  final String detail;

  const _ReleaseEntry({
    required this.icon,
    required this.title,
    required this.detail,
  });
}

class _WhatsNewV3Sheet extends StatelessWidget {
  const _WhatsNewV3Sheet();

  static const List<_ReleaseEntry> _added = [
    _ReleaseEntry(
      icon: Icons.pets_rounded,
      title: 'Music Pet',
      detail:
          'Peliharaan kecil di dalam aplikasi (Mochi, Boba, Yuki, Pipo). Bisa dikasih makan, dimandiin, ditidurin, ganti wallpaper & kostum, plus 4 mini game: Food Drop, Sky Jump, Memory Beat, dan Bubble Pop.',
    ),
    _ReleaseEntry(
      icon: Icons.palette_outlined,
      title: 'Tema & mode OLED',
      detail:
          'Tiga gaya tampilan: Liquid Glass, Neo-Brutalism, dan Classic iPod. Pengaturan warna lebih lengkap lewat Studio Tema, termasuk opsi hitam pekat OLED.',
    ),
    _ReleaseEntry(
      icon: Icons.lyrics_outlined,
      title: 'Cari lewat lirik & utilitas putar',
      detail:
          'Lupa judul tinggal ketik potongan liriknya. Ditambah A-B Loop, bookmark detik, unduh satu playlist sekaligus, dan pilihan Share Card baru.',
    ),
  ];

  static const List<_ReleaseEntry> _improved = [
    _ReleaseEntry(
      icon: Icons.search_rounded,
      title: 'Pencarian utamakan lagu asli',
      detail:
          'Hasil YT Music memprioritaskan rilisan resmi bukan cover atau reupload, memperbaiki pembacaan artis kolaborasi, dan memulihkan lagu terbatas agar tetap muncul dan bisa diputar.',
    ),
    _ReleaseEntry(
      icon: Icons.graphic_eq_rounded,
      title: 'Audio & kontrol pemutaran',
      detail:
          'Streaming dan unduh FLAC Lossless, mode kualitas otomatis (Opus+), equalizer 5-band, bass boost, seimbang L/R, lewati jeda hening, dan ganti output perangkat lebih cepat.',
    ),
    _ReleaseEntry(
      icon: Icons.tune_rounded,
      title: 'Lirik, Pengaturan & perbaikan bug',
      detail:
          'Timing lirik lebih akurat dengan romaji dan terjemahan Bahasa Indonesia. Tata letak Pengaturan serta ruang Pet dirapikan dan beberapa bug navigasi sudah diperbaiki.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final mq = MediaQuery.of(context);
    final accent = theme.accentColor;
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final isLight = theme.isLightCanvas;
    final bottomPad = mq.viewPadding.bottom;
    final radius = isBrutal ? 10.0 : (isIpod ? 12.0 : 14.0);
    final buttonRadius = isBrutal ? 10.0 : (isIpod ? 10.0 : 14.0);
    final onAccent =
        accent.computeLuminance() > 0.45 ? const Color(0xFF111111) : Colors.white;

    return MediaQuery(
      data: mq.copyWith(
        textScaler: mq.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.12,
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * 0.84),
        child: ZunifySheetContainer(
          padding: EdgeInsets.only(top: 10, bottom: bottomPad + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          isBrutal || isIpod ? 9 : 11,
                        ),
                        border: Border.all(
                          color: isBrutal
                              ? theme.brutalBorderColor
                              : theme.dividerColor,
                          width: isBrutal ? 1.6 : 0.8,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/zunify_logo.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Zunify $kAppVersion',
                            style: GoogleFonts.plusJakartaSans(
                              color: theme.textPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Catatan rilis  ·  10 Des 2026',
                            style: TextStyle(
                              color: theme.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IosGlassIconButton(
                      icon: Icons.close_rounded,
                      size: 32,
                      iconSize: 17,
                      onTap: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 0.7, color: theme.dividerColor),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ringkasan fitur baru dan perbaikan yang masuk di versi ini.',
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12.8,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SectionLabel(text: 'BARU', color: theme.textMuted),
                      const SizedBox(height: 8),
                      _EntryGroupCard(
                        entries: _added,
                        theme: theme,
                        radius: radius,
                        isBrutal: isBrutal,
                        isLight: isLight,
                      ),
                      const SizedBox(height: 18),
                      _SectionLabel(
                        text: 'PERBAIKAN & PENINGKATAN',
                        color: theme.textMuted,
                      ),
                      const SizedBox(height: 8),
                      _EntryGroupCard(
                        entries: _improved,
                        theme: theme,
                        radius: radius,
                        isBrutal: isBrutal,
                        isLight: isLight,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Terima kasih sudah memakai Zunify.',
                              style: TextStyle(
                                color: theme.textMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            'v$kAppVersion · Fannz',
                            style: TextStyle(
                              color: theme.textMuted,
                              fontSize: 11.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, thickness: 0.7, color: theme.dividerColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.textPrimary,
                          minimumSize: const Size.fromHeight(44),
                          side: BorderSide(
                            color: isBrutal
                                ? theme.brutalBorderColor
                                : theme.dividerColor,
                            width: isBrutal ? 1.6 : 1.0,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(buttonRadius),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ThemeStudioScreen(),
                            ),
                          );
                        },
                        child: const Text(
                          'Atur Tema',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: IosSpringButton(
                        onTap: () => Navigator.pop(context),
                        borderRadius: buttonRadius,
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(buttonRadius),
                            border: isBrutal
                                ? Border.all(
                                    color: theme.brutalBorderColor,
                                    width: 1.8,
                                  )
                                : null,
                          ),
                          child: Text(
                            'Lanjut',
                            style: TextStyle(
                              color: onAccent,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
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
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final Color color;

  const _SectionLabel({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

class _EntryGroupCard extends StatelessWidget {
  final List<_ReleaseEntry> entries;
  final ThemeProvider theme;
  final double radius;
  final bool isBrutal;
  final bool isLight;

  const _EntryGroupCard({
    required this.entries,
    required this.theme,
    required this.radius,
    required this.isBrutal,
    required this.isLight,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isBrutal
        ? theme.cardBgColor
        : (isLight
            ? Colors.black.withOpacity(0.035)
            : Colors.white.withOpacity(0.045));

    final iconBg = isBrutal
        ? theme.subtleFill
        : (isLight
            ? Colors.black.withOpacity(0.06)
            : Colors.white.withOpacity(0.08));

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isBrutal ? theme.brutalBorderColor : theme.dividerColor,
          width: isBrutal ? 1.5 : 0.7,
        ),
      ),
      child: Column(
        children: [
          for (int i = 0; i < entries.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 58, right: 14),
                child: Divider(
                  height: 1,
                  thickness: 0.65,
                  color: theme.dividerColor,
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(isBrutal ? 7 : 9),
                      border: isBrutal
                          ? Border.all(
                              color: theme.brutalBorderColor,
                              width: 1.1,
                            )
                          : null,
                    ),
                    child: Icon(
                      entries[i].icon,
                      size: 17,
                      color: theme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entries[i].title,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 13.4,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          entries[i].detail,
                          style: TextStyle(
                            color: theme.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            height: 1.44,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
