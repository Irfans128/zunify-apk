import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/pet_model.dart';

enum PetRenderStyle {
  liquidGlass,
  neoBrutalism,
  classicIpodPixel,
}

/// Animated, `RepaintBoundary`-isolated Zunify Music Pet widget.
/// Renders at smooth 60fps when visible and automatically pauses when [animate] is false
/// or when app/tab is off-screen (`TickerMode`). Zero image asset bloat (100% vector/pixel Canvas).
class AnimatedZunifyPet extends StatefulWidget {
  final PetSpecies species;
  final PetAccessory accessory;
  final PetVisualMood mood;
  final PetRenderStyle style;
  final Color accentColor;
  final Color? brutalBorderColor;
  final bool isLightCanvas;
  final bool isOled;
  final double size;
  final bool animate;
  final bool showParticles;

  const AnimatedZunifyPet({
    super.key,
    required this.species,
    required this.accessory,
    required this.mood,
    required this.style,
    required this.accentColor,
    this.brutalBorderColor,
    this.isLightCanvas = false,
    this.isOled = false,
    this.size = 84,
    this.animate = true,
    this.showParticles = true,
  });

  @override
  State<AnimatedZunifyPet> createState() => _AnimatedZunifyPetState();
}

class _AnimatedZunifyPetState extends State<AnimatedZunifyPet>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _appForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: _durationForMood(widget.mood),
    );
    _syncTicker();
  }

  Duration _durationForMood(PetVisualMood m) {
    return switch (m) {
      PetVisualMood.vibing => const Duration(milliseconds: 1400),
      PetVisualMood.ecstatic => const Duration(milliseconds: 1100),
      PetVisualMood.sleepy => const Duration(milliseconds: 3600),
      _ => const Duration(milliseconds: 2600),
    };
  }

  void _syncTicker() {
    final shouldRun = widget.animate && _appForeground;
    final targetDur = _durationForMood(widget.mood);
    if (_controller.duration != targetDur) {
      _controller.duration = targetDur;
    }
    if (shouldRun) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedZunifyPet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate || oldWidget.mood != widget.mood) {
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (_appForeground != fg) {
      _appForeground = fg;
      _syncTicker();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              size: Size.square(widget.size),
              painter: ZunifyPetPainter(
                species: widget.species,
                accessory: widget.accessory,
                mood: widget.mood,
                style: widget.style,
                accentColor: widget.accentColor,
                brutalBorderColor:
                    widget.brutalBorderColor ?? const Color(0xFF111111),
                isLightCanvas: widget.isLightCanvas,
                isOled: widget.isOled,
                phase: _controller.value,
                showParticles: widget.showParticles,
              ),
            );
          },
        ),
      ),
    );
  }
}

class ZunifyPetPainter extends CustomPainter {
  final PetSpecies species;
  final PetAccessory accessory;
  final PetVisualMood mood;
  final PetRenderStyle style;
  final Color accentColor;
  final Color brutalBorderColor;
  final bool isLightCanvas;
  final bool isOled;
  final double phase; // 0.0..1.0 loop
  final bool showParticles;

  ZunifyPetPainter({
    required this.species,
    required this.accessory,
    required this.mood,
    required this.style,
    required this.accentColor,
    required this.brutalBorderColor,
    required this.isLightCanvas,
    required this.isOled,
    required this.phase,
    required this.showParticles,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (style == PetRenderStyle.classicIpodPixel) {
      _paintRetroPixelPet(canvas, size);
      return;
    }
    _paintVectorPet(canvas, size);
  }

  // ===========================================================================
  // VECTOR MODE: Liquid Glass & Neo-Brutalism
  // ===========================================================================
  void _paintVectorPet(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final t = phase * math.pi * 2.0;
    final isBrutal = style == PetRenderStyle.neoBrutalism;
    final isVibing = mood == PetVisualMood.vibing;
    final isEcstatic = mood == PetVisualMood.ecstatic;
    final isSleepy = mood == PetVisualMood.sleepy;

    // Motion curves
    final double bobY;
    final double tiltRad;
    final double scaleX;
    final double scaleY;
    if (isVibing) {
      final bounce = math.sin(t * 2.0).abs();
      bobY = -bounce * s * 0.055;
      tiltRad = math.sin(t) * 0.09;
      scaleX = 1.0 + (1.0 - bounce) * 0.045;
      scaleY = 1.0 - (1.0 - bounce) * 0.035;
    } else if (isEcstatic) {
      final hop = math.sin(t * 2.0).abs();
      bobY = -hop * s * 0.085;
      tiltRad = math.sin(t * 2.0) * 0.07;
      scaleX = 1.0 + (1.0 - hop) * 0.055;
      scaleY = 1.0 - (1.0 - hop) * 0.04;
    } else if (isSleepy) {
      final breath = math.sin(t);
      bobY = s * 0.025 + breath * s * 0.012;
      tiltRad = 0.06;
      scaleX = 1.0 + breath * 0.028;
      scaleY = 1.0 - breath * 0.02;
    } else {
      final breath = math.sin(t);
      bobY = breath * s * 0.018;
      tiltRad = math.sin(t * 0.5) * 0.025;
      scaleX = 1.0 + breath * 0.018;
      scaleY = 1.0 - breath * 0.014;
    }

    final strokeW = isBrutal ? (s * 0.034).clamp(1.5, 3.8) : (s * 0.018).clamp(0.9, 2.0);
    final outlineColor = isBrutal
        ? brutalBorderColor
        : (isLightCanvas ? const Color(0xFF1F2430) : const Color(0xCC111522));

    // 1. Ambient aura glow (Liquid Glass) OR Music Aura accessory
    if (!isBrutal && !isOled) {
      final auraAlpha = accessory == PetAccessory.musicAura
          ? 0.34
          : (isVibing || isEcstatic ? 0.24 : 0.14);
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            accentColor.withOpacity(auraAlpha),
            accentColor.withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(
          center: Offset(s * 0.5, s * 0.54),
          radius: s * 0.48,
        ));
      canvas.drawCircle(Offset(s * 0.5, s * 0.54), s * 0.48, glowPaint);
    }

    if (accessory == PetAccessory.musicAura) {
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.022).clamp(1.2, 2.6)
        ..color = accentColor.withOpacity(0.55 + 0.25 * math.sin(t * 2.0));
      final ringR = s * (0.39 + 0.02 * math.sin(t * 2.0));
      canvas.drawCircle(Offset(s * 0.5, s * 0.54), ringR, ringPaint);
      // Orbiting tiny star dots
      for (int i = 0; i < 4; i++) {
        final a = t + i * math.pi / 2.0;
        final ox = s * 0.5 + math.cos(a) * ringR;
        final oy = s * 0.54 + math.sin(a) * ringR * 0.86;
        canvas.drawCircle(
          Offset(ox, oy),
          (s * 0.024).clamp(1.4, 3.2),
          Paint()..color = i.isEven ? accentColor : const Color(0xFFFFD166),
        );
      }
    }

