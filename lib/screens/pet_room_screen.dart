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
import '../widgets/pet_item_painters.dart';
import '../widgets/pet_room_backdrops.dart';
import '../widgets/zunify_pet_painter.dart';
import 'pet_minigames_screen.dart';

/// Full-Screen 5-Room **Pou-Style Interactive Pet House** for Zunify v3.0.0:
/// 1. Dapur (Kitchen): 12 vector foods, conflict-free vertical drag straight into pet's opening mouth!
/// 2. Kamar Mandi (Bathroom): Bubbly pink soap bar scrub + chrome shower rinse + cute tappable poops!
/// 3. Kamar Tidur (Bedroom): Hanging ceiling lamp toggle + starry night moonbeam + live Energy recovery!
/// 4. Ruang Main (Game Room): 60fps 3D soccer ball w/ pet head-bounce juggle combo + 4 arcade mini-games!
/// 5. Toko & Lab (Shop & Lab): Buy ×1/×3 foods, 4 glowing potions, outfits, accessories, wallpapers & species!
///
/// Back navigation is rock-solid: `_roomHistory` + `PopScope` ensures tapping Back / Android gesture
/// inside Shop, Closet, or Lab cleanly returns to the room you came from, then exits Pet House cleanly.
class PetRoomScreen extends StatefulWidget {
  final PetRoomType initialRoom;

  const PetRoomScreen({super.key, this.initialRoom = PetRoomType.kitchen});

  @override
  State<PetRoomScreen> createState() => _PetRoomScreenState();
}

