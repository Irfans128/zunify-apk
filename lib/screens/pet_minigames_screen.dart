import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/pet_model.dart';
import '../providers/pet_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/pet_item_painters.dart';
import '../widgets/zunify_pet_painter.dart';

PetRenderStyle _gamePetStyle(ThemeProvider t) {
  if (t.isClassicIpod) return PetRenderStyle.classicIpodPixel;
  if (t.isNeoBrutalism) return PetRenderStyle.neoBrutalism;
  return PetRenderStyle.liquidGlass;
}

void _safePopGame(BuildContext context) {
  HapticFeedback.selectionClick();
  final nav = Navigator.of(context);
  if (nav.canPop()) {
    nav.pop();
    return;
  }
  Navigator.of(context, rootNavigator: true).maybePop();
}

// =============================================================================
// SHARED JUICY 3D OVERLAYS (START, PAUSE, GAME OVER — ALL WITH WORKING BACK!)
// =============================================================================
class _ArcadeStartOverlay extends StatelessWidget {
  final Widget badge;
  final String title;
  final String description;
  final List<String> tips;
  final String bestLabel;
  final Color accent;
  final ZunifyPetState pet;
  final PetRenderStyle petStyle;
  final Color? brutalBorderColor;
  final VoidCallback onStart;
  final VoidCallback onExit;

