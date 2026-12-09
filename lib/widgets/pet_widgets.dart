import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/pet_model.dart';
import '../providers/pet_provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/pet_room_screen.dart';
import 'liquid_background_widget.dart';
import 'zunify_pet_painter.dart';

PetRenderStyle _petStyleForTheme(ThemeProvider theme) {
  if (theme.isClassicIpod) return PetRenderStyle.classicIpodPixel;
  if (theme.isNeoBrutalism) return PetRenderStyle.neoBrutalism;
  return PetRenderStyle.liquidGlass;
}

Color _petAccentForTheme(ThemeProvider theme) =>
    theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;

/// Opens the full-screen 5-Room **Pou-Style Zunify Pet House** (`PetRoomScreen`).
/// Always uses `rootNavigator: true` so returning via Back button works cleanly
/// from Home, Dock, Now Playing, Classic iPod, and Settings.
Future<void> showPetStudioSheet(
  BuildContext context, {
  PetRoomType initialRoom = PetRoomType.kitchen,
}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => PetRoomScreen(initialRoom: initialRoom),
      transitionsBuilder: (_, anim, __, child) {
        final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curve,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.05),
              end: Offset.zero,
            ).animate(curve),
            child: child,
          ),
        );
      },
    ),
  );
}

// =============================================================================
// 1. HOME SCREEN LIVING PET CARD (4 Pou Stats + 1-Tap into Full-Screen House!)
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
        (isPlaying && songTitle != null && songTitle.isNotEmpty && !st.needsAttention && !st.isSleeping
            ? 'Ikut nikmatin “$songTitle” ♪'
            : st.statusLabel);

    // Jump straight to the room that needs attention most!
    PetRoomType smartRoom() {
      if (st.isSick) return PetRoomType.shopLab;
      if (st.poopCount > 0 || st.soapLevel > 0.1 || st.cleanliness < 45) {
        return PetRoomType.bathroom;
      }
      if (st.hunger < 45) return PetRoomType.kitchen;
      if (st.isSleeping || st.energy < 40) return PetRoomType.bedroom;
      return PetRoomType.gameRoom;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          showPetStudioSheet(context, initialRoom: smartRoom());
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
              Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      pet.patPet(isPlaying: isPlaying);
                    },
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: st.isSleeping
                            ? const Color(0xFF1E1B4B)
                            : (isIpod
                                ? (theme.isLightCanvas
                                    ? const Color(0xFFEFF4FB)
                                    : const Color(0xFF1A1F2B))
                                : accent.withOpacity(
                                    theme.isLightCanvas ? 0.14 : 0.12)),
                        borderRadius: BorderRadius.circular(
                          isBrutal ? 12 : (isIpod ? 11 : 19),
                        ),
                        border: Border.all(
                          color: isBrutal
                              ? theme.brutalBorderColor
                              : (isIpod
                                  ? theme.ipodWheelBorder
                                  : accent.withOpacity(0.32)),
                          width: isBrutal ? 2.0 : 1.0,
                        ),
                      ),
                      child: Center(
                        child: AnimatedZunifyPet(
                          species: st.species,
                          accessory: st.equippedAccessory,
                          outfit: st.equippedOutfit,
                          mood: visualMood,
                          style: _petStyleForTheme(theme),
                          accentColor: accent,
                          brutalBorderColor: theme.brutalBorderColor,
                          isLightCanvas: theme.isLightCanvas && !st.isSleeping,
                          isOled: theme.oledPureBlack,
                          size: 66,
                          dirtLevel: st.dirtLevel,
                          soapLevel: st.soapLevel,
                          showFlies: st.showFlies,
                          isSick: st.isSick,
                          isSleeping: st.isSleeping,
                        ),
                      ),
                    ),
                  ),
                  if (st.needsAttention)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.8),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),

              // Info + live bubble + 4 compact Pou bars + quick Room jump pills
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
                            color: isBrutal ? accent : accent.withOpacity(0.18),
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
                              fontSize: 9.6,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const Spacer(),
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
                              fontSize: 10.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: pet.bubbleMessage != null || st.needsAttention
                            ? theme.accentText
                            : theme.textSecondary,
                        fontSize: 11.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: _MiniPouChip(
                            icon: Icons.lunch_dining_rounded,
                            iconColor: const Color(0xFFF59E0B),
                            pct: st.hunger.round(),
                            theme: theme,
                            onTap: () => showPetStudioSheet(
                              context,
                              initialRoom: PetRoomType.kitchen,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: _MiniPouChip(
                            icon: Icons.water_drop_rounded,
                            iconColor: const Color(0xFF38BDF8),
                            pct: st.cleanliness.round(),
                            theme: theme,
                            onTap: () => showPetStudioSheet(
                              context,
                              initialRoom: PetRoomType.bathroom,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: _MiniPouChip(
                            icon: Icons.bolt_rounded,
                            iconColor: const Color(0xFFEAB308),
                            pct: st.energy.round(),
                            theme: theme,
                            onTap: () => showPetStudioSheet(
                              context,
                              initialRoom: PetRoomType.bedroom,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4.5,
                          ),
                          decoration: BoxDecoration(
                            color: isBrutal ? accent : accent.withOpacity(0.20),
                            borderRadius: BorderRadius.circular(isBrutal ? 8 : 99),
                            border: Border.all(
                              color: isBrutal
                                  ? theme.brutalBorderColor
                                  : accent.withOpacity(0.45),
                              width: isBrutal ? 1.4 : 0.9,
                            ),
                          ),
                          child: Text(
                            'Main ▸',
                            style: TextStyle(
                              color: isBrutal
                                  ? const Color(0xFF111111)
                                  : theme.accentText,
                              fontSize: 10.0,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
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

class _MiniPouChip extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final int pct;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _MiniPouChip({
    required this.icon,
    required this.iconColor,
    required this.pct,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final low = pct < 38;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 3.5),
        decoration: BoxDecoration(
          color: low
              ? const Color(0xFFEF4444).withOpacity(0.18)
              : theme.subtleFill,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: low
                ? const Color(0xFFEF4444).withOpacity(0.55)
                : theme.dividerColor,
            width: 0.7,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 11.5,
                color: low ? const Color(0xFFEF4444) : iconColor,
              ),
              const SizedBox(width: 2.5),
              Text(
                '$pct%',
                style: TextStyle(
                  color: low ? const Color(0xFFEF4444) : theme.textSecondary,
                  fontSize: 9.6,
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

// =============================================================================
// 2. MINI PET PERCHED ABOVE FLOATING DOCK (Toggleable in Pet Settings)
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
                constraints: const BoxConstraints(maxWidth: 195),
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
            HapticFeedback.selectionClick();
            showPetStudioSheet(context);
          },
          onLongPress: () {
            HapticFeedback.lightImpact();
            pet.patPet(isPlaying: isPlaying);
          },
          child: Tooltip(
            message: 'Tap: Masuk Rumah ${st.name} • Tahan: Elus',
            child: AnimatedZunifyPet(
              species: st.species,
              accessory: st.equippedAccessory,
              outfit: st.equippedOutfit,
              mood: visualMood,
              style: _petStyleForTheme(theme),
              accentColor: accent,
              brutalBorderColor: theme.brutalBorderColor,
              isLightCanvas: theme.isLightCanvas,
              isOled: theme.oledPureBlack,
              size: 46,
              dirtLevel: st.dirtLevel,
              soapLevel: st.soapLevel,
              isSick: st.isSick,
              isSleeping: st.isSleeping,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 3. COMPACT MINI PET BUTTON FOR NOW PLAYING TOP BAR & IPOD STATUS BAR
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
        message: 'Masuk Rumah ${st.name} (Lv.${st.level})',
        child: SizedBox(
          width: size + 2,
          height: size + 2,
          child: Center(
            child: AnimatedZunifyPet(
              species: st.species,
              accessory: st.equippedAccessory,
              outfit: st.equippedOutfit,
              mood: visualMood,
              style: _petStyleForTheme(theme),
              accentColor: accent,
              brutalBorderColor: theme.brutalBorderColor,
              isLightCanvas: theme.isLightCanvas,
              isOled: theme.oledPureBlack,
              size: size,
              showParticles: false,
              dirtLevel: st.dirtLevel,
              soapLevel: st.soapLevel,
              isSick: st.isSick,
              isSleeping: st.isSleeping,
            ),
          ),
        ),
      ),
    );
  }
}
