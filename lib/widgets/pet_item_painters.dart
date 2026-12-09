import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/pet_model.dart';

// =============================================================================
// TACTILE 3D GLOSSY POU / ARCADE UI PRIMITIVES
// =============================================================================

/// Juicy, springy 3D glossy button with thick outline, top specular highlight,
/// bottom bevel extrusion lip, and guaranteed opaque hit-testing.
class Pou3DButton extends StatefulWidget {
  final Widget child;
  final Color color;
  final Color? darkColor;
  final Color borderColor;
  final double borderRadius;
  final double depth;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool enabled;
  final double? width;
  final double? height;
  final bool showGloss;

  const Pou3DButton({
    super.key,
    required this.child,
    required this.color,
    this.darkColor,
    this.borderColor = const Color(0xFF1A1E2E),
    this.borderRadius = 18,
    this.depth = 4.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.onTap,
    this.enabled = true,
    this.width,
    this.height,
    this.showGloss = true,
  });

  @override
  State<Pou3DButton> createState() => _Pou3DButtonState();
}

class _Pou3DButtonState extends State<Pou3DButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    final baseCol = active ? widget.color : const Color(0xFF475569);
    final topCol = Color.lerp(baseCol, Colors.white, 0.20)!;
    final lipCol = widget.darkColor ?? Color.lerp(baseCol, Colors.black, 0.36)!;
    final pressOffset = _pressed && active ? widget.depth * 0.72 : 0.0;
    final visibleDepth = math.max(1.2, widget.depth - pressOffset);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => setState(() => _pressed = true) : null,
      onTapUp: active ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: active ? () => setState(() => _pressed = false) : null,
      onTap: active
          ? () {
              HapticFeedback.selectionClick();
              widget.onTap?.call();
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        width: widget.width,
        height: widget.height,
        margin: EdgeInsets.only(top: pressOffset),
        padding: EdgeInsets.only(bottom: visibleDepth),
        decoration: BoxDecoration(
          color: lipCol,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(color: widget.borderColor, width: 2.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_pressed ? 0.16 : 0.34),
              blurRadius: _pressed ? 4 : 10,
              offset: Offset(0, _pressed ? 2 : 5),
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [topCol, baseCol],
            ),
            borderRadius: BorderRadius.circular(
              math.max(4.0, widget.borderRadius - 2.0),
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.showGloss)
                Positioned(
                  top: 2.5,
                  left: 10,
                  right: 10,
                  height: 7.5,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withOpacity(active ? 0.48 : 0.18),
                            Colors.white.withOpacity(0.0),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              Padding(padding: widget.padding, child: widget.child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Guaranteed 44x44+ tactile glossy circular 3D button (Back, Close, Pause, Settings).
class PouCircle3DBtn extends StatefulWidget {
  final IconData icon;
  final Color color;
  final Color iconColor;
  final double size;
  final double iconSize;
  final VoidCallback onTap;
  final String? tooltip;

  const PouCircle3DBtn({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = const Color(0xFF283048),
    this.iconColor = Colors.white,
    this.size = 44,
    this.iconSize = 21,
    this.tooltip,
  });

  @override
  State<PouCircle3DBtn> createState() => _PouCircle3DBtnState();
}

class _PouCircle3DBtnState extends State<PouCircle3DBtn> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final topCol = Color.lerp(widget.color, Colors.white, 0.24)!;
    final lipCol = Color.lerp(widget.color, Colors.black, 0.38)!;
    final btn = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 80),
        child: Container(
          width: widget.size,
          height: widget.size,
          padding: EdgeInsets.only(bottom: _down ? 1.5 : 3.8),
          decoration: BoxDecoration(
            color: lipCol,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF141824), width: 2.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [topCol, widget.color],
              ),
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: 3,
                  left: widget.size * 0.22,
                  right: widget.size * 0.22,
                  height: widget.size * 0.20,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.36),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Icon(widget.icon, color: widget.iconColor, size: widget.iconSize),
              ],
            ),
          ),
        ),
      ),
    );
    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: btn);
    }
    return btn;
  }
}

/// Embossed golden Music Notes (♪) coin counter pill like classic Pou!
class PouCoinBadge extends StatelessWidget {
  final int notes;
  final VoidCallback? onTap;
  final bool showPlus;

  const PouCoinBadge({
    super.key,
    required this.notes,
    this.onTap,
    this.showPlus = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 3.0),
        decoration: BoxDecoration(
          color: const Color(0xFF78350F),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFF1A1E2E), width: 2.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.32),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 4, 8, 4),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF3A2D18), Color(0xFF1F180D)],
            ),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PetMusicCoinIcon(size: 23),
              const SizedBox(width: 6),
              Text(
                '$notes',
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFFFEF08A),
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  shadows: const [
                    Shadow(color: Colors.black, blurRadius: 3, offset: Offset(0, 1)),
                  ],
                ),
              ),
              if (showPlus && onTap != null) ...[
                const SizedBox(width: 5),
                Container(
                  width: 17,
                  height: 17,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF052E16), width: 1.3),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.add_rounded, size: 12, color: Colors.white),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Iconic Pou circular glossy status dial with radial arc, bezel, shine, & label.
class PouStatusDial extends StatelessWidget {
  final String type; // 'hunger' | 'clean' | 'energy' | 'mood' | 'health'
  final String label;
  final double percent;
  final bool active;
  final String? badge;
  final VoidCallback onTap;