class _PetRoomScreenState extends State<PetRoomScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final math.Random _rng = math.Random();
  late int _roomIndex;
  PetRoomType _lastNonShopRoom = PetRoomType.kitchen;
  final List<PetRoomType> _roomHistory = [];
  int _shopTab = 0; // 0: Makanan, 1: Ramuan, 2: Fashion, 3: Ruang & Hewan
  int _buyQty = 1; // 1 or 3 batch buy inside Shop -> Makanan

  // Smooth ambient backdrop loop (pauses cleanly when backgrounded)
  late final AnimationController _ambientCtrl;

  // Live interactive states for center-stage Pet
  Offset _lookAt = Offset.zero;
  double _mouthOpen = 0.0;
  bool _isChewing = false;
  bool _isShakingNo = false;
  bool _showSparkles = false;
  double _squashImpulse = 0.0; // 0..1 spring squash-and-stretch on interaction!
  Timer? _chewTimer;
  Timer? _shakeTimer;
  Timer? _sparkleTimer;

  // Live 60fps floating burst particles (hearts, crumbs, bubbles, stars, coins, popups!)
  final List<PouParticle> _particles = [];
  final GlobalKey _stageKey = GlobalKey();
  final GlobalKey _rootKey = GlobalKey();

  // Kitchen drag-and-drop food state (uses vertical drag so horizontal fridge scroll NEVER locks!)
  PetFoodItem? _draggingFood;
  Offset? _dragPointerGlobal;

  // Bathroom interactive tool state ('soap' | 'shower' | null)
  // `_armedBathTool` lets user tap once to equip tool & rub directly on pet!
  String? _activeBathTool;
  String? _armedBathTool;
  Offset _bathToolLocal = Offset.zero;
  double _showerAnimPhase = 0.0;
  double _scrubHapticAccum = 0.0;
  double _bathParticleAccum = 0.0;

  // Game Room 60fps bouncing physics ball state + Pet head-juggle counter!
  late final Ticker _fxTicker;
  Duration _lastTick = Duration.zero;
  Offset _ballPos = const Offset(0.22, 0.68);
  Offset _ballVel = const Offset(0.35, -0.55);
  double _ballAngle = 0.0;
  bool _draggingBall = false;
  Offset _lastBallDragPos = Offset.zero;
  double _ballHitCooldown = 0.0;
  int _juggleCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _roomIndex = widget.initialRoom.index;
    if (widget.initialRoom != PetRoomType.shopLab) {
      _lastNonShopRoom = widget.initialRoom;
    }
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _fxTicker = createTicker(_onFxTick);
    _syncFxTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_ambientCtrl.isAnimating) _ambientCtrl.repeat();
      _syncFxTicker();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _ambientCtrl.stop();
      if (_fxTicker.isActive) _fxTicker.stop();
    }
  }

  PetRoomType get _currentRoom => PetRoomType.values[_roomIndex];

  void _goToRoom(PetRoomType room, {bool pushHistory = false}) {
    if (_roomIndex == room.index) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (pushHistory ||
          (room == PetRoomType.shopLab && _currentRoom != PetRoomType.shopLab)) {
        if (_roomHistory.isEmpty || _roomHistory.last != _currentRoom) {
          _roomHistory.add(_currentRoom);
        }
      } else if (room != PetRoomType.shopLab) {
        _roomHistory.clear();
      }
      if (room != PetRoomType.shopLab) {
        _lastNonShopRoom = room;
      }
      _roomIndex = room.index;
      _draggingFood = null;
      _dragPointerGlobal = null;
      _activeBathTool = null;
      _armedBathTool = null;
      _mouthOpen = 0.0;
      _lookAt = Offset.zero;
    });
    _syncFxTicker();
  }

  void _openShopShortcut({required int tab}) {
    HapticFeedback.selectionClick();
    setState(() => _shopTab = tab);
    if (_currentRoom != PetRoomType.shopLab) {
      _goToRoom(PetRoomType.shopLab, pushHistory: true);
    }
  }

  void _returnFromShop() {
    HapticFeedback.selectionClick();
    final target =
        _roomHistory.isNotEmpty ? _roomHistory.removeLast() : _lastNonShopRoom;
    setState(() {
      _roomIndex = target.index;
      _draggingFood = null;
      _dragPointerGlobal = null;
      _activeBathTool = null;
      _armedBathTool = null;
      _mouthOpen = 0.0;
      _lookAt = Offset.zero;
    });
    _syncFxTicker();
  }

  void _handleBack() {
    if (_draggingFood != null ||
        _activeBathTool != null ||
        _armedBathTool != null) {
      setState(() {
        _draggingFood = null;
        _dragPointerGlobal = null;
        _activeBathTool = null;
        _armedBathTool = null;
        _mouthOpen = 0.0;
        _lookAt = Offset.zero;
      });
      _syncFxTicker();
      return;
    }
    if (_roomHistory.isNotEmpty) {
      _returnFromShop();
      return;
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    Navigator.of(context, rootNavigator: true).maybePop();
  }

  void _stepRoom(int delta) {
    final len = PetRoomType.values.length;
    final next = (_roomIndex + delta + len) % len;
    _goToRoom(PetRoomType.values[next]);
  }

  void _syncFxTicker() {
    final needed = _currentRoom == PetRoomType.gameRoom ||
        _activeBathTool == 'shower' ||
        _particles.isNotEmpty ||
        _squashImpulse > 0.005;
    if (needed) {
      if (!_fxTicker.isActive) {
        _lastTick = Duration.zero;
        _fxTicker.start();
      }
    } else {
      if (_fxTicker.isActive) _fxTicker.stop();
    }
  }

  Offset _petStageCenter() {
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return const Offset(180, 180);
    final sz = box.size;
    final yFactor = _currentRoom == PetRoomType.shopLab ? 0.56 : 0.62;
    return Offset(sz.width * 0.5, sz.height * yFactor);
  }

  void _triggerBounce([double amount = 1.0]) {
    _squashImpulse = math.max(_squashImpulse, amount.clamp(0.0, 1.3));
    _syncFxTicker();
  }

  void _spawnHearts({int count = 6}) {
    final c = _petStageCenter();
    const cols = [Color(0xFFFF4D6D), Color(0xFFF472B6), Color(0xFFFF8FA3)];
    for (int i = 0; i < count; i++) {
      _particles.add(PouParticle(
        x: c.dx + (_rng.nextDouble() - 0.5) * 90,
        y: c.dy - 20 + (_rng.nextDouble() - 0.5) * 40,
        vx: (_rng.nextDouble() - 0.5) * 70,
        vy: -75 - _rng.nextDouble() * 80,
        size: 11 + _rng.nextDouble() * 8,
        decay: 0.9 + _rng.nextDouble() * 0.45,
        color: cols[i % cols.length],
        kind: PouParticleKind.heart,
      ));
    }
    _syncFxTicker();
  }

  void _spawnStars({Offset? origin, int count = 10, Color? color}) {
    final c = origin ?? _petStageCenter();
    const cols = [Color(0xFFFACC15), Color(0xFF38BDF8), Color(0xFF4ADE80), Color(0xFFF472B6)];
    for (int i = 0; i < count; i++) {
      final a = (i / count) * math.pi * 2 + _rng.nextDouble() * 0.4;
      final spd = 65 + _rng.nextDouble() * 115;
      _particles.add(PouParticle(
        x: c.dx,
        y: c.dy - 10,
        vx: math.cos(a) * spd,
        vy: math.sin(a) * spd - 35,
        size: 8 + _rng.nextDouble() * 7,
        decay: 1.05 + _rng.nextDouble() * 0.45,
        gravity: 110,
        vRot: (_rng.nextDouble() - 0.5) * 6,
        color: color ?? cols[i % cols.length],
        kind: PouParticleKind.star,
      ));
    }
    _syncFxTicker();
  }

  void _spawnCrumbs(Color tint, {String? label}) {
    final c = _petStageCenter() + const Offset(0, 6);
    for (int i = 0; i < 11; i++) {
      final a = -math.pi * 0.9 + _rng.nextDouble() * math.pi * 0.8;
      final spd = 55 + _rng.nextDouble() * 115;
      _particles.add(PouParticle(
        x: c.dx + (_rng.nextDouble() - 0.5) * 26,
        y: c.dy,
        vx: math.cos(a) * spd,
        vy: math.sin(a) * spd - 30,
        size: 6 + _rng.nextDouble() * 5,
        decay: 1.35 + _rng.nextDouble() * 0.45,
        gravity: 340,
        vRot: (_rng.nextDouble() - 0.5) * 10,
        color: i.isEven ? tint : const Color(0xFFFDE68A),
        kind: PouParticleKind.crumb,
      ));
    }
    if (label != null) {
      _spawnPopupText(label, const Color(0xFF4ADE80), origin: c + const Offset(0, -48));
    }
    _syncFxTicker();
  }

  void _spawnSoapBubbles(Offset localPos, {int count = 3}) {
    const rims = [Color(0xFFBAE6FD), Color(0xFFFBCFE8), Color(0xFFE9D5FF), Colors.white];
    for (int i = 0; i < count; i++) {
      _particles.add(PouParticle(
        x: localPos.dx + (_rng.nextDouble() - 0.5) * 34,
        y: localPos.dy + (_rng.nextDouble() - 0.5) * 24,
        vx: (_rng.nextDouble() - 0.5) * 48,
        vy: -50 - _rng.nextDouble() * 65,
        size: 6 + _rng.nextDouble() * 8,
        decay: 0.85 + _rng.nextDouble() * 0.4,
        color: rims[_rng.nextInt(rims.length)],
        kind: PouParticleKind.bubble,
      ));
    }
    _syncFxTicker();
  }

  void _spawnWaterSplashes(Offset localPos) {
    for (int i = 0; i < 3; i++) {
      _particles.add(PouParticle(
        x: localPos.dx + (_rng.nextDouble() - 0.5) * 76,
        y: localPos.dy + (_rng.nextDouble() - 0.5) * 22,
        vx: (_rng.nextDouble() - 0.5) * 110,
        vy: -55 - _rng.nextDouble() * 75,
        size: 6 + _rng.nextDouble() * 4,
        decay: 1.8,
        gravity: 380,
        color: const Color(0xFFBAE6FD),
        kind: PouParticleKind.splash,
      ));
    }
    _syncFxTicker();
  }

  void _spawnCoins({Offset? origin, int count = 6, String? label}) {
    final c = origin ?? _petStageCenter();
    for (int i = 0; i < count; i++) {
      final a = -math.pi * 0.85 + _rng.nextDouble() * math.pi * 0.7;
      final spd = 70 + _rng.nextDouble() * 90;
      _particles.add(PouParticle(
        x: c.dx,
        y: c.dy - 14,
        vx: math.cos(a) * spd,
        vy: math.sin(a) * spd - 45,
        size: 16,
        decay: 1.05,
        gravity: 220,
        color: const Color(0xFFFACC15),
        kind: PouParticleKind.coin,
      ));
    }
    if (label != null) {
      _spawnPopupText(label, const Color(0xFFFDE047), origin: c + const Offset(0, -44));
    }
    _syncFxTicker();
  }

  void _spawnPopupText(String text, Color color, {Offset? origin}) {
    final c = origin ?? (_petStageCenter() + const Offset(0, -56));
    _particles.add(PouParticle(
      x: c.dx,
      y: c.dy,
      vy: -58,
      size: 15.5,
      decay: 0.88,
      color: color,
      kind: PouParticleKind.text,
      text: text,
    ));
    _syncFxTicker();
  }

  void _onFxTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.04);
    _lastTick = elapsed;

    // 1. Decay squash-and-stretch spring
    if (_squashImpulse > 0) {
      _squashImpulse = math.max(0.0, _squashImpulse - dt * 3.6);
    }
    if (_ballHitCooldown > 0) {
      _ballHitCooldown = math.max(0.0, _ballHitCooldown - dt);
    }

    // 2. Step particles
    for (int i = _particles.length - 1; i >= 0; i--) {
      _particles[i].step(dt);
      if (_particles[i].life <= 0) _particles.removeAt(i);
    }

    // 3. Shower continuous rinse
    if (_activeBathTool == 'shower') {
      _showerAnimPhase = (_showerAnimPhase + dt * 4.1) % 1.0;
      final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null) {
        final sz = box.size;
        final petCenter = Offset(sz.width * 0.5, sz.height * 0.60);
        final dx = (_bathToolLocal.dx - petCenter.dx).abs();
        final dy = petCenter.dy - _bathToolLocal.dy;
        if (dx < sz.width * 0.30 && dy > -70 && dy < sz.height * 0.52) {
          _bathParticleAccum += dt;
          if (_bathParticleAccum > 0.065) {
            _bathParticleAccum = 0;
            _spawnWaterSplashes(petCenter + const Offset(0, -24));
          }
          final finished = context.read<PetProvider>().rinseWithShower(dt * 0.58);
          if (finished) {
            HapticFeedback.mediumImpact();
            _triggerSparkles();
            _triggerBounce(1.1);
            _spawnStars(count: 14);
            _spawnCoins(count: 5, label: 'Wangi! +6 ♪');
          }
        }
      }
    }

    // 4. Game Room 60fps bouncing soccer ball + Pet head-bounce collision!
    if (_currentRoom == PetRoomType.gameRoom && !_draggingBall) {
      _ballVel = Offset(_ballVel.dx * (1.0 - dt * 0.14), _ballVel.dy + 1.62 * dt);
      var nx = _ballPos.dx + _ballVel.dx * dt;
      var ny = _ballPos.dy + _ballVel.dy * dt;
      _ballAngle += _ballVel.dx * dt * 6.8;

      if (nx < 0.09) {
        nx = 0.09;
        _ballVel = Offset(-_ballVel.dx * 0.84, _ballVel.dy);
      } else if (nx > 0.91) {
        nx = 0.91;
        _ballVel = Offset(-_ballVel.dx * 0.84, _ballVel.dy);
      }
      if (ny < 0.11) {
        ny = 0.11;
        _ballVel = Offset(_ballVel.dx, -_ballVel.dy * 0.80);
      } else if (ny > 0.84) {
        ny = 0.84;
        if (_ballVel.dy > 0.35) {
          _juggleCount = 0;
        }
        _ballVel = Offset(_ballVel.dx * 0.91, -_ballVel.dy * 0.77);
        if (_ballVel.dy.abs() < 0.08) _ballVel = Offset(_ballVel.dx, 0);
      }

      // Pet head/body bounce collision! (juggle the ball off your pet!)
      final dxp = nx - 0.5;
      final dyp = ny - 0.58;
      final distP = math.sqrt(dxp * dxp + dyp * dyp);
      if (distP < 0.175 && _ballVel.dy > 0.12 && _ballHitCooldown <= 0) {
        _ballHitCooldown = 0.34;
        _juggleCount++;
        final kickX = (dxp * 3.8 + (_rng.nextDouble() - 0.5) * 0.35).clamp(-1.3, 1.3);
        _ballVel = Offset(kickX, -1.25 - math.min(_juggleCount * 0.05, 0.35));
        ny = 0.58 - 0.18;
        HapticFeedback.lightImpact();
        _triggerBounce(0.95);
        _spawnStars(count: 6, color: const Color(0xFFFACC15));
        if (_juggleCount >= 2) {
          _spawnPopupText('⚽ Juggle ×$_juggleCount!', const Color(0xFFFDE047));
        }
        context.read<PetProvider>().onBallPlayed();
      }

      _ballPos = Offset(nx, ny);
      _lookAt = Offset(
        ((_ballPos.dx - 0.5) * 2.2).clamp(-1.0, 1.0),
        ((_ballPos.dy - 0.58) * 2.2).clamp(-1.0, 1.0),
      );
    }

    setState(() {});
    _syncFxTicker();
  }

  void _triggerChew() {
    _chewTimer?.cancel();
    _triggerBounce(0.95);
    setState(() => _isChewing = true);
    _chewTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _isChewing = false);
    });
  }

  void _triggerShakeNo() {
    _shakeTimer?.cancel();
    setState(() => _isShakingNo = true);
    _spawnPopupText('Sudah kenyang! 😝', const Color(0xFFFB923C));
    _shakeTimer = Timer(const Duration(milliseconds: 620), () {
      if (mounted) setState(() => _isShakingNo = false);
    });
  }

  void _triggerSparkles() {
    _sparkleTimer?.cancel();
    setState(() => _showSparkles = true);
    _sparkleTimer = Timer(const Duration(milliseconds: 2100), () {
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
    final mouthCenter = Offset(sz.width * 0.5, sz.height * 0.62);
    final dx = local.dx - mouthCenter.dx;
    final dy = local.dy - mouthCenter.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final openR = (1.0 - (dist / 170.0)).clamp(0.0, 1.0);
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
      final mouthCenter = Offset(sz.width * 0.5, sz.height * 0.61);
      nearMouth = (local - mouthCenter).distance < 118.0;
    }

    setState(() {
      _draggingFood = null;
      _dragPointerGlobal = null;
      _mouthOpen = 0.0;
      _lookAt = Offset.zero;
    });

    if (food != null && nearMouth) {
      _feedFoodWithJuice(food);
    }
  }

  void _feedFoodWithJuice(PetFoodItem food) {
    final res = context.read<PetProvider>().feedFoodItem(food);
    if (res == 'fed') {
      HapticFeedback.mediumImpact();
      _triggerChew();
      _spawnCrumbs(
        food.tint,
        label: '+${food.hungerGain.round()}% Lapar • +${food.expGain} EXP',
      );
    } else if (res == 'full') {
      HapticFeedback.heavyImpact();
      _triggerShakeNo();
    }
  }

  void _updateBathToolDrag(String tool, Offset globalPos, Offset delta) {
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(globalPos);
    final sz = box.size;
    final petCenter = Offset(sz.width * 0.5, sz.height * 0.60);
    final rel = local - petCenter;

    _lookAt = Offset(
      (rel.dx / (sz.width * 0.36)).clamp(-1.0, 1.0),
      (rel.dy / (sz.height * 0.36)).clamp(-1.0, 1.0),
    );

    if (tool == 'soap' && rel.distance < 122.0) {
      final move = delta.distance;
      if (move > 0.5) {
        context.read<PetProvider>().scrubWithSoap((move / 400.0).clamp(0.0, 0.085));
        _scrubHapticAccum += move;
        if (_scrubHapticAccum >= 38.0) {
          _scrubHapticAccum = 0.0;
          HapticFeedback.selectionClick();
          _spawnSoapBubbles(local, count: 3);
        }
      }
    }
    setState(() {
      _activeBathTool = tool;
      _bathToolLocal = local;
    });
    _syncFxTicker();
  }

  void _endBathToolDrag() {
    setState(() {
      _activeBathTool = null;
      _lookAt = Offset.zero;
    });
    _syncFxTicker();
  }

  Future<void> _openPetSettingsSheet(ThemeProvider theme) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PetSettingsSheet(theme: theme),
    );
  }

  void _launchMiniGame(Widget screen) {
    HapticFeedback.selectionClick();
    Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, __, ___) => screen,
        transitionsBuilder: (_, anim, __, child) {
          final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curve,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curve),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _chewTimer?.cancel();
    _shakeTimer?.cancel();
    _sparkleTimer?.cancel();
    _ambientCtrl.dispose();
    _fxTicker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.watch<PetProvider>();
    final theme = context.watch<ThemeProvider>();
    final playbackSlice =
        context.select<PlayerProvider, (bool, String?, String?)>(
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
    final isLampOff = st.isSleeping;
    final canReturnToRoom = _roomHistory.isNotEmpty;
    final returnRoomLabel = canReturnToRoom
        ? _roomHistory.last.label
        : _lastNonShopRoom.label;

    final bubble = pet.bubbleMessage ??
        (room == PetRoomType.kitchen && _draggingFood != null
            ? 'Aaaam! Sini suapin ${_draggingFood!.label}!'
            : (room == PetRoomType.bathroom && st.soapLevel > 0.25
                ? 'Sekarang bilas pakai Shower!'
                : (room == PetRoomType.bedroom && st.isSleeping
                    ? 'Zzz... Energi pulih ${st.energy.round()}%'
                    : null)));

    // Smooth elastic squash-and-stretch factor when pet is interacted with
    final sWave = math.sin(_squashImpulse * math.pi * 2.2) * _squashImpulse * 0.14;
    final petScaleX = (1.0 + sWave).clamp(0.84, 1.18);
    final petScaleY = (1.0 - sWave * 0.9).clamp(0.84, 1.18);

    // Drag overlay coordinates translated reliably to root Stack
    Offset? dragLocalRoot;
    if (_draggingFood != null && _dragPointerGlobal != null) {
      final rBox = _rootKey.currentContext?.findRenderObject() as RenderBox?;
      dragLocalRoot = rBox != null
          ? rBox.globalToLocal(_dragPointerGlobal!)
          : _dragPointerGlobal!;
    }

    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: mq.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.08,
        ),
      ),
      child: PopScope(
      canPop: !canReturnToRoom &&
          _draggingFood == null &&
          _activeBathTool == null &&
          _armedBathTool == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        key: _rootKey,
        backgroundColor: wp.floorColor,
        body: Stack(
          children: [
            // 1. Hand-Crafted Animated 5-Room Canvas Interior!
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ambientCtrl,
                  builder: (_, __) => CustomPaint(
                    painter: PetRoomBackdropPainter(
                      wallpaper: wp,
                      room: room,
                      isLampOff: isLampOff,
                      isMusicPlaying: isPlaying,
                      accent: accent,
                      ambientPhase: _ambientCtrl.value,
                    ),
                  ),
                ),
              ),
            ),

            // 2. Bedroom Sleep Night Dimming Overlay
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 420),
                  color: isLampOff
                      ? const Color(0xFF04071A).withOpacity(
                          room == PetRoomType.bedroom ? 0.56 : 0.26,
                        )
                      : Colors.transparent,
                ),
              ),
            ),

            // 3. Main Vertical Layout: Top HUD -> Status Dials -> Stage -> Tray -> Switcher
            SafeArea(
              child: Column(
                children: [
                  // --- TOP ROW: Back/Return | Coins ♪ | Name+Lv+EXP | Settings ---
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 5),
                    child: Row(
                      children: [
                        PouCircle3DBtn(
                          icon: canReturnToRoom
                              ? Icons.arrow_back_rounded
                              : Icons.arrow_back_ios_new_rounded,
                          size: 40,
                          iconSize: canReturnToRoom ? 20 : 17,
                          color: canReturnToRoom
                              ? const Color(0xFFF97316)
                              : const Color(0xFF28324B),
                          tooltip: canReturnToRoom
                              ? 'Kembali ke $returnRoomLabel'
                              : 'Kembali ke Zunify',
                          onTap: _handleBack,
                        ),
                        const SizedBox(width: 7),
                        PouCoinBadge(
                          notes: st.notes,
                          showPlus: !isShopRoom,
                          onTap: () {
                            if (!isShopRoom) {
                              _openShopShortcut(tab: 0);
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        // Name + Level + EXP mini bar pill (Flexible: ZERO overflow on 320dp phones!)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _openPetSettingsSheet(theme),
                              child: Container(
                                padding: const EdgeInsets.only(bottom: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F172A),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: const Color(0xFF141824),
                                    width: 2.0,
                                  ),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0xFF334155), Color(0xFF1E293B)],
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              st.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11.4,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5.5,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent,
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              'Lv.${st.level}',
                                              style: const TextStyle(
                                                color: Color(0xFF111111),
                                                fontSize: 9.4,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      SizedBox(
                                        width: 76,
                                        height: 3.8,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(99),
                                          child: LinearProgressIndicator(
                                            value: st.expProgress,
                                            backgroundColor: Colors.white12,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              accent,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        PouCircle3DBtn(
                          icon: Icons.settings_rounded,
                          size: 40,
                          iconSize: 18,
                          color: const Color(0xFF28324B),
                          tooltip: 'Pengaturan Pet',
                          onTap: () => _openPetSettingsSheet(theme),
                        ),
                      ],
                    ),
                  ),

                  // --- ICONIC POU GLOSSY CIRCULAR STATUS DIALS ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        PouStatusDial(
                          type: 'hunger',
                          label: 'Lapar',
                          percent: st.hunger,
                          active: room == PetRoomType.kitchen,
                          onTap: () => _goToRoom(PetRoomType.kitchen),
                        ),
                        PouStatusDial(
                          type: 'clean',
                          label: 'Bersih',
                          percent: st.cleanliness,
                          active: room == PetRoomType.bathroom,
                          badge: st.poopCount > 0 ? '${st.poopCount}' : null,
                          onTap: () => _goToRoom(PetRoomType.bathroom),
                        ),
                        PouStatusDial(
                          type: 'energy',
                          label: 'Energi',
                          percent: st.energy,
                          active: room == PetRoomType.bedroom,
                          onTap: () => _goToRoom(PetRoomType.bedroom),
                        ),
                        PouStatusDial(
                          type: 'mood',
                          label: 'Bahagia',
                          percent: st.mood,
                          active: room == PetRoomType.gameRoom,
                          onTap: () => _goToRoom(PetRoomType.gameRoom),
                        ),
                        if (st.health < 86)
                          PouStatusDial(
                            type: 'health',
                            label: 'Sehat',
                            percent: st.health,
                            active: room == PetRoomType.shopLab && _shopTab == 1,
                            onTap: () => _openShopShortcut(tab: 1),
                          ),
                      ],
                    ),
                  ),

                  // --- SLIM LIVE NOW-PLAYING MUSIC BAR ---
                  if (songTitle != null && songTitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 3, 16, 0),
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A).withOpacity(0.68),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: accent.withOpacity(0.42),
                            width: 1.2,
                          ),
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
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                context.read<PlayerProvider>().togglePlayPause();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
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
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                context.read<PlayerProvider>().playNext();
                              },
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 3,
                                  vertical: 2,
                                ),
                                child: Icon(
                                  Icons.skip_next_rounded,
                                  color: Colors.white70,
                                  size: 18,
                                ),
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
                        final petSize = isShopRoom
                            ? math.min(148.0, sh * 0.84).clamp(96.0, 148.0)
                            : math.min(220.0, sh * 0.72).clamp(146.0, 220.0);

                        return GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onPanStart: (room == PetRoomType.bathroom &&
                                  _armedBathTool != null)
                              ? (d) => _updateBathToolDrag(
                                    _armedBathTool!,
                                    d.globalPosition,
                                    Offset.zero,
                                  )
                              : null,
                          onPanUpdate: (room == PetRoomType.bathroom &&
                                  _armedBathTool != null)
                              ? (d) => _updateBathToolDrag(
                                    _armedBathTool!,
                                    d.globalPosition,
                                    d.delta,
                                  )
                              : null,
                          onPanEnd: (room == PetRoomType.bathroom &&
                                  _armedBathTool != null)
                              ? (_) => _endBathToolDrag()
                              : null,
                          onPanCancel: (room == PetRoomType.bathroom &&
                                  _armedBathTool != null)
                              ? _endBathToolDrag
                              : null,
                          onHorizontalDragEnd: (room == PetRoomType.bathroom &&
                                  _armedBathTool != null)
                              ? null
                              : (d) {
                                  // Swipe empty background gently to flip rooms!
                                  if (_draggingFood != null ||
                                      _activeBathTool != null ||
                                      _draggingBall ||
                                      isShopRoom) {
                                    return;
                                  }
                                  final vx = d.velocity.pixelsPerSecond.dx;
                                  if (vx < -480) _stepRoom(1);
                                  if (vx > 480) _stepRoom(-1);
                                },
                          child: Stack(
                            key: _stageKey,
                            clipBehavior: Clip.hardEdge,
                            children: [
                              // Bedroom interactive hanging ceiling lamp!
                              if (room == PetRoomType.bedroom)
                                Positioned(
                                  top: 0,
                                  left: sw * 0.5 - 48,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      HapticFeedback.mediumImpact();
                                      pet.toggleSleepLamp();
                                      _triggerBounce(0.6);
                                    },
                                    child: SizedBox(
                                      width: 96,
                                      height: 82,
                                      child: Column(
                                        children: [
                                          Container(
                                            width: 4,
                                            height: 22,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                          Container(
                                            width: 68,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: isLampOff
                                                    ? const [
                                                        Color(0xFF475569),
                                                        Color(0xFF1E293B),
                                                      ]
                                                    : const [
                                                        Color(0xFFFEF08A),
                                                        Color(0xFFF59E0B),
                                                      ],
                                              ),
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                top: Radius.circular(32),
                                                bottom: Radius.circular(8),
                                              ),
                                              border: Border.all(
                                                color: const Color(0xFF141824),
                                                width: 2.2,
                                              ),
                                              boxShadow: isLampOff
                                                  ? null
                                                  : [
                                                      BoxShadow(
                                                        color: const Color(
                                                                0xFFFDE047)
                                                            .withOpacity(0.75),
                                                        blurRadius: 36,
                                                        spreadRadius: 10,
                                                      ),
                                                    ],
                                            ),
                                            alignment: Alignment.center,
                                            child: Icon(
                                              isLampOff
                                                  ? Icons.nights_stay_rounded
                                                  : Icons.wb_sunny_rounded,
                                              size: 16,
                                              color: isLampOff
                                                  ? const Color(0xFFC7D2FE)
                                                  : const Color(0xFF78350F),
                                            ),
                                          ),
                                          // Cute glowing pull-chain bulb!
                                          Container(
                                            width: 14,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: isLampOff
                                                  ? const Color(0xFF64748B)
                                                  : Colors.white,
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                bottom: Radius.circular(8),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                              // Cute custom-vector tappable POOPS on Bathroom floor!
                              if (room == PetRoomType.bathroom &&
                                  st.poopCount > 0)
                                for (int i = 0; i < st.poopCount; i++)
                                  Positioned(
                                    left: sw *
                                        (i == 0
                                            ? 0.08
                                            : (i == 1 ? 0.72 : 0.22)),
                                    bottom: sh * (i == 2 ? 0.14 : 0.06),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        final px = sw *
                                                (i == 0
                                                    ? 0.14
                                                    : (i == 1 ? 0.78 : 0.28));
                                        final py = sh * 0.80;
                                        pet.cleanOnePoop();
                                        _triggerSparkles();
                                        _spawnStars(
                                          origin: Offset(px, py),
                                          count: 8,
                                          color: const Color(0xFF4ADE80),
                                        );
                                        _spawnCoins(
                                          origin: Offset(px, py),
                                          count: 3,
                                          label: '+4 ♪',
                                        );
                                      },
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF141824),
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                              border: Border.all(
                                                color: const Color(0xFFFACC15),
                                                width: 1.2,
                                              ),
                                            ),
                                            child: const Text(
                                              'Bersihkan +4♪',
                                              style: TextStyle(
                                                color: Color(0xFFFEF08A),
                                                fontSize: 8.8,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          AnimatedBuilder(
                                            animation: _ambientCtrl,
                                            builder: (_, __) =>
                                                PetCutePoopWidget(
                                              size: 50,
                                              phase: _ambientCtrl.value * 3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                              // Soft grounded contact shadow directly beneath pet
                              Align(
                                alignment: Alignment(
                                  0,
                                  isShopRoom ? 0.86 : 0.79,
                                ),
                                child: Container(
                                  width: petSize * 0.66 * petScaleX,
                                  height: isShopRoom ? 16 : 22,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.24),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),

                              // Center Living Interactive Pet w/ Squash & Stretch!
                              Align(
                                alignment:
                                    Alignment(0, isShopRoom ? 0.42 : 0.46),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    pet.patPet(isPlaying: isPlaying);
                                    _triggerBounce(1.0);
                                    _spawnHearts(count: 6);
                                  },
                                  onPanUpdate: (d) {
                                    final local = d.localPosition;
                                    final half = petSize / 2;
                                    setState(() {
                                      _lookAt = Offset(
                                        ((local.dx - half) / half)
                                            .clamp(-1.0, 1.0),
                                        ((local.dy - half) / half)
                                            .clamp(-1.0, 1.0),
                                      );
                                    });
                                  },
                                  onPanEnd: (_) {
                                    setState(() => _lookAt = Offset.zero);
                                    pet.patPet(isPlaying: isPlaying);
                                    _triggerBounce(0.75);
                                    _spawnHearts(count: 4);
                                  },
                                  child: Transform(
                                    alignment: Alignment.bottomCenter,
                                    transform: Matrix4.identity()
                                      ..scale(petScaleX, petScaleY, 1.0),
                                    child: AnimatedZunifyPet(
                                      species: st.species,
                                      accessory: st.equippedAccessory,
                                      outfit: st.equippedOutfit,
                                      mood: visualMood,
                                      style: petStyle,
                                      accentColor: accent,
                                      brutalBorderColor:
                                          theme.brutalBorderColor,
                                      isLightCanvas: !wp.isDark,
                                      size: petSize,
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
                              ),

                              // Subtle glowing mouth drop-zone halo while dragging food in Kitchen
                              if (room == PetRoomType.kitchen &&
                                  _draggingFood != null)
                                Positioned(
                                  left: sw * 0.5 - 48,
                                  top: sh * 0.60 - 48,
                                  child: IgnorePointer(
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 120),
                                      width: 96,
                                      height: 96,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFFFACC15)
                                            .withOpacity(0.10 + _mouthOpen * 0.16),
                                        border: Border.all(
                                          color: const Color(0xFFFEF08A)
                                              .withOpacity(0.45 + _mouthOpen * 0.50),
                                          width: 2.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                              // Comic Speech Bubble (compact non-blocking in Shop so hats stay visible!)
                              if (bubble != null &&
                                  bubble.isNotEmpty &&
                                  (!isShopRoom || pet.bubbleMessage != null))
                                Positioned(
                                  top: room == PetRoomType.bedroom
                                      ? 68
                                      : (isShopRoom ? 2 : 8),
                                  left: 20,
                                  right: 20,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        child: isShopRoom
                                            ? Container(
                                                key: ValueKey<String>(bubble),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 11,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black
                                                      .withOpacity(0.72),
                                                  borderRadius:
                                                      BorderRadius.circular(99),
                                                  border: Border.all(
                                                    color: const Color(0xFFFACC15)
                                                        .withOpacity(0.75),
                                                    width: 1.2,
                                                  ),
                                                ),
                                                child: Text(
                                                  bubble,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10.6,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              )
                                            : PouSpeechBubble(
                                                key: ValueKey<String>(bubble),
                                                text: bubble,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),

                              // Game Room: 3D Bouncing Vector Soccer Ball!
                              if (room == PetRoomType.gameRoom) ...[
                                // Ground shadow tracks ball height!
                                Positioned(
                                  left: _ballPos.dx * sw - 20,
                                  top: sh * 0.87,
                                  child: IgnorePointer(
                                    child: Container(
                                      width: (40 * (0.55 + _ballPos.dy * 0.5))
                                          .clamp(16.0, 44.0),
                                      height: 9,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(
                                          (0.08 + _ballPos.dy * 0.24)
                                              .clamp(0.05, 0.34),
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: _ballPos.dx * sw - 28,
                                  top: _ballPos.dy * sh - 28,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onPanStart: (d) {
                                      _draggingBall = true;
                                      _lastBallDragPos = d.globalPosition;
                                    },
                                    onPanUpdate: (d) {
                                      final delta =
                                          d.globalPosition - _lastBallDragPos;
                                      _lastBallDragPos = d.globalPosition;
                                      setState(() {
                                        _ballPos = Offset(
                                          (_ballPos.dx + delta.dx / sw)
                                              .clamp(0.08, 0.92),
                                          (_ballPos.dy + delta.dy / sh)
                                              .clamp(0.10, 0.84),
                                        );
                                        _ballVel = Offset(
                                          (delta.dx / sw) * 28.0,
                                          (delta.dy / sh) * 28.0,
                                        );
                                        _lookAt = Offset(
                                          ((_ballPos.dx - 0.5) * 2.2)
                                              .clamp(-1.0, 1.0),
                                          ((_ballPos.dy - 0.58) * 2.2)
                                              .clamp(-1.0, 1.0),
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
                                        (_ballPos.dx < 0.5 ? 0.72 : -0.72),
                                        -1.42,
                                      );
                                      HapticFeedback.lightImpact();
                                      pet.onBallPlayed();
                                    },
                                    child: Transform.rotate(
                                      angle: _ballAngle,
                                      child: const PetSoccerBallWidget(size: 56),
                                    ),
                                  ),
                                ),
                              ],

                              // Bathroom Active Shower Water Spray + Vector Tool under Finger!
                              if (room == PetRoomType.bathroom &&
                                  _activeBathTool == 'shower')
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: PouShowerSprayPainter(
                                        origin: _bathToolLocal,
                                        phase: _showerAnimPhase,
                                      ),
                                    ),
                                  ),
                                ),
                              if (room == PetRoomType.bathroom &&
                                  _activeBathTool != null)
                                Positioned(
                                  left: _bathToolLocal.dx - 34,
                                  top: _bathToolLocal.dy - 34,
                                  child: IgnorePointer(
                                    child: _activeBathTool == 'soap'
                                        ? const PetSoapWidget(size: 68)
                                        : const PetShowerHeadWidget(size: 68),
                                  ),
                                ),

                              // Live 60fps Particle Layer (Hearts, Crumbs, Bubbles, Stars, Popups!)
                              if (_particles.isNotEmpty)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: PouParticlePainter(_particles),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  // --- ROOM-THEMED 3D INTERACTIVE BOTTOM TRAY ---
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
                      flex: 7,
                      child: _buildShopLabPanel(
                        pet,
                        accent,
                        petStyle,
                        theme,
                        returnRoomLabel,
                      ),
                    ),

                  // --- UPGRADED 3D POU BOTTOM ROOM SWITCHER (< 5 Room Tabs >) ---
                  _buildBottomRoomBar(room, accent),
                ],
              ),
            ),

            // 4. Floating Vector Food Icon directly under player's finger during Kitchen drag!
            if (_draggingFood != null && dragLocalRoot != null)
              Positioned(
                left: dragLocalRoot.dx - 36,
                top: dragLocalRoot.dy - 54,
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: 1.05 + _mouthOpen * 0.30,
                    child: PetFoodIcon(id: _draggingFood!.id, size: 72),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildBottomRoomBar(PetRoomType room, Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Container(
        padding: const EdgeInsets.only(bottom: 3.5),
        decoration: BoxDecoration(
          color: const Color(0xFF0A0D16),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF141824), width: 2.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.42),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF29324A), Color(0xFF161C2C)],
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              PouCircle3DBtn(
                icon: Icons.chevron_left_rounded,
                size: 40,
                iconSize: 26,
                color: const Color(0xFF3B486B),
                onTap: () => _stepRoom(-1),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(PetRoomType.values.length, (i) {
                    final r = PetRoomType.values[i];
                    final active = i == _roomIndex;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _goToRoom(r),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          decoration: BoxDecoration(
                            color: active
                                ? accent
                                : Colors.white.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: active
                                  ? Colors.white.withOpacity(0.6)
                                  : Colors.transparent,
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                r.icon,
                                size: 17,
                                color: active
                                    ? const Color(0xFF111827)
                                    : Colors.white70,
                              ),
                              const SizedBox(height: 1),
                              Text(
                                _shortRoomLabel(r),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: active
                                      ? const Color(0xFF111827)
                                      : Colors.white70,
                                  fontSize: 8.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 4),
              PouCircle3DBtn(
                icon: Icons.chevron_right_rounded,
                size: 40,
                iconSize: 26,
                color: const Color(0xFF3B486B),
                onTap: () => _stepRoom(1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _shortRoomLabel(PetRoomType r) => switch (r) {
        PetRoomType.kitchen => 'Dapur',
        PetRoomType.bathroom => 'Mandi',
        PetRoomType.bedroom => 'Tidur',
        PetRoomType.gameRoom => 'Main',
        PetRoomType.shopLab => 'Toko',
      };

  // ===========================================================================
  // ROOM 1: KITCHEN TRAY — Warm Wooden Shelf + Conflict-Free Drag!
  // ===========================================================================
  Widget _buildKitchenTray(PetProvider pet, Color accent) {
    final st = pet.state;
    return PouRoomTrayBox(
      topColor: const Color(0xFF6B3F22),
      bottomColor: const Color(0xFF432512),
      rimColor: const Color(0xFF2E170A),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.kitchen_rounded, color: Color(0xFFFEF08A), size: 16),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Kulkas • Geser samping / tarik ke atas untuk suapin!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFFFFBEB),
                    fontSize: 10.6,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Pou3DButton(
                color: const Color(0xFFFACC15),
                borderRadius: 99,
                depth: 3.0,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                onTap: () => _openShopShortcut(tab: 0),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shopping_cart_rounded, size: 13, color: Color(0xFF111827)),
                    SizedBox(width: 4),
                    Text(
                      'Beli',
                      style: TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 94,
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
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (!hasStock) {
                      if (pet.buyFood(item)) {
                        _spawnCoins(count: 4, label: '+1 ${item.label.split(' ').first}');
                      } else {
                        HapticFeedback.vibrate();
                        _spawnPopupText(
                          'Kurang ${item.costNotes - st.notes} ♪',
                          const Color(0xFFFF6B6B),
                        );
                      }
                    } else {
                      _feedFoodWithJuice(item);
                    }
                  },
                  // Vertical drag lifts food into mouth while ListView scrolls smoothly horizontally!
                  onVerticalDragStart: hasStock
                      ? (d) {
                          HapticFeedback.selectionClick();
                          _draggingFood = item;
                          _updateFoodDrag(d.globalPosition);
                        }
                      : null,
                  onVerticalDragUpdate: hasStock
                      ? (d) => _updateFoodDrag(d.globalPosition)
                      : null,
                  onVerticalDragEnd: hasStock ? (_) => _endFoodDrag() : null,
                  onVerticalDragCancel: hasStock ? _endFoodDrag : null,
                  child: Container(
                    width: 74,
                    padding: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      color: hasStock
                          ? Color.lerp(item.tint, Colors.black, 0.55)
                          : const Color(0xFF1E140E),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFF1A120B),
                        width: 1.8,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: hasStock
                              ? [
                                  const Color(0xFFFFFBEB).withOpacity(0.24),
                                  item.tint.withOpacity(0.22),
                                ]
                              : [
                                  Colors.white.withOpacity(0.06),
                                  Colors.black.withOpacity(0.20),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              PetFoodIcon(
                                id: item.id,
                                size: 42,
                                opacity: hasStock ? 1.0 : 0.42,
                              ),
                              Positioned(
                                right: -10,
                                top: -5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5.5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: hasStock
                                        ? const Color(0xFF22C55E)
                                        : const Color(0xFFFACC15),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: const Color(0xFF141824),
                                      width: 1.3,
                                    ),
                                  ),
                                  child: Text(
                                    hasStock ? '×$qty' : '♪${item.costNotes}',
                                    style: const TextStyle(
                                      color: Color(0xFF111827),
                                      fontSize: 8.8,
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
                              fontSize: 10.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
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
  // ROOM 2: BATHROOM TRAY — Glossy Aqua Ceramic + Vector Soap & Shower!
  // ===========================================================================
  Widget _buildBathroomTray(PetProvider pet, Color accent) {
    final st = pet.state;
    final soapPct = (st.soapLevel * 100).round();
    final needRinse = st.soapLevel >= 0.30;

    return PouRoomTrayBox(
      topColor: const Color(0xFF0E4A6E),
      bottomColor: const Color(0xFF082D47),
      rimColor: const Color(0xFF041C2E),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                needRinse ? Icons.shower_rounded : Icons.auto_awesome_rounded,
                size: 16,
                color: needRinse ? const Color(0xFF7DD3FC) : const Color(0xFFFBCFE8),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  needRinse
                      ? 'Busa $soapPct% • Tahan & seret Shower di atas ${st.name}!'
                      : 'Seret Sabun & gosok badan ${st.name} sampai berbusa!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (soapPct > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF472B6),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '$soapPct%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (d) =>
                      _updateBathToolDrag('soap', d.globalPosition, Offset.zero),
                  onPanUpdate: (d) =>
                      _updateBathToolDrag('soap', d.globalPosition, d.delta),
                  onPanEnd: (_) => _endBathToolDrag(),
                  onPanCancel: _endBathToolDrag,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _armedBathTool = _armedBathTool == 'soap' ? null : 'soap';
                    });
                    pet.scrubWithSoap(0.24);
                    _triggerBounce(0.65);
                    _spawnSoapBubbles(_petStageCenter(), count: 7);
                  },
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 3.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF9D174D),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _armedBathTool == 'soap'
                            ? const Color(0xFFFEF08A)
                            : const Color(0xFF141824),
                        width: _armedBathTool == 'soap' ? 2.5 : 2.0,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: (_activeBathTool == 'soap' || _armedBathTool == 'soap')
                              ? const [Color(0xFFFBCFE8), Color(0xFFEC4899)]
                              : const [Color(0xFFF472B6), Color(0xFFDB2777)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const PetSoapWidget(size: 38),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Sabun Busa',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.4,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  _armedBathTool == 'soap'
                                      ? 'Aktif • Gosok pet!'
                                      : 'Tap / seret gosok',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _armedBathTool == 'soap'
                                        ? const Color(0xFFFEF08A)
                                        : Colors.white70,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (d) =>
                      _updateBathToolDrag('shower', d.globalPosition, Offset.zero),
                  onPanUpdate: (d) =>
                      _updateBathToolDrag('shower', d.globalPosition, d.delta),
                  onPanEnd: (_) => _endBathToolDrag(),
                  onPanCancel: _endBathToolDrag,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _armedBathTool =
                          _armedBathTool == 'shower' ? null : 'shower';
                    });
                    _spawnWaterSplashes(_petStageCenter() + const Offset(0, -18));
                    final done = pet.rinseWithShower(0.36);
                    if (done) {
                      setState(() => _armedBathTool = null);
                      _triggerSparkles();
                      _triggerBounce(1.1);
                      _spawnStars(count: 14);
                      _spawnCoins(count: 5, label: 'Wangi! +6 ♪');
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 3.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0369A1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: (_armedBathTool == 'shower' || needRinse)
                            ? const Color(0xFFFEF08A)
                            : const Color(0xFF141824),
                        width: (_armedBathTool == 'shower' || needRinse) ? 2.5 : 2.0,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: (_activeBathTool == 'shower' ||
                                  _armedBathTool == 'shower')
                              ? const [Color(0xFFBAE6FD), Color(0xFF0284C7)]
                              : const [Color(0xFF38BDF8), Color(0xFF0284C7)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const PetShowerHeadWidget(size: 38),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Shower Air',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.4,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  _armedBathTool == 'shower'
                                      ? 'Aktif • Siram pet!'
                                      : 'Tap / seret bilas',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _armedBathTool == 'shower'
                                        ? const Color(0xFFFEF08A)
                                        : Colors.white70,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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
  // ROOM 3: BEDROOM TRAY — Cozy Quilted Night Indigo!
  // ===========================================================================
  Widget _buildBedroomTray(PetProvider pet, Color accent) {
    final sleeping = pet.state.isSleeping;
    return PouRoomTrayBox(
      topColor: const Color(0xFF2A275C),
      bottomColor: const Color(0xFF161538),
      rimColor: const Color(0xFF0D0C24),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Pou3DButton(
              color: sleeping
                  ? const Color(0xFFFACC15)
                  : const Color(0xFF4F46E5),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              onTap: () {
                HapticFeedback.mediumImpact();
                pet.toggleSleepLamp();
                _triggerBounce(0.6);
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    sleeping
                        ? Icons.wb_sunny_rounded
                        : Icons.nights_stay_rounded,
                    color: sleeping ? const Color(0xFF111827) : Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      sleeping ? 'Nyalakan Lampu' : 'Tidur (Matikan Lampu)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                            sleeping ? const Color(0xFF111827) : Colors.white,
                        fontSize: 12.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Pou3DButton(
              color: const Color(0xFFEC4899),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              onTap: () => _openShopShortcut(tab: 2),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.checkroom_rounded, color: Colors.white, size: 19),
                  SizedBox(width: 6),
                  Text(
                    'Lemari',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.4,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ROOM 4: GAME ROOM TRAY — 2×2 Glossy Arcade Launch Console (4 Mini-Games!)
  // ===========================================================================
  Widget _buildGameRoomTray(PetProvider pet, Color accent) {
    final st = pet.state;
    return PouRoomTrayBox(
      topColor: const Color(0xFF231B45),
      bottomColor: const Color(0xFF120E28),
      rimColor: const Color(0xFF090717),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.sports_esports_rounded, color: Color(0xFFFACC15), size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _juggleCount >= 2
                      ? 'Keren! Juggle Bola ×$_juggleCount • Pilih 4 Mini-Game!'
                      : 'Pantulin bola ke ${st.name} atau main 4 Mini-Game dapat ♪!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.6,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              _ArcadeGameCard(
                icon: const PetFoodIcon(id: 'burger', size: 30),
                title: 'Food Drop',
                subtitle: 'Best ${st.highScoreFoodDrop}',
                color: const Color(0xFFF59E0B),
                onTap: () => _launchMiniGame(const FoodDropGameScreen()),
              ),
              const SizedBox(width: 8),
              _ArcadeGameCard(
                icon: const PetFoodIcon(id: 'rocket', size: 30),
                title: 'Sky Jump',
                subtitle: 'Best ${st.highScoreSkyJump}m',
                color: const Color(0xFF0EA5E9),
                onTap: () => _launchMiniGame(const SkyJumpGameScreen()),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              _ArcadeGameCard(
                icon: const Icon(
                  Icons.graphic_eq_rounded,
                  color: Colors.white,
                  size: 27,
                ),
                title: 'Memory Beat',
                subtitle: 'Best ${st.highScoreMemoryBeat} rnd',
                color: const Color(0xFF8B5CF6),
                onTap: () => _launchMiniGame(const MemoryBeatGameScreen()),
              ),
              const SizedBox(width: 8),
              _ArcadeGameCard(
                icon: const Icon(
                  Icons.bubble_chart_rounded,
                  color: Colors.white,
                  size: 27,
                ),
                title: 'Bubble Pop',
                subtitle: 'Best ${st.highScoreBubblePop}',
                color: const Color(0xFFEC4899),
                badge: 'BARU',
                onTap: () => _launchMiniGame(const BubblePopGameScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ROOM 5: SHOP & LAB PANEL — Prominent Return Button + Rich Visual Cards!
  // ===========================================================================
  Widget _buildShopLabPanel(
    PetProvider pet,
    Color accent,
    PetRenderStyle petStyle,
    ThemeProvider theme,
    String returnRoomLabel,
  ) {
    final st = pet.state;
    return PouRoomTrayBox(
      topColor: const Color(0xFF1F263D),
      bottomColor: const Color(0xFF111626),
      rimColor: const Color(0xFF090C16),
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 8),
      child: Column(
        children: [
          // Header with explicit unmistakable Back/Close button!
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFFACC15).withOpacity(0.55),
                  ),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: Color(0xFFFACC15),
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Toko & Lab ${st.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (_shopTab == 0) ...[
                // Batch buy ×1 / ×3 quick toggle
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _buyQty = _buyQty == 1 ? 3 : 1);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: _buyQty == 3
                          ? const Color(0xFF22C55E)
                          : Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      'Beli ×$_buyQty',
                      style: TextStyle(
                        color: _buyQty == 3 ? const Color(0xFF052E16) : Colors.white,
                        fontSize: 10.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              // Unmistakable Return / Close button inside Shop panel!
              Pou3DButton(
                color: const Color(0xFFEF4444),
                borderRadius: 99,
                depth: 2.8,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                onTap: _returnFromShop,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                    const SizedBox(width: 3),
                    Text(
                      returnRoomLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 4 Glossy Sub-Tabs
          Row(
            children: [
              _Shop3DTab(
                icon: Icons.lunch_dining_rounded,
                label: 'Makan',
                active: _shopTab == 0,
                color: const Color(0xFFF59E0B),
                onTap: () => setState(() => _shopTab = 0),
              ),
              const SizedBox(width: 5),
              _Shop3DTab(
                icon: Icons.science_rounded,
                label: 'Ramuan',
                active: _shopTab == 1,
                color: const Color(0xFF22C55E),
                onTap: () => setState(() => _shopTab = 1),
              ),
              const SizedBox(width: 5),
              _Shop3DTab(
                icon: Icons.checkroom_rounded,
                label: 'Fashion',
                active: _shopTab == 2,
                color: const Color(0xFFEC4899),
                onTap: () => setState(() => _shopTab = 2),
              ),
              const SizedBox(width: 5),
              _Shop3DTab(
                icon: Icons.wallpaper_rounded,
                label: 'Ruang',
                active: _shopTab == 3,
                color: const Color(0xFF38BDF8),
                onTap: () => setState(() => _shopTab = 3),
              ),
            ],
          ),
          const SizedBox(height: 9),

          // Tab Content
          Expanded(
            child: switch (_shopTab) {
              0 => GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: PetFoodItem.catalog.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 118,
                  ),
                  itemBuilder: (_, i) {
                    final item = PetFoodItem.catalog[i];
                    final qty = st.foodCount(item.id);
                    final totalCost = item.costNotes * _buyQty;
                    final canBuy = st.notes >= totalCost;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        if (pet.buyFood(item, qty: _buyQty)) {
                          _triggerBounce(0.7);
                          _spawnCoins(
                            count: 5,
                            label: '+$_buyQty ${item.label.split(' ').first}!',
                          );
                        } else {
                          HapticFeedback.vibrate();
                          _spawnPopupText(
                            'Kurang ${totalCost - st.notes} ♪',
                            const Color(0xFFFF6B6B),
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.only(bottom: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A0D16),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: canBuy
                                ? item.tint.withOpacity(0.70)
                                : Colors.white12,
                            width: 1.5,
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(5, 6, 5, 5),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                item.tint.withOpacity(0.20),
                                const Color(0xFF171D30),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  PetFoodIcon(id: item.id, size: 42),
                                  Positioned(
                                    right: -11,
                                    top: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: qty > 0
                                            ? const Color(0xFF22C55E)
                                            : const Color(0xFF334155),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        '×$qty',
                                        style: TextStyle(
                                          color: qty > 0
                                              ? const Color(0xFF052E16)
                                              : Colors.white70,
                                          fontSize: 8.5,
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
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                '+${item.hungerGain.round()}% Lapar',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 8.6,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: canBuy
                                      ? const Color(0xFFFACC15)
                                      : Colors.white12,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '♪ $totalCost',
                                  style: TextStyle(
                                    color: canBuy
                                        ? const Color(0xFF111827)
                                        : Colors.white38,
                                    fontSize: 9.8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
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
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        if (pet.buyAndUsePotion(po)) {
                          _triggerSparkles();
                          _triggerBounce(1.1);
                          _spawnStars(count: 14, color: po.color);
                          _spawnPopupText('${po.label} ✨', po.color);
                        } else {
                          HapticFeedback.vibrate();
                          _spawnPopupText(
                            'Kurang ${po.costNotes - st.notes} ♪',
                            const Color(0xFFFF6B6B),
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.only(bottom: 3),
                        decoration: BoxDecoration(
                          color: Color.lerp(po.color, Colors.black, 0.65),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: po.color.withOpacity(0.75),
                            width: 1.6,
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                po.color.withOpacity(0.26),
                                const Color(0xFF141A2C),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              PetPotionIcon(
                                color: po.color,
                                size: 46,
                                isMax: po.id == 'max',
                              ),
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
                                    const SizedBox(height: 2),
                                    Text(
                                      po.subtitle,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10.8,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: canBuy ? po.color : Colors.white12,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '♪ ${po.costNotes}',
                                  style: TextStyle(
                                    color: canBuy
                                        ? const Color(0xFF111827)
                                        : Colors.white38,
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
                  },
                ),
              2 => ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    const _ShopSectionTitle(
                      icon: Icons.checkroom_rounded,
                      title: 'Baju & Outfit',
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: PetOutfit.values.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 7,
                        crossAxisSpacing: 7,
                        mainAxisExtent: 102,
                      ),
                      itemBuilder: (_, i) {
                        final o = PetOutfit.values[i];
                        final unlocked = st.isOutfitUnlocked(o);
                        final equipped = st.equippedOutfit == o;
                        return _ShopVisualCard(
                          visual: PetOutfitPreviewIcon(outfit: o, size: 36),
                          label: o.label,
                          status: equipped
                              ? 'Dipakai ✓'
                              : (unlocked ? 'Pakai' : '♪ ${o.costNotes}'),
                          color: o.primaryColor,
                          equipped: equipped,
                          canAfford: unlocked || st.notes >= o.costNotes,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (pet.unlockOrEquipOutfit(o)) {
                              _triggerBounce(0.8);
                              _spawnStars(count: 8, color: o.primaryColor);
                            }
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    const _ShopSectionTitle(
                      icon: Icons.headphones_rounded,
                      title: 'Aksesoris Kepala & Wajah',
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: PetAccessory.values.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 7,
                        crossAxisSpacing: 7,
                        mainAxisExtent: 100,
                      ),
                      itemBuilder: (_, i) {
                        final a = PetAccessory.values[i];
                        final unlocked = st.isAccessoryUnlocked(a);
                        final equipped = st.equippedAccessory == a;
                        return _ShopVisualCard(
                          visual: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.22),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(a.icon, color: accent, size: 20),
                          ),
                          label: a.label,
                          status: equipped
                              ? 'Dipakai ✓'
                              : (unlocked ? 'Pakai' : '♪ ${a.costNotes}'),
                          color: accent,
                          equipped: equipped,
                          canAfford: unlocked || st.notes >= a.costNotes,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (pet.unlockOrEquipAccessory(a)) {
                              _triggerBounce(0.8);
                              _spawnStars(count: 8, color: accent);
                            }
                          },
                        );
                      },
                    ),
                  ],
                ),
              _ => ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    const _ShopSectionTitle(
                      icon: Icons.wallpaper_rounded,
                      title: 'Wallpaper Ruangan',
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: PetWallpaper.values.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 7,
                        crossAxisSpacing: 7,
                        mainAxisExtent: 106,
                      ),
                      itemBuilder: (_, i) {
                        final w = PetWallpaper.values[i];
                        final unlocked = st.isWallpaperUnlocked(w);
                        final equipped = st.equippedWallpaper == w;
                        return _ShopVisualCard(
                          visual: PetWallpaperSwatch(
                            wallpaper: w,
                            width: 68,
                            height: 40,
                          ),
                          label: w.label,
                          status: equipped
                              ? 'Dipakai ✓'
                              : (unlocked ? 'Pakai' : '♪ ${w.costNotes}'),
                          color: w.trimColor,
                          equipped: equipped,
                          canAfford: unlocked || st.notes >= w.costNotes,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (pet.unlockOrEquipWallpaper(w)) {
                              _triggerBounce(0.75);
                              _spawnStars(count: 10, color: w.trimColor);
                            }
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    const _ShopSectionTitle(
                      icon: Icons.pets_rounded,
                      title: 'Ganti Hewan Peliharaan (Gratis)',
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: PetSpecies.values.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        mainAxisExtent: 72,
                      ),
                      itemBuilder: (_, i) {
                        final sp = PetSpecies.values[i];
                        final selected = st.species == sp;
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            pet.setSpecies(sp);
                            _triggerBounce(0.95);
                            _spawnHearts(count: 5);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: selected
                                    ? [
                                        sp.accentMarkColor.withOpacity(0.42),
                                        const Color(0xFF1A2238),
                                      ]
                                    : [
                                        Colors.white.withOpacity(0.08),
                                        const Color(0xFF141A2C),
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? const Color(0xFFFACC15)
                                    : Colors.white24,
                                width: selected ? 2.0 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                AnimatedZunifyPet(
                                  species: sp,
                                  accessory: PetAccessory.none,
                                  mood: selected
                                      ? PetVisualMood.happy
                                      : PetVisualMood.cozy,
                                  style: petStyle,
                                  accentColor: accent,
                                  brutalBorderColor: theme.brutalBorderColor,
                                  size: 48,
                                  animate: false,
                                  showParticles: false,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sp.defaultName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        sp.speciesLabel,
                                        style: const TextStyle(
                                          color: Colors.white60,
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        selected ? 'Aktif ✓' : 'Pilih',
                                        style: TextStyle(
                                          color: selected
                                              ? const Color(0xFFFDE047)
                                              : accent,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w900,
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
// SAFE STATEFUL SETTINGS SHEET (Disposes TextEditingController properly + × btn!)
// =============================================================================
class _PetSettingsSheet extends StatefulWidget {
  final ThemeProvider theme;
  const _PetSettingsSheet({required this.theme});

  @override
  State<_PetSettingsSheet> createState() => _PetSettingsSheetState();
}

class _PetSettingsSheetState extends State<_PetSettingsSheet> {
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: context.read<PetProvider>().state.name,
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final acc = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
    final pet = context.watch<PetProvider>();
    final st = pet.state;

    return Container(
      decoration: BoxDecoration(
        color: theme.sheetBgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: Colors.white12, width: 1.2),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 22,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4.5,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.pets_rounded, color: acc, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pengaturan Pet',
                  style: GoogleFonts.plusJakartaSans(
                    color: theme.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              PouCircle3DBtn(
                icon: Icons.close_rounded,
                size: 38,
                iconSize: 19,
                color: const Color(0xFFEF4444),
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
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
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: theme.dividerColor),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Pou3DButton(
                color: acc,
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                onTap: () {
                  pet.renamePet(_nameCtrl.text);
                  Navigator.of(context).pop();
                },
                child: const Text(
                  'Simpan',
                  style: TextStyle(
                    color: Color(0xFF111827),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
            onChanged: pet.setShowOnHome,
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
            onChanged: pet.setShowOnDock,
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: theme.subtleFill,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(
              'Gelar: ${st.rankTitle} • ${st.totalListenedMinutes} mnt musik • ${st.totalFeeds}× makan • ${st.totalBaths}× mandi • Streak ${st.streakDays} hari • Anti-Mati Aktif ✨',
              style: TextStyle(
                color: theme.textSecondary,
                fontSize: 11.2,
                height: 1.35,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SUB-WIDGETS FOR ARCADE LAUNCH CARDS & SHOP GRID
// =============================================================================
class _ArcadeGameCard extends StatelessWidget {
  final Widget icon;
  final String title;
  final String subtitle;
  final Color color;
  final String? badge;
  final VoidCallback onTap;

  const _ArcadeGameCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Pou3DButton(
        color: color,
        borderRadius: 16,
        depth: 3.5,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.22),
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: icon,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.2,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(color: Colors.black45, blurRadius: 3),
                            ],
                          ),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF08A),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: Color(0xFF111827),
                              fontSize: 7.4,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.88),
                      fontSize: 9.6,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 19),
          ],
        ),
      ),
    );
  }
}

class _Shop3DTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _Shop3DTab({
    required this.icon,
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: active ? color : Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: active ? Colors.white.withOpacity(0.65) : Colors.white12,
              width: active ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13.5,
                color: active ? const Color(0xFF111827) : Colors.white70,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? const Color(0xFF111827) : Colors.white70,
                    fontSize: 10.2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShopSectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  const _ShopSectionTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: const Color(0xFFFEF08A)),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFFFEF08A),
            fontSize: 11.4,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _ShopVisualCard extends StatelessWidget {
  final Widget visual;
  final String label;
  final String status;
  final Color color;
  final bool equipped;
  final bool canAfford;
  final VoidCallback onTap;

  const _ShopVisualCard({
    required this.visual,
    required this.label,
    required this.status,
    required this.color,
    required this.equipped,
    required this.canAfford,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: equipped
                ? [color.withOpacity(0.42), const Color(0xFF182038)]
                : [Colors.white.withOpacity(0.09), const Color(0xFF141A2C)],
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: equipped
                ? const Color(0xFFFACC15)
                : (canAfford ? Colors.white24 : Colors.white10),
            width: equipped ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            visual,
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.8),
              decoration: BoxDecoration(
                color: equipped
                    ? const Color(0xFF22C55E)
                    : (status.startsWith('♪')
                        ? (canAfford ? const Color(0xFFFACC15) : Colors.white12)
                        : Colors.white.withOpacity(0.16)),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: equipped
                      ? const Color(0xFF052E16)
                      : (status.startsWith('♪') && canAfford
                          ? const Color(0xFF111827)
                          : Colors.white70),
                  fontSize: 8.8,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