    // 2. Ground contact shadow
    final shadowW = s * (0.46 - (-bobY / s) * 0.7).clamp(0.28, 0.50);
    final shadowRect = Rect.fromCenter(
      center: Offset(s * 0.5 + (isBrutal ? s * 0.025 : 0), s * 0.87),
      width: shadowW,
      height: s * 0.095,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..color = isBrutal
            ? brutalBorderColor.withOpacity(isLightCanvas ? 0.28 : 0.55)
            : Colors.black.withOpacity(isLightCanvas ? 0.14 : 0.34),
    );

    // 3. Transform for body bounce/tilt/squash
    canvas.save();
    canvas.translate(s * 0.5, s * 0.62 + bobY);
    canvas.rotate(tiltRad);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-s * 0.5, -s * 0.62);

    // Optional Neo-Brutalism hard offset silhouette shadow behind body
    if (isBrutal) {
      canvas.save();
      canvas.translate(s * 0.032, s * 0.032);
      _drawBodyAndEars(
        canvas,
        s,
        t,
        fillOverride: brutalBorderColor.withOpacity(isLightCanvas ? 0.88 : 0.65),
        outlineColor: Colors.transparent,
        strokeW: 0,
        isBrutal: true,
      );
      canvas.restore();
    }

    // Tail behind body
    _drawTail(canvas, s, t, outlineColor, strokeW);

    // Main body, head & ears
    _drawBodyAndEars(
      canvas,
      s,
      t,
      outlineColor: outlineColor,
      strokeW: strokeW,
      isBrutal: isBrutal,
    );

    // Soft glass highlight sheen on head (Liquid Glass only)
    if (!isBrutal) {
      final sheenPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withOpacity(species == PetSpecies.pipo ? 0.24 : 0.42),
            Colors.white.withOpacity(0.0),
          ],
        ).createShader(Rect.fromLTWH(s * 0.30, s * 0.32, s * 0.40, s * 0.18));
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.50, s * 0.40), width: s * 0.36, height: s * 0.14),
        sheenPaint,
      );
    }

    // Cute tiny paws / flippers
    _drawPaws(canvas, s, t, outlineColor, strokeW, isVibing || isEcstatic);

    // Scarf accessory (sits right under chin before face overlays)
    if (accessory == PetAccessory.scarf) {
      _drawScarf(canvas, s, outlineColor, strokeW);
    }

    // Expressive face (eyes, blush cheeks, nose, mouth, whiskers)
    _drawFace(canvas, s, t, outlineColor, strokeW);

    // Head/eye accessories
    switch (accessory) {
      case PetAccessory.headphones:
        _drawHeadphones(canvas, s, outlineColor, strokeW);
      case PetAccessory.sunglasses:
        _drawSunglasses(canvas, s, outlineColor, strokeW);
      case PetAccessory.beanie:
        _drawBeanie(canvas, s, outlineColor, strokeW);
      case PetAccessory.starBow:
        _drawStarBow(canvas, s, outlineColor, strokeW);
      case PetAccessory.crown:
        _drawCrown(canvas, s, outlineColor, strokeW);
      case PetAccessory.none:
      case PetAccessory.scarf:
      case PetAccessory.musicAura:
        break;
    }

    canvas.restore();

    // 4. Floating particles (Music notes ♪, Hearts ♥, Zzz)
    if (showParticles) {
      _drawParticles(canvas, s, t);
    }
  }

  void _drawTail(
    Canvas canvas,
    double s,
    double t,
    Color outlineColor,
    double strokeW,
  ) {
    final wag = math.sin(t * (mood == PetVisualMood.vibing ? 4.0 : 2.0));
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeW;

    switch (species) {
      case PetSpecies.mochi:
        final path = Path()
          ..moveTo(s * 0.72, s * 0.72)
          ..quadraticBezierTo(
            s * (0.88 + wag * 0.05),
            s * 0.67,
            s * (0.85 + wag * 0.06),
            s * 0.53,
          );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = s * 0.085
            ..color = outlineColor,
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = (s * 0.085 - strokeW * 1.4).clamp(2.0, s * 0.07)
            ..color = species.accentMarkColor,
        );
      case PetSpecies.boba:
        final cx = s * (0.78 + wag * 0.035);
        final cy = s * 0.66;
        canvas.drawCircle(Offset(cx, cy), s * 0.085, Paint()..color = species.bodyColor);
        canvas.drawCircle(Offset(cx - s * 0.015, cy - s * 0.01), s * 0.045, Paint()..color = species.accentMarkColor);
        canvas.drawCircle(Offset(cx, cy), s * 0.085, strokePaint..color = outlineColor);
      case PetSpecies.yuki:
        final cx = s * (0.76 + wag * 0.018);
        final cy = s * 0.72;
        canvas.drawCircle(Offset(cx, cy), s * 0.075, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(cx, cy), s * 0.075, strokePaint..color = outlineColor);
      case PetSpecies.pipo:
        // Penguin tail stub
        final p = Path()
          ..moveTo(s * 0.70, s * 0.74)
          ..lineTo(s * 0.80, s * 0.76)
          ..lineTo(s * 0.72, s * 0.80)
          ..close();
        canvas.drawPath(p, Paint()..color = species.shadowColor);
    }
  }

  void _drawBodyAndEars(
    Canvas canvas,
    double s,
    double t, {
    Color? fillOverride,
    required Color outlineColor,
    required double strokeW,
    required bool isBrutal,
  }) {
    final fill = Paint()..style = PaintingStyle.fill;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeJoin = StrokeJoin.round
      ..color = outlineColor;
    final earBounce = mood == PetVisualMood.vibing
        ? math.sin(t * 2.0) * 0.14
        : math.sin(t) * 0.04;

    // Ears
    if (species == PetSpecies.mochi || species == PetSpecies.boba) {
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        final pivot = Offset(s * (0.5 + side * 0.19), s * 0.37);
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(side * earBounce);
        canvas.translate(-pivot.dx, -pivot.dy);

        final ear = Path()
          ..moveTo(s * (0.5 + side * 0.09), s * 0.36)
          ..quadraticBezierTo(
            s * (0.5 + side * 0.24),
            s * 0.16,
            s * (0.5 + side * 0.27),
            s * 0.22,
          )
          ..quadraticBezierTo(
            s * (0.5 + side * 0.29),
            s * 0.33,
            s * (0.5 + side * 0.26),
            s * 0.44,
          )
          ..close();
        canvas.drawPath(ear, fill..color = fillOverride ?? species.bodyColor);
        if (fillOverride == null) {
          final inner = Path()
            ..moveTo(s * (0.5 + side * 0.13), s * 0.35)
            ..lineTo(s * (0.5 + side * 0.24), s * 0.24)
            ..lineTo(s * (0.5 + side * 0.23), s * 0.40)
            ..close();
          canvas.drawPath(inner, fill..color = species.earInnerColor);
        }
        if (strokeW > 0) canvas.drawPath(ear, outline);
        canvas.restore();
      }
    } else if (species == PetSpecies.yuki) {
      // Tall bouncy bunny ears!
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        final pivot = Offset(s * (0.5 + side * 0.13), s * 0.35);
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(side * (0.12 + earBounce * 1.4));
        final earRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, -s * 0.14), width: s * 0.145, height: s * 0.31),
          Radius.circular(s * 0.08),
        );
        canvas.drawRRect(earRect, fill..color = fillOverride ?? species.bodyColor);
        if (fillOverride == null) {
          final innerRect = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0, -s * 0.13), width: s * 0.075, height: s * 0.20),
            Radius.circular(s * 0.05),
          );
          canvas.drawRRect(innerRect, fill..color = species.earInnerColor);
        }
        if (strokeW > 0) canvas.drawRRect(earRect, outline);
        canvas.restore();
      }
    }

    // Chubby rounded mochi-style body + head unified silhouette (extra adorable at both 44px & 150px!)
    final bodyRect = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(s * 0.5, s * 0.58), width: s * 0.58, height: s * 0.52),
      topLeft: Radius.circular(s * 0.28),
      topRight: Radius.circular(s * 0.28),
      bottomLeft: Radius.circular(s * 0.24),
      bottomRight: Radius.circular(s * 0.24),
    );

    if (fillOverride != null) {
      canvas.drawRRect(bodyRect, fill..color = fillOverride);
      return;
    }

    // Gradient or flat pop fill
    if (isBrutal) {
      canvas.drawRRect(bodyRect, fill..color = species.bodyColor);
    } else {
      final gradPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [species.bodyColor, species.shadowColor],
          stops: const [0.58, 1.0],
        ).createShader(bodyRect.outerRect);
      canvas.drawRRect(bodyRect, gradPaint);
    }

    // Species-specific markings
    switch (species) {
      case PetSpecies.mochi:
        // Cute caramel tabby forehead stripes + soft belly oval
        for (int i = -1; i <= 1; i++) {
          final h = i == 0 ? s * 0.08 : s * 0.058;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(s * (0.5 + i * 0.052), s * 0.365),
                width: s * 0.028,
                height: h,
              ),
              Radius.circular(s * 0.015),
            ),
            fill..color = species.accentMarkColor,
          );
        }
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.72), width: s * 0.30, height: s * 0.17),
          fill..color = Colors.white.withOpacity(0.75),
        );
      case PetSpecies.boba:
        // Iconic cream Shiba cheeks/muzzle + belly + tiny cream eyebrow dots
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.66), width: s * 0.44, height: s * 0.30),
          fill..color = species.accentMarkColor,
        );
        for (final side in const [-1.0, 1.0]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(s * (0.5 + side * 0.10), s * 0.455),
              width: s * 0.058,
              height: s * 0.036,
            ),
            fill..color = species.accentMarkColor,
          );
        }
      case PetSpecies.yuki:
        // Soft lavender tuft + bright white belly
        canvas.drawCircle(Offset(s * 0.5, s * 0.345), s * 0.042, fill..color = species.accentMarkColor);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.72), width: s * 0.32, height: s * 0.18),
          fill..color = species.accentMarkColor.withOpacity(0.55),
        );
      case PetSpecies.pipo:
        // Snowy white penguin face mask + plump belly
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.65), width: s * 0.44, height: s * 0.33),
          fill..color = species.accentMarkColor,
        );
        for (final side in const [-1.0, 1.0]) {
          canvas.drawCircle(
            Offset(s * (0.5 + side * 0.085), s * 0.51),
            s * 0.115,
            fill..color = species.accentMarkColor,
          );
        }
        // Cute tiny crown tuft feather
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.31), width: s * 0.05, height: s * 0.06),
          fill..color = species.bodyColor,
        );
    }

    if (strokeW > 0) {
      canvas.drawRRect(bodyRect, outline);
    }
  }

  void _drawPaws(
    Canvas canvas,
    double s,
    double t,
    Color outlineColor,
    double strokeW,
    bool energetic,
  ) {
    final flap = energetic ? math.sin(t * 2.0) * 0.38 : 0.0;
    final fill = Paint()..style = PaintingStyle.fill;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..color = outlineColor;

    if (species == PetSpecies.pipo) {
      // Penguin flippers on sides
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        final p = Offset(s * (0.5 + side * 0.27), s * 0.60);
        canvas.translate(p.dx, p.dy);
        canvas.rotate(side * (-0.35 + flap));
        final wing = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(side * s * 0.03, s * 0.06), width: s * 0.095, height: s * 0.19),
          Radius.circular(s * 0.06),
        );
        canvas.drawRRect(wing, fill..color = species.bodyColor);
        canvas.drawRRect(wing, outline);
        canvas.restore();
      }
      // Golden webbed feet
      for (final side in const [-1.0, 1.0]) {
        final foot = Rect.fromCenter(
          center: Offset(s * (0.5 + side * 0.115), s * 0.825),
          width: s * 0.13,
          height: s * 0.065,
        );
        canvas.drawOval(foot, fill..color = species.noseColor);
        canvas.drawOval(foot, outline);
      }
      return;
    }

    // Little front feet/paws for cat, shiba, bunny
    for (final side in const [-1.0, 1.0]) {
      final pawLift = energetic && (side > 0 ? math.sin(t * 2.0) > 0 : math.sin(t * 2.0) < 0)
          ? -s * 0.025
          : 0.0;
      final pawRect = Rect.fromCenter(
        center: Offset(s * (0.5 + side * 0.14), s * 0.815 + pawLift),
        width: s * 0.12,
        height: s * 0.08,
      );
      canvas.drawOval(pawRect, fill..color = species.bodyColor);
      canvas.drawOval(pawRect, outline);
    }
  }

  void _drawFace(
    Canvas canvas,
    double s,
    double t,
    Color outlineColor,
    double strokeW,
  ) {
    final eyeY = s * 0.535;
    final eyeDx = s * 0.118;
    const eyeDark = Color(0xFF1A1C24);

    // Rosy blushing cheeks
    final blushAlpha = (mood == PetVisualMood.ecstatic || mood == PetVisualMood.vibing)
        ? 0.62
        : 0.40;
    final blushPaint = Paint()..color = species.cheekColor.withOpacity(blushAlpha);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(s * 0.5 + side * (eyeDx + s * 0.052), eyeY + s * 0.055),
          width: s * 0.095,
          height: s * 0.052,
        ),
        blushPaint,
      );
    }

    // Periodic natural blink (~140ms slice in idle/happy/cozy loop)
    final isBlinking = (mood == PetVisualMood.happy || mood == PetVisualMood.cozy) &&
        phase > 0.88 &&
        phase < 0.94;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (s * 0.028).clamp(1.4, 3.2)
      ..color = eyeDark;

    for (final side in const [-1.0, 1.0]) {
      final cx = s * 0.5 + side * eyeDx;
      if (mood == PetVisualMood.ecstatic) {
        // Happy ^ ^ eyes
        final p = Path()
          ..moveTo(cx - s * 0.042, eyeY + s * 0.015)
          ..quadraticBezierTo(cx, eyeY - s * 0.042, cx + s * 0.042, eyeY + s * 0.015);
        canvas.drawPath(p, arcPaint);
      } else if (mood == PetVisualMood.sleepy || isBlinking) {
        // Cozy closed u u eyes
        final p = Path()
          ..moveTo(cx - s * 0.040, eyeY - s * 0.005)
          ..quadraticBezierTo(cx, eyeY + s * 0.032, cx + s * 0.040, eyeY - s * 0.005);
        canvas.drawPath(p, arcPaint);
      } else if (mood == PetVisualMood.vibing && math.sin(t) > 0.55) {
        // Occasional happy wink / groove smile eye!
        final p = Path()
          ..moveTo(cx - s * 0.042, eyeY + s * 0.012)
          ..quadraticBezierTo(cx, eyeY - s * 0.038, cx + s * 0.042, eyeY + s * 0.012);
        canvas.drawPath(p, arcPaint);
      } else {
        // Glossy kawaii eyes with crisp twin specular highlights
        final r = mood == PetVisualMood.hungry ? s * 0.046 : s * 0.040;
        canvas.drawCircle(Offset(cx, eyeY), r, Paint()..color = eyeDark);
        canvas.drawCircle(
          Offset(cx - r * 0.32, eyeY - r * 0.30),
          r * 0.34,
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(
          Offset(cx + r * 0.28, eyeY + r * 0.26),
          r * 0.16,
          Paint()..color = Colors.white.withOpacity(0.8),
        );
      }
    }

    // Nose & Mouth
    final noseY = eyeY + s * 0.048;
    if (species == PetSpecies.pipo) {
      // Cute golden penguin beak
      final beak = Path()
        ..moveTo(s * 0.455, noseY - s * 0.012)
        ..quadraticBezierTo(s * 0.5, noseY - s * 0.032, s * 0.545, noseY - s * 0.012)
        ..lineTo(s * 0.5, noseY + (mood == PetVisualMood.vibing || mood == PetVisualMood.ecstatic ? s * 0.052 : s * 0.036))
        ..close();
      canvas.drawPath(beak, Paint()..color = species.noseColor);
      canvas.drawPath(
        beak,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (strokeW * 0.65).clamp(0.8, 2.0)
          ..color = outlineColor,
      );
    } else {
      // Cute nose
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.5, noseY), width: s * 0.046, height: s * 0.030),
        Paint()..color = species.noseColor,
      );
      final mouthPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (s * 0.020).clamp(1.0, 2.4)
        ..color = eyeDark;

      if (mood == PetVisualMood.hungry) {
        // Tiny cute 'o' / gentle droop mouth
        canvas.drawCircle(
          Offset(s * 0.5, noseY + s * 0.045),
          s * 0.020,
          mouthPaint,
        );
      } else if (mood == PetVisualMood.sleepy) {
        // Tiny peaceful smile
        canvas.drawLine(
          Offset(s * 0.48, noseY + s * 0.04),
          Offset(s * 0.52, noseY + s * 0.04),
          mouthPaint,
        );
      } else {
        // Signature cute ':3' cat/shiba/bunny mouth
        final wPath = Path()
          ..moveTo(s * 0.452, noseY + s * 0.036)
          ..quadraticBezierTo(s * 0.476, noseY + s * 0.060, s * 0.50, noseY + s * 0.034)
          ..quadraticBezierTo(s * 0.524, noseY + s * 0.060, s * 0.548, noseY + s * 0.036);
        canvas.drawPath(wPath, mouthPaint);

        if (mood == PetVisualMood.ecstatic ||
            (species == PetSpecies.boba && mood == PetVisualMood.vibing)) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(s * 0.5, noseY + s * 0.064),
              width: s * 0.040,
              height: s * 0.034,
            ),
            Paint()..color = const Color(0xFFFF758F),
          );
        }
      }
    }

    // Cat whiskers
    if (species == PetSpecies.mochi) {
      final whPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (s * 0.013).clamp(0.7, 1.5)
        ..color = outlineColor.withOpacity(0.65);
      for (final side in const [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(s * (0.5 + side * 0.21), noseY + s * 0.005),
          Offset(s * (0.5 + side * 0.30), noseY - s * 0.014),
          whPaint,
        );
        canvas.drawLine(
          Offset(s * (0.5 + side * 0.21), noseY + s * 0.032),
          Offset(s * (0.5 + side * 0.30), noseY + s * 0.040),
          whPaint,
        );
      }
    }
  }

  // --- Accessories (Vector) ---
  void _drawHeadphones(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final bandPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.055
      ..color = const Color(0xFF1F2430);
    final bandArc = Rect.fromCenter(center: Offset(s * 0.5, s * 0.52), width: s * 0.62, height: s * 0.44);
    canvas.drawArc(bandArc, math.pi * 1.08, math.pi * 0.84, false, bandPaint);

    final innerBand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.025
      ..color = accentColor;
    canvas.drawArc(bandArc, math.pi * 1.15, math.pi * 0.70, false, innerBand);

    for (final side in const [-1.0, 1.0]) {
      final cup = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s * (0.5 + side * 0.305), s * 0.54), width: s * 0.105, height: s * 0.185),
        Radius.circular(s * 0.055),
      );
      canvas.drawRRect(cup, Paint()..color = const Color(0xFF1F2430));
      final pad = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s * (0.5 + side * 0.32), s * 0.54), width: s * 0.042, height: s * 0.125),
        Radius.circular(s * 0.03),
      );
      canvas.drawRRect(pad, Paint()..color = accentColor);
      canvas.drawRRect(
        cup,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (strokeW * 0.75).clamp(0.9, 2.2)
          ..color = outlineColor,
      );
    }
  }

  void _drawSunglasses(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final y = s * 0.535;
    final dark = Paint()..color = const Color(0xFF11131A);
    for (final side in const [-1.0, 1.0]) {
      final lens = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s * (0.5 + side * 0.115), y), width: s * 0.165, height: s * 0.105),
        Radius.circular(s * 0.035),
      );
      canvas.drawRRect(lens, dark);
      // Cool diagonal glass glare
      canvas.drawLine(
        Offset(s * (0.5 + side * 0.115) - s * 0.042, y + s * 0.024),
        Offset(s * (0.5 + side * 0.115) + s * 0.010, y - s * 0.028),
        Paint()
          ..color = Colors.white.withOpacity(0.42)
          ..strokeWidth = (s * 0.018).clamp(1.0, 2.4)
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawLine(
      Offset(s * 0.465, y - s * 0.01),
      Offset(s * 0.535, y - s * 0.01),
      Paint()
        ..color = const Color(0xFF11131A)
        ..strokeWidth = (s * 0.028).clamp(1.4, 3.0),
    );
  }

  void _drawBeanie(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final dome = Rect.fromCenter(center: Offset(s * 0.5, s * 0.35), width: s * 0.40, height: s * 0.24);
    final beaniePaint = Paint()..color = accentColor;
    final out = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.85).clamp(1.0, 2.4)
      ..color = outlineColor;
    canvas.drawArc(dome, math.pi, math.pi, true, beaniePaint);
    canvas.drawArc(dome, math.pi, math.pi, true, out);
    // Pom-pom
    canvas.drawCircle(Offset(s * 0.5, s * 0.21), s * 0.052, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(s * 0.5, s * 0.21), s * 0.052, out);
    // Folded cuff
    final cuff = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(s * 0.5, s * 0.355), width: s * 0.44, height: s * 0.075),
      Radius.circular(s * 0.038),
    );
    canvas.drawRRect(cuff, Paint()..color = Color.lerp(accentColor, Colors.black, 0.22)!);
    canvas.drawRRect(cuff, out);
  }

  void _drawScarf(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final out = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.75).clamp(0.9, 2.2)
      ..color = outlineColor;
    final wrap = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(s * 0.5, s * 0.675), width: s * 0.56, height: s * 0.095),
      Radius.circular(s * 0.05),
    );
    final tail = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.56, s * 0.69, s * 0.115, s * 0.145),
      Radius.circular(s * 0.035),
    );
    canvas.drawRRect(tail, Paint()..color = Color.lerp(accentColor, Colors.black, 0.14)!);
    canvas.drawRRect(tail, out);
    canvas.drawRRect(wrap, Paint()..color = accentColor);
    canvas.drawRRect(wrap, out);
  }

  void _drawStarBow(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final cx = s * 0.65;
    final cy = s * 0.34;
    const bowColor = Color(0xFFF472B6);
    final out = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.75).clamp(0.9, 2.0)
      ..color = outlineColor;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(0.32);
    for (final side in const [-1.0, 1.0]) {
      final wing = Path()
        ..moveTo(0, 0)
        ..lineTo(side * s * 0.095, -s * 0.055)
        ..lineTo(side * s * 0.088, s * 0.055)
        ..close();
      canvas.drawPath(wing, Paint()..color = bowColor);
      canvas.drawPath(wing, out);
    }
    canvas.drawCircle(Offset.zero, s * 0.032, Paint()..color = const Color(0xFFFFD166));
    canvas.drawCircle(Offset.zero, s * 0.032, out);
    canvas.restore();
  }

  void _drawCrown(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final crown = Path()
      ..moveTo(s * 0.36, s * 0.34)
      ..lineTo(s * 0.34, s * 0.19)
      ..lineTo(s * 0.43, s * 0.26)
      ..lineTo(s * 0.50, s * 0.15)
      ..lineTo(s * 0.57, s * 0.26)
      ..lineTo(s * 0.66, s * 0.19)
      ..lineTo(s * 0.64, s * 0.34)
      ..close();
    canvas.drawPath(crown, Paint()..color = const Color(0xFFFACC15));
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (strokeW * 0.8).clamp(1.0, 2.2)
        ..strokeJoin = StrokeJoin.round
        ..color = outlineColor,
    );
    // Tiny ruby gem center
    canvas.drawCircle(Offset(s * 0.5, s * 0.29), s * 0.024, Paint()..color = const Color(0xFFEF4444));
  }

  void _drawParticles(Canvas canvas, double s, double t) {
    if (mood == PetVisualMood.vibing) {
      // Two drifting music notes ♪
      for (int i = 0; i < 2; i++) {
        final p = (phase + i * 0.5) % 1.0;
        final alpha = math.sin(p * math.pi).clamp(0.0, 1.0);
        final x = s * (i == 0 ? 0.16 : 0.84) + math.sin(p * math.pi * 2) * s * 0.035;
        final y = s * (0.42 - p * 0.28);
        _drawMiniNote(canvas, Offset(x, y), s * 0.09, accentColor.withOpacity(alpha * 0.92));
      }
    } else if (mood == PetVisualMood.ecstatic) {
      // Floating rosy hearts ♥
      for (int i = 0; i < 2; i++) {
        final p = (phase + i * 0.45) % 1.0;
        final alpha = math.sin(p * math.pi).clamp(0.0, 1.0);
        final x = s * (i == 0 ? 0.20 : 0.80) + math.sin(p * math.pi * 2) * s * 0.03;
        final y = s * (0.38 - p * 0.26);
        _drawMiniHeart(canvas, Offset(x, y), s * 0.068, const Color(0xFFFF5C8A).withOpacity(alpha));
      }
    } else if (mood == PetVisualMood.sleepy) {
      // Gentle drifting 'z'
      final p = phase;
      final alpha = math.sin(p * math.pi).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: p > 0.5 ? 'Z' : 'z',
          style: TextStyle(
            color: (isLightCanvas ? const Color(0xFF334155) : Colors.white)
                .withOpacity(alpha * 0.78),
            fontSize: (s * (0.11 + p * 0.05)).clamp(7.0, 20.0),
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(s * (0.68 + p * 0.10), s * (0.32 - p * 0.18)),
      );
    }
  }

  void _drawMiniNote(Canvas canvas, Offset center, double size, Color color) {
    final p = Paint()..color = color;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx - size * 0.18, center.dy + size * 0.26), width: size * 0.46, height: size * 0.34),
      p,
    );
    canvas.drawLine(
      Offset(center.dx + size * 0.02, center.dy + size * 0.22),
      Offset(center.dx + size * 0.02, center.dy - size * 0.42),
      Paint()
        ..color = color
        ..strokeWidth = (size * 0.16).clamp(1.1, 2.6)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(center.dx + size * 0.02, center.dy - size * 0.42),
      Offset(center.dx + size * 0.36, center.dy - size * 0.24),
      Paint()
        ..color = color
        ..strokeWidth = (size * 0.16).clamp(1.1, 2.6)
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawMiniHeart(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy + r * 0.65)
      ..cubicTo(c.dx - r * 1.1, c.dy + r * 0.05, c.dx - r * 0.95, c.dy - r * 0.85, c.dx, c.dy - r * 0.22)
      ..cubicTo(c.dx + r * 0.95, c.dy - r * 0.85, c.dx + r * 1.1, c.dy + r * 0.05, c.dx, c.dy + r * 0.65)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  // ===========================================================================
  // CLASSIC IPOD RETRO PIXEL MODE (16x16 crisp Tamagotchi LCD style!)
  // ===========================================================================
  void _paintRetroPixelPet(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final px = s / 18.0; // 18x18 crisp pixel grid
    final step = (phase * 4).floor() % 2; // classic 2-frame retro LCD bounce!
    final dy = (mood == PetVisualMood.vibing || mood == PetVisualMood.ecstatic)
        ? (step == 0 ? 0 : -1)
        : (mood == PetVisualMood.sleepy ? 1 : 0);

    void dot(int x, int y, Color color, {int w = 1, int h = 1}) {
      canvas.drawRect(
        Rect.fromLTWH(x * px, (y + dy) * px, w * px + 0.35, h * px + 0.35),
        Paint()
          ..color = color
          ..isAntiAlias = false,
      );
    }

    final border = isLightCanvas ? const Color(0xFF1E293B) : const Color(0xFF0B0E14);
    final body = species.bodyColor;
    final mark = species.accentMarkColor;
    final inner = species.earInnerColor;
    final cheek = species.cheekColor;
    final nose = species.noseColor;

    // Ground pixel shadow (static y)
    canvas.drawRect(
      Rect.fromLTWH(5 * px, 15 * px, 8 * px, 1 * px),
      Paint()
        ..color = border.withOpacity(0.22)
        ..isAntiAlias = false,
    );

    // Aura ring pixel accents
    if (accessory == PetAccessory.musicAura) {
      final ac = accentColor.withOpacity(step == 0 ? 0.9 : 0.45);
      dot(2, 6, ac);
      dot(15, 6, ac);
      dot(3, 12, ac);
      dot(14, 12, ac);
    }

    // Species ears
    if (species == PetSpecies.mochi || species == PetSpecies.boba) {
      dot(4, 4, border, w: 2, h: 1);
      dot(12, 4, border, w: 2, h: 1);
      dot(4, 5, border);
      dot(5, 5, inner);
      dot(6, 5, body);
      dot(11, 5, body);
      dot(12, 5, inner);
      dot(13, 5, border);
    } else if (species == PetSpecies.yuki) {
      final earShift = (mood == PetVisualMood.vibing && step == 1) ? 1 : 0;
      dot(5, 2 + earShift, border, w: 2, h: 4);
      dot(11, 2 + earShift, border, w: 2, h: 4);
      dot(5, 3 + earShift, body, w: 2, h: 3);
      dot(11, 3 + earShift, body, w: 2, h: 3);
      dot(6, 3 + earShift, inner, w: 1, h: 2);
      dot(11, 3 + earShift, inner, w: 1, h: 2);
    }

    // Crisp pixel body outline + fill
    dot(5, 6, border, w: 8, h: 1);
    dot(4, 7, border, w: 10, h: 7);
    dot(5, 14, border, w: 8, h: 1);
    dot(5, 7, body, w: 8, h: 7);

    // Markings
    if (species == PetSpecies.mochi) {
      dot(7, 7, mark);
      dot(10, 7, mark);
      dot(8, 7, mark, w: 2, h: 1);
      dot(7, 12, Colors.white, w: 4, h: 2);
      // Pixel tail
      dot(14, 12, border);
      dot(15, 11 - step, mark);
    } else if (species == PetSpecies.boba) {
      dot(6, 10, mark, w: 6, h: 4);
      dot(6, 8, mark);
      dot(11, 8, mark);
      dot(14, 11 - step, body, w: 1, h: 2);
    } else if (species == PetSpecies.yuki) {
      dot(7, 12, mark, w: 4, h: 2);
      dot(14, 12, Colors.white);
    } else if (species == PetSpecies.pipo) {
      dot(6, 8, mark, w: 6, h: 6);
      // Pixel flippers
      dot(3, 10 - (mood == PetVisualMood.vibing ? step : 0), body, w: 1, h: 3);
      dot(14, 10 - (mood == PetVisualMood.vibing ? step : 0), body, w: 1, h: 3);
      // Golden feet
      dot(6, 14, nose, w: 2, h: 1);
      dot(10, 14, nose, w: 2, h: 1);
    }

    // Scarf
    if (accessory == PetAccessory.scarf) {
      dot(4, 12, accentColor, w: 10, h: 1);
      dot(11, 13, accentColor, w: 2, h: 2);
    }

    // Face pixels
    dot(5, 10, cheek);
    dot(12, 10, cheek);
    if (mood == PetVisualMood.sleepy) {
      dot(6, 9, border, w: 2, h: 1);
      dot(10, 9, border, w: 2, h: 1);
    } else if (mood == PetVisualMood.ecstatic) {
      dot(6, 9, border);
      dot(7, 8, border);
      dot(10, 8, border);
      dot(11, 9, border);
    } else {
      dot(6, 9, border);
      dot(11, 9, border);
    }
    dot(8, 10, nose, w: 2, h: 1);
    if (mood == PetVisualMood.vibing || mood == PetVisualMood.ecstatic) {
      dot(8, 11, const Color(0xFFFF758F), w: 2, h: 1);
    }

    // Pixel accessories
    switch (accessory) {
      case PetAccessory.headphones:
        dot(4, 5, accentColor, w: 10, h: 1);
        dot(3, 8, accentColor, w: 1, h: 3);
        dot(14, 8, accentColor, w: 1, h: 3);
      case PetAccessory.sunglasses:
        dot(5, 9, const Color(0xFF0F172A), w: 3, h: 1);
        dot(10, 9, const Color(0xFF0F172A), w: 3, h: 1);
        dot(8, 9, const Color(0xFF0F172A), w: 2, h: 1);
      case PetAccessory.beanie:
        dot(5, 5, accentColor, w: 8, h: 2);
        dot(8, 4, Colors.white, w: 2, h: 1);
      case PetAccessory.starBow:
        dot(11, 5, const Color(0xFFF472B6), w: 3, h: 1);
        dot(12, 5, const Color(0xFFFFD166));
      case PetAccessory.crown:
        dot(6, 5, const Color(0xFFFACC15), w: 6, h: 1);
        dot(6, 4, const Color(0xFFFACC15));
        dot(9, 4, const Color(0xFFFACC15));
        dot(11, 4, const Color(0xFFFACC15));
      case PetAccessory.none:
      case PetAccessory.scarf:
      case PetAccessory.musicAura:
        break;
    }

    // Retro pixel status particle
    if (showParticles) {
      if (mood == PetVisualMood.vibing) {
        dot(15, 4 - step, accentColor);
        dot(15, 5 - step, accentColor);
        dot(14, 6 - step, accentColor);
      } else if (mood == PetVisualMood.ecstatic) {
        dot(14, 4 - step, const Color(0xFFFF5C8A), w: 2, h: 1);
        dot(14, 5 - step, const Color(0xFFFF5C8A));
      } else if (mood == PetVisualMood.sleepy) {
        dot(14, 4 - step, border.withOpacity(0.6), w: 2, h: 1);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ZunifyPetPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.species != species ||
        oldDelegate.accessory != accessory ||
        oldDelegate.mood != mood ||
        oldDelegate.style != style ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.brutalBorderColor != brutalBorderColor ||
        oldDelegate.isLightCanvas != isLightCanvas ||
        oldDelegate.isOled != isOled ||
        oldDelegate.showParticles != showParticles;
  }
}
