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
import '../widgets/zunify_pet_painter.dart';

PetRenderStyle _gamePetStyle(ThemeProvider t) {
  if (t.isClassicIpod) return PetRenderStyle.classicIpodPixel;
  if (t.isNeoBrutalism) return PetRenderStyle.neoBrutalism;
  return PetRenderStyle.liquidGlass;
}

// =============================================================================
// SHARED GAME OVER REWARD OVERLAY
// =============================================================================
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
      color: Colors.black.withOpacity(0.62),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        decoration: BoxDecoration(
          color: const Color(0xFF141826),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withOpacity(0.55), width: 1.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.45),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (reward.isNewBest)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  '🏆 REKOR BARU!',
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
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
            const SizedBox(height: 14),
            Text(
              '${reward.score}$scoreUnit',
              style: GoogleFonts.plusJakartaSans(
                color: accent,
                fontSize: 44,
                fontWeight: FontWeight.w900,
                height: 1.0,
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
                  bg: const Color(0xFFF59E0B),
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
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withOpacity(0.28)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: onExit,
                    child: const Text(
                      'Kembali',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: const Color(0xFF111111),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: onReplay,
                    child: const Text(
                      'Main Lagi',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ],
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
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: BoxDecoration(
        color: bg.withOpacity(0.20),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: bg.withOpacity(0.75), width: 1.2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: bg,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

// =============================================================================
// MINI-GAME 1: FOOD DROP (Iconic Pou Catch-the-Food!)
// =============================================================================
class _FallingDrop {
  double x; // 0.08..0.92 normalized width
  double y; // -0.05..1.05 normalized height
  double speed;
  final String emoji;
  final bool isHazard;
  final bool isCoin;
  final int points;

  _FallingDrop({
    required this.x,
    required this.y,
    required this.speed,
    required this.emoji,
    this.isHazard = false,
    this.isCoin = false,
    this.points = 1,
  });
}

class _FloatingScorePopup {
  double x;
  double y;
  double life; // 1.0 -> 0.0
  final String text;
  final Color color;

  _FloatingScorePopup({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
  }) : life = 1.0;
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
  bool _finished = false;
  MiniGameReward? _reward;

  double _petX = 0.5; // normalized 0.12..0.88
  int _score = 0;
  int _bonusCoins = 0;
  int _combo = 0;
  int _lives = 3;
  double _spawnTimer = 0.0;
  double _elapsed = 0.0;
  double _chewTimer = 0.0;
  double _hurtTimer = 0.0;

  final List<_FallingDrop> _drops = [];
  final List<_FloatingScorePopup> _popups = [];

  static const _goodEmojis = ['🍎', '🍩', '🍔', '🍕', '🍣', '🧋', '🍦', '🍰', '🍜'];
  static const _badEmojis = ['💣', '🥾', '🗑️'];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  void _startGame() {
    setState(() {
      _started = true;
      _finished = false;
      _reward = null;
      _petX = 0.5;
      _score = 0;
      _bonusCoins = 0;
      _combo = 0;
      _lives = 3;
      _spawnTimer = 0.25;
      _elapsed = 0.0;
      _chewTimer = 0.0;
      _hurtTimer = 0.0;
      _drops.clear();
      _popups.clear();
    });
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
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
      _reward = reward;
    });
  }

  void _onTick(Duration elapsed) {
    if (!_started || _finished) return;
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.04);
    _lastTick = elapsed;

    _elapsed += dt;
    if (_chewTimer > 0) _chewTimer = (_chewTimer - dt).clamp(0.0, 1.0);
    if (_hurtTimer > 0) _hurtTimer = (_hurtTimer - dt).clamp(0.0, 1.0);

    // Progressive spawn interval & fall speed
    final difficulty = (_elapsed / 40.0).clamp(0.0, 1.35);
    final spawnInterval = (0.86 - difficulty * 0.34).clamp(0.34, 0.86);
    _spawnTimer -= dt;
    if (_spawnTimer <= 0) {
      _spawnTimer = spawnInterval * (0.78 + _rng.nextDouble() * 0.44);
      final roll = _rng.nextDouble();
      final hazardChance = (0.18 + difficulty * 0.14).clamp(0.18, 0.36);
      if (roll < hazardChance) {
        _drops.add(_FallingDrop(
          x: 0.10 + _rng.nextDouble() * 0.80,
          y: -0.04,
          speed: 0.36 + difficulty * 0.24 + _rng.nextDouble() * 0.10,
          emoji: _badEmojis[_rng.nextInt(_badEmojis.length)],
          isHazard: true,
        ));
      } else if (roll < hazardChance + 0.12) {
        _drops.add(_FallingDrop(
          x: 0.10 + _rng.nextDouble() * 0.80,
          y: -0.04,
          speed: 0.34 + difficulty * 0.20,
          emoji: '🪙',
          isCoin: true,
          points: 2,
        ));
      } else {
        _drops.add(_FallingDrop(
          x: 0.10 + _rng.nextDouble() * 0.80,
          y: -0.04,
          speed: 0.30 + difficulty * 0.23 + _rng.nextDouble() * 0.09,
          emoji: _goodEmojis[_rng.nextInt(_goodEmojis.length)],
          points: 1,
        ));
      }
    }

    const catchY = 0.80;
    for (int i = _drops.length - 1; i >= 0; i--) {
      final d = _drops[i];
      d.y += d.speed * dt;
      final hitX = (d.x - _petX).abs() < 0.135;
      final hitY = (d.y - catchY).abs() < 0.068;

      if (hitX && hitY) {
        _drops.removeAt(i);
        if (d.isHazard) {
          HapticFeedback.heavyImpact();
          _lives--;
          _combo = 0;
          _hurtTimer = 0.55;
          _popups.add(_FloatingScorePopup(
            x: d.x,
            y: catchY - 0.06,
            text: 'Aduh! -1 ❤️',
            color: const Color(0xFFFF5252),
          ));
          if (_lives <= 0) {
            _finishGame();
            return;
          }
        } else if (d.isCoin) {
          HapticFeedback.lightImpact();
          _score += 2;
          _bonusCoins += 3;
          _combo++;
          _chewTimer = 0.25;
          _popups.add(_FloatingScorePopup(
            x: d.x,
            y: catchY - 0.06,
            text: '+3 ♪',
            color: const Color(0xFFFACC15),
          ));
        } else {
          HapticFeedback.selectionClick();
          _combo++;
          final gain = _combo >= 8 ? 2 : 1;
          _score += gain;
          _chewTimer = 0.28;
          _popups.add(_FloatingScorePopup(
            x: d.x,
            y: catchY - 0.06,
            text: _combo >= 5 ? '+$gain 🔥×$_combo' : '+$gain',
            color: const Color(0xFF4ADE80),
          ));
        }
      } else if (d.y > 1.03) {
        _drops.removeAt(i);
        if (!d.isHazard && !d.isCoin) {
          _combo = 0;
          if (_score >= 8) {
            _lives--;
            _popups.add(_FloatingScorePopup(
              x: d.x.clamp(0.15, 0.85),
              y: 0.91,
              text: 'Lewat! -1 ❤️',
              color: const Color(0xFFFB923C),
            ));
            if (_lives <= 0) {
              _finishGame();
              return;
            }
          }
        }
      }
    }

    for (int i = _popups.length - 1; i >= 0; i--) {
      _popups[i].y -= dt * 0.14;
      _popups[i].life -= dt * 1.4;
      if (_popups[i].life <= 0) _popups.removeAt(i);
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

    // Look at nearest falling good drop & open mouth excitedly when close!
    Offset look = const Offset(0, -0.55);
    double mouthOpen = 0.0;
    double bestDist = 99.0;
    for (final d in _drops) {
      if (d.isHazard || d.y > 0.84) continue;
      final dx = d.x - _petX;
      final dy = d.y - 0.80;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < bestDist) {
        bestDist = dist;
        look = Offset((dx * 3.0).clamp(-1.0, 1.0), (dy * 2.2).clamp(-1.0, 0.5));
        if (dist < 0.28 && d.y > 0.48) {
          mouthOpen = ((0.28 - dist) / 0.18).clamp(0.0, 1.0);
        }
      }
    }

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) {
              if (!_started || _finished) return;
              setState(() {
                _petX = (_petX + d.delta.dx / w).clamp(0.11, 0.89);
              });
            },
            onTapDown: (d) {
              if (!_started || _finished) return;
              setState(() {
                _petX = (d.localPosition.dx / w).clamp(0.11, 0.89);
              });
            },
            child: Stack(
              children: [
                // Sunny Pou outdoor sky + fluffy clouds + green meadow ground
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF38BDF8),
                        Color(0xFFBAE6FD),
                        Color(0xFFE0F2FE),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: h * 0.17,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.elliptical(260, 28),
                      ),
                    ),
                  ),
                ),

                // Falling foods, coins & hazards
                for (final d in _drops)
                  Positioned(
                    left: d.x * w - 22,
                    top: d.y * h - 22,
                    child: Text(
                      d.emoji,
                      style: TextStyle(
                        fontSize: d.isHazard ? 36 : 38,
                        shadows: const [
                          Shadow(
                            color: Colors.black26,
                            blurRadius: 6,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Player's actual customized Pet catching food!
                Positioned(
                  left: _petX * w - 54,
                  top: h * 0.80 - 54,
                  child: AnimatedZunifyPet(
                    species: pet.species,
                    accessory: pet.equippedAccessory,
                    outfit: pet.equippedOutfit,
                    mood: _hurtTimer > 0
                        ? PetVisualMood.sick
                        : (_chewTimer > 0
                            ? PetVisualMood.ecstatic
                            : PetVisualMood.happy),
                    style: _gamePetStyle(theme),
                    accentColor: accent,
                    brutalBorderColor: theme.brutalBorderColor,
                    isLightCanvas: true,
                    size: 108,
                    showParticles: false,
                    lookAtOffset: look,
                    mouthOpenRatio: _chewTimer > 0 ? 0.0 : mouthOpen,
                    isChewing: _chewTimer > 0,
                    isShakingNo: _hurtTimer > 0,
                  ),
                ),

                // Floating score popups
                for (final p in _popups)
                  Positioned(
                    left: (p.x * w - 45).clamp(8.0, w - 100),
                    top: p.y * h,
                    child: Opacity(
                      opacity: p.life.clamp(0.0, 1.0),
                      child: Text(
                        p.text,
                        style: GoogleFonts.plusJakartaSans(
                          color: p.color,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          shadows: const [
                            Shadow(color: Colors.black54, blurRadius: 4),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Top HUD
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        _HudCircleBtn(
                          icon: Icons.close_rounded,
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.45),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'Skor: $_score   •   ♪ +$_bonusCoins',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.45),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '❤️' * _lives + '🖤' * (3 - _lives),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (!_started)
                  _StartOverlay(
                    emoji: '🍔',
                    title: 'Food Drop',
                    description:
                        'Geser ${pet.name} ke kiri/kanan buat nangkap makanan & koin!\nHindari 💣 🥾 🗑️ (3 nyawa).',
                    bestLabel: 'Rekor Terbaik: ${pet.highScoreFoodDrop}',
                    accent: const Color(0xFFF59E0B),
                    onStart: _startGame,
                  ),

                if (_finished && _reward != null)
                  _MiniGameResultCard(
                    title: 'Food Drop Selesai!',
                    reward: _reward!,
                    accent: const Color(0xFFF59E0B),
                    onReplay: _startGame,
                    onExit: () => Navigator.pop(context),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================
// MINI-GAME 2: SKY JUMP (Iconic Pou Cloud Jumper!)
// =============================================================================
class _JumpPlatform {
  double x; // center normalized 0.14..0.86
  double y; // world Y (upward is negative or positive? Here: higher = larger worldY!)
  double width;
  bool isMoving;
  double moveDir;
  bool hasSpring;
  bool hasCoin;
  bool coinTaken;

  _JumpPlatform({
    required this.x,
    required this.y,
    this.width = 0.23,
    this.isMoving = false,
    this.moveDir = 1.0,
    this.hasSpring = false,
    this.hasCoin = false,
  }) : coinTaken = false;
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
  bool _finished = false;
  MiniGameReward? _reward;

  // World units: width = 0..1, height screen span = 1.0 (worldY increases UPWARD)
  double _petX = 0.5;
  double _petY = 0.22;
  double _vy = 1.42;
  double _cameraY = 0.0;
  double _maxHeight = 0.0;
  double _highestPlatY = 0.0;
  double _bounceBoostTimer = 0.0;
  int _bonusCoins = 0;

  final List<_JumpPlatform> _platforms = [];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _resetWorld();
  }

  void _resetWorld() {
    _petX = 0.5;
    _petY = 0.22;
    _vy = 1.50;
    _cameraY = 0.0;
    _maxHeight = 0.0;
    _bonusCoins = 0;
    _bounceBoostTimer = 0.0;
    _platforms.clear();

    // Guaranteed wide base cloud right below player
    _platforms.add(_JumpPlatform(x: 0.5, y: 0.12, width: 0.34));
    _highestPlatY = 0.12;
    for (int i = 0; i < 12; i++) {
      _spawnNextPlatform();
    }
  }

  void _spawnNextPlatform() {
    final gap = 0.115 + _rng.nextDouble() * 0.055;
    _highestPlatY += gap;
    final difficulty = (_highestPlatY / 18.0).clamp(0.0, 1.0);
    final moving = _highestPlatY > 1.8 && _rng.nextDouble() < (0.14 + difficulty * 0.28);
    final spring = !moving && _rng.nextDouble() < 0.14;
    final coin = _rng.nextDouble() < 0.30;
    _platforms.add(_JumpPlatform(
      x: 0.16 + _rng.nextDouble() * 0.68,
      y: _highestPlatY,
      width: (0.24 - difficulty * 0.055).clamp(0.165, 0.24),
      isMoving: moving,
      moveDir: _rng.nextBool() ? 1.0 : -1.0,
      hasSpring: spring,
      hasCoin: coin,
    ));
  }

  void _startGame() {
    _resetWorld();
    setState(() {
      _started = true;
      _finished = false;
      _reward = null;
    });
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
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
      _reward = reward;
    });
  }

  void _onTick(Duration elapsed) {
    if (!_started || _finished) return;
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.036);
    _lastTick = elapsed;

    if (_bounceBoostTimer > 0) {
      _bounceBoostTimer = (_bounceBoostTimer - dt).clamp(0.0, 1.0);
    }

    // Move moving clouds horizontally
    for (final p in _platforms) {
      if (!p.isMoving) continue;
      p.x += p.moveDir * 0.26 * dt;
      if (p.x < 0.14) {
        p.x = 0.14;
        p.moveDir = 1.0;
      } else if (p.x > 0.86) {
        p.x = 0.86;
        p.moveDir = -1.0;
      }
    }

    final prevY = _petY;
    _vy -= 3.15 * dt; // crisp snappy Pou gravity
    _petY += _vy * dt;

    // Classic screen horizontal wrap-around
    if (_petX < 0.0) _petX += 1.0;
    if (_petX > 1.0) _petX -= 1.0;

    // Collect floating coins
    for (final p in _platforms) {
      if (p.hasCoin && !p.coinTaken) {
        final dx = (_petX - p.x).abs();
        final dy = (_petY - (p.y + 0.075)).abs();
        if (dx < 0.10 && dy < 0.075) {
          p.coinTaken = true;
          _bonusCoins += 2;
          HapticFeedback.selectionClick();
        }
      }
    }

    // Bounce ONLY when falling down across platform top
    if (_vy < 0) {
      for (final p in _platforms) {
        final withinX = (_petX - p.x).abs() < (p.width * 0.5 + 0.065);
        if (withinX && prevY >= p.y && _petY <= p.y + 0.025) {
          _petY = p.y;
          if (p.hasSpring) {
            _vy = 2.38; // SUPER SPRING JUMP!
            _bounceBoostTimer = 0.55;
            HapticFeedback.mediumImpact();
          } else {
            _vy = 1.48;
            HapticFeedback.selectionClick();
          }
          break;
        }
      }
    }

    if (_petY > _maxHeight) _maxHeight = _petY;
    if (_petY - _cameraY > 0.48) {
      _cameraY = _petY - 0.48;
    }

    while (_highestPlatY < _cameraY + 1.35) {
      _spawnNextPlatform();
    }
    _platforms.removeWhere((p) => p.y < _cameraY - 0.15);

    if (_petY < _cameraY - 0.14) {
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

    // Dynamic altitude sky transition: Morning -> Sunset -> Space!
    final altT = (meters / 1400.0).clamp(0.0, 1.0);
    final skyTop = Color.lerp(
      const Color(0xFF0EA5E9),
      const Color(0xFF0F172A),
      altT,
    )!;
    final skyBot = Color.lerp(
      const Color(0xFFE0F2FE),
      const Color(0xFF312E81),
      altT,
    )!;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          double toScreenY(double worldY) => h * (1.0 - (worldY - _cameraY));

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) {
              if (!_started || _finished) return;
              setState(() {
                _petX += (d.delta.dx / w) * 1.28;
                if (_petX < 0.0) _petX += 1.0;
                if (_petX > 1.0) _petX -= 1.0;
              });
            },
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [skyTop, skyBot],
                    ),
                  ),
                ),

                // Platforms (clouds, moving ice clouds, golden spring pads)
                for (final p in _platforms) ...[
                  Positioned(
                    left: (p.x - p.width * 0.5) * w,
                    top: toScreenY(p.y) - 9,
                    child: Container(
                      width: p.width * w,
                      height: 18,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: p.isMoving
                              ? const [Color(0xFF7DD3FC), Color(0xFF0284C7)]
                              : const [Color(0xFFFFFFFF), Color(0xFFCBD5E1)],
                        ),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.black.withOpacity(0.16),
                          width: 1.2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 6,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (p.hasSpring)
                    Positioned(
                      left: p.x * w - 13,
                      top: toScreenY(p.y) - 21,
                      child: Container(
                        width: 26,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFACC15),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xFF854D0E), width: 1.4),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '▲',
                          style: TextStyle(fontSize: 8, color: Color(0xFF111111)),
                        ),
                      ),
                    ),
                  if (p.hasCoin && !p.coinTaken)
                    Positioned(
                      left: p.x * w - 12,
                      top: toScreenY(p.y + 0.075) - 12,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFACC15),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFB45309), width: 1.6),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '♪',
                          style: TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],

                // Jumping Pet
                Positioned(
                  left: _petX * w - 38,
                  top: toScreenY(_petY) - 68,
                  child: AnimatedZunifyPet(
                    species: pet.species,
                    accessory: pet.equippedAccessory,
                    outfit: pet.equippedOutfit,
                    mood: _bounceBoostTimer > 0
                        ? PetVisualMood.ecstatic
                        : PetVisualMood.happy,
                    style: _gamePetStyle(theme),
                    accentColor: accent,
                    brutalBorderColor: theme.brutalBorderColor,
                    isLightCanvas: altT < 0.5,
                    size: 76,
                    showParticles: _bounceBoostTimer > 0,
                    lookAtOffset: Offset(0, _vy > 0 ? -0.65 : 0.65),
                    mouthOpenRatio: _bounceBoostTimer > 0 ? 0.65 : 0.0,
                  ),
                ),

                // Top HUD
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        _HudCircleBtn(
                          icon: Icons.close_rounded,
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.45),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '${meters}m   •   ♪ +$_bonusCoins',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (!_started)
                  _StartOverlay(
                    emoji: '☁️',
                    title: 'Sky Jump',
                    description:
                        'Geser jari ke kiri/kanan buat arahkan ${pet.name} loncat naik ke awan!\nInjak pegas kuning ▲ buat lompatan super!',
                    bestLabel: 'Rekor Terbaik: ${pet.highScoreSkyJump}m',
                    accent: const Color(0xFF38BDF8),
                    onStart: _startGame,
                  ),

                if (_finished && _reward != null)
                  _MiniGameResultCard(
                    title: 'Sky Jump Selesai!',
                    scoreUnit: 'm',
                    reward: _reward!,
                    accent: const Color(0xFF38BDF8),
                    onReplay: _startGame,
                    onExit: () => Navigator.pop(context),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================
// MINI-GAME 3: MEMORY BEAT (Simon Says Musical 4-Pad Game!)
// =============================================================================
class MemoryBeatGameScreen extends StatefulWidget {
  const MemoryBeatGameScreen({super.key});

  @override
  State<MemoryBeatGameScreen> createState() => _MemoryBeatGameScreenState();
}

class _MemoryBeatGameScreenState extends State<MemoryBeatGameScreen> {
  final math.Random _rng = math.Random();
  final List<int> _sequence = [];
  int _inputIndex = 0;
  int _roundsCleared = 0;
  int? _litPad;
  bool _showingSequence = false;
  bool _started = false;
  bool _finished = false;
  bool _wrongShake = false;
  bool _roundHappy = false;
  MiniGameReward? _reward;
  int _sessionToken = 0;

  static const _pads = [
    (label: 'DO', icon: Icons.music_note_rounded, color: Color(0xFF38BDF8), look: Offset(-0.7, 0.3)),
    (label: 'RE', icon: Icons.favorite_rounded, color: Color(0xFFF472B6), look: Offset(0.7, 0.3)),
    (label: 'MI', icon: Icons.star_rounded, color: Color(0xFFFACC15), look: Offset(-0.7, 0.85)),
    (label: 'FA', icon: Icons.bolt_rounded, color: Color(0xFF34D399), look: Offset(0.7, 0.85)),
  ];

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
    });
    _nextRound();
  }

  Future<void> _nextRound() async {
    final tok = _sessionToken;
    _sequence.add(_rng.nextInt(4));
    _inputIndex = 0;
    setState(() {
      _showingSequence = true;
      _roundHappy = false;
    });

    await Future<void>.delayed(const Duration(milliseconds: 550));
    final speedMs = (440 - _sequence.length * 18).clamp(210, 440);
    for (final pad in _sequence) {
      if (!mounted || tok != _sessionToken) return;
      HapticFeedback.selectionClick();
      setState(() => _litPad = pad);
      await Future<void>.delayed(Duration(milliseconds: speedMs));
      if (!mounted || tok != _sessionToken) return;
      setState(() => _litPad = null);
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }
    if (!mounted || tok != _sessionToken) return;
    setState(() => _showingSequence = false);
  }

  Future<void> _onPadTap(int idx) async {
    if (!_started || _finished || _showingSequence) return;
    final tok = _sessionToken;
    HapticFeedback.lightImpact();
    setState(() => _litPad = idx);
    Future<void>.delayed(const Duration(milliseconds: 190), () {
      if (mounted && tok == _sessionToken && _litPad == idx) {
        setState(() => _litPad = null);
      }
    });

    if (_sequence[_inputIndex] == idx) {
      _inputIndex++;
      if (_inputIndex >= _sequence.length) {
        _roundsCleared++;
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
      await Future<void>.delayed(const Duration(milliseconds: 420));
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = context.read<PetProvider>().state;
    final theme = context.watch<ThemeProvider>();
    final accent = theme.isClassicIpod ? theme.ipodAccent : theme.accentColor;
    final look = _litPad != null ? _pads[_litPad!].look : Offset.zero;

    return Scaffold(
      backgroundColor: const Color(0xFF0E1120),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF171A30), Color(0xFF0B0E1A)],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      _HudCircleBtn(
                        icon: Icons.close_rounded,
                        onTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Ronde: $_roundsCleared   •   Rekor: ${pet.highScoreMemoryBeat}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedZunifyPet(
                  species: pet.species,
                  accessory: pet.equippedAccessory,
                  outfit: pet.equippedOutfit,
                  mood: _roundHappy
                      ? PetVisualMood.ecstatic
                      : (_showingSequence ? PetVisualMood.vibing : PetVisualMood.happy),
                  style: _gamePetStyle(theme),
                  accentColor: _litPad != null ? _pads[_litPad!].color : accent,
                  size: 132,
                  lookAtOffset: look,
                  isShakingNo: _wrongShake,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color: (_showingSequence
                            ? const Color(0xFFFACC15)
                            : const Color(0xFF34D399))
                        .withOpacity(0.16),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: (_showingSequence
                              ? const Color(0xFFFACC15)
                              : const Color(0xFF34D399))
                          .withOpacity(0.55),
                    ),
                  ),
                  child: Text(
                    _roundHappy
                        ? 'Hebat! Lanjut ronde berikutnya ✨'
                        : (_showingSequence
                            ? 'Perhatikan polanya... 👀 (${_sequence.length} nada)'
                            : 'Giliran kamu! Tap $_inputIndex/${_sequence.length} 🎵'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 34),
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 4,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                      ),
                      itemBuilder: (context, i) {
                        final pad = _pads[i];
                        final lit = _litPad == i;
                        return GestureDetector(
                          onTap: () => _onPadTap(i),
                          child: AnimatedScale(
                            scale: lit ? 0.94 : 1.0,
                            duration: const Duration(milliseconds: 110),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              decoration: BoxDecoration(
                                color: lit
                                    ? pad.color
                                    : pad.color.withOpacity(0.22),
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: lit
                                      ? Colors.white
                                      : pad.color.withOpacity(0.65),
                                  width: lit ? 3.2 : 1.8,
                                ),
                                boxShadow: lit
                                    ? [
                                        BoxShadow(
                                          color: pad.color.withOpacity(0.75),
                                          blurRadius: 28,
                                          spreadRadius: 3,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    pad.icon,
                                    size: 46,
                                    color: lit
                                        ? const Color(0xFF111111)
                                        : pad.color,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    pad.label,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: lit
                                          ? const Color(0xFF111111)
                                          : Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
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
                ),
              ],
            ),
          ),

          if (!_started)
            _StartOverlay(
              emoji: '🎵',
              title: 'Memory Beat',
              description:
                  'Hafalkan urutan lampu 4 pad nada, lalu ulangi dengan benar!\nTiap ronde dapat +4 ♪!',
              bestLabel: 'Rekor Terbaik: ${pet.highScoreMemoryBeat} ronde',
              accent: const Color(0xFFA78BFA),
              onStart: _startGame,
            ),

          if (_finished && _reward != null)
            _MiniGameResultCard(
              title: 'Memory Beat Selesai!',
              scoreUnit: ' ronde',
              reward: _reward!,
              accent: const Color(0xFFA78BFA),
              onReplay: _startGame,
              onExit: () => Navigator.pop(context),
            ),
        ],
      ),
    );
  }
}

class _HudCircleBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _HudCircleBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class _StartOverlay extends StatelessWidget {
  final String emoji;
  final String title;
  final String description;
  final String bestLabel;
  final Color accent;
  final VoidCallback onStart;

  const _StartOverlay({
    required this.emoji,
    required this.title,
    required this.description,
    required this.bestLabel,
    required this.accent,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.56),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 330),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF141826),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withOpacity(0.6), width: 1.8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              bestLabel,
              style: TextStyle(
                color: accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: const Color(0xFF111111),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: onStart,
                child: const Text(
                  'MULAI MAIN ▶',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
