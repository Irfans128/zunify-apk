import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/pet_model.dart';
import '../providers/pet_provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/zunify_pet_painter.dart';
import 'pet_minigames_screen.dart';

/// Full-Screen 5-Room **Pou-Style Interactive Pet House** for Zunify v3.0.0:
/// 1. Dapur (Kitchen): Drag-and-drop 9 foods directly into pet's opening mouth + chewing/full-refusal!
/// 2. Kamar Mandi (Bathroom): Interactive soap scrubbing (bubbles) + shower water stream rinse + poop cleanup!
/// 3. Kamar Tidur (Bedroom): Tap room lamp to dim into starry night + live Energy recovery + blanket!
/// 4. Ruang Main (Game Room): 60fps bouncing physics ball (pet eyes track it!) + 3 Pou mini-games!
/// 5. Toko & Lab (Shop & Lab): Buy foods, 4 Lab Potions, 6 Outfits, 8 Accessories, 6 Wallpapers & switch 4 species!
class PetRoomScreen extends StatefulWidget {
  final PetRoomType initialRoom;

  const PetRoomScreen({super.key, this.initialRoom = PetRoomType.kitchen});

  @override
  State<PetRoomScreen> createState() => _PetRoomScreenState();
}

class _PetRoomScreenState extends State<PetRoomScreen>
    with SingleTickerProviderStateMixin {
  late int _roomIndex;
  int _shopTab = 0; // 0: Makanan, 1: Ramuan, 2: Fashion, 3: Ruangan & Hewan

  // Live interactive states for the center-stage Pet
  Offset _lookAt = Offset.zero;
  double _mouthOpen = 0.0;
  bool _isChewing = false;
  bool _isShakingNo = false;
  bool _showSparkles = false;
  Timer? _chewTimer;
  Timer? _shakeTimer;
  Timer? _sparkleTimer;

  // Kitchen drag-and-drop food state
  PetFoodItem? _draggingFood;
  Offset? _dragPointerGlobal;
  final GlobalKey _stageKey = GlobalKey();

  // Bathroom interactive tool state ('soap' | 'shower' | null)
  String? _activeBathTool;
  Offset _bathToolLocal = Offset.zero;
  double _showerAnimPhase = 0.0;
  double _scrubHapticAccum = 0.0;

  // Game Room 60fps bouncing physics ball state!
  late final Ticker _physicsTicker;
  Duration _lastPhysTick = Duration.zero;
  Offset _ballPos = const Offset(0.24, 0.72); // normalized inside stage
  Offset _ballVel = const Offset(0.32, -0.45);
  double _ballAngle = 0.0;
  bool _draggingBall = false;
  Offset _lastBallDragPos = Offset.zero;

  @override
  void initState() {
    super.initState();
    _roomIndex = widget.initialRoom.index;
    _physicsTicker = createTicker(_onPhysicsTick);
    _syncPhysicsTicker();
  }

  PetRoomType get _currentRoom => PetRoomType.values[_roomIndex];

  void _goToRoom(PetRoomType room) {
    if (_roomIndex == room.index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _roomIndex = room.index;
      _draggingFood = null;
      _activeBathTool = null;
      _mouthOpen = 0.0;
      _lookAt = Offset.zero;
    });
    _syncPhysicsTicker();
  }

  void _stepRoom(int delta) {
    final len = PetRoomType.values.length;
    final next = (_roomIndex + delta + len) % len;
    _goToRoom(PetRoomType.values[next]);
  }

  void _syncPhysicsTicker() {
    final needTicker =
        _currentRoom == PetRoomType.gameRoom || _activeBathTool == 'shower';
    if (needTicker) {
      if (!_physicsTicker.isActive) {
        _lastPhysTick = Duration.zero;
        _physicsTicker.start();
      }
    } else {
      if (_physicsTicker.isActive) {
        _physicsTicker.stop();
      }
    }
  }

  void _onPhysicsTick(Duration elapsed) {
    final dt = _lastPhysTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastPhysTick).inMicroseconds / 1e6).clamp(0.001, 0.04);
    _lastPhysTick = elapsed;

    if (_activeBathTool == 'shower') {
      _showerAnimPhase = (_showerAnimPhase + dt * 3.8) % 1.0;
      final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null) {
        final sz = box.size;
        final petCenter = Offset(sz.width * 0.5, sz.height * 0.56);
        final dx = (_bathToolLocal.dx - petCenter.dx).abs();
        final dy = petCenter.dy - _bathToolLocal.dy;
        // Spraying above or over pet rinses soap suds cleanly!
        if (dx < sz.width * 0.28 && dy > -60 && dy < sz.height * 0.48) {
          final finished = context.read<PetProvider>().rinseWithShower(dt * 0.55);
          if (finished) {
            HapticFeedback.mediumImpact();
            _triggerSparkles();
          }
        }
      }
      setState(() {});
      return;
    }

    if (_currentRoom == PetRoomType.gameRoom && !_draggingBall) {
      _ballVel = Offset(_ballVel.dx * (1.0 - dt * 0.16), _ballVel.dy + 1.55 * dt);
      var nx = _ballPos.dx + _ballVel.dx * dt;
      var ny = _ballPos.dy + _ballVel.dy * dt;
      _ballAngle += _ballVel.dx * dt * 6.0;

      if (nx < 0.09) {
        nx = 0.09;
        _ballVel = Offset(-_ballVel.dx * 0.82, _ballVel.dy);
      } else if (nx > 0.91) {
        nx = 0.91;
        _ballVel = Offset(-_ballVel.dx * 0.82, _ballVel.dy);
      }
      if (ny < 0.12) {
        ny = 0.12;
        _ballVel = Offset(_ballVel.dx, -_ballVel.dy * 0.78);
      } else if (ny > 0.83) {
        ny = 0.83;
        _ballVel = Offset(_ballVel.dx * 0.92, -_ballVel.dy * 0.76);
        if (_ballVel.dy.abs() < 0.08) _ballVel = Offset(_ballVel.dx, 0);
      }
      _ballPos = Offset(nx, ny);
      // Pet eyes literally track the bouncing ball around the room!
      _lookAt = Offset(
        ((_ballPos.dx - 0.5) * 2.2).clamp(-1.0, 1.0),
        ((_ballPos.dy - 0.55) * 2.2).clamp(-1.0, 1.0),
      );
      setState(() {});
    }
  }

  void _triggerChew() {
    _chewTimer?.cancel();
    setState(() => _isChewing = true);
    _chewTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _isChewing = false);
    });
  }

  void _triggerShakeNo() {
    _shakeTimer?.cancel();
    setState(() => _isShakingNo = true);
    _shakeTimer = Timer(const Duration(milliseconds: 620), () {
      if (mounted) setState(() => _isShakingNo = false);
    });
  }

  void _triggerSparkles() {
    _sparkleTimer?.cancel();
    setState(() => _showSparkles = true);
    _sparkleTimer = Timer(const Duration(milliseconds: 1900), () {
      if (mounted) setState(() => _showSparkles = false);
    });
  }

  void _updateFoodDrag(Offset globalPos) {
    _dragPointerGlobal = globalPos;
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) {
      setState(() {});
      return;
    }
    final local = box.globalToLocal(globalPos);
    final sz = box.size;
    final mouthCenter = Offset(sz.width * 0.5, sz.height * 0.58);
    final dx = local.dx - mouthCenter.dx;
    final dy = local.dy - mouthCenter.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final openR = (1.0 - (dist / 155.0)).clamp(0.0, 1.0);
    setState(() {
      _mouthOpen = openR;
      _lookAt = Offset(
        (dx / (sz.width * 0.36)).clamp(-1.0, 1.0),
        (dy / (sz.height * 0.36)).clamp(-1.0, 1.0),
      );
    });
  }

  void _endFoodDrag() {
    final food = _draggingFood;
    final gPos = _dragPointerGlobal;
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    bool nearMouth = false;
    if (food != null && gPos != null && box != null) {
      final local = box.globalToLocal(gPos);
      final sz = box.size;
      final mouthCenter = Offset(sz.width * 0.5, sz.height * 0.57);
      nearMouth = (local - mouthCenter).distance < 105.0;
    }

    setState(() {
      _draggingFood = null;
      _dragPointerGlobal = null;
      _mouthOpen = 0.0;
      _lookAt = Offset.zero;
    });

    if (food != null && nearMouth) {
      final res = context.read<PetProvider>().feedFoodItem(food);
      if (res == 'fed') {
        HapticFeedback.mediumImpact();
        _triggerChew();
      } else if (res == 'full') {
        HapticFeedback.heavyImpact();
        _triggerShakeNo();
      }
    }
  }

  void _updateBathToolDrag(String tool, Offset globalPos, Offset delta) {
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(globalPos);
    final sz = box.size;
    final petCenter = Offset(sz.width * 0.5, sz.height * 0.56);
    final rel = local - petCenter;

    _lookAt = Offset(
      (rel.dx / (sz.width * 0.36)).clamp(-1.0, 1.0),
      (rel.dy / (sz.height * 0.36)).clamp(-1.0, 1.0),
    );

    if (tool == 'soap' && rel.distance < 115.0) {
      final move = delta.distance;
      if (move > 0.5) {
        context.read<PetProvider>().scrubWithSoap((move / 420.0).clamp(0.0, 0.08));
        _scrubHapticAccum += move;
        if (_scrubHapticAccum >= 52.0) {
          _scrubHapticAccum = 0.0;
          HapticFeedback.selectionClick();
        }
      }
    }
    setState(() {
      _activeBathTool = tool;
      _bathToolLocal = local;
    });
    _syncPhysicsTicker();
  }

  void _endBathToolDrag() {
    setState(() {
      _activeBathTool = null;
      _lookAt = Offset.zero;
    });
    _syncPhysicsTicker();
  }

  Future<void> _openPetSettingsSheet(
    PetProvider pet,
    ThemeProvider theme,
  ) async {
    final nameCtrl = TextEditingController(text: pet.state.name);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.sheetBgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Consumer<PetProvider>(
          builder: (c, p, _) {
            final st = p.state;
            final acc = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.viewInsetsOf(c).bottom +
                    MediaQuery.viewPaddingOf(c).bottom +
                    20,
              ),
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
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Pengaturan Pet',
                    style: GoogleFonts.plusJakartaSans(
                      color: theme.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameCtrl,
                          maxLength: 18,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Nama Pet',
                            labelStyle: TextStyle(color: theme.textSecondary),
                            counterText: '',
                            filled: true,
                            fillColor: theme.subtleFill,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: theme.dividerColor),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: acc,
                          foregroundColor: const Color(0xFF111111),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        onPressed: () {
                          p.renamePet(nameCtrl.text);
                          Navigator.pop(c);
                        },
                        child: const Text(
                          'Simpan',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    activeColor: acc,
                    title: Text(
                      'Kartu Pet di Beranda',
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    value: st.showOnHome,
                    onChanged: p.setShowOnHome,
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    activeColor: acc,
                    title: Text(
                      'Mini Pet di Dock & Player',
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    value: st.showOnDock,
                    onChanged: p.setShowOnDock,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Statistik: ${st.totalListenedMinutes} mnt dengerin musik • ${st.totalFeeds}× makan • ${st.totalBaths}× mandi • Streak ${st.streakDays} hari • Mode Anti-Mati Aktif ✨',
                    style: TextStyle(
                      color: theme.textMuted,
                      fontSize: 11.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    nameCtrl.dispose();
  }

  @override
  void dispose() {
    _chewTimer?.cancel();
    _shakeTimer?.cancel();
    _sparkleTimer?.cancel();
    _physicsTicker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.watch<PetProvider>();
    final theme = context.watch<ThemeProvider>();
    final playbackSlice = context.select<PlayerProvider, (bool, String?, String?)>(
      (p) => (p.isPlaying, p.currentSong?.title, p.currentSong?.artist),
    );
    final isPlaying = playbackSlice.$1;
    final songTitle = playbackSlice.$2;
    final st = pet.state;
    final wp = st.equippedWallpaper;
    final accent = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
    final room = _currentRoom;
    final petStyle = theme.isClassicIpod
        ? PetRenderStyle.classicIpodPixel
        : (theme.isNeoBrutalism
            ? PetRenderStyle.neoBrutalism
            : PetRenderStyle.liquidGlass);

    final visualMood = st.resolveVisualMood(
      isPlaying: isPlaying,
      activeReaction: pet.activeReaction,
    );

    final isShopRoom = room == PetRoomType.shopLab;
    final petDisplaySize = isShopRoom ? 156.0 : 216.0;
    final isLampOff = st.isSleeping;

    final bubble = pet.bubbleMessage ??
        (room == PetRoomType.kitchen && _draggingFood != null
            ? 'Aaaam! Sini suapin ${_draggingFood!.emoji}'
            : (room == PetRoomType.bathroom && st.soapLevel > 0.25
                ? 'Sekarang bilas pakai Shower 🚿!'
                : (room == PetRoomType.bedroom && st.isSleeping
                    ? 'Zzz... Energi ${st.energy.round()}%'
                    : null)));

    return Scaffold(
      backgroundColor: wp.floorColor,
      body: Stack(
        children: [
          // 1. Custom Illustrated Room Backdrop (adapts to Wallpaper + active Room!)
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _RoomBackdropPainter(
                  wallpaper: wp,
                  room: room,
                  isLampOff: isLampOff,
                  accent: accent,
                ),
              ),
            ),
          ),

          // 2. Bedroom Sleep Night Dimming Overlay (smooth crossfade!)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 450),
                color: isLampOff
                    ? const Color(0xFF05081A).withOpacity(
                        room == PetRoomType.bedroom ? 0.56 : 0.30,
                      )
                    : Colors.transparent,
              ),
            ),
          ),

          // 3. Main Vertical Layout: Pou HUD -> Interactive Stage -> Room Tray -> Room Switcher
          SafeArea(
            child: Column(
              children: [
                // --- TOP ROW: Back | Coins ♪ | Level | Settings ---
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Row(
                    children: [
                      _GlassRoundBtn(
                        icon: Icons.arrow_back_ios_new_rounded,
                        size: 38,
                        onTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 8),
                      // Gold Music Notes Coin Pill (Pou iconic coin counter!)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.42),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: const Color(0xFFFACC15).withOpacity(0.8),
                            width: 1.4,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 19,
                              height: 19,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFACC15),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                '♪',
                                style: TextStyle(
                                  color: Color(0xFF111111),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${st.notes}',
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      // Name & Level Pill with EXP progress
                      GestureDetector(
                        onTap: () => _openPetSettingsSheet(pet, theme),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.42),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                st.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'Lv.${st.level}',
                                  style: const TextStyle(
                                    color: Color(0xFF111111),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _GlassRoundBtn(
                        icon: Icons.settings_rounded,
                        size: 38,
                        onTap: () => _openPetSettingsSheet(pet, theme),
                      ),
                    ],
                  ),
                ),

                // --- 4 ICONIC POU CIRCULAR STATUS METERS (Tap any meter to jump straight to that room!) ---
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _PouStatusRing(
                        emoji: '🍔',
                        label: 'Lapar',
                        percent: st.hunger,
                        active: room == PetRoomType.kitchen,
                        onTap: () => _goToRoom(PetRoomType.kitchen),
                      ),
                      _PouStatusRing(
                        emoji: '🧼',
                        label: 'Bersih',
                        percent: st.cleanliness,
                        active: room == PetRoomType.bathroom,
                        badge: st.poopCount > 0 ? '${st.poopCount}' : null,
                        onTap: () => _goToRoom(PetRoomType.bathroom),
                      ),
                      _PouStatusRing(
                        emoji: '⚡',
                        label: 'Energi',
                        percent: st.energy,
                        active: room == PetRoomType.bedroom,
                        onTap: () => _goToRoom(PetRoomType.bedroom),
                      ),
                      _PouStatusRing(
                        emoji: '😊',
                        label: 'Bahagia',
                        percent: st.mood,
                        active: room == PetRoomType.gameRoom,
                        onTap: () => _goToRoom(PetRoomType.gameRoom),
                      ),
                      if (st.health < 82)
                        _PouStatusRing(
                          emoji: '❤️',
                          label: 'Sehat',
                          percent: st.health,
                          active: room == PetRoomType.shopLab,
                          onTap: () {
                            setState(() => _shopTab = 1);
                            _goToRoom(PetRoomType.shopLab);
                          },
                        ),
                    ],
                  ),
                ),

                // --- OPTIONAL SLIM NOW-PLAYING MUSIC BAR (control music while playing Pou!) ---
                if (songTitle != null && songTitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.36),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isPlaying
                                ? Icons.graphic_eq_rounded
                                : Icons.music_note_rounded,
                            size: 14,
                            color: accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '$songTitle • +5 ♪/mnt',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              context.read<PlayerProvider>().togglePlayPause();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Icon(
                                isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              context.read<PlayerProvider>().playNext();
                            },
                            child: const Icon(
                              Icons.skip_next_rounded,
                              color: Colors.white70,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // --- CENTER INTERACTIVE PET STAGE ---
                Expanded(
                  flex: isShopRoom ? 4 : 6,
                  child: LayoutBuilder(
                    builder: (context, stageConstraints) {
                      final sw = stageConstraints.maxWidth;
                      final sh = stageConstraints.maxHeight;
                      return Stack(
                        key: _stageKey,
                        clipBehavior: Clip.none,
                        children: [
                          // Hanging Interactive Bedroom Lamp (tap lamp to toggle sleep!)
                          if (room == PetRoomType.bedroom)
                            Positioned(
                              top: 0,
                              left: sw * 0.5 - 42,
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  pet.toggleSleepLamp();
                                },
                                child: SizedBox(
                                  width: 84,
                                  height: 76,
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 3,
                                        height: 22,
                                        color: const Color(0xFF475569),
                                      ),
                                      Container(
                                        width: 58,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: isLampOff
                                              ? const Color(0xFF334155)
                                              : const Color(0xFFFDE047),
                                          borderRadius:
                                              const BorderRadius.vertical(
                                            top: Radius.circular(28),
                                            bottom: Radius.circular(6),
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF1E293B),
                                            width: 2,
                                          ),
                                          boxShadow: isLampOff
                                              ? null
                                              : [
                                                  BoxShadow(
                                                    color: const Color(0xFFFDE047)
                                                        .withOpacity(0.72),
                                                    blurRadius: 34,
                                                    spreadRadius: 8,
                                                  ),
                                                ],
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          isLampOff
                                              ? Icons.nights_stay_rounded
                                              : Icons.wb_sunny_rounded,
                                          size: 15,
                                          color: isLampOff
                                              ? const Color(0xFFC7D2FE)
                                              : const Color(0xFF854D0E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          // Cute tappable POOPS on Bathroom floor!
                          if (room == PetRoomType.bathroom && st.poopCount > 0)
                            for (int i = 0; i < st.poopCount; i++)
                              Positioned(
                                left: sw * (i == 0 ? 0.14 : (i == 1 ? 0.75 : 0.24)),
                                bottom: sh * (i == 2 ? 0.16 : 0.10),
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    pet.cleanOnePoop();
                                    _triggerSparkles();
                                  },
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          'Tap +4 ♪',
                                          style: TextStyle(
                                            color: Color(0xFFFDE047),
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      const Text(
                                        '💩',
                                        style: TextStyle(fontSize: 34),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                          // Center Living Interactive Pet!
                          Align(
                            alignment: Alignment(0, isShopRoom ? 0.25 : 0.34),
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                pet.patPet(isPlaying: isPlaying);
                              },
                              onPanUpdate: (d) {
                                final local = d.localPosition;
                                final half = petDisplaySize / 2;
                                setState(() {
                                  _lookAt = Offset(
                                    ((local.dx - half) / half).clamp(-1.0, 1.0),
                                    ((local.dy - half) / half).clamp(-1.0, 1.0),
                                  );
                                });
                              },
                              onPanEnd: (_) {
                                setState(() => _lookAt = Offset.zero);
                                pet.patPet(isPlaying: isPlaying);
                              },
                              child: AnimatedZunifyPet(
                                species: st.species,
                                accessory: st.equippedAccessory,
                                outfit: st.equippedOutfit,
                                mood: visualMood,
                                style: petStyle,
                                accentColor: accent,
                                brutalBorderColor: theme.brutalBorderColor,
                                isLightCanvas: !wp.isDark,
                                size: petDisplaySize,
                                lookAtOffset: _lookAt,
                                mouthOpenRatio: _mouthOpen,
                                isChewing: _isChewing,
                                isShakingNo: _isShakingNo,
                                dirtLevel: st.dirtLevel,
                                soapLevel: st.soapLevel,
                                showFlies: st.showFlies,
                                isSick: st.isSick,
                                isSleeping: st.isSleeping,
                                showBlanket: room == PetRoomType.bedroom,
                                showSparkles: _showSparkles,
                              ),
                            ),
                          ),

                          // Floating Speech Bubble right above Pet
                          if (bubble != null && bubble.isNotEmpty)
                            Positioned(
                              top: room == PetRoomType.bedroom ? 74 : 14,
                              left: 24,
                              right: 24,
                              child: Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: Container(
                                    key: ValueKey<String>(bubble),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.95),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: const Color(0xFF1E293B),
                                        width: 1.8,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 10,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      bubble,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xFF111827),
                                        fontSize: 12.2,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          // Game Room: LIVE Bouncing Physics Ball!
                          if (room == PetRoomType.gameRoom)
                            Positioned(
                              left: _ballPos.dx * sw - 26,
                              top: _ballPos.dy * sh - 26,
                              child: GestureDetector(
                                onPanStart: (d) {
                                  _draggingBall = true;
                                  _lastBallDragPos = d.globalPosition;
                                },
                                onPanUpdate: (d) {
                                  final delta = d.globalPosition - _lastBallDragPos;
                                  _lastBallDragPos = d.globalPosition;
                                  setState(() {
                                    _ballPos = Offset(
                                      (_ballPos.dx + delta.dx / sw).clamp(0.08, 0.92),
                                      (_ballPos.dy + delta.dy / sh).clamp(0.10, 0.84),
                                    );
                                    _ballVel = Offset(
                                      (delta.dx / sw) * 28.0,
                                      (delta.dy / sh) * 28.0,
                                    );
                                    _lookAt = Offset(
                                      ((_ballPos.dx - 0.5) * 2.2).clamp(-1.0, 1.0),
                                      ((_ballPos.dy - 0.55) * 2.2).clamp(-1.0, 1.0),
                                    );
                                  });
                                },
                                onPanEnd: (d) {
                                  _draggingBall = false;
                                  final v = d.velocity.pixelsPerSecond;
                                  _ballVel = Offset(
                                    (v.dx / sw).clamp(-2.8, 2.8),
                                    (v.dy / sh).clamp(-2.8, 2.0),
                                  );
                                  HapticFeedback.lightImpact();
                                  pet.onBallPlayed();
                                },
                                onTap: () {
                                  _ballVel = Offset(
                                    (_ballPos.dx < 0.5 ? 0.95 : -0.95),
                                    -1.35,
                                  );
                                  HapticFeedback.lightImpact();
                                  pet.onBallPlayed();
                                },
                                child: Transform.rotate(
                                  angle: _ballAngle,
                                  child: Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.28),
                                          blurRadius: 8,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      '⚽',
                                      style: TextStyle(fontSize: 42),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          // Bathroom Active Shower Water Spray + Soap Floating under Finger!
                          if (room == PetRoomType.bathroom &&
                              _activeBathTool == 'shower')
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _ShowerSprayPainter(
                                    origin: _bathToolLocal,
                                    phase: _showerAnimPhase,
                                  ),
                                ),
                              ),
                            ),
                          if (room == PetRoomType.bathroom &&
                              _activeBathTool != null)
                            Positioned(
                              left: _bathToolLocal.dx - 30,
                              top: _bathToolLocal.dy - 30,
                              child: IgnorePointer(
                                child: Text(
                                  _activeBathTool == 'soap' ? '🧼' : '🚿',
                                  style: const TextStyle(
                                    fontSize: 52,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black38,
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),

                // --- ROOM-SPECIFIC INTERACTIVE BOTTOM TRAY ---
                if (room == PetRoomType.kitchen)
                  _buildKitchenTray(pet, accent),
                if (room == PetRoomType.bathroom)
                  _buildBathroomTray(pet, accent),
                if (room == PetRoomType.bedroom)
                  _buildBedroomTray(pet, accent),
                if (room == PetRoomType.gameRoom)
                  _buildGameRoomTray(pet, accent),
                if (room == PetRoomType.shopLab)
                  Expanded(
                    flex: 6,
                    child: _buildShopLabPanel(pet, accent),
                  ),

                // --- ICONIC POU BOTTOM ROOM SWITCHER (<  Dapur  >) ---
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.54),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white24, width: 1.1),
                    ),
                    child: Row(
                      children: [
                        _RoomArrowBtn(
                          icon: Icons.chevron_left_rounded,
                          onTap: () => _stepRoom(-1),
                        ),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(room.icon, color: accent, size: 17),
                                  const SizedBox(width: 6),
                                  Text(
                                    room.label,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(
                                  PetRoomType.values.length,
                                  (i) => GestureDetector(
                                    onTap: () =>
                                        _goToRoom(PetRoomType.values[i]),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 3.5,
                                      ),
                                      width: i == _roomIndex ? 20 : 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: i == _roomIndex
                                            ? accent
                                            : Colors.white38,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _RoomArrowBtn(
                          icon: Icons.chevron_right_rounded,
                          onTap: () => _stepRoom(1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 4. Floating Dragged Food Icon directly under player's finger!
          if (_draggingFood != null && _dragPointerGlobal != null)
            Positioned(
              left: _dragPointerGlobal!.dx - 32,
              top: _dragPointerGlobal!.dy - 44,
              child: IgnorePointer(
                child: Transform.scale(
                  scale: 1.0 + _mouthOpen * 0.25,
                  child: Text(
                    _draggingFood!.emoji,
                    style: const TextStyle(
                      fontSize: 54,
                      shadows: [
                        Shadow(
                          color: Colors.black45,
                          blurRadius: 12,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ROOM 1: KITCHEN TRAY (Drag food straight into pet's mouth!)
  // ===========================================================================
  Widget _buildKitchenTray(PetProvider pet, Color accent) {
    final st = pet.state;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.46),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text(
                '🧊 Kulkas — Seret makanan ke mulut!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11.4,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  setState(() => _shopTab = 0);
                  _goToRoom(PetRoomType.shopLab);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    '+ Beli 🛒',
                    style: TextStyle(
                      color: Color(0xFF111111),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: PetFoodItem.catalog.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final item = PetFoodItem.catalog[i];
                final qty = st.foodCount(item.id);
                final hasStock = qty > 0;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (!hasStock) {
                      pet.buyFood(item);
                    } else {
                      final res = pet.feedFoodItem(item);
                      if (res == 'fed') _triggerChew();
                      if (res == 'full') _triggerShakeNo();
                    }
                  },
                  onPanStart: hasStock
                      ? (d) {
                          HapticFeedback.selectionClick();
                          _draggingFood = item;
                          _updateFoodDrag(d.globalPosition);
                        }
                      : null,
                  onPanUpdate: hasStock
                      ? (d) => _updateFoodDrag(d.globalPosition)
                      : null,
                  onPanEnd: hasStock ? (_) => _endFoodDrag() : null,
                  onPanCancel: hasStock ? _endFoodDrag : null,
                  child: Container(
                    width: 68,
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                    decoration: BoxDecoration(
                      color: hasStock
                          ? Colors.white.withOpacity(0.16)
                          : Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hasStock
                            ? item.tint.withOpacity(0.75)
                            : Colors.white24,
                        width: hasStock ? 1.4 : 0.8,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Opacity(
                              opacity: hasStock ? 1.0 : 0.42,
                              child: Text(
                                item.emoji,
                                style: const TextStyle(fontSize: 28),
                              ),
                            ),
                            Positioned(
                              right: -10,
                              top: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: hasStock
                                      ? const Color(0xFF22C55E)
                                      : const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  hasStock ? '×$qty' : '♪${item.costNotes}',
                                  style: const TextStyle(
                                    color: Color(0xFF111111),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label.split(' ').first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ROOM 2: BATHROOM TRAY (Drag Soap Sponge & Shower Head!)
  // ===========================================================================
  Widget _buildBathroomTray(PetProvider pet, Color accent) {
    final st = pet.state;
    final soapPct = (st.soapLevel * 100).round();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.46),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            st.soapLevel >= 0.30
                ? 'Busa $soapPct% • Tahan & seret 🚿 Shower di atas ${st.name} untuk bilas!'
                : 'Tahan & gosok 🧼 Sabun ke badan ${st.name} sampai berbusa!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.4,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onPanStart: (d) =>
                      _updateBathToolDrag('soap', d.globalPosition, Offset.zero),
                  onPanUpdate: (d) =>
                      _updateBathToolDrag('soap', d.globalPosition, d.delta),
                  onPanEnd: (_) => _endBathToolDrag(),
                  onPanCancel: _endBathToolDrag,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    pet.scrubWithSoap(0.24);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _activeBathTool == 'soap'
                          ? const Color(0xFFF472B6).withOpacity(0.38)
                          : Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFF472B6).withOpacity(0.8),
                        width: 1.5,
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('🧼', style: TextStyle(fontSize: 26)),
                        SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sabun Busa',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Seret & gosok',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onPanStart: (d) =>
                      _updateBathToolDrag('shower', d.globalPosition, Offset.zero),
                  onPanUpdate: (d) =>
                      _updateBathToolDrag('shower', d.globalPosition, d.delta),
                  onPanEnd: (_) => _endBathToolDrag(),
                  onPanCancel: _endBathToolDrag,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    final done = pet.rinseWithShower(0.36);
                    if (done) _triggerSparkles();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _activeBathTool == 'shower'
                          ? const Color(0xFF38BDF8).withOpacity(0.38)
                          : Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF38BDF8).withOpacity(0.85),
                        width: 1.5,
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('🚿', style: TextStyle(fontSize: 26)),
                        SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Shower Air',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Tahan di atas',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ROOM 3: BEDROOM TRAY (Lamp Sleep Switch + Closet shortcut)
  // ===========================================================================
  Widget _buildBedroomTray(PetProvider pet, Color accent) {
    final sleeping = pet.state.isSleeping;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.48),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.mediumImpact();
                pet.toggleSleepLamp();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: sleeping
                      ? const Color(0xFFFDE047)
                      : const Color(0xFF312E81),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: sleeping
                        ? const Color(0xFFCA8A04)
                        : const Color(0xFF818CF8),
                    width: 1.6,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      sleeping
                          ? Icons.wb_sunny_rounded
                          : Icons.nights_stay_rounded,
                      color: sleeping ? const Color(0xFF111111) : Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      sleeping ? 'Nyalakan Lampu' : 'Matikan Lampu (Tidur)',
                      style: TextStyle(
                        color: sleeping ? const Color(0xFF111111) : Colors.white,
                        fontSize: 12.8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: GestureDetector(
              onTap: () {
                setState(() => _shopTab = 2);
                _goToRoom(PetRoomType.shopLab);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accent.withOpacity(0.7)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('👕', style: TextStyle(fontSize: 18)),
                    SizedBox(width: 6),
                    Text(
                      'Lemari',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ROOM 4: GAME ROOM TRAY (3 Classic Pou Mini-Games!)
  // ===========================================================================
  Widget _buildGameRoomTray(PetProvider pet, Color accent) {
    final st = pet.state;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.48),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '⚽ Lempar bola di atas • atau pilih Mini Game dapat ♪!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _MiniGameLaunchCard(
                emoji: '🍔',
                title: 'Food Drop',
                best: 'Best: ${st.highScoreFoodDrop}',
                color: const Color(0xFFF59E0B),
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FoodDropGameScreen()),
                  );
                },
              ),
              const SizedBox(width: 8),
              _MiniGameLaunchCard(
                emoji: '☁️',
                title: 'Sky Jump',
                best: 'Best: ${st.highScoreSkyJump}m',
                color: const Color(0xFF38BDF8),
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SkyJumpGameScreen()),
                  );
                },
              ),
              const SizedBox(width: 8),
              _MiniGameLaunchCard(
                emoji: '🎵',
                title: 'Memory Beat',
                best: 'Best: ${st.highScoreMemoryBeat}',
                color: const Color(0xFFA78BFA),
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const MemoryBeatGameScreen()),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ROOM 5: SHOP & LAB PANEL (Foods, Potions, Outfits, Accessories, Wallpapers, Species)
  // ===========================================================================
  Widget _buildShopLabPanel(PetProvider pet, Color accent) {
    final st = pet.state;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1320).withOpacity(0.90),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _ShopTabBtn(
                label: 'Makanan',
                active: _shopTab == 0,
                accent: accent,
                onTap: () => setState(() => _shopTab = 0),
              ),
              const SizedBox(width: 6),
              _ShopTabBtn(
                label: 'Ramuan',
                active: _shopTab == 1,
                accent: accent,
                onTap: () => setState(() => _shopTab = 1),
              ),
              const SizedBox(width: 6),
              _ShopTabBtn(
                label: 'Fashion',
                active: _shopTab == 2,
                accent: accent,
                onTap: () => setState(() => _shopTab = 2),
              ),
              const SizedBox(width: 6),
              _ShopTabBtn(
                label: 'Ruang',
                active: _shopTab == 3,
                accent: accent,
                onTap: () => setState(() => _shopTab = 3),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: switch (_shopTab) {
              0 => GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: PetFoodItem.catalog.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.92,
                  ),
                  itemBuilder: (_, i) {
                    final item = PetFoodItem.catalog[i];
                    final qty = st.foodCount(item.id);
                    final canBuy = st.notes >= item.costNotes;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        pet.buyFood(item);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: canBuy
                                ? item.tint.withOpacity(0.55)
                                : Colors.white12,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(item.emoji, style: const TextStyle(fontSize: 28)),
                            Text(
                              item.label.split(' ').first,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '+${item.hungerGain.round()}🍔 • ×$qty',
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 9.2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: canBuy
                                    ? const Color(0xFFFACC15)
                                    : Colors.white12,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '♪ ${item.costNotes}',
                                style: TextStyle(
                                  color: canBuy
                                      ? const Color(0xFF111111)
                                      : Colors.white54,
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              1 => ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: PetPotion.catalog.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final po = PetPotion.catalog[i];
                    final canBuy = st.notes >= po.costNotes;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        if (pet.buyAndUsePotion(po)) {
                          _triggerSparkles();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: po.color.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: po.color.withOpacity(0.55)),
                        ),
                        child: Row(
                          children: [
                            Text(po.emoji, style: const TextStyle(fontSize: 30)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    po.label,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    po.subtitle,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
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
                                color: canBuy ? po.color : Colors.white12,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '♪ ${po.costNotes}',
                                style: TextStyle(
                                  color: canBuy
                                      ? const Color(0xFF111111)
                                      : Colors.white54,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              2 => ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    const Text(
                      '👕 Baju & Outfit',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: PetOutfit.values.map((o) {
                        final unlocked = st.isOutfitUnlocked(o);
                        final equipped = st.equippedOutfit == o;
                        return _ShopChip(
                          label: o.label,
                          status: equipped
                              ? 'Dipakai ✓'
                              : (unlocked ? 'Pakai' : '♪ ${o.costNotes}'),
                          color: o.primaryColor,
                          equipped: equipped,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            pet.unlockOrEquipOutfit(o);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '🎧 Aksesoris Kepala & Wajah',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: PetAccessory.values.map((a) {
                        final unlocked = st.isAccessoryUnlocked(a);
                        final equipped = st.equippedAccessory == a;
                        return _ShopChip(
                          label: a.label,
                          status: equipped
                              ? 'Dipakai ✓'
                              : (unlocked ? 'Pakai' : '♪ ${a.costNotes}'),
                          color: accent,
                          equipped: equipped,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            pet.unlockOrEquipAccessory(a);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              _ => ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    const Text(
                      '🏠 Wallpaper Ruangan',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: PetWallpaper.values.map((w) {
                        final unlocked = st.isWallpaperUnlocked(w);
                        final equipped = st.equippedWallpaper == w;
                        return _ShopChip(
                          label: w.label,
                          status: equipped
                              ? 'Dipakai ✓'
                              : (unlocked ? 'Pakai' : '♪ ${w.costNotes}'),
                          color: w.trimColor,
                          equipped: equipped,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            pet.unlockOrEquipWallpaper(w);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '🐾 Ganti Karakter Hewan (Gratis)',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: PetSpecies.values.map((sp) {
                        final selected = st.species == sp;
                        return _ShopChip(
                          label: '${sp.defaultName} (${sp.speciesLabel})',
                          status: selected ? 'Aktif ✓' : 'Pilih',
                          color: sp.accentMarkColor,
                          equipped: selected,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            pet.setSpecies(sp);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
            },
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// POU CIRCULAR RADIAL STATUS RING WIDGET
// =============================================================================
class _PouStatusRing extends StatelessWidget {
  final String emoji;
  final String label;
  final double percent;
  final bool active;
  final String? badge;
  final VoidCallback onTap;

  const _PouStatusRing({
    required this.emoji,
    required this.label,
    required this.percent,
    required this.active,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final val = (percent / 100.0).clamp(0.0, 1.0);
    final ringColor = percent >= 60
        ? const Color(0xFF4ADE80)
        : (percent >= 35
            ? const Color(0xFFFACC15)
            : const Color(0xFFFF5252));

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(active ? 0.62 : 0.40),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: CircularProgressIndicator(
                    value: val,
                    strokeWidth: active ? 4.4 : 3.6,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation<Color>(ringColor),
                  ),
                ),
              ),
              Text(emoji, style: const TextStyle(fontSize: 19)),
              if (badge != null)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF4444),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${percent.round()}%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9.8,
              fontWeight: FontWeight.w900,
              shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassRoundBtn extends StatelessWidget {
  final IconData icon;
  final double size;
  final VoidCallback onTap;
  const _GlassRoundBtn({
    required this.icon,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.42),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: Colors.white, size: 19),
      ),
    );
  }
}

class _RoomArrowBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoomArrowBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.14),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(icon, color: Colors.white, size: 28),
      ),
    );
  }
}

class _MiniGameLaunchCard extends StatelessWidget {
  final String emoji;
  final String title;
  final String best;
  final Color color;
  final VoidCallback onTap;

  const _MiniGameLaunchCard({
    required this.emoji,
    required this.title,
    required this.best,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.20),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.8), width: 1.4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 25)),
              const SizedBox(height: 3),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                best,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 9.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShopTabBtn extends StatelessWidget {
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _ShopTabBtn({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: active ? accent : Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(99),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? const Color(0xFF111111) : Colors.white70,
              fontSize: 11.2,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShopChip extends StatelessWidget {
  final String label;
  final String status;
  final Color color;
  final bool equipped;
  final VoidCallback onTap;

  const _ShopChip({
    required this.label,
    required this.status,
    required this.color,
    required this.equipped,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: equipped
              ? color.withOpacity(0.32)
              : Colors.white.withOpacity(0.09),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: equipped ? color : Colors.white24,
            width: equipped ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              status,
              style: TextStyle(
                color: equipped ? const Color(0xFFFDE047) : Colors.white70,
                fontSize: 10.2,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTER: ILLUSTRATED 5-ROOM BACKDROPS + SHOWER WATER SPRAY
// =============================================================================
class _RoomBackdropPainter extends CustomPainter {
  final PetWallpaper wallpaper;
  final PetRoomType room;
  final bool isLampOff;
  final Color accent;

  const _RoomBackdropPainter({
    required this.wallpaper,
    required this.room,
    required this.isLampOff,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final floorY = room == PetRoomType.shopLab ? h * 0.44 : h * 0.61;

    // 1. Wall gradient (slightly room-tinted for distinct cozy Pou feel!)
    final Color topCol;
    final Color botCol;
    if (room == PetRoomType.bathroom) {
      topCol = Color.lerp(wallpaper.wallTop, const Color(0xFFBAE6FD), 0.42)!;
      botCol = Color.lerp(wallpaper.wallBottom, const Color(0xFFE0F2FE), 0.42)!;
    } else if (room == PetRoomType.kitchen) {
      topCol = Color.lerp(wallpaper.wallTop, const Color(0xFFFDE68A), 0.22)!;
      botCol = Color.lerp(wallpaper.wallBottom, const Color(0xFFFEF3C7), 0.22)!;
    } else if (room == PetRoomType.gameRoom) {
      topCol = Color.lerp(wallpaper.wallTop, accent, 0.16)!;
      botCol = wallpaper.wallBottom;
    } else {
      topCol = wallpaper.wallTop;
      botCol = wallpaper.wallBottom;
    }

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, floorY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topCol, botCol],
        ).createShader(Rect.fromLTWH(0, 0, w, floorY)),
    );

    // 2. Subtle wallpaper pattern
    if (room == PetRoomType.bathroom) {
      // Glossy ceramic bathroom tile grid!
      final tilePaint = Paint()
        ..color = Colors.white.withOpacity(wallpaper.isDark ? 0.08 : 0.35)
        ..strokeWidth = 1.2;
      const step = 40.0;
      for (double x = 0; x < w; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, floorY), tilePaint);
      }
      for (double y = 0; y < floorY; y += step) {
        canvas.drawLine(Offset(0, y), Offset(w, y), tilePaint);
      }
    } else {
      // Soft vertical cozy wallpaper stripes
      final stripe = Paint()
        ..color = (wallpaper.isDark ? Colors.white : Colors.black)
            .withOpacity(0.035);
      for (double x = 0; x < w; x += 48) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 22, floorY), stripe);
      }
    }

    // 3. Framed Window showing outdoor sky / starry night!
    if (room != PetRoomType.shopLab) {
      final winRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, floorY * 0.56), width: w * 0.42, height: floorY * 0.34),
        const Radius.circular(18),
      );
      canvas.drawRRect(
        winRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: (isLampOff || wallpaper == PetWallpaper.starryNight)
                ? const [Color(0xFF0F172A), Color(0xFF312E81)]
                : const [Color(0xFF38BDF8), Color(0xFFE0F2FE)],
          ).createShader(winRect.outerRect),
      );
      if (isLampOff || wallpaper == PetWallpaper.starryNight) {
        // Twinkling moon & stars in bedroom window!
        canvas.drawCircle(
          Offset(winRect.left + winRect.width * 0.72, winRect.top + winRect.height * 0.30),
          14,
          Paint()..color = const Color(0xFFFEF08A),
        );
        for (final st in const [(0.22, 0.25), (0.42, 0.42), (0.30, 0.68), (0.62, 0.62)]) {
          canvas.drawCircle(
            Offset(winRect.left + winRect.width * st.$1, winRect.top + winRect.height * st.$2),
            2.2,
            Paint()..color = Colors.white,
          );
        }
      } else {
        // Fluffy daytime clouds
        final cloud = Paint()..color = Colors.white.withOpacity(0.85);
        canvas.drawCircle(Offset(winRect.left + winRect.width * 0.30, winRect.top + winRect.height * 0.45), 14, cloud);
        canvas.drawCircle(Offset(winRect.left + winRect.width * 0.40, winRect.top + winRect.height * 0.42), 18, cloud);
        canvas.drawCircle(Offset(winRect.left + winRect.width * 0.52, winRect.top + winRect.height * 0.46), 13, cloud);
      }
      // Crisp window muntin bars & frame
      final framePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white.withOpacity(wallpaper.isDark ? 0.35 : 0.90);
      canvas.drawRRect(winRect, framePaint);
      canvas.drawLine(
        Offset(winRect.center.dx, winRect.top),
        Offset(winRect.center.dx, winRect.bottom),
        framePaint..strokeWidth = 3.5,
      );
      canvas.drawLine(
        Offset(winRect.left, winRect.center.dy),
        Offset(winRect.right, winRect.center.dy),
        framePaint,
      );
    }

    // 4. Baseboard Trim + Warm Floor / Countertop
    canvas.drawRect(
      Rect.fromLTWH(0, floorY, w, h - floorY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            room == PetRoomType.bathroom
                ? const Color(0xFF7DD3FC)
                : wallpaper.floorColor,
            Color.lerp(
              room == PetRoomType.bathroom
                  ? const Color(0xFF0284C7)
                  : wallpaper.floorColor,
              Colors.black,
              0.30,
            )!,
          ],
        ).createShader(Rect.fromLTWH(0, floorY, w, h - floorY)),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, floorY - 8, w, 12),
      Paint()..color = wallpaper.trimColor,
    );

    // 5. Cozy floor rug in Game Room / Bedroom
    if (room == PetRoomType.gameRoom || room == PetRoomType.bedroom) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.5, floorY + 56), width: w * 0.68, height: 68),
        Paint()..color = accent.withOpacity(0.28),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.5, floorY + 56), width: w * 0.52, height: 48),
        Paint()..color = Colors.white.withOpacity(0.16),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RoomBackdropPainter oldDelegate) =>
      oldDelegate.wallpaper != wallpaper ||
      oldDelegate.room != room ||
      oldDelegate.isLampOff != isLampOff ||
      oldDelegate.accent != accent;
}

class _ShowerSprayPainter extends CustomPainter {
  final Offset origin;
  final double phase;

  const _ShowerSprayPainter({required this.origin, required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final dropPaint = Paint()
      ..color = const Color(0xFF7DD3FC).withOpacity(0.88)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    for (int col = -3; col <= 3; col++) {
      for (int row = 0; row < 6; row++) {
        final p = (phase + row / 6.0 + (col.abs() * 0.08)) % 1.0;
        final x = origin.dx + col * (6.0 + p * 12.0);
        final y = origin.dy + 16.0 + p * 230.0;
        canvas.drawLine(
          Offset(x, y),
          Offset(x + col * 1.4, y + 14.0),
          dropPaint..color = const Color(0xFFBAE6FD).withOpacity((1.0 - p * 0.55) * 0.9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ShowerSprayPainter oldDelegate) =>
      oldDelegate.origin != origin || oldDelegate.phase != phase;
}