  const PouStatusDial({
    super.key,
    required this.type,
    required this.label,
    required this.percent,
    required this.active,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLow = percent < 36;
    final val = (percent / 100.0).clamp(0.0, 1.0);
    final ringColor = percent >= 62
        ? const Color(0xFF4ADE80)
        : (percent >= 36
            ? const Color(0xFFFACC15)
            : const Color(0xFFFF4D6D));
    final ringGlow = ringColor.withOpacity(active || isLow ? 0.55 : 0.20);

    final IconData iconData;
    final Color iconColor;
    switch (type) {
      case 'hunger':
        iconData = Icons.lunch_dining_rounded;
        iconColor = const Color(0xFFFBBF24);
      case 'clean':
        iconData = Icons.water_drop_rounded;
        iconColor = const Color(0xFF38BDF8);
      case 'energy':
        iconData = Icons.bolt_rounded;
        iconColor = const Color(0xFFFDE047);
      case 'health':
        iconData = Icons.favorite_rounded;
        iconColor = const Color(0xFFFF4D6D);
      default:
        iconData = Icons.sentiment_very_satisfied_rounded;
        iconColor = const Color(0xFFF472B6);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedScale(
        scale: active ? 1.08 : 1.0,
        duration: const Duration(milliseconds: 160),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF141824),
                    border: Border.all(
                      color: active
                          ? Colors.white
                          : (isLow ? const Color(0xFFFF4D6D) : const Color(0xFF141824)),
                      width: active ? 2.4 : 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: ringGlow,
                        blurRadius: active || isLow ? 14 : 6,
                        spreadRadius: active ? 1.5 : 0,
                      ),
                      const BoxShadow(
                        color: Colors.black45,
                        blurRadius: 6,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: CustomPaint(
                    painter: _StatusArcPainter(
                      value: val,
                      color: ringColor,
                      active: active,
                    ),
                    child: Center(
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color.lerp(const Color(0xFF28324B), iconColor, 0.22)!,
                              const Color(0xFF151B2C),
                            ],
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: 2.5,
                              left: 7,
                              right: 7,
                              height: 7,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.28),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                            Icon(
                              iconData,
                              color: iconColor,
                              size: 20,
                              shadows: const [
                                Shadow(color: Colors.black54, blurRadius: 3),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (badge != null)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF6B6B), Color(0xFFDC2626)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.6),
                      ),
                      alignment: Alignment.center,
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
            const SizedBox(height: 2.5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.2),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(active ? 0.78 : 0.52),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: active ? ringColor.withOpacity(0.90) : Colors.white12,
                  width: 0.9,
                ),
              ),
              child: Text(
                '$label ${percent.round()}%',
                maxLines: 1,
                style: TextStyle(
                  color: isLow ? const Color(0xFFFFB3C1) : Colors.white,
                  fontSize: 8.6,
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

class _StatusArcPainter extends CustomPainter {
  final double value;
  final Color color;
  final bool active;

  const _StatusArcPainter({
    required this.value,
    required this.color,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4.2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.6
        ..color = Colors.white.withOpacity(0.14),
    );

    if (value > 0.01) {
      final sweep = math.pi * 2 * value;
      final bright = Color.lerp(color, Colors.white, 0.35)!;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 6.0 : 5.4
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: -math.pi / 2 + math.pi * 2,
            colors: [bright, color, Color.lerp(color, Colors.black, 0.12)!],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StatusArcPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.color != color ||
      oldDelegate.active != active;
}

/// Comic speech bubble with crisp dark outline, inner gloss, and triangular tail.
class PouSpeechBubble extends StatelessWidget {
  final String text;
  const PouSpeechBubble({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SpeechBubbleTailPainter(),
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF1E293B), width: 2.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.28),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF0F172A),
            fontSize: 12.2,
            fontWeight: FontWeight.w900,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

class _SpeechBubbleTailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final y0 = size.height - 11.2;
    final tail = Path()
      ..moveTo(cx - 8, y0)
      ..lineTo(cx, size.height - 0.5)
      ..lineTo(cx + 8, y0)
      ..close();
    canvas.drawPath(tail, Paint()..color = const Color(0xFFF1F5F9));
    final stroke = Path()
      ..moveTo(cx - 8, y0 + 1)
      ..lineTo(cx, size.height - 0.5)
      ..lineTo(cx + 8, y0 + 1);
    canvas.drawPath(
      stroke,
      Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Textured 3D beveled room tray container styled per room theme!
class PouRoomTrayBox extends StatelessWidget {
  final Widget child;
  final Color topColor;
  final Color bottomColor;
  final Color rimColor;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;

  const PouRoomTrayBox({
    super.key,
    required this.child,
    required this.topColor,
    required this.bottomColor,
    required this.rimColor,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 10),
    this.margin = const EdgeInsets.symmetric(horizontal: 12),
    this.borderRadius = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.only(bottom: 4.5),
      decoration: BoxDecoration(
        color: Color.lerp(rimColor, Colors.black, 0.35),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: const Color(0xFF141824), width: 2.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.42),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [topColor, bottomColor],
          ),
          borderRadius: BorderRadius.circular(borderRadius - 2),
          border: Border.all(
            color: Colors.white.withOpacity(0.22),
            width: 1.2,
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

// =============================================================================
// REUSABLE 60FPS PARTICLE SYSTEM (Hearts, Stars, Coins, Bubbles, Crumbs, Text!)
// =============================================================================

enum PouParticleKind { heart, star, coin, bubble, crumb, splash, ring, text }

class PouParticle {
  double x;
  double y;
  double vx;
  double vy;
  double size;
  double life; // 1.0 -> 0.0
  double decay;
  double gravity;
  double rotation;
  double vRot;
  final Color color;
  final PouParticleKind kind;
  final String? text;

  PouParticle({
    required this.x,
    required this.y,
    this.vx = 0,
    this.vy = 0,
    this.size = 10,
    this.decay = 1.4,
    this.gravity = 0,
    this.rotation = 0,
    this.vRot = 0,
    required this.color,
    required this.kind,
    this.text,
  }) : life = 1.0;

  void step(double dt) {
    vy += gravity * dt;
    x += vx * dt;
    y += vy * dt;
    rotation += vRot * dt;
    life -= decay * dt;
  }
}

class PouParticlePainter extends CustomPainter {
  final List<PouParticle> particles;
  const PouParticlePainter(this.particles);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      if (p.life <= 0) continue;
      final a = p.life.clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(p.x, p.y);
      if (p.rotation != 0) canvas.rotate(p.rotation);

      switch (p.kind) {
        case PouParticleKind.heart:
          final s = p.size * (0.7 + 0.4 * math.sin(a * math.pi));
          final path = Path()
            ..moveTo(0, s * 0.42)
            ..cubicTo(-s * 0.9, -s * 0.15, -s * 0.55, -s * 0.85, 0, -s * 0.25)
            ..cubicTo(s * 0.55, -s * 0.85, s * 0.9, -s * 0.15, 0, s * 0.42)
            ..close();
          canvas.drawPath(path, Paint()..color = p.color.withOpacity(a));
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = Colors.white.withOpacity(a * 0.8),
          );
        case PouParticleKind.star:
          final r = p.size * (0.65 + 0.45 * a);
          final path = Path();
          for (int i = 0; i < 8; i++) {
            final ang = i * math.pi / 4;
            final rad = i.isEven ? r : r * 0.38;
            final px = math.cos(ang) * rad;
            final py = math.sin(ang) * rad;
            if (i == 0) {
              path.moveTo(px, py);
            } else {
              path.lineTo(px, py);
            }
          }
          path.close();
          canvas.drawPath(path, Paint()..color = p.color.withOpacity(a));
          canvas.drawCircle(
            Offset.zero,
            r * 0.26,
            Paint()..color = Colors.white.withOpacity(a * 0.9),
          );
        case PouParticleKind.coin:
          final r = p.size * 0.55;
          canvas.drawCircle(
            Offset.zero,
            r,
            Paint()..color = const Color(0xFFFACC15).withOpacity(a),
          );
          canvas.drawCircle(
            Offset.zero,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8
              ..color = const Color(0xFFB45309).withOpacity(a),
          );
          canvas.drawCircle(
            Offset(-r * 0.28, -r * 0.28),
            r * 0.25,
            Paint()..color = Colors.white.withOpacity(a * 0.75),
          );
        case PouParticleKind.bubble:
          final r = p.size * (0.85 + (1.0 - a) * 0.28);
          canvas.drawCircle(
            Offset.zero,
            r,
            Paint()..color = Colors.white.withOpacity(a * 0.30),
          );
          canvas.drawCircle(
            Offset.zero,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = p.color.withOpacity(a * 0.85),
          );
          canvas.drawCircle(
            Offset(-r * 0.32, -r * 0.32),
            r * 0.26,
            Paint()..color = Colors.white.withOpacity(a * 0.9),
          );
        case PouParticleKind.crumb:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size,
                height: p.size * 0.78,
              ),
              Radius.circular(p.size * 0.28),
            ),
            Paint()..color = p.color.withOpacity(a),
          );
        case PouParticleKind.splash:
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 0.7,
              height: p.size * 1.15,
            ),
            Paint()..color = p.color.withOpacity(a),
          );
        case PouParticleKind.ring:
          final r = p.size * (0.4 + (1.0 - a) * 1.8);
          canvas.drawCircle(
            Offset.zero,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = (3.5 * a).clamp(0.8, 4.0)
              ..color = p.color.withOpacity(a * 0.85),
          );
        case PouParticleKind.text:
          if (p.text != null) {
            final tp = TextPainter(
              text: TextSpan(
                text: p.text,
                style: TextStyle(
                  color: p.color.withOpacity(a),
                  fontSize: p.size,
                  fontWeight: FontWeight.w900,
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(a * 0.85),
                      blurRadius: 5,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
          }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant PouParticlePainter oldDelegate) => true;
}

// =============================================================================
// CUSTOM CARTOON VECTOR ART: 12 FOODS + HAZARDS + POWER-UPS + TOOLS!
// =============================================================================

class PetMusicCoinIcon extends StatelessWidget {
  final double size;
  const PetMusicCoinIcon({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MusicCoinPainter()),
    );
  }
}

class _MusicCoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.46;
    canvas.drawCircle(
      c + Offset(0, r * 0.08),
      r,
      Paint()..color = const Color(0xFFB45309),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [Color(0xFFFEF08A), Color(0xFFFACC15), Color(0xFFD97706)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.78,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.06).clamp(1.0, 2.2)
        ..color = const Color(0xFFFEF9C3).withOpacity(0.75),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.07).clamp(1.2, 2.4)
        ..color = const Color(0xFF78350F),
    );
    // Crisp ♪ symbol
    final tp = TextPainter(
      text: TextSpan(
        text: '♪',
        style: TextStyle(
          color: const Color(0xFF78350F),
          fontSize: size.width * 0.56,
          fontWeight: FontWeight.w900,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Custom-drawn glossy 3D cartoon vector art for all 12 foods, hazards & pickups!
/// Valid `id`: apple, donut, icecream, boba, pizza, burger, sushi, ramen, cake,
/// strawberry, fries, pancake, bomb, boot, trash, star, heart, rocket, coin.
class PetFoodIcon extends StatelessWidget {
  final String id;
  final double size;
  final double opacity;

  const PetFoodIcon({
    super.key,
    required this.id,
    this.size = 38,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final child = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _VectorFoodPainter(id)),
    );
    if (opacity < 0.999) {
      return Opacity(opacity: opacity, child: child);
    }
    return child;
  }
}

class _VectorFoodPainter extends CustomPainter {
  final String id;
  const _VectorFoodPainter(this.id);

  static const _ink = Color(0xFF1E1B24);

  Paint _stroke(double w) => Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final cx = size.width / 2;
    final cy = size.height / 2;
    final sw = (s * 0.055).clamp(1.3, 3.0);

    // Subtle bottom contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.39), width: s * 0.62, height: s * 0.14),
      Paint()..color = Colors.black.withOpacity(0.20),
    );

    switch (id) {
      case 'apple':
        _drawApple(canvas, cx, cy, s, sw);
      case 'strawberry':
        _drawStrawberry(canvas, cx, cy, s, sw);
      case 'donut':
        _drawDonut(canvas, cx, cy, s, sw);
      case 'icecream':
        _drawIceCream(canvas, cx, cy, s, sw);
      case 'boba':
        _drawBoba(canvas, cx, cy, s, sw);
      case 'pizza':
        _drawPizza(canvas, cx, cy, s, sw);
      case 'burger':
        _drawBurger(canvas, cx, cy, s, sw);
      case 'fries':
        _drawFries(canvas, cx, cy, s, sw);
      case 'sushi':
        _drawSushi(canvas, cx, cy, s, sw);
      case 'ramen':
        _drawRamen(canvas, cx, cy, s, sw);
      case 'pancake':
        _drawPancake(canvas, cx, cy, s, sw);
      case 'cake':
        _drawCake(canvas, cx, cy, s, sw);
      case 'bomb':
        _drawBomb(canvas, cx, cy, s, sw);
      case 'boot':
        _drawBoot(canvas, cx, cy, s, sw);
      case 'trash':
        _drawTrash(canvas, cx, cy, s, sw);
      case 'star':
        _drawGoldStar(canvas, cx, cy, s, sw);
      case 'heart':
        _drawHeartPickup(canvas, cx, cy, s, sw);
      case 'rocket':
        _drawRocket(canvas, cx, cy, s, sw);
      case 'coin':
        _MusicCoinPainter().paint(canvas, size);
      default:
        _drawApple(canvas, cx, cy, s, sw);
    }
  }

  void _drawApple(Canvas canvas, double cx, double cy, double s, double sw) {
    final p = Path()
      ..moveTo(cx, cy - s * 0.21)
      ..cubicTo(cx - s * 0.34, cy - s * 0.36, cx - s * 0.44, cy + s * 0.08, cx - s * 0.20, cy + s * 0.33)
      ..quadraticBezierTo(cx - s * 0.06, cy + s * 0.39, cx, cy + s * 0.31)
      ..quadraticBezierTo(cx + s * 0.06, cy + s * 0.39, cx + s * 0.20, cy + s * 0.33)
      ..cubicTo(cx + s * 0.44, cy + s * 0.08, cx + s * 0.34, cy - s * 0.36, cx, cy - s * 0.21)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: const [Color(0xFFFF7A7A), Color(0xFFEF4444), Color(0xFFB91C1C)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: s * 0.44)),
    );
    canvas.drawPath(p, _stroke(sw));
    // Glossy shine
    canvas.save();
    canvas.translate(cx - s * 0.16, cy - s * 0.05);
    canvas.rotate(-0.4);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: s * 0.11, height: s * 0.20),
      Paint()..color = Colors.white.withOpacity(0.58),
    );
    canvas.restore();
    // Stem
    canvas.drawLine(
      Offset(cx, cy - s * 0.20),
      Offset(cx + s * 0.03, cy - s * 0.38),
      Paint()
        ..color = const Color(0xFF78350F)
        ..strokeWidth = sw * 1.4
        ..strokeCap = StrokeCap.round,
    );
    // Green leaf
    final leaf = Path()
      ..moveTo(cx + s * 0.02, cy - s * 0.28)
      ..quadraticBezierTo(cx + s * 0.24, cy - s * 0.42, cx + s * 0.28, cy - s * 0.24)
      ..quadraticBezierTo(cx + s * 0.16, cy - s * 0.18, cx + s * 0.02, cy - s * 0.28)
      ..close();
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF22C55E));
    canvas.drawPath(leaf, _stroke(sw * 0.75));
  }

  void _drawStrawberry(Canvas canvas, double cx, double cy, double s, double sw) {
    final p = Path()
      ..moveTo(cx, cy + s * 0.36)
      ..cubicTo(cx - s * 0.38, cy + s * 0.16, cx - s * 0.36, cy - s * 0.24, cx, cy - s * 0.22)
      ..cubicTo(cx + s * 0.36, cy - s * 0.24, cx + s * 0.38, cy + s * 0.16, cx, cy + s * 0.36)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFFF8FA3), Color(0xFFF43F5E), Color(0xFFBE123C)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: s * 0.4)),
    );
    canvas.drawPath(p, _stroke(sw));
    // Seeds
    final seed = Paint()..color = const Color(0xFFFEF08A);
    for (final pt in const [(-0.14, -0.05), (0.0, -0.02), (0.14, -0.05), (-0.11, 0.10), (0.04, 0.12), (0.13, 0.08), (-0.03, 0.22)]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + pt.$1 * s, cy + pt.$2 * s), width: s * 0.045, height: s * 0.07),
        seed,
      );
    }
    // Crown leaves
    final crown = Path()
      ..moveTo(cx - s * 0.25, cy - s * 0.18)
      ..lineTo(cx - s * 0.10, cy - s * 0.27)
      ..lineTo(cx, cy - s * 0.38)
      ..lineTo(cx + s * 0.10, cy - s * 0.27)
      ..lineTo(cx + s * 0.25, cy - s * 0.18)
      ..lineTo(cx + s * 0.10, cy - s * 0.12)
      ..lineTo(cx, cy - s * 0.08)
      ..lineTo(cx - s * 0.10, cy - s * 0.12)
      ..close();
    canvas.drawPath(crown, Paint()..color = const Color(0xFF22C55E));
    canvas.drawPath(crown, _stroke(sw * 0.78));
  }

  void _drawDonut(Canvas canvas, double cx, double cy, double s, double sw) {
    final c = Offset(cx, cy + s * 0.02);
    final outer = s * 0.37;
    final inner = s * 0.125;
    // Dough ring (using Path evenOdd so center is transparent!)
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: c, radius: outer))
      ..addOval(Rect.fromCircle(center: c, radius: inner));
    canvas.drawPath(
      ring,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFCD34D), Color(0xFFD97706)],
        ).createShader(Rect.fromCircle(center: c, radius: outer)),
    );
    // Pink glaze wave
    final glaze = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCenter(center: c - Offset(0, s * 0.025), width: outer * 1.92, height: outer * 1.72))
      ..addOval(Rect.fromCircle(center: c, radius: inner));
    canvas.drawPath(
      glaze,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFFFBCFE8), Color(0xFFF472B6), Color(0xFFDB2777)],
        ).createShader(Rect.fromCircle(center: c, radius: outer)),
    );
    canvas.drawCircle(c, outer, _stroke(sw));
    canvas.drawCircle(c, inner, _stroke(sw));
    // Sprinkles!
    final spr = [
      (-0.18, -0.15, 0.5, const Color(0xFFFEF08A)),
      (0.16, -0.16, -0.6, const Color(0xFF38BDF8)),
      (0.22, 0.04, 0.9, const Color(0xFF4ADE80)),
      (-0.22, 0.06, -0.4, Colors.white),
      (0.02, -0.24, 0.1, const Color(0xFFF97316)),
      (-0.08, 0.21, 0.7, const Color(0xFF38BDF8)),
      (0.12, 0.19, -0.5, const Color(0xFFFEF08A)),
    ];
    for (final sp in spr) {
      canvas.save();
      canvas.translate(cx + sp.$1 * s, cy + sp.$2 * s);
      canvas.rotate(sp.$3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s * 0.10, height: s * 0.042),
          const Radius.circular(4),
        ),
        Paint()..color = sp.$4,
      );
      canvas.restore();
    }
  }

  void _drawIceCream(Canvas canvas, double cx, double cy, double s, double sw) {
    // Waffle cone
    final cone = Path()
      ..moveTo(cx - s * 0.21, cy + s * 0.01)
      ..lineTo(cx, cy + s * 0.40)
      ..lineTo(cx + s * 0.21, cy + s * 0.01)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFBBF24), Color(0xFFB45309)],
        ).createShader(Rect.fromLTWH(cx - s * 0.22, cy, s * 0.44, s * 0.42)),
    );
    canvas.drawPath(cone, _stroke(sw));
    // Waffle hatch lines
    final hatch = Paint()
      ..color = const Color(0xFF92400E).withOpacity(0.5)
      ..strokeWidth = sw * 0.55;
    canvas.drawLine(Offset(cx - s * 0.13, cy + s * 0.10), Offset(cx + s * 0.08, cy + s * 0.22), hatch);
    canvas.drawLine(Offset(cx + s * 0.13, cy + s * 0.10), Offset(cx - s * 0.08, cy + s * 0.22), hatch);
    // Mint scoop + strawberry swirl top
    final s1 = Offset(cx, cy - s * 0.05);
    canvas.drawCircle(s1, s * 0.23, Paint()..color = const Color(0xFF67E8F9));
    canvas.drawCircle(s1, s * 0.23, _stroke(sw));
    final s2 = Offset(cx, cy - s * 0.21);
    canvas.drawCircle(
      s2,
      s * 0.185,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFFFF1F2), Color(0xFFFDA4AF), Color(0xFFF43F5E)],
        ).createShader(Rect.fromCircle(center: s2, radius: s * 0.2)),
    );
    canvas.drawCircle(s2, s * 0.185, _stroke(sw));
    // Cherry
    canvas.drawCircle(Offset(cx + s * 0.02, cy - s * 0.36), s * 0.068, Paint()..color = const Color(0xFFEF4444));
    canvas.drawCircle(Offset(cx + s * 0.02, cy - s * 0.36), s * 0.068, _stroke(sw * 0.7));
  }

  void _drawBoba(Canvas canvas, double cx, double cy, double s, double sw) {
    // Wide straw
    canvas.save();
    canvas.translate(cx + s * 0.05, cy - s * 0.28);
    canvas.rotate(0.16);
    final straw = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: s * 0.10, height: s * 0.32),
      const Radius.circular(3),
    );
    canvas.drawRRect(straw, Paint()..color = const Color(0xFFA855F7));
    canvas.drawRRect(straw, _stroke(sw * 0.8));
    canvas.restore();
    // Cup trapezoid
    final cup = Path()
      ..moveTo(cx - s * 0.24, cy - s * 0.12)
      ..lineTo(cx - s * 0.17, cy + s * 0.35)
      ..quadraticBezierTo(cx, cy + s * 0.39, cx + s * 0.17, cy + s * 0.35)
      ..lineTo(cx + s * 0.24, cy - s * 0.12)
      ..close();
    canvas.drawPath(
      cup,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEDE9FE), Color(0xFFC4B5FD), Color(0xFFA78BFA)],
        ).createShader(Rect.fromLTWH(cx - s * 0.25, cy - s * 0.14, s * 0.5, s * 0.54)),
    );
    // Tapioca pearls at bottom
    final pearl = Paint()..color = const Color(0xFF1E1B4B);
    for (final pt in const [(-0.09, 0.28), (0.0, 0.30), (0.09, 0.28), (-0.05, 0.21), (0.06, 0.21)]) {
      canvas.drawCircle(Offset(cx + pt.$1 * s, cy + pt.$2 * s), s * 0.048, pearl);
    }
    canvas.drawPath(cup, _stroke(sw));
    // Lid dome rim
    final lid = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy - s * 0.13), width: s * 0.54, height: s * 0.10),
      const Radius.circular(8),
    );
    canvas.drawRRect(lid, Paint()..color = Colors.white);
    canvas.drawRRect(lid, _stroke(sw));
    // Vertical shine
    canvas.drawLine(
      Offset(cx - s * 0.14, cy - s * 0.03),
      Offset(cx - s * 0.10, cy + s * 0.20),
      Paint()
        ..color = Colors.white.withOpacity(0.55)
        ..strokeWidth = sw * 1.1
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawPizza(Canvas canvas, double cx, double cy, double s, double sw) {
    final slice = Path()
      ..moveTo(cx - s * 0.34, cy - s * 0.16)
      ..quadraticBezierTo(cx, cy - s * 0.36, cx + s * 0.34, cy - s * 0.16)
      ..lineTo(cx, cy + s * 0.38)
      ..close();
    canvas.drawPath(
      slice,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFDE047), Color(0xFFF59E0B)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: s * 0.4)),
    );
    // Crust arc
    final crust = Path()
      ..moveTo(cx - s * 0.35, cy - s * 0.15)
      ..quadraticBezierTo(cx, cy - s * 0.39, cx + s * 0.35, cy - s * 0.15)
      ..lineTo(cx + s * 0.29, cy - s * 0.06)
      ..quadraticBezierTo(cx, cy - s * 0.25, cx - s * 0.29, cy - s * 0.06)
      ..close();
    canvas.drawPath(crust, Paint()..color = const Color(0xFFD97706));
    canvas.drawPath(slice, _stroke(sw));
    canvas.drawPath(crust, _stroke(sw * 0.9));
    // Pepperoni discs
    for (final pt in const [(-0.11, -0.04, 0.08), (0.11, -0.02, 0.075), (0.0, 0.14, 0.07)]) {
      final c = Offset(cx + pt.$1 * s, cy + pt.$2 * s);
      canvas.drawCircle(c, pt.$3 * s, Paint()..color = const Color(0xFFDC2626));
      canvas.drawCircle(c, pt.$3 * s, _stroke(sw * 0.55));
    }
    // Basil dot
    canvas.drawCircle(Offset(cx - s * 0.02, cy + s * 0.01), s * 0.036, Paint()..color = const Color(0xFF22C55E));
  }

  void _drawBurger(Canvas canvas, double cx, double cy, double s, double sw) {
    // Bottom bun
    final bot = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.24), width: s * 0.72, height: s * 0.17),
      bottomLeft: Radius.circular(s * 0.11),
      bottomRight: Radius.circular(s * 0.11),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
    );
    canvas.drawRRect(bot, Paint()..color = const Color(0xFFD97706));
    canvas.drawRRect(bot, _stroke(sw));
    // Patty
    final patty = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.11), width: s * 0.76, height: s * 0.15),
      Radius.circular(s * 0.08),
    );
    canvas.drawRRect(patty, Paint()..color = const Color(0xFF5C2D16));
    canvas.drawRRect(patty, _stroke(sw));
    // Melted cheese triangle
    final ch = Path()
      ..moveTo(cx - s * 0.36, cy + s * 0.03)
      ..lineTo(cx + s * 0.36, cy + s * 0.03)
      ..lineTo(cx + s * 0.14, cy + s * 0.17)
      ..lineTo(cx - s * 0.06, cy + s * 0.08)
      ..lineTo(cx - s * 0.22, cy + s * 0.16)
      ..close();
    canvas.drawPath(ch, Paint()..color = const Color(0xFFFACC15));
    canvas.drawPath(ch, _stroke(sw * 0.75));
    // Lettuce wave
    final let = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy - s * 0.01), width: s * 0.80, height: s * 0.095),
      Radius.circular(s * 0.06),
    );
    canvas.drawRRect(let, Paint()..color = const Color(0xFF22C55E));
    canvas.drawRRect(let, _stroke(sw * 0.78));
    // Dome top bun
    final top = Path()
      ..moveTo(cx - s * 0.37, cy - s * 0.04)
      ..cubicTo(cx - s * 0.38, cy - s * 0.38, cx + s * 0.38, cy - s * 0.38, cx + s * 0.37, cy - s * 0.04)
      ..close();
    canvas.drawPath(
      top,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.25, -0.4),
          colors: [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFB45309)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy - s * 0.12), radius: s * 0.42)),
    );
    canvas.drawPath(top, _stroke(sw));
    // Sesame seeds
    final ses = Paint()..color = const Color(0xFFFEF9C3);
    for (final pt in const [(-0.16, -0.17), (0.0, -0.22), (0.16, -0.17), (-0.07, -0.12), (0.09, -0.12)]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + pt.$1 * s, cy + pt.$2 * s), width: s * 0.065, height: s * 0.036),
        ses,
      );
    }
  }

  void _drawFries(Canvas canvas, double cx, double cy, double s, double sw) {
    // Crispy golden fries sticks behind carton
    final sticks = [
      (-0.18, -0.28, -0.14),
      (-0.09, -0.34, -0.05),
      (0.0, -0.36, 0.0),
      (0.09, -0.33, 0.07),
      (0.18, -0.27, 0.16),
    ];
    for (final st in sticks) {
      canvas.save();
      canvas.translate(cx + st.$1 * s, cy + st.$2 * s + s * 0.18);
      canvas.rotate(st.$3);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: s * 0.11, height: s * 0.40),
        const Radius.circular(3),
      );
      canvas.drawRRect(r, Paint()..color = const Color(0xFFFACC15));
      canvas.drawRRect(r, _stroke(sw * 0.72));
      canvas.restore();
    }
    // Red box carton
    final box = Path()
      ..moveTo(cx - s * 0.28, cy - s * 0.06)
      ..quadraticBezierTo(cx, cy + s * 0.06, cx + s * 0.28, cy - s * 0.06)
      ..lineTo(cx + s * 0.21, cy + s * 0.36)
      ..lineTo(cx - s * 0.21, cy + s * 0.36)
      ..close();
    canvas.drawPath(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEF4444), Color(0xFFB91C1C)],
        ).createShader(Rect.fromLTWH(cx - s * 0.3, cy - s * 0.08, s * 0.6, s * 0.45)),
    );
    canvas.drawPath(box, _stroke(sw));
    // Gold emblem dot
    canvas.drawCircle(Offset(cx, cy + s * 0.18), s * 0.08, Paint()..color = const Color(0xFFFACC15));
  }

  void _drawSushi(Canvas canvas, double cx, double cy, double s, double sw) {
    // Rice pillow
    final rice = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.11), width: s * 0.66, height: s * 0.32),
      Radius.circular(s * 0.14),
    );
    canvas.drawRRect(rice, Paint()..color = const Color(0xFFF8FAFC));
    canvas.drawRRect(rice, _stroke(sw));
    // Salmon slice draped over top
    final sal = Path()
      ..moveTo(cx - s * 0.38, cy + s * 0.04)
      ..cubicTo(cx - s * 0.32, cy - s * 0.28, cx + s * 0.32, cy - s * 0.28, cx + s * 0.38, cy + s * 0.04)
      ..quadraticBezierTo(cx, cy + s * 0.12, cx - s * 0.38, cy + s * 0.04)
      ..close();
    canvas.drawPath(
      sal,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFB7185), Color(0xFFFB923C)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy - s * 0.06), radius: s * 0.38)),
    );
    // White salmon marbling stripes
    final stripe = Paint()
      ..color = Colors.white.withOpacity(0.55)
      ..strokeWidth = sw * 0.85
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx - s * 0.22, cy - s * 0.08), Offset(cx - s * 0.14, cy + s * 0.03), stripe);
    canvas.drawLine(Offset(cx + s * 0.14, cy - s * 0.10), Offset(cx + s * 0.22, cy + s * 0.02), stripe);
    canvas.drawPath(sal, _stroke(sw));
    // Nori seaweed belt
    final nori = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.03), width: s * 0.16, height: s * 0.44),
      const Radius.circular(3),
    );
    canvas.drawRRect(nori, Paint()..color = const Color(0xFF1E293B));
    canvas.drawRRect(nori, _stroke(sw * 0.7));
  }

  void _drawRamen(Canvas canvas, double cx, double cy, double s, double sw) {
    // Chopsticks sticking up
    final chop = Paint()
      ..color = const Color(0xFFD97706)
      ..strokeWidth = sw * 1.15
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx + s * 0.04, cy - s * 0.08), Offset(cx + s * 0.30, cy - s * 0.36), chop);
    canvas.drawLine(Offset(cx + s * 0.11, cy - s * 0.06), Offset(cx + s * 0.37, cy - s * 0.28), chop);
    // Broth & noodles oval
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy - s * 0.02), width: s * 0.74, height: s * 0.26),
      Paint()..color = const Color(0xFFFDE047),
    );
    // Narutomaki fishcake + half egg
    canvas.drawCircle(Offset(cx - s * 0.15, cy - s * 0.07), s * 0.11, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(cx - s * 0.15, cy - s * 0.07), s * 0.055, Paint()..color = const Color(0xFFF472B6));
    canvas.drawCircle(Offset(cx - s * 0.15, cy - s * 0.07), s * 0.11, _stroke(sw * 0.7));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + s * 0.10, cy - s * 0.08), width: s * 0.20, height: s * 0.15),
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(Offset(cx + s * 0.10, cy - s * 0.08), s * 0.055, Paint()..color = const Color(0xFFF97316));
    // Red ceramic bowl
    final bowl = Path()
      ..moveTo(cx - s * 0.39, cy - s * 0.02)
      ..lineTo(cx + s * 0.39, cy - s * 0.02)
      ..cubicTo(cx + s * 0.37, cy + s * 0.37, cx - s * 0.37, cy + s * 0.37, cx - s * 0.39, cy - s * 0.02)
      ..close();
    canvas.drawPath(
      bowl,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEF4444), Color(0xFF991B1B)],
        ).createShader(Rect.fromLTWH(cx - s * 0.4, cy, s * 0.8, s * 0.4)),
    );
    // Gold stripe on bowl
    canvas.drawLine(
      Offset(cx - s * 0.32, cy + s * 0.09),
      Offset(cx + s * 0.32, cy + s * 0.09),
      Paint()
        ..color = const Color(0xFFFACC15)
        ..strokeWidth = sw * 1.1,
    );
    canvas.drawPath(bowl, _stroke(sw));
  }

  void _drawPancake(Canvas canvas, double cx, double cy, double s, double sw) {
    // White plate
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.28), width: s * 0.84, height: s * 0.20),
      Paint()..color = const Color(0xFFF1F5F9),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.28), width: s * 0.84, height: s * 0.20),
      _stroke(sw * 0.8),
    );
    // 3 stacked golden pancakes
    for (int i = 0; i < 3; i++) {
      final y = cy + s * (0.18 - i * 0.13);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, y), width: s * (0.68 - i * 0.04), height: s * 0.16),
        Radius.circular(s * 0.09),
      );
      canvas.drawRRect(r, Paint()..color = i == 2 ? const Color(0xFFF59E0B) : const Color(0xFFD97706));
      canvas.drawRRect(r, _stroke(sw * 0.85));
    }
    // Dripping honey glaze
    final honey = Path()
      ..moveTo(cx - s * 0.22, cy - s * 0.12)
      ..lineTo(cx + s * 0.22, cy - s * 0.12)
      ..quadraticBezierTo(cx + s * 0.18, cy + s * 0.12, cx + s * 0.10, cy + s * 0.02)
      ..quadraticBezierTo(cx, cy + s * 0.18, cx - s * 0.08, cy + s * 0.03)
      ..quadraticBezierTo(cx - s * 0.18, cy + s * 0.10, cx - s * 0.22, cy - s * 0.12)
      ..close();
    canvas.drawPath(honey, Paint()..color = const Color(0xFF92400E).withOpacity(0.85));
    // Butter pat
    final but = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy - s * 0.21), width: s * 0.22, height: s * 0.12),
      const Radius.circular(3),
    );
    canvas.drawRRect(but, Paint()..color = const Color(0xFFFEF08A));
    canvas.drawRRect(but, _stroke(sw * 0.72));
  }

  void _drawCake(Canvas canvas, double cx, double cy, double s, double sw) {
    // Wedge shortcake slice
    final front = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.13), width: s * 0.70, height: s * 0.38),
      const Radius.circular(6),
    );
    canvas.drawRRect(front, Paint()..color = const Color(0xFFFDE68A));
    // Middle cream & strawberry layer
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.13), width: s * 0.68, height: s * 0.12),
      Paint()..color = const Color(0xFFF472B6),
    );
    canvas.drawRRect(front, _stroke(sw));
    // Fluffy white icing top triangle
    final top = Path()
      ..moveTo(cx - s * 0.36, cy - s * 0.04)
      ..lineTo(cx + s * 0.14, cy - s * 0.26)
      ..lineTo(cx + s * 0.36, cy - s * 0.04)
      ..close();
    canvas.drawPath(top, Paint()..color = Colors.white);
    canvas.drawPath(top, _stroke(sw));
    // Strawberry on top
    final sb = Offset(cx + s * 0.05, cy - s * 0.23);
    canvas.drawCircle(sb, s * 0.11, Paint()..color = const Color(0xFFEF4444));
    canvas.drawCircle(sb, s * 0.11, _stroke(sw * 0.8));
    canvas.drawCircle(sb - Offset(s * 0.03, s * 0.03), s * 0.03, Paint()..color = Colors.white70);
  }

  void _drawBomb(Canvas canvas, double cx, double cy, double s, double sw) {
    final c = Offset(cx, cy + s * 0.08);
    // Red danger halo ring
    canvas.drawCircle(c, s * 0.42, Paint()..color = const Color(0xFFFF4D6D).withOpacity(0.28));
    // Fuse cap & rope
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx + s * 0.06, cy - s * 0.22), width: s * 0.16, height: s * 0.11),
      Paint()..color = const Color(0xFF475569),
    );
    final fuse = Path()
      ..moveTo(cx + s * 0.08, cy - s * 0.26)
      ..quadraticBezierTo(cx + s * 0.22, cy - s * 0.40, cx + s * 0.30, cy - s * 0.30);
    canvas.drawPath(
      fuse,
      Paint()
        ..color = const Color(0xFFF59E0B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw * 1.15
        ..strokeCap = StrokeCap.round,
    );
    // Spark burst
    canvas.drawCircle(Offset(cx + s * 0.31, cy - s * 0.30), s * 0.10, Paint()..color = const Color(0xFFEF4444));
    canvas.drawCircle(Offset(cx + s * 0.31, cy - s * 0.30), s * 0.055, Paint()..color = const Color(0xFFFEF08A));
    // Sphere
    canvas.drawCircle(
      c,
      s * 0.31,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [Color(0xFF64748B), Color(0xFF1E293B), Color(0xFF090B12)],
        ).createShader(Rect.fromCircle(center: c, radius: s * 0.31)),
    );
    canvas.drawCircle(c, s * 0.31, _stroke(sw));
    canvas.drawCircle(c - Offset(s * 0.11, s * 0.11), s * 0.07, Paint()..color = Colors.white.withOpacity(0.45));
    // Angry X mark
    final xp = Paint()
      ..color = const Color(0xFFFF5252)
      ..strokeWidth = sw * 1.1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c + Offset(-s * 0.09, -s * 0.05), c + Offset(s * 0.09, s * 0.13), xp);
    canvas.drawLine(c + Offset(s * 0.09, -s * 0.05), c + Offset(-s * 0.09, s * 0.13), xp);
  }

  void _drawBoot(Canvas canvas, double cx, double cy, double s, double sw) {
    final p = Path()
      ..moveTo(cx - s * 0.24, cy - s * 0.28)
      ..lineTo(cx + s * 0.04, cy - s * 0.28)
      ..lineTo(cx + s * 0.04, cy + s * 0.06)
      ..quadraticBezierTo(cx + s * 0.34, cy + s * 0.06, cx + s * 0.34, cy + s * 0.28)
      ..lineTo(cx - s * 0.24, cy + s * 0.28)
      ..close();
    canvas.drawPath(p, Paint()..color = const Color(0xFF78716C));
    canvas.drawPath(p, _stroke(sw));
    canvas.drawRect(
      Rect.fromLTRB(cx - s * 0.24, cy + s * 0.22, cx + s * 0.34, cy + s * 0.31),
      Paint()..color = const Color(0xFF292524),
    );
  }

  void _drawTrash(Canvas canvas, double cx, double cy, double s, double sw) {
    final bag = Path()
      ..moveTo(cx - s * 0.10, cy - s * 0.22)
      ..cubicTo(cx - s * 0.38, cy - s * 0.04, cx - s * 0.36, cy + s * 0.34, cx, cy + s * 0.34)
      ..cubicTo(cx + s * 0.36, cy + s * 0.34, cx + s * 0.38, cy - s * 0.04, cx + s * 0.10, cy - s * 0.22)
      ..lineTo(cx + s * 0.18, cy - s * 0.34)
      ..lineTo(cx, cy - s * 0.28)
      ..lineTo(cx - s * 0.18, cy - s * 0.34)
      ..close();
    canvas.drawPath(bag, Paint()..color = const Color(0xFF334155));
    canvas.drawPath(bag, _stroke(sw));
    canvas.drawLine(
      Offset(cx - s * 0.12, cy - s * 0.20),
      Offset(cx + s * 0.12, cy - s * 0.20),
      Paint()
        ..color = const Color(0xFFEF4444)
        ..strokeWidth = sw * 1.4,
    );
  }

  void _drawGoldStar(Canvas canvas, double cx, double cy, double s, double sw) {
    final c = Offset(cx, cy);
    canvas.drawCircle(c, s * 0.44, Paint()..color = const Color(0xFFFACC15).withOpacity(0.32));
    final path = Path();
    for (int i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? s * 0.39 : s * 0.18;
      final pt = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.2, -0.3),
          colors: [Color(0xFFFFFFFF), Color(0xFFFEF08A), Color(0xFFF59E0B)],
        ).createShader(Rect.fromCircle(center: c, radius: s * 0.4)),
    );
    canvas.drawPath(path, _stroke(sw * 0.85));
  }

  void _drawHeartPickup(Canvas canvas, double cx, double cy, double s, double sw) {
    final r = s * 0.40;
    final p = Path()
      ..moveTo(cx, cy + r * 0.80)
      ..cubicTo(cx - r * 1.25, cy + r * 0.05, cx - r * 0.85, cy - r * 0.98, cx, cy - r * 0.30)
      ..cubicTo(cx + r * 0.85, cy - r * 0.98, cx + r * 1.25, cy + r * 0.05, cx, cy + r * 0.80)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFFFB3C1), Color(0xFFFF4D6D), Color(0xFFBE123C)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
    );
    canvas.drawPath(p, _stroke(sw * 0.85));
    canvas.drawCircle(Offset(cx - r * 0.34, cy - r * 0.25), r * 0.15, Paint()..color = Colors.white70);
  }

  void _drawRocket(Canvas canvas, double cx, double cy, double s, double sw) {
    // Flame
    final fl = Path()
      ..moveTo(cx - s * 0.10, cy + s * 0.24)
      ..lineTo(cx, cy + s * 0.44)
      ..lineTo(cx + s * 0.10, cy + s * 0.24)
      ..close();
    canvas.drawPath(fl, Paint()..color = const Color(0xFFFACC15));
    // Side fins
    final lf = Path()
      ..moveTo(cx - s * 0.16, cy + s * 0.05)
      ..lineTo(cx - s * 0.32, cy + s * 0.26)
      ..lineTo(cx - s * 0.14, cy + s * 0.24)
      ..close();
    final rf = Path()
      ..moveTo(cx + s * 0.16, cy + s * 0.05)
      ..lineTo(cx + s * 0.32, cy + s * 0.26)
      ..lineTo(cx + s * 0.14, cy + s * 0.24)
      ..close();
    canvas.drawPath(lf, Paint()..color = const Color(0xFFEF4444));
    canvas.drawPath(rf, Paint()..color = const Color(0xFFEF4444));
    canvas.drawPath(lf, _stroke(sw * 0.8));
    canvas.drawPath(rf, _stroke(sw * 0.8));
    // Body
    final body = Path()
      ..moveTo(cx, cy - s * 0.40)
      ..cubicTo(cx + s * 0.24, cy - s * 0.12, cx + s * 0.22, cy + s * 0.14, cx + s * 0.14, cy + s * 0.26)
      ..lineTo(cx - s * 0.14, cy + s * 0.26)
      ..cubicTo(cx - s * 0.22, cy + s * 0.14, cx - s * 0.24, cy - s * 0.12, cx, cy - s * 0.40)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFF8FAFC));
    canvas.drawPath(body, _stroke(sw));
    // Red nose window
    canvas.drawCircle(Offset(cx, cy - s * 0.04), s * 0.095, Paint()..color = const Color(0xFF38BDF8));
    canvas.drawCircle(Offset(cx, cy - s * 0.04), s * 0.095, _stroke(sw * 0.75));
  }

  @override
  bool shouldRepaint(covariant _VectorFoodPainter oldDelegate) => oldDelegate.id != id;
}