  const _ArcadeStartOverlay({
    required this.badge,
    required this.title,
    required this.description,
    required this.tips,
    required this.bestLabel,
    required this.accent,
    required this.pet,
    required this.petStyle,
    this.brutalBorderColor,
    required this.onStart,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF070A14).withOpacity(0.66),
      alignment: Alignment.center,
      padding: const EdgeInsets.fromLTRB(22, 62, 22, 20),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Container(
        constraints: const BoxConstraints(maxWidth: 350),
        padding: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(
          color: Color.lerp(accent, Colors.black, 0.58),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFF141824), width: 2.5),
          boxShadow: [
            BoxShadow(
              color: accent.withOpacity(0.35),
              blurRadius: 28,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF212944), Color(0xFF111627)],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.18), width: 1.2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  badge,
                  const SizedBox(width: 10),
                  AnimatedZunifyPet(
                    species: pet.species,
                    accessory: pet.equippedAccessory,
                    outfit: pet.equippedOutfit,
                    mood: PetVisualMood.ecstatic,
                    style: petStyle,
                    accentColor: accent,
                    brutalBorderColor: brutalBorderColor,
                    size: 68,
                    showParticles: false,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.6,
                  height: 1.38,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: tips
                    .map(
                      (t) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.09),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Text(
                          t,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: accent.withOpacity(0.75)),
                ),
                child: Text(
                  '🏆 $bestLabel',
                  style: TextStyle(
                    color: Color.lerp(accent, Colors.white, 0.35),
                    fontSize: 11.8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Pou3DButton(
                width: double.infinity,
                color: accent,
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(vertical: 13),
                onTap: onStart,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.play_arrow_rounded, color: Color(0xFF111827), size: 22),
                    SizedBox(width: 4),
                    Text(
                      'MULAI MAIN',
                      style: TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Pou3DButton(
                width: double.infinity,
                color: const Color(0xFF334155),
                borderRadius: 16,
                depth: 3.0,
                padding: const EdgeInsets.symmetric(vertical: 10),
                onTap: onExit,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.arrow_back_rounded, color: Colors.white, size: 17),
                    SizedBox(width: 6),
                    Text(
                      'Kembali ke Ruang Main',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.6,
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
    );
  }
}

class _ArcadePauseOverlay extends StatelessWidget {
  final String title;
  final Color accent;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onExit;

  const _ArcadePauseOverlay({
    required this.title,
    required this.accent,
    required this.onResume,
    required this.onRestart,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.68),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF212944), Color(0xFF111627)],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withOpacity(0.7), width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.pause_circle_filled_rounded, color: Colors.white, size: 42),
            const SizedBox(height: 6),
            Text(
              '$title Dijeda',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 16),
            Pou3DButton(
              width: double.infinity,
              color: const Color(0xFF22C55E),
              onTap: onResume,
              child: const Text(
                '▶  Lanjutkan',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14),
              ),
            ),
            const SizedBox(height: 9),
            Pou3DButton(
              width: double.infinity,
              color: accent,
              onTap: onRestart,
              child: const Text(
                '↻  Main Ulang',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF111827), fontWeight: FontWeight.w900, fontSize: 13.5),
              ),
            ),
            const SizedBox(height: 9),
            Pou3DButton(
              width: double.infinity,
              color: const Color(0xFFEF4444),
              onTap: onExit,
              child: const Text(
                '←  Keluar Game',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniGameResultCard extends StatelessWidget {
  final String title;
  final String scoreUnit;
  final MiniGameReward reward;
  final Color accent;
  final VoidCallback onReplay;
  final VoidCallback onExit;

  const _MiniGameResultCard({
    required this.title,
    this.scoreUnit = '',
    required this.reward,
    required this.accent,
    required this.onReplay,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.68),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(
          color: Color.lerp(accent, Colors.black, 0.58),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFF141824), width: 2.5),
          boxShadow: [
            BoxShadow(
              color: accent.withOpacity(0.38),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF212944), Color(0xFF111627)],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reward.isNewBest)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
                    ),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFF78350F), width: 1.5),
                  ),
                  child: const Text(
                    '🏆 REKOR BARU! +12 ♪',
                    style: TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${reward.score}$scoreUnit',
                style: GoogleFonts.plusJakartaSans(
                  color: accent,
                  fontSize: 48,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                  shadows: [Shadow(color: accent.withOpacity(0.5), blurRadius: 16)],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Terbaik: ${reward.bestScore}$scoreUnit',
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RewardPill(
                    label: '+${reward.coinsEarned} ♪',
                    bg: const Color(0xFFFACC15),
                  ),
                  const SizedBox(width: 10),
                  _RewardPill(
                    label: '+${reward.expEarned} EXP',
                    bg: const Color(0xFF34D399),
                  ),
                ],
              ),
              if (reward.leveledUp)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    '🎉 LEVEL UP! Bonus +25 ♪',
                    style: TextStyle(
                      color: Color(0xFFFDE047),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Pou3DButton(
                      color: const Color(0xFF475569),
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      onTap: onExit,
                      child: const Text(
                        '← Kembali',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Pou3DButton(
                      color: accent,
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      onTap: onReplay,
                      child: const Text(
                        '↻ Main Lagi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF111827),
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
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
      ),
    );
  }
}

class _RewardPill extends StatelessWidget {
  final String label;
  final Color bg;
  const _RewardPill({required this.label, required this.bg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: bg.withOpacity(0.18),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: bg, width: 1.6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: bg,
          fontSize: 13.2,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _HudPill extends StatelessWidget {
  final Widget child;
  final Color borderColor;
  const _HudPill({required this.child, this.borderColor = Colors.white24});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withOpacity(0.76),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: borderColor, width: 1.6),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: child,
    );
  }
}

// =============================================================================
// MINI-GAME 1: FOOD DROP (Sunny Meadow Feast w/ Fever 2×, Hearts & Particles!)
// =============================================================================
class _FallingDrop {
  double x;
  double y;
  double speed;
  double angle;
  double spin;
  final String itemId;
  final Color tint;
  final bool isHazard;
  final bool isCoin;
  final bool isFeverStar;
  final bool isHeart;

  _FallingDrop({
    required this.x,
    required this.y,
    required this.speed,
    required this.itemId,
    required this.tint,
    this.spin = 0,
    this.isHazard = false,
    this.isCoin = false,
    this.isFeverStar = false,
    this.isHeart = false,
  }) : angle = 0;
}

class FoodDropGameScreen extends StatefulWidget {
  const FoodDropGameScreen({super.key});

  @override
  State<FoodDropGameScreen> createState() => _FoodDropGameScreenState();
}

class _FoodDropGameScreenState extends State<FoodDropGameScreen>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  bool _started = false;
  bool _paused = false;
  bool _finished = false;
  MiniGameReward? _reward;

  double _petX = 0.5;
  double _petTilt = 0.0;
  double _petSquash = 0.0;
  int _score = 0;
  int _bonusCoins = 0;
  int _combo = 0;
  int _lives = 3;
  double _spawnTimer = 0.0;
  double _elapsed = 0.0;
  double _chewTimer = 0.0;
  double _hurtTimer = 0.0;
  double _feverTimer = 0.0; // >0 = 2× FEVER MODE!
  double _shakeTimer = 0.0;
  Size _arenaSize = const Size(380, 760);

  final List<_FallingDrop> _drops = [];
  final List<PouParticle> _particles = [];

  static const _badIds = ['bomb', 'boot', 'trash'];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  void _startGame() {
    setState(() {
      _started = true;
      _paused = false;
      _finished = false;
      _reward = null;
      _petX = 0.5;
      _petTilt = 0.0;
      _petSquash = 0.0;
      _score = 0;
      _bonusCoins = 0;
      _combo = 0;
      _lives = 3;
      _spawnTimer = 0.25;
      _elapsed = 0.0;
      _chewTimer = 0.0;
      _hurtTimer = 0.0;
      _feverTimer = 0.0;
      _shakeTimer = 0.0;
      _drops.clear();
      _particles.clear();
    });
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _togglePause() {
    if (!_started || _finished) return;
    setState(() => _paused = !_paused);
    if (_paused) {
      _ticker.stop();
    } else {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _finishGame() {
    if (_finished) return;
    _ticker.stop();
    final reward = context.read<PetProvider>().completeMiniGame(
          gameId: 'food_drop',
          score: _score,
          bonusCoins: _bonusCoins,
        );
    setState(() {
      _finished = true;
      _paused = false;
      _reward = reward;
    });
  }

  void _burst(double nx, double ny, Color col, {int count = 9, PouParticleKind kind = PouParticleKind.crumb}) {
    final px = nx * _arenaSize.width;
    final py = ny * _arenaSize.height;
    for (int i = 0; i < count; i++) {
      final a = (i / count) * math.pi * 2 + _rng.nextDouble() * 0.4;
      final spd = 65 + _rng.nextDouble() * 145;
      _particles.add(PouParticle(
        x: px,
        y: py,
        vx: math.cos(a) * spd,
        vy: math.sin(a) * spd - 45,
        size: 7 + _rng.nextDouble() * 6,
        decay: 1.45,
        gravity: 340,
        vRot: (_rng.nextDouble() - 0.5) * 9,
        color: col,
        kind: kind,
      ));
    }
  }

  void _popup(double nx, double ny, String text, Color col) {
    _particles.add(PouParticle(
      x: (nx * _arenaSize.width).clamp(46.0, _arenaSize.width - 46.0),
      y: ny * _arenaSize.height,
      vy: -78,
      size: 16.5,
      decay: 1.05,
      color: col,
      kind: PouParticleKind.text,
      text: text,
    ));
  }

  void _onTick(Duration elapsed) {
    if (!_started || _paused || _finished) return;
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.04);
    _lastTick = elapsed;

    _elapsed += dt;
    _petTilt *= (1.0 - dt * 10.0).clamp(0.0, 1.0);
    if (_petSquash > 0) _petSquash = math.max(0.0, _petSquash - dt * 4.5);
    if (_chewTimer > 0) _chewTimer = math.max(0.0, _chewTimer - dt);
    if (_hurtTimer > 0) _hurtTimer = math.max(0.0, _hurtTimer - dt);
    if (_feverTimer > 0) _feverTimer = math.max(0.0, _feverTimer - dt);
    if (_shakeTimer > 0) _shakeTimer = math.max(0.0, _shakeTimer - dt);

    final isFever = _feverTimer > 0;
    final difficulty = (_elapsed / 42.0).clamp(0.0, 1.4);
    final spawnInterval = ((isFever ? 0.56 : 0.84) - difficulty * 0.30).clamp(0.28, 0.84);
    _spawnTimer -= dt;
    if (_spawnTimer <= 0) {
      _spawnTimer = spawnInterval * (0.76 + _rng.nextDouble() * 0.44);
      final roll = _rng.nextDouble();
      final hazardChance = isFever ? 0.08 : (0.17 + difficulty * 0.14).clamp(0.17, 0.34);

      if (_lives < 3 && roll < 0.055) {
        _drops.add(_FallingDrop(
          x: 0.12 + _rng.nextDouble() * 0.76,
          y: -0.05,
          speed: 0.32 + difficulty * 0.16,
          itemId: 'heart',
          tint: const Color(0xFFFF4D6D),
          isHeart: true,
        ));
      } else if (!isFever && roll < 0.105 && _elapsed > 6.0) {
        _drops.add(_FallingDrop(
          x: 0.12 + _rng.nextDouble() * 0.76,
          y: -0.05,
          speed: 0.35 + difficulty * 0.16,
          spin: 3.4,
          itemId: 'star',
          tint: const Color(0xFFFACC15),
          isFeverStar: true,
        ));
      } else if (roll < hazardChance + 0.08) {
        final bid = _badIds[_rng.nextInt(_badIds.length)];
        _drops.add(_FallingDrop(
          x: 0.10 + _rng.nextDouble() * 0.80,
          y: -0.05,
          speed: 0.35 + difficulty * 0.24 + _rng.nextDouble() * 0.09,
          spin: (_rng.nextDouble() - 0.5) * 4.5,
          itemId: bid,
          tint: const Color(0xFFFF4D6D),
          isHazard: true,
        ));
      } else if (roll < hazardChance + 0.22) {
        _drops.add(_FallingDrop(
          x: 0.10 + _rng.nextDouble() * 0.80,
          y: -0.05,
          speed: 0.33 + difficulty * 0.19,
          spin: 2.2,
          itemId: 'coin',
          tint: const Color(0xFFFACC15),
          isCoin: true,
        ));
      } else {
        final f = PetFoodItem.catalog[_rng.nextInt(PetFoodItem.catalog.length)];
        _drops.add(_FallingDrop(
          x: 0.10 + _rng.nextDouble() * 0.80,
          y: -0.05,
          speed: 0.29 + difficulty * 0.22 + _rng.nextDouble() * 0.09,
          spin: (_rng.nextDouble() - 0.5) * 3.0,
          itemId: f.id,
          tint: f.tint,
        ));
      }
    }

    const catchY = 0.81;
    for (int i = _drops.length - 1; i >= 0; i--) {
      final d = _drops[i];
      d.y += d.speed * dt;
      d.angle += d.spin * dt;
      final hitX = (d.x - _petX).abs() < 0.145;
      final hitY = (d.y - catchY).abs() < 0.072;

      if (hitX && hitY) {
        _drops.removeAt(i);
        if (d.isHazard) {
          HapticFeedback.heavyImpact();
          _lives--;
          _combo = 0;
          _hurtTimer = 0.58;
          _shakeTimer = 0.36;
          _burst(d.x, catchY, const Color(0xFFFF4D6D), count: 14, kind: PouParticleKind.star);
          _popup(d.x, catchY - 0.06, 'DUAR! -1 ❤️', const Color(0xFFFF5252));
          if (_lives <= 0) {
            _finishGame();
            return;
          }
        } else if (d.isHeart) {
          HapticFeedback.mediumImpact();
          _lives = math.min(3, _lives + 1);
          _petSquash = 1.0;
          _burst(d.x, catchY, const Color(0xFFFF4D6D), count: 10, kind: PouParticleKind.heart);
          _popup(d.x, catchY - 0.06, '+1 NYAWA 💖', const Color(0xFFFF8FA3));
        } else if (d.isFeverStar) {
          HapticFeedback.mediumImpact();
          _feverTimer = 6.5;
          _score += 3;
          _petSquash = 1.2;
          _burst(d.x, catchY, const Color(0xFFFACC15), count: 18, kind: PouParticleKind.star);
          _popup(d.x, catchY - 0.07, '⭐ FEVER 2×!', const Color(0xFFFEF08A));
        } else if (d.isCoin) {
          HapticFeedback.lightImpact();
          final mult = isFever ? 2 : 1;
          _score += 2 * mult;
          _bonusCoins += 3 * mult;
          _combo++;
          _chewTimer = 0.25;
          _petSquash = 0.85;
          _burst(d.x, catchY, const Color(0xFFFACC15), count: 8, kind: PouParticleKind.coin);
          _popup(d.x, catchY - 0.06, '+${3 * mult} ♪', const Color(0xFFFEF08A));
        } else {
          HapticFeedback.selectionClick();
          _combo++;
          final mult = (isFever ? 2 : 1) * (_combo >= 10 ? 2 : 1);
          _score += mult;
          _chewTimer = 0.26;
          _petSquash = 0.82;
          _burst(d.x, catchY, d.tint, count: 8, kind: PouParticleKind.crumb);
          _popup(
            d.x,
            catchY - 0.06,
            _combo >= 5 ? '+$mult 🔥×$_combo' : '+$mult',
            isFever ? const Color(0xFFFEF08A) : const Color(0xFF4ADE80),
          );
        }
      } else if (d.y > 1.04) {
        _drops.removeAt(i);
        if (!d.isHazard && !d.isCoin && !d.isFeverStar && !d.isHeart) {
          _combo = 0;
          if (_score >= 10 && !isFever) {
            _lives--;
            _shakeTimer = 0.20;
            _popup(d.x.clamp(0.15, 0.85), 0.90, 'Lewat! -1 ❤️', const Color(0xFFFB923C));
            if (_lives <= 0) {
              _finishGame();
              return;
            }
          }
        }
      }
    }

    for (int i = _particles.length - 1; i >= 0; i--) {
      _particles[i].step(dt);
      if (_particles[i].life <= 0) _particles.removeAt(i);
    }

    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.read<PetProvider>().state;
    final theme = context.watch<ThemeProvider>();
    final accent = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
    final isFever = _feverTimer > 0;

    Offset look = const Offset(0, -0.55);
    double mouthOpen = 0.0;
    double bestDist = 99.0;
    for (final d in _drops) {
      if (d.isHazard || d.y > 0.85) continue;
      final dx = d.x - _petX;
      final dy = d.y - 0.81;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < bestDist) {
        bestDist = dist;
        look = Offset((dx * 3.0).clamp(-1.0, 1.0), (dy * 2.2).clamp(-1.0, 0.5));
        if (dist < 0.30 && d.y > 0.44) {
          mouthOpen = ((0.30 - dist) / 0.18).clamp(0.0, 1.0);
        }
      }
    }

    final shakeX = _shakeTimer > 0 ? math.sin(_elapsed * 65) * 9.0 * (_shakeTimer / 0.36) : 0.0;
    final shakeY = _shakeTimer > 0 ? math.cos(_elapsed * 58) * 6.0 * (_shakeTimer / 0.36) : 0.0;
    final sqWave = math.sin(_petSquash * math.pi * 2) * _petSquash * 0.16;

    return PopScope(
      canPop: !_started || _finished || _paused,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _togglePause();
        }
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            _arenaSize = Size(w, h);

            return Stack(
              children: [
                // Playfield with drag & hit screen-shake!
                Transform.translate(
                  offset: Offset(shakeX, shakeY),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragUpdate: (d) {
                      if (!_started || _paused || _finished) return;
                      setState(() {
                        _petX = (_petX + d.delta.dx / w).clamp(0.11, 0.89);
                        _petTilt = (d.delta.dx * 0.022).clamp(-0.22, 0.22);
                      });
                    },
                    onTapDown: (d) {
                      if (!_started || _paused || _finished) return;
                      final target = (d.localPosition.dx / w).clamp(0.11, 0.89);
                      setState(() {
                        _petTilt = ((target - _petX) * 1.4).clamp(-0.22, 0.22);
                        _petX = target;
                      });
                    },
                    child: Stack(
                      children: [
                        // Illustrated parallax sunny meadow backdrop!
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _MeadowBackdropPainter(
                              time: _elapsed,
                              isFever: isFever,
                            ),
                          ),
                        ),

                        // Ground contact shadow beneath pet
                        Positioned(
                          left: _petX * w - 40,
                          top: h * 0.81 + 38,
                          child: Container(
                            width: 80,
                            height: 16,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.24),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),

                        // Spinning vector falling foods, power-ups & hazards!
                        for (final d in _drops)
                          Positioned(
                            left: d.x * w - 26,
                            top: d.y * h - 26,
                            child: Transform.rotate(
                              angle: d.angle,
                              child: PetFoodIcon(
                                id: d.itemId,
                                size: d.isFeverStar ? 54 : 50,
                              ),
                            ),
                          ),

                        // Player's customized pet catching food w/ squash & tilt!
                        Positioned(
                          left: _petX * w - 56,
                          top: h * 0.81 - 56,
                          child: Transform(
                            alignment: Alignment.bottomCenter,
                            transform: Matrix4.identity()
                              ..rotateZ(_petTilt)
                              ..scale(
                                (1.0 + sqWave).clamp(0.84, 1.22),
                                (1.0 - sqWave * 0.85).clamp(0.84, 1.22),
                                1.0,
                              ),
                            child: AnimatedZunifyPet(
                              species: pet.species,
                              accessory: pet.equippedAccessory,
                              outfit: pet.equippedOutfit,
                              mood: _hurtTimer > 0
                                  ? PetVisualMood.sick
                                  : ((_chewTimer > 0 || isFever)
                                      ? PetVisualMood.ecstatic
                                      : PetVisualMood.happy),
                              style: _gamePetStyle(theme),
                              accentColor: isFever ? const Color(0xFFFACC15) : accent,
                              brutalBorderColor: theme.brutalBorderColor,
                              isLightCanvas: true,
                              size: 112,
                              showParticles: isFever,
                              showSparkles: isFever,
                              lookAtOffset: look,
                              mouthOpenRatio: _chewTimer > 0 ? 0.0 : mouthOpen,
                              isChewing: _chewTimer > 0,
                              isShakingNo: _hurtTimer > 0,
                            ),
                          ),
                        ),

                        // 60fps Particle & Popup Layer
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(painter: PouParticlePainter(_particles)),
                          ),
                        ),

                        // Red hit flash vignette
                        if (_hurtTimer > 0)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Container(
                                color: const Color(0xFFFF1744).withOpacity(
                                  (_hurtTimer * 0.42).clamp(0.0, 0.28),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Fever banner pill while 2× mode is active
                if (isFever && _started && !_finished)
                  Positioned(
                    top: MediaQuery.viewPaddingOf(context).top + 62,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
                            ),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: const Color(0xFF78350F), width: 2),
                          ),
                          child: Text(
                            '⭐ FEVER 2× AKTIF! (${_feverTimer.toStringAsFixed(1)}s)',
                            style: const TextStyle(
                              color: Color(0xFF111827),
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Overlays (rendered BELOW the always-clickable Top-Left Close button!)
                if (!_started)
                  _ArcadeStartOverlay(
                    badge: const PetFoodIcon(id: 'burger', size: 62),
                    title: 'Food Drop',
                    description:
                        'Geser atau tap kiri/kanan buat tangkap makanan lezat & koin Nada (♪)!',
                    tips: const [
                      '⭐ Bintang = Fever 2×',
                      '💖 Hati = +1 Nyawa',
                      '💣 Hindari Bom & Sampah',
                    ],
                    bestLabel: 'Rekor Terbaik: ${pet.highScoreFoodDrop}',
                    accent: const Color(0xFFF59E0B),
                    pet: pet,
                    petStyle: _gamePetStyle(theme),
                    brutalBorderColor: theme.brutalBorderColor,
                    onStart: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                if (_paused && _started && !_finished)
                  _ArcadePauseOverlay(
                    title: 'Food Drop',
                    accent: const Color(0xFFF59E0B),
                    onResume: _togglePause,
                    onRestart: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                if (_finished && _reward != null)
                  _MiniGameResultCard(
                    title: 'Food Drop Selesai!',
                    reward: _reward!,
                    accent: const Color(0xFFF59E0B),
                    onReplay: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                // ALWAYS-ON-TOP HUD (Close button is NEVER blocked!)
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        PouCircle3DBtn(
                          icon: Icons.close_rounded,
                          size: 42,
                          color: const Color(0xFFEF4444),
                          tooltip: 'Kembali',
                          onTap: () => _safePopGame(context),
                        ),
                        if (_started && !_finished) ...[
                          const SizedBox(width: 8),
                          _HudPill(
                            borderColor: isFever
                                ? const Color(0xFFFACC15)
                                : Colors.white24,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$_score',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (_combo >= 3) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '🔥×$_combo',
                                    style: const TextStyle(
                                      color: Color(0xFFFDE047),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 8),
                                const PetMusicCoinIcon(size: 16),
                                const SizedBox(width: 3),
                                Text(
                                  '+$_bonusCoins',
                                  style: const TextStyle(
                                    color: Color(0xFFFEF08A),
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          _HudPill(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(
                                3,
                                (i) => Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 17,
                                    color: i < _lives
                                        ? const Color(0xFFFF4D6D)
                                        : Colors.white24,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          PouCircle3DBtn(
                            icon: _paused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 40,
                            color: const Color(0xFF334155),
                            onTap: _togglePause,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MeadowBackdropPainter extends CustomPainter {
  final double time;
  final bool isFever;
  const _MeadowBackdropPainter({required this.time, required this.isFever});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sky gradient (shifts to vibrant golden-pink sunset during Fever 2×!)
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isFever
              ? const [Color(0xFF7C3AED), Color(0xFFF472B6), Color(0xFFFEF08A)]
              : const [Color(0xFF0284C7), Color(0xFF38BDF8), Color(0xFFE0F2FE)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Rotating glowing sun with soft rays!
    final sunC = Offset(w * 0.82, h * 0.16);
    canvas.drawCircle(sunC, 76, Paint()..color = const Color(0xFFFEF08A).withOpacity(0.22));
    canvas.save();
    canvas.translate(sunC.dx, sunC.dy);
    canvas.rotate(time * 0.25);
    final rayP = Paint()
      ..color = const Color(0xFFFEF08A).withOpacity(0.42)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 10; i++) {
      final a = i * math.pi / 5;
      canvas.drawLine(
        Offset(math.cos(a) * 34, math.sin(a) * 34),
        Offset(math.cos(a) * 52, math.sin(a) * 52),
        rayP,
      );
    }
    canvas.restore();
    canvas.drawCircle(sunC, 29, Paint()..color = const Color(0xFFFDE047));
    canvas.drawCircle(sunC - const Offset(6, 6), 9, Paint()..color = Colors.white.withOpacity(0.45));

    // Layered drifting fluffy clouds
    void cloud(double bx, double by, double sc, double spd) {
      final x = ((bx + time * spd) % (w + 160)) - 80;
      final sh = Paint()..color = const Color(0xFFBAE6FD).withOpacity(0.65);
      final cp = Paint()..color = Colors.white.withOpacity(0.92);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, by + 10 * sc), width: 78 * sc, height: 22 * sc), Radius.circular(14 * sc)),
        sh,
      );
      canvas.drawCircle(Offset(x - 22 * sc, by + 2 * sc), 18 * sc, cp);
      canvas.drawCircle(Offset(x, by - 7 * sc), 24 * sc, cp);
      canvas.drawCircle(Offset(x + 24 * sc, by + 3 * sc), 17 * sc, cp);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, by + 6 * sc), width: 70 * sc, height: 18 * sc), Radius.circular(12 * sc)),
        cp,
      );
    }
    cloud(w * 0.15, h * 0.22, 1.05, 11);
    cloud(w * 0.62, h * 0.33, 0.78, 7.5);
    cloud(w * 0.35, h * 0.48, 0.65, 5.5);

    // Distant rolling hills
    final gTop = h * 0.81;
    canvas.drawOval(
      Rect.fromLTWH(-w * 0.20, gTop - 68, w * 0.88, 140),
      Paint()..color = const Color(0xFF86EFAC),
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.32, gTop - 52, w * 0.90, 125),
      Paint()..color = const Color(0xFF4ADE80),
    );

    // Cute white wooden picket fence!
    final fenceY = gTop - 22;
    canvas.drawRect(Rect.fromLTWH(0, fenceY + 6, w, 5), Paint()..color = const Color(0xFFF1F5F9));
    canvas.drawRect(Rect.fromLTWH(0, fenceY + 20, w, 5), Paint()..color = const Color(0xFFE2E8F0));
    for (double x = 8; x < w; x += 26) {
      final post = Path()
        ..moveTo(x, fenceY + 32)
        ..lineTo(x, fenceY)
        ..lineTo(x + 6, fenceY - 7)
        ..lineTo(x + 12, fenceY)
        ..lineTo(x + 12, fenceY + 32)
        ..close();
      canvas.drawPath(post, Paint()..color = Colors.white.withOpacity(0.94));
      canvas.drawPath(
        post,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 1.0..color = const Color(0xFF94A3B8).withOpacity(0.5),
      );
    }

    // Lush foreground meadow curve
    final ground = Path()
      ..moveTo(0, gTop + 8)
      ..quadraticBezierTo(w * 0.5, gTop - 16, w, gTop + 8)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      ground,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4ADE80), Color(0xFF22C55E), Color(0xFF15803D)],
        ).createShader(Rect.fromLTWH(0, gTop - 16, w, h - gTop + 16)),
    );

    // Tiny swaying wildflowers!
    const fCols = [Color(0xFFF472B6), Color(0xFFFEF08A), Colors.white, Color(0xFFC084FC)];
    for (int i = 0; i < 8; i++) {
      final fx = w * (0.07 + i * 0.125);
      final fy = gTop + 26 + (i.isEven ? 14 : 34);
      final sway = math.sin(time * 2.4 + i) * 3.0;
      canvas.drawCircle(Offset(fx + sway, fy), 5.0, Paint()..color = fCols[i % fCols.length]);
      canvas.drawCircle(Offset(fx + sway, fy), 2.1, Paint()..color = const Color(0xFFF59E0B));
    }
  }

  @override
  bool shouldRepaint(covariant _MeadowBackdropPainter oldDelegate) => true;
}

// =============================================================================
// MINI-GAME 2: SKY JUMP (5-Biome Cloud-to-Galaxy w/ Fragile Clouds & Jetpack!)
// =============================================================================
class _JumpPlatform {
  double x;
  double y;
  double width;
  bool isMoving;
  bool isFragile;
  bool broken;
  double moveDir;
  bool hasSpring;
  bool hasRocket;
  bool rocketTaken;
  bool hasCoin;
  bool coinTaken;

  _JumpPlatform({
    required this.x,
    required this.y,
    this.width = 0.25,
    this.isMoving = false,
    this.isFragile = false,
    this.moveDir = 1.0,
    this.hasSpring = false,
    this.hasRocket = false,
    this.hasCoin = false,
  })  : broken = false,
        rocketTaken = false,
        coinTaken = false;
}

class SkyJumpGameScreen extends StatefulWidget {
  const SkyJumpGameScreen({super.key});

  @override
  State<SkyJumpGameScreen> createState() => _SkyJumpGameScreenState();
}

class _SkyJumpGameScreenState extends State<SkyJumpGameScreen>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  bool _started = false;
  bool _paused = false;
  bool _finished = false;
  MiniGameReward? _reward;

  double _petX = 0.5;
  double _petY = 0.22;
  double _vy = 1.50;
  double _petTilt = 0.0;
  double _squash = 0.0;
  double _cameraY = 0.0;
  double _maxHeight = 0.0;
  double _highestPlatY = 0.0;
  double _bounceBoostTimer = 0.0;
  double _rocketTimer = 0.0;
  double _elapsed = 0.0;
  int _bonusCoins = 0;
  int _nextMilestone = 100;
  String? _milestoneText;
  double _milestoneTimer = 0.0;
  Size _arenaSize = const Size(380, 760);

  final List<_JumpPlatform> _platforms = [];
  final List<PouParticle> _particles = [];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _resetWorld();
  }

  void _resetWorld() {
    _petX = 0.5;
    _petY = 0.22;
    _vy = 1.54;
    _petTilt = 0.0;
    _squash = 0.0;
    _cameraY = 0.0;
    _maxHeight = 0.0;
    _bonusCoins = 0;
    _bounceBoostTimer = 0.0;
    _rocketTimer = 0.0;
    _elapsed = 0.0;
    _nextMilestone = 100;
    _milestoneText = null;
    _milestoneTimer = 0.0;
    _platforms.clear();
    _particles.clear();

    _platforms.add(_JumpPlatform(x: 0.5, y: 0.12, width: 0.36));
    _highestPlatY = 0.12;
    for (int i = 0; i < 13; i++) {
      _spawnNextPlatform();
    }
  }

  void _spawnNextPlatform() {
    final gap = 0.11 + _rng.nextDouble() * 0.052;
    _highestPlatY += gap;
    final difficulty = (_highestPlatY / 20.0).clamp(0.0, 1.0);
    final moving =
        _highestPlatY > 1.4 && _rng.nextDouble() < (0.14 + difficulty * 0.26);
    final fragile = !moving &&
        _highestPlatY > 2.4 &&
        _rng.nextDouble() < (0.10 + difficulty * 0.14);
    final spring = !moving && !fragile && _rng.nextDouble() < 0.15;
    final rocket = !moving && !fragile && !spring && _highestPlatY > 1.6 && _rng.nextDouble() < 0.045;
    final coin = !rocket && _rng.nextDouble() < 0.32;

    _platforms.add(_JumpPlatform(
      x: 0.16 + _rng.nextDouble() * 0.68,
      y: _highestPlatY,
      width: (0.26 - difficulty * 0.06).clamp(0.18, 0.26),
      isMoving: moving,
      isFragile: fragile,
      moveDir: _rng.nextBool() ? 1.0 : -1.0,
      hasSpring: spring,
      hasRocket: rocket,
      hasCoin: coin,
    ));
  }

  void _startGame() {
    _resetWorld();
    setState(() {
      _started = true;
      _paused = false;
      _finished = false;
      _reward = null;
    });
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _togglePause() {
    if (!_started || _finished) return;
    setState(() => _paused = !_paused);
    if (_paused) {
      _ticker.stop();
    } else {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _finishGame() {
    if (_finished) return;
    _ticker.stop();
    final meters = (_maxHeight * 120).round();
    final reward = context.read<PetProvider>().completeMiniGame(
          gameId: 'sky_jump',
          score: meters,
          bonusCoins: _bonusCoins,
        );
    setState(() {
      _finished = true;
      _paused = false;
      _reward = reward;
    });
  }

  double _worldToScreenY(double worldY) =>
      _arenaSize.height * (1.0 - (worldY - _cameraY));

  void _spawnCloudPuff(double nx, double worldY, Color col, {int count = 7}) {
    final sx = nx * _arenaSize.width;
    final sy = _worldToScreenY(worldY);
    for (int i = 0; i < count; i++) {
      _particles.add(PouParticle(
        x: sx + (_rng.nextDouble() - 0.5) * 44,
        y: sy,
        vx: (_rng.nextDouble() - 0.5) * 110,
        vy: 30 + _rng.nextDouble() * 75,
        size: 6 + _rng.nextDouble() * 6,
        decay: 1.8,
        gravity: 220,
        color: col,
        kind: PouParticleKind.crumb,
      ));
    }
  }

  void _onTick(Duration elapsed) {
    if (!_started || _paused || _finished) return;
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.036);
    _lastTick = elapsed;
    _elapsed += dt;

    _petTilt *= (1.0 - dt * 8.0).clamp(0.0, 1.0);
    if (_squash > 0) _squash = math.max(0.0, _squash - dt * 5.0);
    if (_bounceBoostTimer > 0) {
      _bounceBoostTimer = math.max(0.0, _bounceBoostTimer - dt);
    }
    if (_milestoneTimer > 0) {
      _milestoneTimer = math.max(0.0, _milestoneTimer - dt);
      if (_milestoneTimer <= 0) _milestoneText = null;
    }

    for (final p in _platforms) {
      if (!p.isMoving) continue;
      p.x += p.moveDir * 0.25 * dt;
      if (p.x < 0.14) {
        p.x = 0.14;
        p.moveDir = 1.0;
      } else if (p.x > 0.86) {
        p.x = 0.86;
        p.moveDir = -1.0;
      }
    }

    final prevY = _petY;
    if (_rocketTimer > 0) {
      _rocketTimer = math.max(0.0, _rocketTimer - dt);
      _vy = 2.65;
      _petY += _vy * dt;
      // Fiery jetpack exhaust particles!
      _particles.add(PouParticle(
        x: _petX * _arenaSize.width + (_rng.nextDouble() - 0.5) * 18,
        y: _worldToScreenY(_petY) + 4,
        vx: (_rng.nextDouble() - 0.5) * 45,
        vy: 160 + _rng.nextDouble() * 90,
        size: 9 + _rng.nextDouble() * 6,
        decay: 2.6,
        color: _rng.nextBool() ? const Color(0xFFFACC15) : const Color(0xFFF97316),
        kind: PouParticleKind.star,
      ));
    } else {
      _vy -= 3.12 * dt;
      _petY += _vy * dt;
    }

    if (_petX < 0.0) _petX += 1.0;
    if (_petX > 1.0) _petX -= 1.0;

    // Collect coins & rocket pickups!
    for (final p in _platforms) {
      if (p.hasCoin && !p.coinTaken) {
        if ((_petX - p.x).abs() < 0.11 && (_petY - (p.y + 0.075)).abs() < 0.08) {
          p.coinTaken = true;
          _bonusCoins += 2;
          HapticFeedback.selectionClick();
          _particles.add(PouParticle(
            x: p.x * _arenaSize.width,
            y: _worldToScreenY(p.y + 0.075),
            vy: -70,
            size: 14.5,
            decay: 1.25,
            color: const Color(0xFFFEF08A),
            kind: PouParticleKind.text,
            text: '+2 ♪',
          ));
        }
      }
      if (p.hasRocket && !p.rocketTaken) {
        if ((_petX - p.x).abs() < 0.12 && (_petY - (p.y + 0.06)).abs() < 0.09) {
          p.rocketTaken = true;
          _rocketTimer = 1.65;
          _bounceBoostTimer = 1.65;
          HapticFeedback.heavyImpact();
          _particles.add(PouParticle(
            x: p.x * _arenaSize.width,
            y: _worldToScreenY(p.y + 0.06),
            vy: -80,
            size: 16,
            decay: 0.95,
            color: const Color(0xFFFEF08A),
            kind: PouParticleKind.text,
            text: '🚀 TURBO ROKET!',
          ));
        }
      }
    }

    // Bounce on landing
    if (_vy < 0 && _rocketTimer <= 0) {
      for (final p in _platforms) {
        if (p.broken) continue;
        final withinX = (_petX - p.x).abs() < (p.width * 0.5 + 0.068);
        if (withinX && prevY >= p.y - 0.005 && _petY <= p.y + 0.028) {
          _petY = p.y;
          _squash = 1.0;
          if (p.isFragile) {
            p.broken = true;
            _vy = 1.44;
            _spawnCloudPuff(p.x, p.y, const Color(0xFFD97706), count: 10);
            HapticFeedback.lightImpact();
          } else if (p.hasSpring) {
            _vy = 2.48;
            _bounceBoostTimer = 0.65;
            _spawnCloudPuff(p.x, p.y, const Color(0xFFFACC15), count: 12);
            HapticFeedback.mediumImpact();
          } else {
            _vy = 1.50;
            _spawnCloudPuff(p.x, p.y, Colors.white, count: 5);
            HapticFeedback.selectionClick();
          }
          break;
        }
      }
    }

    if (_petY > _maxHeight) {
      _maxHeight = _petY;
      final m = (_maxHeight * 120).round();
      if (m >= _nextMilestone) {
        _milestoneText = '✨ ${_nextMilestone}m TERCAPAI!';
        _milestoneTimer = 1.6;
        _bonusCoins += 2;
        _nextMilestone = _nextMilestone < 500
            ? (_nextMilestone == 100 ? 250 : 500)
            : _nextMilestone + 500;
      }
    }
    if (_petY - _cameraY > 0.48) {
      _cameraY = _petY - 0.48;
    }

    while (_highestPlatY < _cameraY + 1.38) {
      _spawnNextPlatform();
    }
    _platforms.removeWhere((p) => p.y < _cameraY - 0.16);

    for (int i = _particles.length - 1; i >= 0; i--) {
      _particles[i].step(dt);
      if (_particles[i].life <= 0) _particles.removeAt(i);
    }

    if (_petY < _cameraY - 0.15) {
      HapticFeedback.heavyImpact();
      _finishGame();
      return;
    }

    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.read<PetProvider>().state;
    final theme = context.watch<ThemeProvider>();
    final accent = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
    final meters = (_maxHeight * 120).round();
    final sq = math.sin(_squash * math.pi * 2) * _squash * 0.18;

    return PopScope(
      canPop: !_started || _finished || _paused,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _togglePause();
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            _arenaSize = Size(w, h);
            double toScreenY(double worldY) => h * (1.0 - (worldY - _cameraY));

            final biomeLabel = meters < 250
                ? 'Pagi'
                : (meters < 600
                    ? 'Senja'
                    : (meters < 1000
                        ? 'Aurora'
                        : (meters < 1500 ? 'Bintang' : 'Galaksi')));

            return Stack(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) {
                    if (!_started || _paused || _finished) return;
                    setState(() {
                      _petX += (d.delta.dx / w) * 1.32;
                      if (_petX < 0.0) _petX += 1.0;
                      if (_petX > 1.0) _petX -= 1.0;
                      _petTilt = (d.delta.dx * 0.025).clamp(-0.26, 0.26);
                    });
                  },
                  child: Stack(
                    children: [
                      // 5-Biome Dynamic Altitude Backdrop!
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _SkyJumpBackdropPainter(
                            meters: meters.toDouble(),
                            cameraY: _cameraY,
                            time: _elapsed,
                          ),
                        ),
                      ),

                      // Custom fluffy vector cloud platforms!
                      for (final p in _platforms)
                        if (!p.broken) ...[
                          Positioned(
                            left: (p.x - p.width * 0.5) * w,
                            top: toScreenY(p.y) - 14,
                            child: SizedBox(
                              width: p.width * w,
                              height: 28,
                              child: CustomPaint(
                                painter: _FluffyCloudPlatformPainter(
                                  isMoving: p.isMoving,
                                  isFragile: p.isFragile,
                                ),
                              ),
                            ),
                          ),
                          if (p.hasSpring)
                            Positioned(
                              left: p.x * w - 16,
                              top: toScreenY(p.y) - 27,
                              child: Container(
                                width: 32,
                                height: 15,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF78350F), width: 1.8),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.keyboard_double_arrow_up_rounded,
                                  size: 13,
                                  color: Color(0xFF78350F),
                                ),
                              ),
                            ),
                          if (p.hasRocket && !p.rocketTaken)
                            Positioned(
                              left: p.x * w - 20,
                              top: toScreenY(p.y + 0.055) - 20,
                              child: const PetFoodIcon(id: 'rocket', size: 40),
                            ),
                          if (p.hasCoin && !p.coinTaken)
                            Positioned(
                              left: p.x * w - 14,
                              top: toScreenY(p.y + 0.075) - 14,
                              child: const PetMusicCoinIcon(size: 28),
                            ),
                        ],

                      // Particles
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(painter: PouParticlePainter(_particles)),
                        ),
                      ),

                      // Jumping Pet w/ squash, tilt & jetpack flame!
                      Positioned(
                        left: _petX * w - 41,
                        top: toScreenY(_petY) - 72,
                        child: Transform(
                          alignment: Alignment.bottomCenter,
                          transform: Matrix4.identity()
                            ..rotateZ(_petTilt)
                            ..scale(
                              (1.0 + sq).clamp(0.82, 1.24),
                              (1.0 - sq * 0.85).clamp(0.82, 1.24),
                              1.0,
                            ),
                          child: AnimatedZunifyPet(
                            species: pet.species,
                            accessory: pet.equippedAccessory,
                            outfit: pet.equippedOutfit,
                            mood: (_bounceBoostTimer > 0 || _rocketTimer > 0)
                                ? PetVisualMood.ecstatic
                                : PetVisualMood.happy,
                            style: _gamePetStyle(theme),
                            accentColor: _rocketTimer > 0 ? const Color(0xFFFACC15) : accent,
                            brutalBorderColor: theme.brutalBorderColor,
                            isLightCanvas: meters < 550,
                            size: 82,
                            showParticles: _bounceBoostTimer > 0 || _rocketTimer > 0,
                            showSparkles: _rocketTimer > 0,
                            lookAtOffset: Offset(_petTilt * 2.5, _vy > 0 ? -0.68 : 0.68),
                            mouthOpenRatio: (_bounceBoostTimer > 0 || _rocketTimer > 0) ? 0.72 : 0.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Milestone celebration banner!
                if (_milestoneText != null && _started && !_finished)
                  Positioned(
                    top: MediaQuery.viewPaddingOf(context).top + 64,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
                            ),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: const Color(0xFF78350F), width: 2),
                          ),
                          child: Text(
                            '$_milestoneText  +2 ♪',
                            style: const TextStyle(
                              color: Color(0xFF111827),
                              fontSize: 12.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Overlays
                if (!_started)
                  _ArcadeStartOverlay(
                    badge: const PetFoodIcon(id: 'rocket', size: 62),
                    title: 'Sky Jump',
                    description:
                        'Geser jari ke kiri/kanan buat arahkan ${pet.name} loncat menembus 5 langit sampai galaksi!',
                    tips: const [
                      '☁️ Awan Coklat = Rapuh',
                      '▲ Pegas = Super Jump',
                      '🚀 Roket = Turbo Terbang',
                    ],
                    bestLabel: 'Rekor Terbaik: ${pet.highScoreSkyJump}m',
                    accent: const Color(0xFF38BDF8),
                    pet: pet,
                    petStyle: _gamePetStyle(theme),
                    brutalBorderColor: theme.brutalBorderColor,
                    onStart: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                if (_paused && _started && !_finished)
                  _ArcadePauseOverlay(
                    title: 'Sky Jump',
                    accent: const Color(0xFF38BDF8),
                    onResume: _togglePause,
                    onRestart: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                if (_finished && _reward != null)
                  _MiniGameResultCard(
                    title: 'Sky Jump Selesai!',
                    scoreUnit: 'm',
                    reward: _reward!,
                    accent: const Color(0xFF38BDF8),
                    onReplay: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                // ALWAYS-ON-TOP HUD
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        PouCircle3DBtn(
                          icon: Icons.close_rounded,
                          size: 42,
                          color: const Color(0xFFEF4444),
                          tooltip: 'Kembali',
                          onTap: () => _safePopGame(context),
                        ),
                        if (_started && !_finished) ...[
                          const SizedBox(width: 8),
                          _HudPill(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${meters}m',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '• $biomeLabel',
                                  style: const TextStyle(
                                    color: Color(0xFF7DD3FC),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const PetMusicCoinIcon(size: 16),
                                const SizedBox(width: 3),
                                Text(
                                  '+$_bonusCoins',
                                  style: const TextStyle(
                                    color: Color(0xFFFEF08A),
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          PouCircle3DBtn(
                            icon: _paused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 40,
                            color: const Color(0xFF334155),
                            onTap: _togglePause,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SkyJumpBackdropPainter extends CustomPainter {
  final double meters;
  final double cameraY;
  final double time;

  const _SkyJumpBackdropPainter({
    required this.meters,
    required this.cameraY,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 5 smooth altitude biome gradients!
    Color top;
    Color bot;
    if (meters < 250) {
      final t = (meters / 250.0).clamp(0.0, 1.0);
      top = Color.lerp(const Color(0xFF0EA5E9), const Color(0xFF6366F1), t * 0.45)!;
      bot = Color.lerp(const Color(0xFFE0F2FE), const Color(0xFFFDE68A), t * 0.7)!;
    } else if (meters < 600) {
      final t = ((meters - 250) / 350.0).clamp(0.0, 1.0);
      top = Color.lerp(const Color(0xFF3B82F6), const Color(0xFF312E81), t)!;
      bot = Color.lerp(const Color(0xFFFDE68A), const Color(0xFFFB7185), t)!;
    } else if (meters < 1050) {
      final t = ((meters - 600) / 450.0).clamp(0.0, 1.0);
      top = Color.lerp(const Color(0xFF312E81), const Color(0xFF0F172A), t)!;
      bot = Color.lerp(const Color(0xFFFB7185), const Color(0xFF134E4A), t)!;
    } else {
      final t = ((meters - 1050) / 550.0).clamp(0.0, 1.0);
      top = Color.lerp(const Color(0xFF0F172A), const Color(0xFF05040E), t)!;
      bot = Color.lerp(const Color(0xFF134E4A), const Color(0xFF2E1065), t)!;
    }

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bot],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Hot-air balloon in daytime/sunset biomes!
    if (meters < 580) {
      final fade = (1.0 - (meters / 580.0)).clamp(0.0, 1.0);
      final bx = w * 0.80 + math.sin(time * 0.6) * 14;
      final by = h * 0.36 + (cameraY * 65) % (h * 0.8);
      final bp = Paint()..color = const Color(0xFFFB7185).withOpacity(0.55 * fade);
      canvas.drawCircle(Offset(bx, by), 22, bp);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(bx, by + 29), width: 11, height: 8),
        Paint()..color = const Color(0xFF92400E).withOpacity(0.5 * fade),
      );
    }

    // Soft parallax background clouds in lower altitude
    if (meters < 850) {
      final cOp = (1.0 - (meters / 850.0)).clamp(0.0, 1.0) * 0.34;
      final cp = Paint()..color = Colors.white.withOpacity(cOp);
      for (int i = 0; i < 4; i++) {
        final cx = ((w * (0.2 + i * 0.25)) + time * (6 + i * 2)) % (w + 120) - 60;
        final cy = ((h * (0.18 + i * 0.22)) + cameraY * 90) % (h + 80) - 40;
        canvas.drawCircle(Offset(cx - 18, cy), 18, cp);
        canvas.drawCircle(Offset(cx, cy - 8), 24, cp);
        canvas.drawCircle(Offset(cx + 20, cy), 17, cp);
      }
    }

    // Waving neon Aurora ribbons (550m - 1250m)
    if (meters > 520 && meters < 1300) {
      final aOp = (math.sin(((meters - 520) / 780.0).clamp(0.0, 1.0) * math.pi) * 0.34);
      final path = Path()..moveTo(0, h * 0.38);
      for (double x = 0; x <= w; x += 24) {
        final y = h * 0.32 + math.sin(x * 0.018 + time * 1.4) * 32;
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, h * 0.56)
        ..lineTo(0, h * 0.56)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF34D399).withOpacity(aOp),
              const Color(0xFF38BDF8).withOpacity(0),
            ],
          ).createShader(Rect.fromLTWH(0, h * 0.2, w, h * 0.4)),
      );
    }

    // Twinkling stars + ringed planet in stratosphere / galaxy!
    if (meters > 520) {
      final sOp = ((meters - 520) / 380.0).clamp(0.0, 1.0);
      for (int i = 0; i < 28; i++) {
        final sx = ((i * 73.1) % 100) / 100.0 * w;
        final sy = (((i * 41.7) % 100) / 100.0 * h + cameraY * 45) % h;
        final tw = 0.4 + 0.6 * math.sin(time * 3.0 + i * 1.3).abs();
        canvas.drawCircle(
          Offset(sx, sy),
          1.4 + (i % 3) * 0.9,
          Paint()..color = Colors.white.withOpacity(sOp * tw),
        );
      }
    }
    if (meters > 1100) {
      final pOp = ((meters - 1100) / 350.0).clamp(0.0, 1.0);
      final pc = Offset(w * 0.78, h * 0.28);
      canvas.drawCircle(pc, 42, Paint()..color = const Color(0xFFA78BFA).withOpacity(0.18 * pOp));
      canvas.drawCircle(pc, 26, Paint()..color = const Color(0xFFC084FC).withOpacity(0.75 * pOp));
      canvas.save();
      canvas.translate(pc.dx, pc.dy);
      canvas.rotate(-0.35);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 78, height: 18),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = const Color(0xFFFEF08A).withOpacity(0.65 * pOp),
      );
      canvas.restore();
    }

    // Grassy meadow launch ground at bottom (cameraY near 0)
    final groundY = h * (1.0 - (0.04 - cameraY));
    if (groundY < h + 40) {
      canvas.drawRect(
        Rect.fromLTWH(0, groundY, w, h - groundY + 40),
        Paint()..color = const Color(0xFF22C55E),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SkyJumpBackdropPainter oldDelegate) => true;
}

class _FluffyCloudPlatformPainter extends CustomPainter {
  final bool isMoving;
  final bool isFragile;
  const _FluffyCloudPlatformPainter({
    required this.isMoving,
    required this.isFragile,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final Color topCol;
    final Color botCol;
    final Color borderCol;
    if (isFragile) {
      topCol = const Color(0xFFFDE68A);
      botCol = const Color(0xFFB45309);
      borderCol = const Color(0xFF451A03);
    } else if (isMoving) {
      topCol = const Color(0xFFE0F2FE);
      botCol = const Color(0xFF0EA5E9);
      borderCol = const Color(0xFF0C4A6E);
    } else {
      topCol = const Color(0xFFFFFFFF);
      botCol = const Color(0xFFCBD5E1);
      borderCol = const Color(0xFF334155);
    }

    final p = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(2, h * 0.36, w - 4, h * 0.54),
        Radius.circular(h * 0.30),
      ))
      ..addOval(Rect.fromCenter(center: Offset(w * 0.26, h * 0.42), width: w * 0.34, height: h * 0.62))
      ..addOval(Rect.fromCenter(center: Offset(w * 0.52, h * 0.32), width: w * 0.42, height: h * 0.72))
      ..addOval(Rect.fromCenter(center: Offset(w * 0.76, h * 0.44), width: w * 0.32, height: h * 0.58));

    // Drop shadow
    canvas.drawPath(p.shift(const Offset(0, 3)), Paint()..color = Colors.black.withOpacity(0.24));
    canvas.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topCol, botCol],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = borderCol.withOpacity(0.65),
    );

    if (isFragile) {
      // Crisp zigzag crack lines!
      final crack = Path()
        ..moveTo(w * 0.44, h * 0.16)
        ..lineTo(w * 0.51, h * 0.48)
        ..lineTo(w * 0.46, h * 0.72)
        ..lineTo(w * 0.54, h * 0.88);
      canvas.drawPath(
        crack,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = const Color(0xFF451A03),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FluffyCloudPlatformPainter oldDelegate) =>
      oldDelegate.isMoving != isMoving || oldDelegate.isFragile != isFragile;
}

// =============================================================================
// MINI-GAME 3: MEMORY BEAT (Neon Concert DJ Stage w/ Spotlights & Hint!)
// =============================================================================
class MemoryBeatGameScreen extends StatefulWidget {
  const MemoryBeatGameScreen({super.key});

  @override
  State<MemoryBeatGameScreen> createState() => _MemoryBeatGameScreenState();
}

class _MemoryBeatGameScreenState extends State<MemoryBeatGameScreen>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  late final AnimationController _stageCtrl;
  final List<int> _sequence = [];
  int _inputIndex = 0;
  int _roundsCleared = 0;
  int? _litPad;
  bool _showingSequence = false;
  bool _started = false;
  bool _finished = false;
  bool _wrongShake = false;
  bool _roundHappy = false;
  bool _hintUsed = false;
  MiniGameReward? _reward;
  int _sessionToken = 0;

  static const _pads = [
    (label: 'DO', icon: Icons.music_note_rounded, color: Color(0xFF38BDF8), dark: Color(0xFF0369A1), look: Offset(-0.7, 0.3)),
    (label: 'RE', icon: Icons.favorite_rounded, color: Color(0xFFF472B6), dark: Color(0xFFBE185D), look: Offset(0.7, 0.3)),
    (label: 'MI', icon: Icons.star_rounded, color: Color(0xFFFACC15), dark: Color(0xFFB45309), look: Offset(-0.7, 0.85)),
    (label: 'FA', icon: Icons.bolt_rounded, color: Color(0xFF34D399), dark: Color(0xFF047857), look: Offset(0.7, 0.85)),
  ];

  @override
  void initState() {
    super.initState();
    _stageCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  void _startGame() {
    _sessionToken++;
    setState(() {
      _started = true;
      _finished = false;
      _reward = null;
      _sequence.clear();
      _inputIndex = 0;
      _roundsCleared = 0;
      _litPad = null;
      _wrongShake = false;
      _roundHappy = false;
      _hintUsed = false;
    });
    _nextRound();
  }

  Future<void> _replaySequenceHint() async {
    if (_hintUsed || _showingSequence || _finished || !_started) return;
    HapticFeedback.selectionClick();
    setState(() {
      _hintUsed = true;
      _inputIndex = 0;
    });
    await _playSequence();
  }

  Future<void> _playSequence() async {
    final tok = _sessionToken;
    setState(() {
      _showingSequence = true;
      _roundHappy = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 420));
    final speedMs = (440 - _sequence.length * 18).clamp(200, 440);
    for (final pad in _sequence) {
      if (!mounted || tok != _sessionToken) return;
      HapticFeedback.selectionClick();
      setState(() => _litPad = pad);
      await Future<void>.delayed(Duration(milliseconds: speedMs));
      if (!mounted || tok != _sessionToken) return;
      setState(() => _litPad = null);
      await Future<void>.delayed(const Duration(milliseconds: 145));
    }
    if (!mounted || tok != _sessionToken) return;
    setState(() => _showingSequence = false);
  }

  Future<void> _nextRound() async {
    _sequence.add(_rng.nextInt(4));
    _inputIndex = 0;
    await _playSequence();
  }

  Future<void> _onPadTap(int idx) async {
    if (!_started || _finished || _showingSequence) return;
    final tok = _sessionToken;
    HapticFeedback.lightImpact();
    setState(() => _litPad = idx);
    Future<void>.delayed(const Duration(milliseconds: 185), () {
      if (mounted && tok == _sessionToken && _litPad == idx) {
        setState(() => _litPad = null);
      }
    });

    if (_sequence[_inputIndex] == idx) {
      _inputIndex++;
      if (_inputIndex >= _sequence.length) {
        _roundsCleared++;
        HapticFeedback.mediumImpact();
        setState(() {
          _roundHappy = true;
          _showingSequence = true;
        });
        await Future<void>.delayed(const Duration(milliseconds: 520));
        if (mounted && tok == _sessionToken) {
          unawaited(_nextRound());
        }
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() => _wrongShake = true);
      await Future<void>.delayed(const Duration(milliseconds: 440));
      if (!mounted || tok != _sessionToken) return;
      final reward = context.read<PetProvider>().completeMiniGame(
            gameId: 'memory_beat',
            score: _roundsCleared,
          );
      setState(() {
        _wrongShake = false;
        _finished = true;
        _reward = reward;
      });
    }
  }

  @override
  void dispose() {
    _sessionToken++;
    _stageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.read<PetProvider>().state;
    final theme = context.watch<ThemeProvider>();
    final accent = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
    final activeColor = _litPad != null ? _pads[_litPad!].color : accent;
    final look = _litPad != null ? _pads[_litPad!].look : Offset.zero;
    final speedMult = (1.0 + _roundsCleared * 0.08).clamp(1.0, 2.2);

    return PopScope(
      canPop: true,
      child: Scaffold(
      backgroundColor: const Color(0xFF0A0B18),
      body: Stack(
        children: [
          // Animated Neon Concert Stage Backdrop!
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _stageCtrl,
              builder: (_, __) => CustomPaint(
                painter: _ConcertStagePainter(
                  phase: _stageCtrl.value,
                  activeColor: activeColor,
                  pulse: _litPad != null || _roundHappy ? 1.0 : 0.35,
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 54), // space for always-on-top HUD
                // Live Pet DJ with glowing spectrum ring!
                AnimatedZunifyPet(
                  species: pet.species,
                  accessory: pet.equippedAccessory,
                  outfit: pet.equippedOutfit,
                  mood: _roundHappy
                      ? PetVisualMood.ecstatic
                      : (_showingSequence ? PetVisualMood.vibing : PetVisualMood.happy),
                  style: _gamePetStyle(theme),
                  accentColor: activeColor,
                  brutalBorderColor: theme.brutalBorderColor,
                  size: 128,
                  showSparkles: _roundHappy,
                  lookAtOffset: look,
                  isShakingNo: _wrongShake,
                ),
                const SizedBox(height: 6),

                // Status & Hint Row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: (_roundHappy
                                    ? const Color(0xFF22C55E)
                                    : (_showingSequence
                                        ? const Color(0xFFFACC15)
                                        : const Color(0xFF38BDF8)))
                                .withOpacity(0.22),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: _roundHappy
                                  ? const Color(0xFF4ADE80)
                                  : (_showingSequence
                                      ? const Color(0xFFFACC15)
                                      : const Color(0xFF38BDF8)),
                              width: 1.6,
                            ),
                          ),
                          child: Text(
                            _roundHappy
                                ? 'Mantap! Lanjut ronde ${_roundsCleared + 1} ✨'
                                : (_showingSequence
                                    ? 'Perhatikan polanya... 👀 (${_sequence.length} nada)'
                                    : 'Giliran kamu! $_inputIndex / ${_sequence.length} 🎵'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      if (_started && !_finished && !_hintUsed && !_showingSequence) ...[
                        const SizedBox(width: 8),
                        Pou3DButton(
                          color: const Color(0xFFFACC15),
                          borderRadius: 99,
                          depth: 2.8,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          onTap: _replaySequenceHint,
                          child: const Text(
                            '💡 Ulang',
                            style: TextStyle(
                              color: Color(0xFF111827),
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Pattern progress LED dots!
                if (_sequence.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Wrap(
                      spacing: 6,
                      children: List.generate(
                        math.min(_sequence.length, 16),
                        (i) {
                          final done = !_showingSequence && i < _inputIndex;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            width: done ? 11 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: done
                                  ? const Color(0xFF4ADE80)
                                  : Colors.white24,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: done
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF4ADE80).withOpacity(0.75),
                                        blurRadius: 6,
                                      ),
                                    ]
                                  : null,
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                const SizedBox(height: 10),

                // 3D Glossy Beveled DJ Arcade Drum Pads (auto-scales on compact screens!)
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 350),
                        child: AspectRatio(
                          aspectRatio: 1.0,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0E1324).withOpacity(0.86),
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(color: Colors.white12, width: 2),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 20,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 4,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                        ),
                        itemBuilder: (context, i) {
                          final pad = _pads[i];
                          final lit = _litPad == i;
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _onPadTap(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 95),
                              margin: EdgeInsets.only(top: lit ? 6 : 0),
                              padding: EdgeInsets.only(bottom: lit ? 2 : 8),
                              decoration: BoxDecoration(
                                color: pad.dark,
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: lit ? Colors.white : const Color(0xFF0B0F1A),
                                  width: lit ? 3.0 : 2.4,
                                ),
                                boxShadow: lit
                                    ? [
                                        BoxShadow(
                                          color: pad.color.withOpacity(0.85),
                                          blurRadius: 30,
                                          spreadRadius: 4,
                                        ),
                                      ]
                                    : const [
                                        BoxShadow(
                                          color: Colors.black45,
                                          blurRadius: 8,
                                          offset: Offset(0, 5),
                                        ),
                                      ],
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: lit
                                        ? [Colors.white, pad.color]
                                        : [
                                            pad.color.withOpacity(0.55),
                                            pad.color.withOpacity(0.28),
                                          ],
                                  ),
                                  borderRadius: BorderRadius.circular(23),
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Positioned(
                                      top: 6,
                                      left: 18,
                                      right: 18,
                                      height: 12,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(lit ? 0.65 : 0.28),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                      ),
                                    ),
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          pad.icon,
                                          size: 46,
                                          color: lit ? const Color(0xFF111827) : Colors.white,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          pad.label,
                                          style: GoogleFonts.plusJakartaSans(
                                            color: lit ? const Color(0xFF111827) : Colors.white,
                                            fontSize: 17,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 1.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (!_started)
            _ArcadeStartOverlay(
              badge: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFC084FC), Color(0xFF7C3AED)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 34),
              ),
              title: 'Memory Beat',
              description:
                  'Hafalkan urutan lampu 4 drum pad DJ, lalu ulangi polanya di panggung konser!',
              tips: const [
                '🎵 +4 ♪ per ronde',
                '💡 1× Hint Ulang Pola',
                '⚡ Makin cepat tiap ronde',
              ],
              bestLabel: 'Rekor Terbaik: ${pet.highScoreMemoryBeat} ronde',
              accent: const Color(0xFFA78BFA),
              pet: pet,
              petStyle: _gamePetStyle(theme),
              brutalBorderColor: theme.brutalBorderColor,
              onStart: _startGame,
              onExit: () => _safePopGame(context),
            ),

          if (_finished && _reward != null)
            _MiniGameResultCard(
              title: 'Memory Beat Selesai!',
              scoreUnit: ' ronde',
              reward: _reward!,
              accent: const Color(0xFFA78BFA),
              onReplay: _startGame,
              onExit: () => _safePopGame(context),
            ),

          // ALWAYS-ON-TOP HUD
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  PouCircle3DBtn(
                    icon: Icons.close_rounded,
                    size: 42,
                    color: const Color(0xFFEF4444),
                    tooltip: 'Kembali',
                    onTap: () => _safePopGame(context),
                  ),
                  if (_started && !_finished) ...[
                    const SizedBox(width: 8),
                    _HudPill(
                      borderColor: activeColor.withOpacity(0.7),
                      child: Text(
                        'Ronde $_roundsCleared  •  ${speedMult.toStringAsFixed(1)}×  •  🏆 ${pet.highScoreMemoryBeat}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _ConcertStagePainter extends CustomPainter {
  final double phase;
  final Color activeColor;
  final double pulse;

  const _ConcertStagePainter({
    required this.phase,
    required this.activeColor,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(const Color(0xFF14112B), activeColor, 0.16 * pulse)!,
            const Color(0xFF090B17),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Sweeping spotlight beams!
    final sway = math.sin(phase * math.pi * 2) * 0.24;
    void beam(double ox, double tx, Color col) {
      final p = Path()
        ..moveTo(ox, 0)
        ..lineTo(tx - 95, h * 0.72)
        ..lineTo(tx + 95, h * 0.72)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [col.withOpacity(0.28 * pulse + 0.08), Colors.transparent],
          ).createShader(Rect.fromLTWH(0, 0, w, h * 0.72)),
      );
    }
    beam(w * 0.08, w * (0.48 + sway), activeColor);
    beam(w * 0.92, w * (0.52 - sway), const Color(0xFFF472B6));

    // Pulsing circular audio-spectrum ring behind the pet!
    final center = Offset(w * 0.5, h * 0.21);
    const bars = 28;
    for (int i = 0; i < bars; i++) {
      final a = (i / bars) * math.pi * 2 + phase * math.pi * 2 * 0.25;
      final wave = 0.5 + 0.5 * math.sin(phase * math.pi * 2 * 4 + i * 0.75);
      final r0 = 62.0;
      final r1 = r0 + (8 + wave * 24) * (0.45 + 0.75 * pulse);
      canvas.drawLine(
        Offset(center.dx + math.cos(a) * r0, center.dy + math.sin(a) * r0),
        Offset(center.dx + math.cos(a) * r1, center.dy + math.sin(a) * r1),
        Paint()
          ..color = activeColor.withOpacity(0.30 + 0.50 * pulse)
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // Perspective retro-neon grid on lower floor
    final horizY = h * 0.48;
    final gridP = Paint()
      ..color = activeColor.withOpacity(0.16)
      ..strokeWidth = 1.2;
    for (int i = -6; i <= 6; i++) {
      canvas.drawLine(
        Offset(w * 0.5 + i * 32, horizY),
        Offset(w * 0.5 + i * 96, h),
        gridP,
      );
    }
    for (int r = 0; r < 7; r++) {
      final t = (r + (phase * 4 % 1.0)) / 7.0;
      final y = horizY + (h - horizY) * (t * t);
      canvas.drawLine(Offset(0, y), Offset(w, y), gridP);
    }
  }

  @override
  bool shouldRepaint(covariant _ConcertStagePainter oldDelegate) => true;
}

// =============================================================================
// MINI-GAME 4 (NEW!): BUBBLE POP (45-Second Musical Combo Pop Arcade!)
// =============================================================================
class _BubbleTarget {
  double x; // 0.12..0.88
  double y; // 1.05 -> -0.10
  double speed;
  double radius; // px
  double swayOffset;
  final Color color;
  final String kind; // 'note' | 'gold' | 'time' | 'bomb'

  _BubbleTarget({
    required this.x,
    required this.y,
    required this.speed,
    required this.radius,
    required this.swayOffset,
    required this.color,
    required this.kind,
  });
}

class BubblePopGameScreen extends StatefulWidget {
  const BubblePopGameScreen({super.key});

  @override
  State<BubblePopGameScreen> createState() => _BubblePopGameScreenState();
}

class _BubblePopGameScreenState extends State<BubblePopGameScreen>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  bool _started = false;
  bool _paused = false;
  bool _finished = false;
  MiniGameReward? _reward;

  double _timeLeft = 45.0;
  double _elapsed = 0.0;
  double _spawnTimer = 0.0;
  int _score = 0;
  int _combo = 0;
  int _bonusCoins = 0;
  Offset _petLook = Offset.zero;
  double _petHappyTimer = 0.0;
  double _shakeTimer = 0.0;
  Size _arenaSize = const Size(380, 760);

  final List<_BubbleTarget> _bubbles = [];
  final List<PouParticle> _particles = [];

  static const _noteColors = [
    Color(0xFF38BDF8),
    Color(0xFFF472B6),
    Color(0xFF4ADE80),
    Color(0xFFA78BFA),
    Color(0xFFFB923C),
  ];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  void _startGame() {
    setState(() {
      _started = true;
      _paused = false;
      _finished = false;
      _reward = null;
      _timeLeft = 45.0;
      _elapsed = 0.0;
      _spawnTimer = 0.12;
      _score = 0;
      _combo = 0;
      _bonusCoins = 0;
      _petLook = Offset.zero;
      _petHappyTimer = 0.0;
      _shakeTimer = 0.0;
      _bubbles.clear();
      _particles.clear();
    });
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _togglePause() {
    if (!_started || _finished) return;
    setState(() => _paused = !_paused);
    if (_paused) {
      _ticker.stop();
    } else {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _finishGame() {
    if (_finished) return;
    _ticker.stop();
    final reward = context.read<PetProvider>().completeMiniGame(
          gameId: 'bubble_pop',
          score: _score,
          bonusCoins: _bonusCoins,
        );
    setState(() {
      _finished = true;
      _paused = false;
      _reward = reward;
    });
  }

  void _popBubbleTarget(_BubbleTarget b, double screenX, double screenY) {
    if (!_bubbles.remove(b)) return;
    _petLook = Offset(
      ((screenX / _arenaSize.width - 0.5) * 2.2).clamp(-1.0, 1.0),
      ((screenY / _arenaSize.height - 0.85) * 1.8).clamp(-1.0, 0.4),
    );

    // Expanding shockwave ring!
    _particles.add(PouParticle(
      x: screenX,
      y: screenY,
      size: b.radius * 0.9,
      decay: 2.6,
      color: b.color,
      kind: PouParticleKind.ring,
    ));

    if (b.kind == 'bomb') {
      HapticFeedback.heavyImpact();
      _combo = 0;
      _timeLeft = math.max(0.0, _timeLeft - 3.5);
      _shakeTimer = 0.32;
      for (int i = 0; i < 12; i++) {
        final a = i * math.pi * 2 / 12;
        _particles.add(PouParticle(
          x: screenX,
          y: screenY,
          vx: math.cos(a) * 140,
          vy: math.sin(a) * 140,
          size: 8,
          decay: 2.0,
          color: const Color(0xFFFF4D6D),
          kind: PouParticleKind.star,
        ));
      }
      _particles.add(PouParticle(
        x: screenX,
        y: screenY - 12,
        vy: -70,
        size: 16,
        decay: 1.2,
        color: const Color(0xFFFF5252),
        kind: PouParticleKind.text,
        text: 'DUAR! -3.5s',
      ));
    } else if (b.kind == 'gold') {
      HapticFeedback.mediumImpact();
      _combo++;
      _score += 3;
      _bonusCoins += 3;
      _petHappyTimer = 0.4;
      for (int i = 0; i < 10; i++) {
        final a = i * math.pi * 2 / 10;
        _particles.add(PouParticle(
          x: screenX,
          y: screenY,
          vx: math.cos(a) * 120,
          vy: math.sin(a) * 120,
          size: 12,
          decay: 1.7,
          color: const Color(0xFFFACC15),
          kind: PouParticleKind.coin,
        ));
      }
      _particles.add(PouParticle(
        x: screenX,
        y: screenY - 12,
        vy: -75,
        size: 16,
        decay: 1.1,
        color: const Color(0xFFFEF08A),
        kind: PouParticleKind.text,
        text: '+3  •  +3 ♪',
      ));
    } else if (b.kind == 'time') {
      HapticFeedback.mediumImpact();
      _combo++;
      _score += 2;
      _timeLeft = math.min(60.0, _timeLeft + 4.0);
      _petHappyTimer = 0.4;
      _particles.add(PouParticle(
        x: screenX,
        y: screenY - 12,
        vy: -75,
        size: 16,
        decay: 1.1,
        color: const Color(0xFF7DD3FC),
        kind: PouParticleKind.text,
        text: '+4 DETIK! ⏱',
      ));
    } else {
      HapticFeedback.selectionClick();
      _combo++;
      final gain = _combo >= 12 ? 3 : (_combo >= 6 ? 2 : 1);
      _score += gain;
      _petHappyTimer = 0.25;
      for (int i = 0; i < 7; i++) {
        final a = _rng.nextDouble() * math.pi * 2;
        final spd = 65 + _rng.nextDouble() * 90;
        _particles.add(PouParticle(
          x: screenX,
          y: screenY,
          vx: math.cos(a) * spd,
          vy: math.sin(a) * spd,
          size: 6 + _rng.nextDouble() * 4,
          decay: 2.2,
          color: b.color,
          kind: PouParticleKind.bubble,
        ));
      }
      _particles.add(PouParticle(
        x: screenX,
        y: screenY - 8,
        vy: -68,
        size: _combo >= 6 ? 16 : 14,
        decay: 1.4,
        color: Colors.white,
        kind: PouParticleKind.text,
        text: _combo >= 6 ? '+$gain ×$_combo' : '+$gain',
      ));
    }
    setState(() {});
  }

  void _onTick(Duration elapsed) {
    if (!_started || _paused || _finished) return;
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.04);
    _lastTick = elapsed;

    _elapsed += dt;
    _timeLeft -= dt;
    if (_petHappyTimer > 0) _petHappyTimer = math.max(0.0, _petHappyTimer - dt);
    if (_shakeTimer > 0) _shakeTimer = math.max(0.0, _shakeTimer - dt);

    if (_timeLeft <= 0) {
      _timeLeft = 0;
      _finishGame();
      return;
    }

    final diff = (_elapsed / 40.0).clamp(0.0, 1.0);
    _spawnTimer -= dt;
    if (_spawnTimer <= 0 && _bubbles.length < 13) {
      _spawnTimer = (0.58 - diff * 0.24).clamp(0.28, 0.58);
      final roll = _rng.nextDouble();
      final String kind;
      final Color col;
      final double rad;
      if (roll < 0.14 + diff * 0.08) {
        kind = 'bomb';
        col = const Color(0xFFFF4D6D);
        rad = 32;
      } else if (roll < 0.25) {
        kind = 'gold';
        col = const Color(0xFFFACC15);
        rad = 30;
      } else if (roll < 0.31 && _timeLeft < 34) {
        kind = 'time';
        col = const Color(0xFF38BDF8);
        rad = 31;
      } else {
        kind = 'note';
        col = _noteColors[_rng.nextInt(_noteColors.length)];
        rad = 30 + _rng.nextDouble() * 14;
      }
      _bubbles.add(_BubbleTarget(
        x: 0.14 + _rng.nextDouble() * 0.72,
        y: 1.04,
        speed: 0.20 + diff * 0.14 + _rng.nextDouble() * 0.11,
        radius: rad,
        swayOffset: _rng.nextDouble() * math.pi * 2,
        color: col,
        kind: kind,
      ));
    }

    for (int i = _bubbles.length - 1; i >= 0; i--) {
      final b = _bubbles[i];
      b.y -= b.speed * dt;
      if (b.y < -0.08) {
        _bubbles.removeAt(i);
        if (b.kind == 'note') _combo = 0;
      }
    }

    for (int i = _particles.length - 1; i >= 0; i--) {
      _particles[i].step(dt);
      if (_particles[i].life <= 0) _particles.removeAt(i);
    }

    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.read<PetProvider>().state;
    final theme = context.watch<ThemeProvider>();
    final accent = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
    final sxOff = _shakeTimer > 0 ? math.sin(_elapsed * 64) * 8.0 : 0.0;

    return PopScope(
      canPop: !_started || _finished || _paused,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _togglePause();
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            _arenaSize = Size(w, h);

            return Stack(
              children: [
                Transform.translate(
                  offset: Offset(sxOff, 0),
                  child: Stack(
                    children: [
                      // Vibrant Dream Lagoon Backdrop
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _BubbleLagoonPainter(time: _elapsed),
                        ),
                      ),

                      // Cheering pet at bottom tracking your pops!
                      Positioned(
                        left: w * 0.5 - 48,
                        bottom: MediaQuery.viewPaddingOf(context).bottom + 6,
                        child: IgnorePointer(
                          child: AnimatedZunifyPet(
                            species: pet.species,
                            accessory: pet.equippedAccessory,
                            outfit: pet.equippedOutfit,
                            mood: _shakeTimer > 0
                                ? PetVisualMood.sick
                                : (_petHappyTimer > 0
                                    ? PetVisualMood.ecstatic
                                    : PetVisualMood.vibing),
                            style: _gamePetStyle(theme),
                            accentColor: const Color(0xFFEC4899),
                            brutalBorderColor: theme.brutalBorderColor,
                            size: 96,
                            showParticles: false,
                            lookAtOffset: _petLook,
                            isShakingNo: _shakeTimer > 0,
                          ),
                        ),
                      ),

                      // Rising glossy iridescent clickable bubbles (object-safe for rapid multi-tap!)
                      for (final b in List<_BubbleTarget>.of(_bubbles))
                        Builder(
                          builder: (_) {
                            final sway = math.sin(_elapsed * 2.5 + b.swayOffset) * 18;
                            final bx = (b.x * w + sway).clamp(b.radius + 6, w - b.radius - 6);
                            final by = b.y * h;
                            return Positioned(
                              left: bx - b.radius,
                              top: by - b.radius,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (_) {
                                  if (_started && !_paused && !_finished) {
                                    _popBubbleTarget(b, bx, by);
                                  }
                                },
                                child: SizedBox(
                                  width: b.radius * 2,
                                  height: b.radius * 2,
                                  child: CustomPaint(
                                    painter: _GlossyBubblePainter(
                                      color: b.color,
                                      kind: b.kind,
                                      phase: _elapsed,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                      // Particle splash & shockwave layer
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(painter: PouParticlePainter(_particles)),
                        ),
                      ),
                    ],
                  ),
                ),

                if (!_started)
                  _ArcadeStartOverlay(
                    badge: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF472B6), Color(0xFFEC4899)],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.2),
                      ),
                      child: const Icon(Icons.bubble_chart_rounded, color: Colors.white, size: 34),
                    ),
                    title: 'Bubble Pop',
                    description:
                        'Pecahkan gelembung nada sebanyak-banyaknya dalam 45 detik buat kombo & koin!',
                    tips: const [
                      '★ Emas = +3 ♪',
                      '⏱ Biru = +4 Detik',
                      '💣 Merah Berduri = Hindari',
                    ],
                    bestLabel: 'Rekor Terbaik: ${pet.highScoreBubblePop}',
                    accent: const Color(0xFFEC4899),
                    pet: pet,
                    petStyle: _gamePetStyle(theme),
                    brutalBorderColor: theme.brutalBorderColor,
                    onStart: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                if (_paused && _started && !_finished)
                  _ArcadePauseOverlay(
                    title: 'Bubble Pop',
                    accent: const Color(0xFFEC4899),
                    onResume: _togglePause,
                    onRestart: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                if (_finished && _reward != null)
                  _MiniGameResultCard(
                    title: 'Bubble Pop Selesai!',
                    reward: _reward!,
                    accent: const Color(0xFFEC4899),
                    onReplay: _startGame,
                    onExit: () => _safePopGame(context),
                  ),

                // ALWAYS-ON-TOP HUD
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        PouCircle3DBtn(
                          icon: Icons.close_rounded,
                          size: 42,
                          color: const Color(0xFFEF4444),
                          tooltip: 'Kembali',
                          onTap: () => _safePopGame(context),
                        ),
                        if (_started && !_finished) ...[
                          const SizedBox(width: 8),
                          _HudPill(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$_score',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (_combo >= 4) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '×$_combo',
                                    style: const TextStyle(
                                      color: Color(0xFFF472B6),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 8),
                                const PetMusicCoinIcon(size: 16),
                                const SizedBox(width: 3),
                                Text(
                                  '+$_bonusCoins',
                                  style: const TextStyle(
                                    color: Color(0xFFFEF08A),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          _HudPill(
                            borderColor: _timeLeft <= 8
                                ? const Color(0xFFFF4D6D)
                                : accent.withOpacity(0.55),
                            child: Text(
                              '⏱ ${_timeLeft.ceil()}s',
                              style: TextStyle(
                                color: _timeLeft <= 8
                                    ? const Color(0xFFFFB3C1)
                                    : Colors.white,
                                fontSize: 13.2,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          PouCircle3DBtn(
                            icon: _paused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 40,
                            color: const Color(0xFF334155),
                            onTap: _togglePause,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BubbleLagoonPainter extends CustomPainter {
  final double time;
  const _BubbleLagoonPainter({required this.time});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0E7490), Color(0xFF155E75), Color(0xFF1E1B4B)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Underwater sunlit caustic shafts
    for (int i = 0; i < 4; i++) {
      final bx = w * (0.12 + i * 0.26) + math.sin(time * 0.8 + i) * 20;
      final ray = Path()
        ..moveTo(bx - 18, 0)
        ..lineTo(bx + 18, 0)
        ..lineTo(bx + 68, h * 0.78)
        ..lineTo(bx - 42, h * 0.78)
        ..close();
      canvas.drawPath(
        ray,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF67E8F9).withOpacity(0.14),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(0, 0, w, h * 0.78)),
      );
    }

    // Soft distant pastel seabed hills
    canvas.drawOval(
      Rect.fromLTWH(-40, h - 105, w * 0.75, 160),
      Paint()..color = const Color(0xFF312E81).withOpacity(0.75),
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.35, h - 92, w * 0.82, 150),
      Paint()..color = const Color(0xFF4C1D95).withOpacity(0.68),
    );
  }

  @override
  bool shouldRepaint(covariant _BubbleLagoonPainter oldDelegate) => true;
}

class _GlossyBubblePainter extends CustomPainter {
  final Color color;
  final String kind;
  final double phase;
  const _GlossyBubblePainter({
    required this.color,
    required this.kind,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.45;

    if (kind == 'bomb') {
      // Spiky pulsing red sea-mine bubble!
      final spikeP = Paint()
        ..color = const Color(0xFF991B1B)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + phase * 1.4;
        canvas.drawLine(
          c + Offset(math.cos(a) * r * 0.75, math.sin(a) * r * 0.75),
          c + Offset(math.cos(a) * r * 1.12, math.sin(a) * r * 1.12),
          spikeP,
        );
      }
      canvas.drawCircle(
        c,
        r * 0.86,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.3),
            colors: [Color(0xFFFF6B6B), Color(0xFFDC2626), Color(0xFF450A0A)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
      canvas.drawCircle(
        c,
        r * 0.86,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = Colors.white70,
      );
      final tp = TextPainter(
        text: const TextSpan(
          text: '✕',
          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - tp.height / 2));
      return;
    }

    // Translucent glossy soap bubble dome!
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.32, -0.35),
          colors: [
            Colors.white.withOpacity(0.55),
            color.withOpacity(kind == 'gold' ? 0.58 : 0.36),
            color.withOpacity(kind == 'gold' ? 0.85 : 0.65),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = kind == 'gold'
            ? const Color(0xFFFEF08A)
            : Colors.white.withOpacity(0.85),
    );
    // Specular oval highlight
    canvas.save();
    canvas.translate(c.dx - r * 0.34, c.dy - r * 0.34);
    canvas.rotate(-0.65);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.48, height: r * 0.24),
      Paint()..color = Colors.white.withOpacity(0.82),
    );
    canvas.restore();

    final glyph = kind == 'gold' ? '★' : (kind == 'time' ? '+4s' : '♪');
    final tp = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          color: Colors.white,
          fontSize: kind == 'time' ? 14 : 21,
          fontWeight: FontWeight.w900,
          shadows: const [Shadow(color: Colors.black54, blurRadius: 4)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GlossyBubblePainter oldDelegate) =>
      oldDelegate.kind == 'bomb';
}
