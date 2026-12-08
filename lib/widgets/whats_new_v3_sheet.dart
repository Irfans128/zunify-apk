import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_version.dart';
import '../providers/theme_provider.dart';
import '../screens/theme_studio_screen.dart';
import 'liquid_background_widget.dart';

const String _kWhatsNewV300ShownKey = 'whats_new_v3_0_0_final_shown';

/// Shows the one-time "Apa yang Baru di v3.0.0" showcase sheet after updating.
Future<void> showWhatsNewV3IfNeeded(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final alreadyShown = prefs.getBool(_kWhatsNewV300ShownKey) ?? false;
  if (alreadyShown) return;
  await prefs.setBool(_kWhatsNewV300ShownKey, true);
  if (!context.mounted) return;
  await showWhatsNewV3Sheet(context);
}

/// Opens the "Apa yang Baru di v3.0.0" showcase sheet on demand (e.g. from Settings).
Future<void> showWhatsNewV3Sheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _WhatsNewV3Sheet(),
  );
}

class _WhatsNewV3Sheet extends StatelessWidget {
  const _WhatsNewV3Sheet();

  static const _features = [
    (
      icon: Icons.pets_rounded,
      color: Color(0xFFF59E0B),
      title: 'Zunify Music Pet — 5 Ruangan & 4 Mini Game!',
      subtitle:
          'Rawat Mochi, Boba, Yuki, atau Pipo ala Pou di 5 ruangan berilustrasi penuh: suapin 12 makanan, mandiin sabun & shower, tidurin, juggle bola 3D, main Food Drop / Sky Jump / Memory Beat / Bubble Pop, & koleksi kostum!',
    ),
    (
      icon: Icons.palette_rounded,
      color: Color(0xFF38BDF8),
      title: 'Studio Tema, Mode Gelap OLED & UI Lebih Halus',
      subtitle:
          '3 tema penuh (Liquid Glass, Neo-Brutalism, Classic iPod), Mode Gelap OLED pekat, plus animasi transisi mulus di seluruh layar.',
    ),
    (
      icon: Icons.equalizer_rounded,
      color: Color(0xFFF59E0B),
      title: 'Equalizer Hardware, Balance L/R & Audio Pro',
      subtitle:
          'Equalizer 5-band instan, Bass Boost, Efek Ruang 3D, Balance kiri-kanan, Skip Silence, Auto-Gain, hingga USB DAC Bit-Perfect.',
    ),
    (
      icon: Icons.manage_search_rounded,
      color: Color(0xFFA78BFA),
      title: 'Katalog Lagu Lebih Lengkap & Cari via Lirik',
      subtitle:
          'Pencarian lagu lebih luas termasuk trek terbatas, ditambah fitur Cari via Lirik yang langsung menebak lagu dari potongan lirik.',
    ),
    (
      icon: Icons.lyrics_rounded,
      color: Color(0xFF34D399),
      title: 'Lirik Sinkron Akurat, Romaji & Terjemahan',
      subtitle:
          'Pemilihan sumber lirik paling pas & bersih khusus penyanyi utama, posisi otomatis pas saat dibuka, serta terjemahan Bahasa Indonesia.',
    ),
    (
      icon: Icons.high_quality_rounded,
      color: Color(0xFFFB7185),
      title: 'Audio Auto Adaptif, FLAC Lossless & Automix Halus',
      subtitle:
          'Kualitas Auto sesuai sinyal, streaming & unduh FLAC Lossless, transisi lagu mulus tanpa putus, dan pemutaran latar belakang lebih stabil.',
    ),
    (
      icon: Icons.bookmarks_rounded,
      color: Color(0xFF22D3EE),
      title: 'A-B Loop, Bookmark Detik & Output Switcher',
      subtitle:
          'Ulangi bagian lagu favorit, tandai detik terbaik, ganti output TWS/Speaker cepat, unduh 1 playlist, dan Share Card baru.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final accent = theme.accentColor;
    final isBrutal = theme.isNeoBrutalism;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      child: ZunifySheetContainer(
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPad + 20),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(isBrutal ? 0.92 : 0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: isBrutal
                        ? Border.all(
                            color: theme.brutalBorderColor,
                            width: 1.5,
                          )
                        : Border.all(
                            color: accent.withOpacity(0.45),
                            width: 1.0,
                          ),
                  ),
                  child: Text(
                    'BARU DI v$kAppVersion',
                    style: TextStyle(
                      color: isBrutal
                          ? const Color(0xFF111111)
                          : theme.accentText,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const Spacer(),
                IosGlassIconButton(
                  icon: Icons.close_rounded,
                  size: 32,
                  iconSize: 17,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Selamat Datang di Zunify 3.0',
              style: GoogleFonts.plusJakartaSans(
                color: theme.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.6,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pembaruan terbesar untuk tampilan, lirik, pemutaran, dan koleksi musikmu.',
              style: TextStyle(
                color: theme.textSecondary,
                fontSize: 12.6,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            ..._features.map((f) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LiquidGlassBox(
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  tintColor: f.color,
                  tintOpacity: isBrutal ? 0.14 : 0.08,
                  rimIntensity: 0.30,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: f.color.withOpacity(isBrutal ? 0.88 : 0.18),
                          borderRadius: BorderRadius.circular(11),
                          border: isBrutal
                              ? Border.all(
                                  color: theme.brutalBorderColor,
                                  width: 1.4,
                                )
                              : null,
                        ),
                        child: Icon(
                          f.icon,
                          color: isBrutal ? const Color(0xFF111111) : f.color,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.title,
                              style: TextStyle(
                                color: theme.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              f.subtitle,
                              style: TextStyle(
                                color: theme.textSecondary,
                                fontSize: 11.7,
                                fontWeight: FontWeight.w500,
                                height: 1.38,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: IosGlassPillButton(
                    icon: Icons.palette_rounded,
                    label: 'Studio Tema',
                    height: 44,
                    expand: true,
                    fontSize: 12.6,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ThemeStudioScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: IosSpringButton(
                    onTap: () => Navigator.pop(context),
                    borderRadius: isBrutal ? 12 : 22,
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(isBrutal ? 12 : 22),
                        border: isBrutal
                            ? Border.all(
                                color: theme.brutalBorderColor,
                                width: 1.8,
                              )
                            : null,
                      ),
                      child: const Text(
                        'Mulai Dengarkan',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}