/// Glowing vector glass lab potion flask with cork stopper & bubbles!
class PetPotionIcon extends StatelessWidget {
  final Color color;
  final double size;
  final bool isMax;

  const PetPotionIcon({
    super.key,
    required this.color,
    this.size = 42,
    this.isMax = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PotionFlaskPainter(color, isMax)),
    );
  }
}

class _PotionFlaskPainter extends CustomPainter {
  final Color color;
  final bool isMax;
  const _PotionFlaskPainter(this.color, this.isMax);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cx = s / 2;
    final cy = s / 2;
    final sw = (s * 0.055).clamp(1.4, 2.6);
    final stroke = Paint()
      ..color = const Color(0xFF141824)
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeJoin = StrokeJoin.round;

    // Outer magic glow
    canvas.drawCircle(
      Offset(cx, cy + s * 0.08),
      s * 0.40,
      Paint()..color = color.withOpacity(0.28),
    );

    // Cork stopper
    final cork = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy - s * 0.33), width: s * 0.22, height: s * 0.14),
      const Radius.circular(3),
    );
    canvas.drawRRect(cork, Paint()..color = const Color(0xFFD97706));
    canvas.drawRRect(cork, stroke);

    // Glass flask silhouette
    final flask = Path()
      ..moveTo(cx - s * 0.12, cy - s * 0.27)
      ..lineTo(cx - s * 0.12, cy - s * 0.11)
      ..cubicTo(cx - s * 0.36, cy - s * 0.02, cx - s * 0.38, cy + s * 0.37, cx, cy + s * 0.38)
      ..cubicTo(cx + s * 0.38, cy + s * 0.37, cx + s * 0.36, cy - s * 0.02, cx + s * 0.12, cy - s * 0.11)
      ..lineTo(cx + s * 0.12, cy - s * 0.27)
      ..close();
    canvas.drawPath(flask, Paint()..color = Colors.white.withOpacity(0.35));

    // Clipped glowing liquid inside
    canvas.save();
    canvas.clipPath(flask);
    final liqRect = Rect.fromLTWH(0, cy - s * 0.01, s, s * 0.46);
    canvas.drawRect(
      liqRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isMax
              ? const [Color(0xFFF472B6), Color(0xFFC084FC), Color(0xFF38BDF8)]
              : [Color.lerp(color, Colors.white, 0.30)!, color, Color.lerp(color, Colors.black, 0.25)!],
        ).createShader(liqRect),
    );
    // Meniscus wave highlight
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: s * 0.56, height: s * 0.08),
      Paint()..color = Colors.white.withOpacity(0.45),
    );
    // Inner bubbles
    canvas.drawCircle(Offset(cx - s * 0.09, cy + s * 0.16), s * 0.055, Paint()..color = Colors.white54);
    canvas.drawCircle(Offset(cx + s * 0.08, cy + s * 0.22), s * 0.04, Paint()..color = Colors.white54);
    canvas.drawCircle(Offset(cx + s * 0.02, cy + s * 0.08), s * 0.032, Paint()..color = Colors.white70);
    canvas.restore();

    canvas.drawPath(flask, stroke);
    // Neck collar lip
    final rim = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy - s * 0.26), width: s * 0.32, height: s * 0.075),
      const Radius.circular(6),
    );
    canvas.drawRRect(rim, Paint()..color = const Color(0xFFE2E8F0));
    canvas.drawRRect(rim, stroke);

    // Glossy reflection arc
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, cy + s * 0.14), width: s * 0.46, height: s * 0.38),
      math.pi * 0.92,
      math.pi * 0.45,
      false,
      Paint()
        ..color = Colors.white.withOpacity(0.68)
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw * 1.15
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PotionFlaskPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isMax != isMax;
}

