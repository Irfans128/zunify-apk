import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/pet_model.dart';
import '../providers/pet_provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import 'liquid_background_widget.dart';
import 'zunify_pet_painter.dart';

PetRenderStyle _petStyleForTheme(ThemeProvider theme) {
  if (theme.isClassicIpod) return PetRenderStyle.classicIpodPixel;
  if (theme.isNeoBrutalism) return PetRenderStyle.neoBrutalism;
  return PetRenderStyle.liquidGlass;
}

Color _petAccentForTheme(ThemeProvider theme) =>
    theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;

/// Opens the full interactive **Zunify Pet Studio** modal sheet.
Future<void> showPetStudioSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const PetStudioSheet(),
  );
}

// =============================================================================
// 1. HOME SCREEN LIVING PET CARD
// =============================================================================
class HomePetCard extends StatelessWidget {
  const HomePetCard({super.key});

  @override
  Widget build(BuildContext context) {
    final pet = context.watch<PetProvider>();
    if (!pet.showOnHome) return const SizedBox.shrink();

    final theme = context.watch<ThemeProvider>();
    final playbackSlice = context.select<PlayerProvider, (bool, String?)>(
      (p) => (p.isPlaying, p.currentSong?.title),
    );
    final isPlaying = playbackSlice.$1;
    final songTitle = playbackSlice.$2;
    final st = pet.state;
    final accent = _petAccentForTheme(theme);
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final visualMood = st.resolveVisualMood(
      isPlaying: isPlaying,
      activeReaction: pet.activeReaction,
    );

    final subtitleLine = pet.bubbleMessage ??
        (isPlaying && songTitle != null && songTitle.isNotEmpty
            ? 'Ikut nikmatin “$songTitle” ♪'
            : st.statusLabel);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          showPetStudioSheet(context);
        },
        child: LiquidGlassBox(
          borderRadius: isBrutal ? 16 : (isIpod ? 16 : 24),
          padding: const EdgeInsets.fromLTRB(12, 11, 13, 11),
          tintColor: accent,
          tintOpacity: isBrutal ? 0.14 : (isIpod ? 0.08 : 0.10),
          rimIntensity: theme.oledPureBlack ? 0.30 : 0.42,
          child: Row(
            children: [
              // Interactive animated pet avatar (tap directly to pat!)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  pet.patPet(isPlaying: isPlaying);
                },
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: isIpod
                        ? (theme.isLightCanvas
                            ? const Color(0xFFEFF4FB)
                            : const Color(0xFF1A1F2B))
                        : accent.withOpacity(theme.isLightCanvas ? 0.14 : 0.12),
                    borderRadius: BorderRadius.circular(
                      isBrutal ? 12 : (isIpod ? 11 : 18),
                    ),
                    border: Border.all(
                      color: isBrutal
                          ? theme.brutalBorderColor
                          : (isIpod
                              ? theme.ipodWheelBorder
                              : accent.withOpacity(0.28)),
                      width: isBrutal ? 2.0 : 1.0,
                    ),
                  ),
                  child: Center(
                    child: AnimatedZunifyPet(
                      species: st.species,
                      accessory: st.equippedAccessory,
                      mood: visualMood,
                      style: _petStyleForTheme(theme),
                      accentColor: accent,
                      brutalBorderColor: theme.brutalBorderColor,
                      isLightCanvas: theme.isLightCanvas,
                      isOled: theme.oledPureBlack,
                      size: 62,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Info + live bubble + mini Kenyang/Mood meters
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            st.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              color: theme.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isBrutal
                                ? accent
                                : accent.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(99),
                            border: isBrutal
                                ? Border.all(
                                    color: theme.brutalBorderColor,
                                    width: 1.2,
                                  )
                                : null,
                          ),
                          child: Text(
                            'Lv.${st.level}',
                            style: TextStyle(
                              color: isBrutal
                                  ? const Color(0xFF111111)
                                  : theme.accentText,
                              fontSize: 9.8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const Spacer(),
                        // Music Notes currency badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: theme.subtleFill,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: theme.dividerColor,
                              width: 0.9,
                            ),
                          ),
                          child: Text(
                            '♪ ${st.notes}',
                            style: TextStyle(
                              color: theme.textPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      layoutBuilder: (cur, prev) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...prev, if (cur != null) cur],
                      ),
                      child: Text(
                        subtitleLine,
                        key: ValueKey<String>(subtitleLine),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: pet.bubbleMessage != null
                              ? theme.accentText
                              : theme.textSecondary,
                          fontSize: 11.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _MiniStatBar(
                            label: 'Kenyang',
                            value: st.hunger / 100.0,
                            color: const Color(0xFFF59E0B),
                            theme: theme,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniStatBar(
                            label: 'Mood',
                            value: st.mood / 100.0,
                            color: const Color(0xFF34D399),
                            theme: theme,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Quick Pat pill
                        _QuickPetActionBtn(
                          icon: Icons.favorite_rounded,
                          tooltip: 'Elus ${st.name}',
                          color: const Color(0xFFF472B6),
                          theme: theme,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            pet.patPet(isPlaying: isPlaying);
                          },
                        ),
                        const SizedBox(width: 5),
                        // Quick Studio / Feed pill
                        _QuickPetActionBtn(
                          icon: Icons.cookie_rounded,
                          tooltip: 'Buka Pet Studio',
                          color: accent,
                          theme: theme,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            showPetStudioSheet(context);
                          },
                        ),
                      ],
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

class _MiniStatBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final ThemeProvider theme;

  const _MiniStatBar({
    required this.label,
    required this.value,
    required this.color,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).round().clamp(0, 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: theme.textMuted,
                fontSize: 9.2,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$pct%',
              style: TextStyle(
                color: theme.textSecondary,
                fontSize: 9.2,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 5,
            color: theme.subtleFill,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value.clamp(0.05, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickPetActionBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _QuickPetActionBtn({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isBrutal = theme.isNeoBrutalism;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color.withOpacity(isBrutal ? 0.24 : 0.16),
            borderRadius: BorderRadius.circular(isBrutal ? 8 : 99),
            border: Border.all(
              color: isBrutal
                  ? theme.brutalBorderColor
                  : color.withOpacity(0.40),
              width: isBrutal ? 1.4 : 0.9,
            ),
          ),
          child: Icon(
            icon,
            size: 14,
            color: isBrutal && theme.isLightCanvas
                ? const Color(0xFF111111)
                : color,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 2. MINI PET PERCHED ABOVE FLOATING DOCK (Toggleable in Settings / Pet Studio)
// =============================================================================
class DockMiniPetBadge extends StatelessWidget {
  const DockMiniPetBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final show = context.select<PetProvider, bool>((p) => p.showOnDock);
    if (!show) return const SizedBox.shrink();

    final pet = context.watch<PetProvider>();
    final theme = context.watch<ThemeProvider>();
    final isPlaying = context.select<PlayerProvider, bool>((p) => p.isPlaying);
    final st = pet.state;
    final accent = _petAccentForTheme(theme);
    final visualMood = st.resolveVisualMood(
      isPlaying: isPlaying,
      activeReaction: pet.activeReaction,
    );
    final bubble = pet.bubbleMessage;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (bubble != null && bubble.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 6, bottom: 10),
            child: GestureDetector(
              onTap: () => showPetStudioSheet(context),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 190),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: theme.cardBgColor.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(
                    theme.isNeoBrutalism ? 10 : 14,
                  ),
                  border: Border.all(
                    color: theme.isNeoBrutalism
                        ? theme.brutalBorderColor
                        : accent.withOpacity(0.45),
                    width: theme.isNeoBrutalism ? 1.8 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.isNeoBrutalism
                          ? theme.brutalShadowColor
                          : Colors.black.withOpacity(0.22),
                      blurRadius: theme.isNeoBrutalism ? 0 : 10,
                      offset: theme.isNeoBrutalism
                          ? const Offset(2, 2)
                          : const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  bubble,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.lightImpact();
            pet.patPet(isPlaying: isPlaying);
          },
          onLongPress: () {
            HapticFeedback.mediumImpact();
            showPetStudioSheet(context);
          },
          child: Tooltip(
            message: 'Tap: Elus ${st.name} • Tahan: Pet Studio',
            child: AnimatedZunifyPet(
              species: st.species,
              accessory: st.equippedAccessory,
              mood: visualMood,
              style: _petStyleForTheme(theme),
              accentColor: accent,
              brutalBorderColor: theme.brutalBorderColor,
              isLightCanvas: theme.isLightCanvas,
              isOled: theme.oledPureBlack,
              size: 46,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 2.5 COMPACT MINI PET BUTTON FOR NOW PLAYING TOP BAR
// =============================================================================
class NowPlayingMiniPetButton extends StatelessWidget {
  final double size;

  const NowPlayingMiniPetButton({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final show = context.select<PetProvider, bool>((p) => p.showOnDock);
    if (!show) return const SizedBox.shrink();

    final pet = context.watch<PetProvider>();
    final theme = context.watch<ThemeProvider>();
    final isPlaying = context.select<PlayerProvider, bool>((p) => p.isPlaying);
    final st = pet.state;
    final accent = _petAccentForTheme(theme);
    final visualMood = st.resolveVisualMood(
      isPlaying: isPlaying,
      activeReaction: pet.activeReaction,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        showPetStudioSheet(context);
      },
      child: Tooltip(
        message: '${st.name} • Lv.${st.level}',
        child: SizedBox(
          width: size + 2,
          height: size + 2,
          child: Center(
            child: AnimatedZunifyPet(
              species: st.species,
              accessory: st.equippedAccessory,
              mood: visualMood,
              style: _petStyleForTheme(theme),
              accentColor: accent,
              brutalBorderColor: theme.brutalBorderColor,
              isLightCanvas: theme.isLightCanvas,
              isOled: theme.oledPureBlack,
              size: size,
              showParticles: false,
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 3. PET STUDIO BOTTOM SHEET (Feed, Accessories, Species, Rename & Toggles)
// =============================================================================
class PetStudioSheet extends StatefulWidget {
  const PetStudioSheet({super.key});

  @override
  State<PetStudioSheet> createState() => _PetStudioSheetState();
}

class _PetStudioSheetState extends State<PetStudioSheet> {
  int _tabIndex = 0; // 0: Makan, 1: Aksesoris, 2: Karakter

  Future<void> _openRenameDialog(PetProvider pet, ThemeProvider theme) async {
    final ctrl = TextEditingController(text: pet.state.name);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: theme.sheetBgColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(theme.isNeoBrutalism ? 14 : 22),
            side: BorderSide(
              color: theme.isNeoBrutalism
                  ? theme.brutalBorderColor
                  : theme.dividerColor,
              width: theme.isNeoBrutalism ? 2.0 : 1.0,
            ),
          ),
          title: Text(
            'Ganti Nama Pet',
            style: TextStyle(
              color: theme.textPrimary,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 18,
            style: TextStyle(color: theme.textPrimary, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              hintText: 'Contoh: Mochi, Boba...',
              hintStyle: TextStyle(color: theme.textMuted),
              filled: true,
              fillColor: theme.subtleFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: _petAccentForTheme(theme), width: 1.8),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Batal', style: TextStyle(color: theme.textSecondary)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _petAccentForTheme(theme),
                foregroundColor: const Color(0xFF111111),
              ),
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (result != null && result.trim().isNotEmpty) {
      pet.renamePet(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.watch<PetProvider>();
    final theme = context.watch<ThemeProvider>();
    final isPlaying = context.select<PlayerProvider, bool>((p) => p.isPlaying);
    final songTitle = context.select<PlayerProvider, String?>(
      (p) => p.currentSong?.title,
    );
    final st = pet.state;
    final accent = _petAccentForTheme(theme);
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;
    final visualMood = st.resolveVisualMood(
      isPlaying: isPlaying,
      activeReaction: pet.activeReaction,
    );

    final bubbleText = pet.bubbleMessage ??
        (isPlaying && songTitle != null && songTitle.isNotEmpty
            ? 'Lagi asyik dengerin “$songTitle” ♪'
            : '${st.statusLabel} • Tap aku buat elus!');

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      child: ZunifySheetContainer(
        padding: EdgeInsets.fromLTRB(18, 10, 18, bottomPad + 18),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                st.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  color: theme.textPrimary,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => _openRenameDialog(pet, theme),
                              child: Icon(
                                Icons.edit_rounded,
                                size: 16,
                                color: theme.textMuted,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${st.species.speciesLabel} • ${st.rankTitle} • Lv.${st.level}',
                          style: TextStyle(
                            color: theme.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Music Notes coin balance
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isBrutal ? accent : accent.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: isBrutal
                            ? theme.brutalBorderColor
                            : accent.withOpacity(0.45),
                        width: isBrutal ? 1.8 : 1.0,
                      ),
                    ),
                    child: Text(
                      '♪ ${st.notes} Nada',
                      style: TextStyle(
                        color: isBrutal
                            ? const Color(0xFF111111)
                            : theme.accentText,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IosGlassIconButton(
                    icon: Icons.close_rounded,
                    size: 32,
                    iconSize: 17,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Living Interactive Stage
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  pet.patPet(isPlaying: isPlaying);
                },
                child: LiquidGlassBox(
                  borderRadius: isBrutal ? 16 : (isIpod ? 14 : 24),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  tintColor: accent,
                  tintOpacity: isIpod ? 0.08 : 0.12,
                  rimIntensity: 0.42,
                  child: Column(
                    children: [
                      // Speech bubble
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: theme.cardBgColor.withOpacity(
                            theme.isLightCanvas ? 0.92 : 0.68,
                          ),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: isBrutal
                                ? theme.brutalBorderColor
                                : theme.dividerColor,
                            width: isBrutal ? 1.5 : 1.0,
                          ),
                        ),
                        child: Text(
                          bubbleText,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 11.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Big animated pet
                      AnimatedZunifyPet(
                        species: st.species,
                        accessory: st.equippedAccessory,
                        mood: visualMood,
                        style: _petStyleForTheme(theme),
                        accentColor: accent,
                        brutalBorderColor: theme.brutalBorderColor,
                        isLightCanvas: theme.isLightCanvas,
                        isOled: theme.oledPureBlack,
                        size: 138,
                      ),

                      // Level EXP bar
                      Row(
                        children: [
                          Text(
                            'EXP Lv.${st.level}',
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${st.exp} / ${st.expForNextLevel}',
                            style: TextStyle(
                              color: theme.textMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          height: 7,
                          color: theme.subtleFill,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: st.expProgress.clamp(0.03, 1.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Kenyang + Mood bars
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStatBar(
                              label: 'Kenyang',
                              value: st.hunger / 100.0,
                              color: const Color(0xFFF59E0B),
                              theme: theme,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _MiniStatBar(
                              label: 'Mood',
                              value: st.mood / 100.0,
                              color: const Color(0xFF34D399),
                              theme: theme,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 11),

                      // Compact stats strip + Anti-death reassurance
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _StatChip(
                            label: '${st.totalListenedMinutes} mnt',
                            caption: 'Dengar',
                            theme: theme,
                          ),
                          _StatChip(
                            label: '${st.streakDays} hari',
                            caption: 'Streak',
                            theme: theme,
                          ),
                          _StatChip(
                            label: '${st.totalPats}×',
                            caption: 'Dielus',
                            theme: theme,
                          ),
                          _StatChip(
                            label: 'Anti-Mati',
                            caption: 'Mode Aman',
                            theme: theme,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 3 Segmented Tabs: Makan | Aksesoris | Karakter
              Row(
                children: [
                  _StudioTabPill(
                    label: 'Makan',
                    icon: Icons.cookie_rounded,
                    active: _tabIndex == 0,
                    accent: accent,
                    theme: theme,
                    onTap: () => setState(() => _tabIndex = 0),
                  ),
                  const SizedBox(width: 8),
                  _StudioTabPill(
                    label: 'Aksesoris',
                    icon: Icons.headphones_rounded,
                    active: _tabIndex == 1,
                    accent: accent,
                    theme: theme,
                    onTap: () => setState(() => _tabIndex = 1),
                  ),
                  const SizedBox(width: 8),
                  _StudioTabPill(
                    label: 'Karakter',
                    icon: Icons.pets_rounded,
                    active: _tabIndex == 2,
                    accent: accent,
                    theme: theme,
                    onTap: () => setState(() => _tabIndex = 2),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_tabIndex == 0) _buildFeedTab(pet, theme, accent),
              if (_tabIndex == 1) _buildAccessoriesTab(pet, theme, accent),
              if (_tabIndex == 2) _buildSpeciesAndSettingsTab(pet, theme, accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedTab(PetProvider pet, ThemeProvider theme, Color accent) {
    final isBrutal = theme.isNeoBrutalism;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...PetSnack.menu.map((snack) {
          final canAfford = pet.state.notes >= snack.costNotes;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                pet.feedSnack(snack);
              },
              child: LiquidGlassBox(
                borderRadius: isBrutal ? 12 : 16,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                tintColor: snack.tint,
                tintOpacity: 0.08,
                rimIntensity: 0.28,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: snack.tint.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(snack.icon, color: snack.tint, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            snack.label,
                            style: TextStyle(
                              color: theme.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${snack.subtitle} • +${snack.expGain} EXP',
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 11.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: canAfford
                            ? (isBrutal ? accent : accent.withOpacity(0.20))
                            : theme.subtleFill,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: canAfford
                              ? (isBrutal
                                  ? theme.brutalBorderColor
                                  : accent.withOpacity(0.5))
                              : theme.dividerColor,
                          width: isBrutal ? 1.5 : 0.9,
                        ),
                      ),
                      child: Text(
                        '♪ ${snack.costNotes}',
                        style: TextStyle(
                          color: canAfford
                              ? (isBrutal
                                  ? const Color(0xFF111111)
                                  : theme.accentText)
                              : theme.textMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 4),
        Text(
          'Tips: Setiap 1 menit dengerin musik otomatis dapat +10 EXP & +5 ♪. Pet tidak akan pernah mati walau lama tidak dibuka!',
          style: TextStyle(
            color: theme.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildAccessoriesTab(
    PetProvider pet,
    ThemeProvider theme,
    Color accent,
  ) {
    final isBrutal = theme.isNeoBrutalism;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: PetAccessory.values.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.05,
      ),
      itemBuilder: (context, index) {
        final acc = PetAccessory.values[index];
        final unlocked = pet.state.isAccessoryUnlocked(acc);
        final equipped = pet.state.equippedAccessory == acc;
        final canAfford = pet.state.notes >= acc.costNotes;

        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            pet.unlockOrEquipAccessory(acc);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: equipped
                  ? accent.withOpacity(isBrutal ? 0.28 : 0.18)
                  : theme.cardBgColor.withOpacity(theme.isLightCanvas ? 0.95 : 0.65),
              borderRadius: BorderRadius.circular(isBrutal ? 12 : 16),
              border: Border.all(
                color: equipped
                    ? (isBrutal ? theme.brutalBorderColor : accent)
                    : (isBrutal ? theme.brutalBorderColor : theme.dividerColor),
                width: equipped ? (isBrutal ? 2.2 : 1.5) : (isBrutal ? 1.4 : 0.9),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: equipped
                        ? accent.withOpacity(0.25)
                        : theme.subtleFill,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    acc.icon,
                    size: 18,
                    color: equipped
                        ? (isBrutal && theme.isLightCanvas
                            ? const Color(0xFF111111)
                            : theme.accentText)
                        : theme.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        acc.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 12.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        equipped
                            ? 'Dipakai ✓'
                            : (unlocked
                                ? 'Pakai'
                                : '♪ ${acc.costNotes}'),
                        style: TextStyle(
                          color: equipped
                              ? theme.accentText
                              : (unlocked || canAfford
                                  ? theme.textSecondary
                                  : theme.textMuted),
                          fontSize: 10.6,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSpeciesAndSettingsTab(
    PetProvider pet,
    ThemeProvider theme,
    Color accent,
  ) {
    final isBrutal = theme.isNeoBrutalism;
    final st = pet.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: PetSpecies.values.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.48,
          ),
          itemBuilder: (context, index) {
            final sp = PetSpecies.values[index];
            final selected = st.species == sp;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                pet.setSpecies(sp);
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: selected
                      ? accent.withOpacity(isBrutal ? 0.25 : 0.16)
                      : theme.cardBgColor.withOpacity(
                          theme.isLightCanvas ? 0.95 : 0.65,
                        ),
                  borderRadius: BorderRadius.circular(isBrutal ? 12 : 16),
                  border: Border.all(
                    color: selected
                        ? (isBrutal ? theme.brutalBorderColor : accent)
                        : (isBrutal ? theme.brutalBorderColor : theme.dividerColor),
                    width: selected ? 2.0 : 1.0,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedZunifyPet(
                      species: sp,
                      accessory: st.equippedAccessory,
                      mood: selected ? PetVisualMood.happy : PetVisualMood.cozy,
                      style: _petStyleForTheme(theme),
                      accentColor: accent,
                      brutalBorderColor: theme.brutalBorderColor,
                      isLightCanvas: theme.isLightCanvas,
                      isOled: theme.oledPureBlack,
                      size: 56,
                      animate: selected,
                      showParticles: false,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${sp.defaultName} (${sp.speciesLabel})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 11.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        // Visibility Toggles
        LiquidGlassBox(
          borderRadius: isBrutal ? 12 : 16,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          rimIntensity: 0.25,
          child: Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: accent,
                title: Text(
                  'Tampilkan Kartu di Beranda',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                value: st.showOnHome,
                onChanged: pet.setShowOnHome,
              ),
              Divider(height: 1, color: theme.dividerColor),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: accent,
                title: Text(
                  'Mini Pet di Atas Dock',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  'Tap untuk elus cepat, tahan untuk buka Studio',
                  style: TextStyle(color: theme.textMuted, fontSize: 10.8),
                ),
                value: st.showOnDock,
                onChanged: pet.setShowOnDock,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String caption;
  final ThemeProvider theme;

  const _StatChip({
    required this.label,
    required this.caption,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: theme.textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          caption,
          style: TextStyle(
            color: theme.textMuted,
            fontSize: 9.4,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StudioTabPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final Color accent;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _StudioTabPill({
    required this.label,
    required this.icon,
    required this.active,
    required this.accent,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isBrutal = theme.isNeoBrutalism;
    final fg = active
        ? (isBrutal ? const Color(0xFF111111) : theme.accentText)
        : theme.textSecondary;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active
                ? (isBrutal ? accent : accent.withOpacity(0.20))
                : theme.subtleFill,
            borderRadius: BorderRadius.circular(isBrutal ? 10 : 99),
            border: Border.all(
              color: active
                  ? (isBrutal ? theme.brutalBorderColor : accent.withOpacity(0.55))
                  : (isBrutal ? theme.brutalBorderColor : theme.dividerColor),
              width: isBrutal ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