/// Sculpted bubbly pink cartoon Soap Bar!
class PetSoapWidget extends StatelessWidget {
  final double size;
  const PetSoapWidget({super.key, this.size = 54});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SoapBarPainter()),
    );
  }
}

class _SoapBarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cx = s / 2;
    final cy = s / 2;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(-0.22);
    final rect = Rect.fromCenter(center: Offset.zero, width: s * 0.78, height: s * 0.48);
    // Bottom 3D slab
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(Offset(0, s * 0.07)), Radius.circular(s * 0.20)),
      Paint()..color = const Color(0xFFBE185D),
    );
    // Main glossy bar
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.20));
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFBCFE8), Color(0xFFF472B6), Color(0xFFEC4899)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.048).clamp(1.6, 2.8)
        ..color = const Color(0xFF1E1B24),
    );
    // Inner engraved oval
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(s * 0.085), Radius.circular(s * 0.14)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withOpacity(0.55),
    );
    // Top specular shine
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-s * 0.12, -s * 0.12), width: s * 0.30, height: s * 0.09),
      Paint()..color = Colors.white.withOpacity(0.65),
    );
    canvas.restore();

    // Clinging foam bubbles!
    for (final b in const [(0.22, 0.24, 0.11), (0.34, 0.18, 0.075), (0.79, 0.68, 0.10), (0.72, 0.26, 0.07)]) {
      final bc = Offset(s * b.$1, s * b.$2);
      final br = s * b.$3;
      canvas.drawCircle(bc, br, Paint()..color = Colors.white.withOpacity(0.86));
      canvas.drawCircle(
        bc,
        br,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = const Color(0xFF93C5FD),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Glossy angled chrome handheld Shower Head!
class PetShowerHeadWidget extends StatelessWidget {
  final double size;
  const PetShowerHeadWidget({super.key, this.size = 54});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ShowerHeadPainter()),
    );
  }
}

class _ShowerHeadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.048).clamp(1.6, 2.8)
      ..strokeJoin = StrokeJoin.round;

    // Curved handle extending top-right
    final handle = Path()
      ..moveTo(s * 0.52, s * 0.36)
      ..quadraticBezierTo(s * 0.78, s * 0.12, s * 0.90, s * 0.18)
      ..lineTo(s * 0.92, s * 0.30)
      ..quadraticBezierTo(s * 0.78, s * 0.26, s * 0.62, s * 0.46)
      ..close();
    canvas.drawPath(handle, Paint()..color = const Color(0xFF38BDF8));
    canvas.drawPath(handle, stroke);

    // Metallic bell head
    final head = Path()
      ..moveTo(s * 0.20, s * 0.64)
      ..cubicTo(s * 0.22, s * 0.28, s * 0.68, s * 0.22, s * 0.76, s * 0.56)
      ..close();
    canvas.drawPath(
      head,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFCBD5E1), Color(0xFF64748B)],
        ).createShader(Rect.fromLTWH(s * 0.18, s * 0.22, s * 0.60, s * 0.45)),
    );
    canvas.drawPath(head, stroke);

    // Spray faceplate oval
    canvas.save();
    canvas.translate(s * 0.48, s * 0.60);
    canvas.rotate(-0.14);
    final plate = Rect.fromCenter(center: Offset.zero, width: s * 0.58, height: s * 0.16);
    canvas.drawOval(plate, Paint()..color = const Color(0xFF0EA5E9));
    canvas.drawOval(plate, stroke);
    for (int i = -2; i <= 2; i++) {
      canvas.drawCircle(Offset(i * s * 0.095, 0), s * 0.026, Paint()..color = const Color(0xFFE0F2FE));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Classic 3D glossy cartoon soccer ball for Game Room physics!
class PetSoccerBallWidget extends StatelessWidget {
  final double size;
  const PetSoccerBallWidget({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SoccerBallPainter()),
    );
  }
}

class _SoccerBallPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.46;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.38),
          colors: [Color(0xFFFFFFFF), Color(0xFFE2E8F0), Color(0xFF94A3B8)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    final pent = Path();
    final pr = r * 0.40;
    for (int i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * math.pi * 2 / 5;
      final pt = Offset(c.dx + math.cos(a) * pr, c.dy + math.sin(a) * pr);
      if (i == 0) {
        pent.moveTo(pt.dx, pt.dy);
      } else {
        pent.lineTo(pt.dx, pt.dy);
      }
      // Seam line outward to rim patch
      final rim = Offset(c.dx + math.cos(a) * r * 0.96, c.dy + math.sin(a) * r * 0.96);
      canvas.drawLine(
        pt,
        rim,
        Paint()
          ..color = const Color(0xFF334155)
          ..strokeWidth = 1.6,
      );
      canvas.drawCircle(rim, r * 0.25, Paint()..color = const Color(0xFF1E293B));
    }
    pent.close();
    canvas.drawPath(pent, Paint()..color = const Color(0xFF1E293B));
    // Specular highlight
    canvas.drawOval(
      Rect.fromCenter(center: c - Offset(r * 0.28, r * 0.34), width: r * 0.56, height: r * 0.28),
      Paint()..color = Colors.white.withOpacity(0.55),
    );
    canvas.restore();
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xFF0F172A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cute classic Pou cartoon swirl poop with animated stink waves!
class PetCutePoopWidget extends StatelessWidget {
  final double size;
  final double phase;
  const PetCutePoopWidget({super.key, this.size = 48, this.phase = 0});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CutePoopPainter(phase)),
    );
  }
}

class _CutePoopPainter extends CustomPainter {
  final double phase;
  const _CutePoopPainter(this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cx = s / 2;
    final stroke = Paint()
      ..color = const Color(0xFF2B1810)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1;

    // Animated wavy green stink lines
    final stink = Paint()
      ..color = const Color(0xFF84CC16).withOpacity(0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    for (int i = -1; i <= 1; i += 2) {
      final sx = cx + i * s * 0.16;
      final wave = math.sin(phase * math.pi * 2 + i) * 3.0;
      final p = Path()
        ..moveTo(sx, s * 0.28)
        ..quadraticBezierTo(sx + wave, s * 0.16, sx - wave * 0.7, s * 0.06);
      canvas.drawPath(p, stink);
    }

    // Contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, s * 0.88), width: s * 0.78, height: s * 0.14),
      Paint()..color = Colors.black26,
    );

    // 3 brown swirl tiers
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFA16207), Color(0xFF78350F), Color(0xFF451A03)],
      ).createShader(Rect.fromLTWH(0, s * 0.25, s, s * 0.65));

    for (final tier in const [(0.74, 0.74, 0.24), (0.56, 0.56, 0.22)]) {
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, s * tier.$1), width: s * tier.$2, height: s * tier.$3),
        Radius.circular(s * 0.12),
      );
      canvas.drawRRect(r, fill);
      canvas.drawRRect(r, stroke);
    }
    final tip = Path()
      ..moveTo(cx - s * 0.18, s * 0.48)
      ..quadraticBezierTo(cx - s * 0.02, s * 0.22, cx + s * 0.06, s * 0.25)
      ..quadraticBezierTo(cx + s * 0.04, s * 0.36, cx + s * 0.18, s * 0.48)
      ..close();
    canvas.drawPath(tip, fill);
    canvas.drawPath(tip, stroke);

    // Cute tiny eyes so it's adorable & playful
    canvas.drawCircle(Offset(cx - s * 0.10, s * 0.68), s * 0.052, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(cx + s * 0.10, s * 0.68), s * 0.052, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(cx - s * 0.10, s * 0.68), s * 0.028, Paint()..color = Colors.black);
    canvas.drawCircle(Offset(cx + s * 0.10, s * 0.68), s * 0.028, Paint()..color = Colors.black);
  }

  @override
  bool shouldRepaint(covariant _CutePoopPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// Mini illustrated room thumbnail card for Shop -> Wallpaper picker!
class PetWallpaperSwatch extends StatelessWidget {
  final PetWallpaper wallpaper;
  final double width;
  final double height;

  const PetWallpaperSwatch({
    super.key,
    required this.wallpaper,
    this.width = 76,
    this.height = 46,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(painter: _WallpaperSwatchPainter(wallpaper)),
      ),
    );
  }
}

class _WallpaperSwatchPainter extends CustomPainter {
  final PetWallpaper wp;
  const _WallpaperSwatchPainter(this.wp);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fy = h * 0.68;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, fy),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [wp.wallTop, wp.wallBottom],
        ).createShader(Rect.fromLTWH(0, 0, w, fy)),
    );
    // Tiny stripes
    final st = Paint()
      ..color = (wp.isDark ? Colors.white : Colors.black).withOpacity(0.08);
    for (double x = 0; x < w; x += 12) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 5, fy), st);
    }
    // Tiny window
    final wr = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, fy * 0.48), width: w * 0.34, height: fy * 0.58),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      wr,
      Paint()
        ..color = wp.isDark ? const Color(0xFF1E1B4B) : const Color(0xFF7DD3FC),
    );
    canvas.drawRRect(
      wr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white70,
    );
    // Trim + floor
    canvas.drawRect(Rect.fromLTWH(0, fy, w, h - fy), Paint()..color = wp.floorColor);
    canvas.drawRect(Rect.fromLTWH(0, fy - 3, w, 4), Paint()..color = wp.trimColor);
    // Outer frame
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.black26,
    );
  }

  @override
  bool shouldRepaint(covariant _WallpaperSwatchPainter oldDelegate) =>
      oldDelegate.wp != wp;
}

/// Mini stylized garment illustration for Shop -> Outfits!
class PetOutfitPreviewIcon extends StatelessWidget {
  final PetOutfit outfit;
  final double size;

  const PetOutfitPreviewIcon({
    super.key,
    required this.outfit,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) {
    if (outfit == PetOutfit.none) {
      return Icon(Icons.block_rounded, size: size * 0.72, color: Colors.white54);
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _OutfitMiniPainter(outfit)),
    );
  }
}

class _OutfitMiniPainter extends CustomPainter {
  final PetOutfit outfit;
  const _OutfitMiniPainter(this.outfit);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cx = s / 2;
    final cy = s / 2;
    final stroke = Paint()
      ..color = const Color(0xFF111827)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;

    if (outfit == PetOutfit.royalCape) {
      final cape = Path()
        ..moveTo(cx - s * 0.22, cy - s * 0.28)
        ..lineTo(cx + s * 0.22, cy - s * 0.28)
        ..lineTo(cx + s * 0.40, cy + s * 0.34)
        ..quadraticBezierTo(cx, cy + s * 0.24, cx - s * 0.40, cy + s * 0.34)
        ..close();
      canvas.drawPath(cape, Paint()..color = outfit.primaryColor);
      canvas.drawPath(cape, stroke);
      final fur = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy - s * 0.26), width: s * 0.52, height: s * 0.14),
        const Radius.circular(6),
      );
      canvas.drawRRect(fur, Paint()..color = Colors.white);
      canvas.drawRRect(fur, stroke);
      canvas.drawCircle(Offset(cx, cy - s * 0.22), s * 0.06, Paint()..color = outfit.secondaryColor);
      return;
    }

    // Shirt / jacket silhouette
    final shirt = Path()
      ..moveTo(cx - s * 0.18, cy - s * 0.30)
      ..lineTo(cx - s * 0.42, cy - s * 0.10)
      ..lineTo(cx - s * 0.30, cy + s * 0.06)
      ..lineTo(cx - s * 0.23, cy - s * 0.02)
      ..lineTo(cx - s * 0.23, cy + s * 0.34)
      ..lineTo(cx + s * 0.23, cy + s * 0.34)
      ..lineTo(cx + s * 0.23, cy - s * 0.02)
      ..lineTo(cx + s * 0.30, cy + s * 0.06)
      ..lineTo(cx + s * 0.42, cy - s * 0.10)
      ..lineTo(cx + s * 0.18, cy - s * 0.30)
      ..quadraticBezierTo(cx, cy - s * 0.16, cx - s * 0.18, cy - s * 0.30)
      ..close();
    canvas.drawPath(shirt, Paint()..color = outfit.primaryColor);
    if (outfit == PetOutfit.stripes) {
      canvas.save();
      canvas.clipPath(shirt);
      for (int i = 0; i < 3; i++) {
        canvas.drawRect(
          Rect.fromLTWH(0, cy - s * 0.10 + i * s * 0.16, s, s * 0.07),
          Paint()..color = outfit.secondaryColor,
        );
      }
      canvas.restore();
    } else if (outfit == PetOutfit.hoodie) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy + s * 0.18), width: s * 0.28, height: s * 0.13),
          const Radius.circular(4),
        ),
        Paint()..color = outfit.secondaryColor,
      );
    } else if (outfit == PetOutfit.varsity) {
      canvas.drawLine(
        Offset(cx, cy - s * 0.18),
        Offset(cx, cy + s * 0.33),
        Paint()
          ..color = outfit.secondaryColor
          ..strokeWidth = 2.2,
      );
    } else if (outfit == PetOutfit.sweater) {
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy + s * 0.06), width: s * 0.42, height: s * 0.12),
        Paint()..color = outfit.secondaryColor,
      );
    }
    canvas.drawPath(shirt, stroke);
  }

  @override
  bool shouldRepaint(covariant _OutfitMiniPainter oldDelegate) =>
      oldDelegate.outfit != outfit;
}
