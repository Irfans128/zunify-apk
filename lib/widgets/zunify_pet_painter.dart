import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/pet_model.dart';

enum PetRenderStyle {
  liquidGlass,
  neoBrutalism,
  classicIpodPixel,
}

/// Animated, `RepaintBoundary`-isolated, Pou-level interactive Zunify Music Pet.
/// Features:
/// - Real-time eye tracking toward dragged food, soap, shower, or physics ball (`lookAtOffset`)
/// - Dynamic mouth opening (`mouthOpenRatio`), chewing (`isChewing`), full head-shake (`isShakingNo`)
/// - Physical status overlays: mud dirt smudges, buzzing flies, iridescent soap suds, sparkles, sick bandage, sleep blanket
/// - 6 wearable body outfits + 8 head/face accessories across all 4 species & 3 themes
/// - Auto-pauses ticker when backgrounded or `TickerMode` disabled (zero wasted battery)
class AnimatedZunifyPet extends StatefulWidget {
  final PetSpecies species;
  final PetAccessory accessory;
  final PetOutfit outfit;
  final PetVisualMood mood;
  final PetRenderStyle style;
  final Color accentColor;
  final Color? brutalBorderColor;
  final bool isLightCanvas;
  final bool isOled;
  final double size;
  final bool animate;
  final bool showParticles;

  // Interactive Pou states (optional; defaults keep mini badges zero-config!)
  final Offset lookAtOffset; // normalized -1..1 on x & y
  final double mouthOpenRatio; // 0..1 when food approaches mouth
  final bool isChewing;
  final bool isShakingNo;
  final double dirtLevel; // 0..1 mud patches
  final double soapLevel; // 0..1 clinging soap bubbles
  final bool showFlies;
  final bool isSick;
  final bool isSleeping;
  final bool showBlanket;
  final bool showSparkles;

  const AnimatedZunifyPet({
    super.key,
    required this.species,
    required this.accessory,
    this.outfit = PetOutfit.none,
    required this.mood,
    required this.style,
    required this.accentColor,
    this.brutalBorderColor,
    this.isLightCanvas = false,
    this.isOled = false,
    this.size = 84,
    this.animate = true,
    this.showParticles = true,
    this.lookAtOffset = Offset.zero,
    this.mouthOpenRatio = 0.0,
    this.isChewing = false,
    this.isShakingNo = false,
    this.dirtLevel = 0.0,
    this.soapLevel = 0.0,
    this.showFlies = false,
    this.isSick = false,
    this.isSleeping = false,
    this.showBlanket = false,
    this.showSparkles = false,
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
      duration: _durationForMood(),
    );
    _syncTicker();
  }

  Duration _durationForMood() {
    if (widget.isChewing || widget.isShakingNo) {
      return const Duration(milliseconds: 520);
    }
    return switch (widget.mood) {
      PetVisualMood.vibing => const Duration(milliseconds: 1350),
      PetVisualMood.ecstatic => const Duration(milliseconds: 1050),
      PetVisualMood.sleepy => const Duration(milliseconds: 3400),
      _ => const Duration(milliseconds: 2400),
    };
  }

  void _syncTicker() {
    final shouldRun = widget.animate && _appForeground;
    final targetDur = _durationForMood();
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
    if (oldWidget.animate != widget.animate ||
        oldWidget.mood != widget.mood ||
        oldWidget.isChewing != widget.isChewing ||
        oldWidget.isShakingNo != widget.isShakingNo) {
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
                outfit: widget.outfit,
                mood: widget.mood,
                style: widget.style,
                accentColor: widget.accentColor,
                brutalBorderColor:
                    widget.brutalBorderColor ?? const Color(0xFF111111),
                isLightCanvas: widget.isLightCanvas,
                isOled: widget.isOled,
                phase: _controller.value,
                showParticles: widget.showParticles,
                lookAtOffset: widget.lookAtOffset,
                mouthOpenRatio: widget.mouthOpenRatio,
                isChewing: widget.isChewing,
                isShakingNo: widget.isShakingNo,
                dirtLevel: widget.dirtLevel,
                soapLevel: widget.soapLevel,
                showFlies: widget.showFlies,
                isSick: widget.isSick,
                isSleeping: widget.isSleeping,
                showBlanket: widget.showBlanket,
                showSparkles: widget.showSparkles,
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
  final PetOutfit outfit;
  final PetVisualMood mood;
  final PetRenderStyle style;
  final Color accentColor;
  final Color brutalBorderColor;
  final bool isLightCanvas;
  final bool isOled;
  final double phase; // 0..1 loop
  final bool showParticles;

  final Offset lookAtOffset;
  final double mouthOpenRatio;
  final bool isChewing;
  final bool isShakingNo;
  final double dirtLevel;
  final double soapLevel;
  final bool showFlies;
  final bool isSick;
  final bool isSleeping;
  final bool showBlanket;
  final bool showSparkles;

  ZunifyPetPainter({
    required this.species,
    required this.accessory,
    required this.outfit,
    required this.mood,
    required this.style,
    required this.accentColor,
    required this.brutalBorderColor,
    required this.isLightCanvas,
    required this.isOled,
    required this.phase,
    required this.showParticles,
    required this.lookAtOffset,
    required this.mouthOpenRatio,
    required this.isChewing,
    required this.isShakingNo,
    required this.dirtLevel,
    required this.soapLevel,
    required this.showFlies,
    required this.isSick,
    required this.isSleeping,
    required this.showBlanket,
    required this.showSparkles,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (style == PetRenderStyle.classicIpodPixel) {
      _paintRetroPixelPet(canvas, size);
      return;
    }
    _paintRichVectorPet(canvas, size);
  }

  // ===========================================================================
  // RICH POU-LEVEL VECTOR MODE (Liquid Glass & Neo-Brutalism)
  // ===========================================================================
  void _paintRichVectorPet(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final t = phase * math.pi * 2.0;
    final isBrutal = style == PetRenderStyle.neoBrutalism;
    final isVibing = mood == PetVisualMood.vibing;
    final isEcstatic = mood == PetVisualMood.ecstatic;
    final sleepy = isSleeping || mood == PetVisualMood.sleepy;

    // Motion physics: bounce, chew squash, shake-no refusal, gentle breath
    double dx = 0.0;
    double bobY = 0.0;
    double tiltRad = 0.0;
    double scaleX = 1.0;
    double scaleY = 1.0;

    if (isShakingNo) {
      dx = math.sin(t * 2.0) * s * 0.055;
      tiltRad = math.sin(t * 2.0) * 0.14;
    } else if (isChewing) {
      final munch = math.sin(t * 2.0);
      bobY = munch.abs() * s * 0.015;
      scaleX = 1.0 + munch * 0.055;
      scaleY = 1.0 - munch * 0.045;
    } else if (mouthOpenRatio > 0.15) {
      // Excited eager lean toward approaching food!
      scaleX = 1.0 - mouthOpenRatio * 0.035;
      scaleY = 1.0 + mouthOpenRatio * 0.055;
      bobY = -mouthOpenRatio * s * 0.028;
      tiltRad = lookAtOffset.dx.clamp(-1.0, 1.0) * 0.08 * mouthOpenRatio;
    } else if (isVibing) {
      final bounce = math.sin(t * 2.0).abs();
      bobY = -bounce * s * 0.06;
      tiltRad = math.sin(t) * 0.095;
      scaleX = 1.0 + (1.0 - bounce) * 0.05;
      scaleY = 1.0 - (1.0 - bounce) * 0.04;
    } else if (isEcstatic) {
      final hop = math.sin(t * 2.0).abs();
      bobY = -hop * s * 0.088;
      tiltRad = math.sin(t * 2.0) * 0.075;
      scaleX = 1.0 + (1.0 - hop) * 0.06;
      scaleY = 1.0 - (1.0 - hop) * 0.045;
    } else if (sleepy) {
      final breath = math.sin(t);
      bobY = s * 0.03 + breath * s * 0.014;
      tiltRad = isSleeping ? 0.05 : 0.03;
      scaleX = 1.0 + breath * 0.034;
      scaleY = 1.0 - breath * 0.024;
    } else {
      final breath = math.sin(t);
      bobY = breath * s * 0.018;
      tiltRad = math.sin(t * 0.5) * 0.025 + lookAtOffset.dx * 0.04;
      scaleX = 1.0 + breath * 0.022;
      scaleY = 1.0 - breath * 0.018;
    }

    final strokeW =
        isBrutal ? (s * 0.030).clamp(1.6, 4.0) : (s * 0.019).clamp(1.0, 2.8);
    final outlineColor = isBrutal
        ? brutalBorderColor
        : Color.lerp(species.shadowColor, const Color(0xFF151822), 0.72)!;

    // 1. Soft Ambient Aura (Liquid Glass) / Music Aura ring
    if (!isBrutal && !isOled) {
      final auraAlpha = accessory == PetAccessory.musicAura
          ? 0.34
          : (isVibing || isEcstatic ? 0.24 : 0.14);
      canvas.drawCircle(
        Offset(s * 0.5, s * 0.54),
        s * 0.48,
        Paint()
          ..shader = RadialGradient(
            colors: [
              accentColor.withOpacity(auraAlpha),
              accentColor.withOpacity(0.0),
            ],
          ).createShader(Rect.fromCircle(
            center: Offset(s * 0.5, s * 0.54),
            radius: s * 0.48,
          )),
      );
    }

    if (accessory == PetAccessory.musicAura) {
      final ringR = s * (0.40 + 0.018 * math.sin(t * 2.0));
      canvas.drawCircle(
        Offset(s * 0.5, s * 0.55),
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.022).clamp(1.2, 3.0)
          ..color = accentColor.withOpacity(0.55 + 0.25 * math.sin(t * 2.0)),
      );
      for (int i = 0; i < 4; i++) {
        final a = t + i * math.pi / 2.0;
        canvas.drawCircle(
          Offset(s * 0.5 + math.cos(a) * ringR,
              s * 0.55 + math.sin(a) * ringR * 0.86),
          (s * 0.024).clamp(1.4, 4.0),
          Paint()..color = i.isEven ? accentColor : const Color(0xFFFFD166),
        );
      }
    }

    // 2. Ground contact shadow
    final shadowW = s * (0.52 - (-bobY / s) * 0.75).clamp(0.30, 0.56);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.5 + dx * 0.5 + (isBrutal ? s * 0.025 : 0), s * 0.875),
        width: shadowW,
        height: s * 0.105,
      ),
      Paint()
        ..color = isBrutal
            ? brutalBorderColor.withOpacity(isLightCanvas ? 0.28 : 0.55)
            : Colors.black.withOpacity(isLightCanvas ? 0.17 : 0.36),
    );

    // 3. Body Transform
    canvas.save();
    canvas.translate(s * 0.5 + dx, s * 0.62 + bobY);
    canvas.rotate(tiltRad);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-s * 0.5, -s * 0.62);

    // Neo-Brutalism solid drop silhouette
    if (isBrutal) {
      canvas.save();
      canvas.translate(s * 0.032, s * 0.032);
      _drawBodyAndEars(
        canvas,
        s,
        t,
        fillOverride: brutalBorderColor.withOpacity(isLightCanvas ? 0.85 : 0.60),
        outlineColor: Colors.transparent,
        strokeW: 0,
        isBrutal: true,
      );
      canvas.restore();
    }

    // Royal cape back layer behind body
    if (outfit == PetOutfit.royalCape) {
      final capeBack = Path()
        ..moveTo(s * 0.24, s * 0.62)
        ..quadraticBezierTo(s * 0.11, s * 0.79, s * 0.19, s * 0.86)
        ..lineTo(s * 0.81, s * 0.86)
        ..quadraticBezierTo(s * 0.89, s * 0.79, s * 0.76, s * 0.62)
        ..close();
      canvas.drawPath(capeBack, Paint()..color = outfit.primaryColor);
      canvas.drawPath(
        capeBack,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..color = outlineColor,
      );
    }

    // Tail behind body
    _drawTail(canvas, s, t, outlineColor, strokeW);

    // Main plump 3D-shaded body + animated ears
    _drawBodyAndEars(
      canvas,
      s,
      t,
      outlineColor: outlineColor,
      strokeW: strokeW,
      isBrutal: isBrutal,
    );

    // Body Outfit / Clothes (Hoodie, Varsity, Stripes, Sweater, Royal Cape collar)
    if (outfit != PetOutfit.none) {
      _drawOutfit(canvas, s, outlineColor, strokeW, isBrutal);
    }

    // Glossy specular 3D highlight on head (gives lush plush Pou/toy depth!)
    if (!isBrutal) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(s * 0.44, s * 0.37), width: s * 0.26, height: s * 0.095),
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withOpacity(species == PetSpecies.pipo ? 0.28 : 0.56),
              Colors.white.withOpacity(0.0),
            ],
          ).createShader(Rect.fromCenter(
              center: Offset(s * 0.44, s * 0.37), width: s * 0.28, height: s * 0.12)),
      );
    }

    // Soft side arms / paws / flippers
    _drawPaws(canvas, s, t, outlineColor, strokeW, isVibing || isEcstatic || isChewing);

    // Scarf accessory (sits snugly around neck)
    if (accessory == PetAccessory.scarf) {
      _drawScarf(canvas, s, outlineColor, strokeW);
    }

    // Mud / Dirt splatters when cleanliness < 60%
    if (dirtLevel > 0.02) {
      _drawDirtPatches(canvas, s, dirtLevel);
    }

    // Expressive living face (eye-tracking pupils, dynamic mouth, blush, whiskers)
    _drawFace(canvas, s, t, outlineColor, strokeW);

    // Sick forehead bandage when health < 48%
    if (isSick || mood == PetVisualMood.sick) {
      _drawSickBandage(canvas, s, outlineColor, strokeW);
    }

    // Cozy blanket tucked over belly when sleeping in Bedroom!
    if (isSleeping && showBlanket) {
      _drawSleepBlanket(canvas, s, outlineColor, strokeW);
    }

    // Head & Face Accessories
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

    // Clinging fluffy soap suds & iridescent bubbles during bath!
    if (soapLevel > 0.02) {
      _drawSoapSuds(canvas, s, t, soapLevel);
    }

    canvas.restore();

    // 4. Floating world particles (flies, sparkles, crumbs, music notes, hearts, Zzz)
    if (showFlies && showParticles) {
      _drawBuzzingFlies(canvas, s, t);
    }
    if (showSparkles && showParticles) {
      _drawCleanSparkles(canvas, s, t);
    }
    if (isChewing && showParticles) {
      _drawFoodCrumbs(canvas, s, t);
    }
    if (showParticles) {
      _drawMoodParticles(canvas, s, t);
    }
  }

  RRect _bodyRRect(double s) => RRect.fromRectAndCorners(
        Rect.fromCenter(
          center: Offset(s * 0.5, s * 0.585),
          width: s * 0.62,
          height: s * 0.55,
        ),
        topLeft: Radius.circular(s * 0.30),
        topRight: Radius.circular(s * 0.30),
        bottomLeft: Radius.circular(s * 0.25),
        bottomRight: Radius.circular(s * 0.25),
      );

  void _drawTail(
    Canvas canvas,
    double s,
    double t,
    Color outlineColor,
    double strokeW,
  ) {
    final wag = isSleeping
        ? math.sin(t) * 0.25
        : math.sin(t * (mood == PetVisualMood.vibing || mood == PetVisualMood.ecstatic ? 4.0 : 2.0));
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeW
      ..color = outlineColor;

    switch (species) {
      case PetSpecies.mochi:
        final path = Path()
          ..moveTo(s * 0.74, s * 0.73)
          ..quadraticBezierTo(
            s * (0.91 + wag * 0.05),
            s * 0.68,
            s * (0.88 + wag * 0.06),
            s * 0.52,
          );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = s * 0.09
            ..color = outlineColor,
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = (s * 0.09 - strokeW * 1.4).clamp(2.0, s * 0.072)
            ..color = species.accentMarkColor,
        );
      case PetSpecies.boba:
        final cx = s * (0.81 + wag * 0.035);
        final cy = s * 0.67;
        canvas.drawCircle(Offset(cx, cy), s * 0.092, Paint()..color = species.bodyColor);
        canvas.drawCircle(
          Offset(cx - s * 0.015, cy - s * 0.012),
          s * 0.05,
          Paint()..color = species.accentMarkColor,
        );
        canvas.drawCircle(Offset(cx, cy), s * 0.092, strokePaint);
      case PetSpecies.yuki:
        final cx = s * (0.79 + wag * 0.02);
        final cy = s * 0.73;
        canvas.drawCircle(Offset(cx, cy), s * 0.082, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(cx, cy), s * 0.082, strokePaint);
      case PetSpecies.pipo:
        final p = Path()
          ..moveTo(s * 0.72, s * 0.75)
          ..lineTo(s * 0.83, s * 0.77)
          ..lineTo(s * 0.74, s * 0.81)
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
    final earBounce = isSleeping
        ? 0.08
        : (mood == PetVisualMood.vibing || mood == PetVisualMood.ecstatic
            ? math.sin(t * 2.0) * 0.16
            : math.sin(t) * 0.045);

    // Base tint shifts subtly pale when sick
    final bodyCol = fillOverride ??
        (isSick ? Color.lerp(species.bodyColor, const Color(0xFFD6E4DA), 0.25)! : species.bodyColor);
    final shadowCol = fillOverride ??
        (isSick ? Color.lerp(species.shadowColor, const Color(0xFFA7BFA8), 0.25)! : species.shadowColor);

    // Ears
    if (species == PetSpecies.mochi || species == PetSpecies.boba) {
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        final pivot = Offset(s * (0.5 + side * 0.20), s * 0.36);
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(side * earBounce);
        canvas.translate(-pivot.dx, -pivot.dy);

        final ear = Path()
          ..moveTo(s * (0.5 + side * 0.09), s * 0.35)
          ..quadraticBezierTo(
            s * (0.5 + side * 0.25),
            s * 0.13,
            s * (0.5 + side * 0.29),
            s * 0.20,
          )
          ..quadraticBezierTo(
            s * (0.5 + side * 0.31),
            s * 0.32,
            s * (0.5 + side * 0.28),
            s * 0.44,
          )
          ..close();
        canvas.drawPath(ear, fill..color = bodyCol);
        if (fillOverride == null) {
          final inner = Path()
            ..moveTo(s * (0.5 + side * 0.135), s * 0.34)
            ..lineTo(s * (0.5 + side * 0.255), s * 0.22)
            ..lineTo(s * (0.5 + side * 0.245), s * 0.39)
            ..close();
          canvas.drawPath(inner, fill..color = species.earInnerColor);
        }
        if (strokeW > 0) canvas.drawPath(ear, outline);
        canvas.restore();
      }
    } else if (species == PetSpecies.yuki) {
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        final pivot = Offset(s * (0.5 + side * 0.14), s * 0.34);
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(side * (0.14 + earBounce * 1.45));
        final earRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, -s * 0.15), width: s * 0.155, height: s * 0.33),
          Radius.circular(s * 0.085),
        );
        canvas.drawRRect(earRect, fill..color = bodyCol);
        if (fillOverride == null) {
          final innerRect = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0, -s * 0.14), width: s * 0.082, height: s * 0.22),
            Radius.circular(s * 0.05),
          );
          canvas.drawRRect(innerRect, fill..color = species.earInnerColor);
        }
        if (strokeW > 0) canvas.drawRRect(earRect, outline);
        canvas.restore();
      }
    }

    // Main plump 3D spherical-mochi silhouette
    final bodyRect = _bodyRRect(s);
    if (fillOverride != null) {
      canvas.drawRRect(bodyRect, fill..color = fillOverride);
      return;
    }

    if (isBrutal) {
      canvas.drawRRect(bodyRect, fill..color = bodyCol);
    } else {
      // Rich radial + vertical 3D plush toy shading
      canvas.drawRRect(
        bodyRect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.22, -0.45),
            radius: 0.95,
            colors: [
              Color.lerp(bodyCol, Colors.white, 0.22)!,
              bodyCol,
              shadowCol,
            ],
            stops: const [0.0, 0.56, 1.0],
          ).createShader(bodyRect.outerRect),
      );
    }

    // Species markings (clipped cleanly inside body)
    canvas.save();
    canvas.clipRRect(bodyRect);
    switch (species) {
      case PetSpecies.mochi:
        for (int i = -1; i <= 1; i++) {
          final h = i == 0 ? s * 0.092 : s * 0.064;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(s * (0.5 + i * 0.055), s * 0.35),
                width: s * 0.032,
                height: h,
              ),
              Radius.circular(s * 0.018),
            ),
            fill..color = species.accentMarkColor,
          );
        }
        // Cute soft cheek tabby stripes
        for (final side in const [-1.0, 1.0]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(s * (0.5 + side * 0.28), s * 0.55),
              width: s * 0.09,
              height: s * 0.04,
            ),
            fill..color = species.accentMarkColor.withOpacity(0.65),
          );
        }
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.75), width: s * 0.34, height: s * 0.21),
          fill..color = Colors.white.withOpacity(0.82),
        );
      case PetSpecies.boba:
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.67), width: s * 0.48, height: s * 0.34),
          fill..color = species.accentMarkColor,
        );
        for (final side in const [-1.0, 1.0]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(s * (0.5 + side * 0.11), s * 0.435),
              width: s * 0.064,
              height: s * 0.038,
            ),
            fill..color = species.accentMarkColor,
          );
        }
      case PetSpecies.yuki:
        canvas.drawCircle(
          Offset(s * 0.5, s * 0.33),
          s * 0.05,
          fill..color = species.accentMarkColor,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.75), width: s * 0.35, height: s * 0.21),
          fill..color = species.accentMarkColor.withOpacity(0.58),
        );
      case PetSpecies.pipo:
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.67), width: s * 0.48, height: s * 0.36),
          fill..color = species.accentMarkColor,
        );
        for (final side in const [-1.0, 1.0]) {
          canvas.drawCircle(
            Offset(s * (0.5 + side * 0.092), s * 0.50),
            s * 0.125,
            fill..color = species.accentMarkColor,
          );
        }
    }
    // Bottom rim ambient occlusion shadow
    if (!isBrutal) {
      canvas.drawRect(
        Rect.fromLTWH(s * 0.16, s * 0.78, s * 0.68, s * 0.12),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withOpacity(0.11)],
          ).createShader(Rect.fromLTWH(s * 0.16, s * 0.78, s * 0.68, s * 0.12)),
      );
    }
    canvas.restore();

    if (species == PetSpecies.pipo) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.5, s * 0.30), width: s * 0.055, height: s * 0.065),
        fill..color = bodyCol,
      );
    }

    if (strokeW > 0) {
      canvas.drawRRect(bodyRect, outline);
    }
  }

  void _drawOutfit(
    Canvas canvas,
    double s,
    Color outlineColor,
    double strokeW,
    bool isBrutal,
  ) {
    final bodyRect = _bodyRRect(s);
    canvas.save();
    canvas.clipRRect(bodyRect);

    final shirtTop = s * 0.655;
    final shirtRect = Rect.fromLTWH(s * 0.16, shirtTop, s * 0.68, s * 0.25);

    switch (outfit) {
      case PetOutfit.hoodie:
        canvas.drawRect(shirtRect, Paint()..color = outfit.primaryColor);
        // Collar rim
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 0.5, shirtTop + s * 0.01), width: s * 0.34, height: s * 0.10),
          0,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.025
            ..color = outfit.secondaryColor,
        );
        // Cute hoodie drawstrings
        final cord = Paint()
          ..color = Colors.white
          ..strokeWidth = (s * 0.014).clamp(0.8, 2.2)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(s * 0.44, shirtTop + s * 0.045), Offset(s * 0.43, shirtTop + s * 0.11), cord);
        canvas.drawLine(Offset(s * 0.56, shirtTop + s * 0.045), Offset(s * 0.57, shirtTop + s * 0.11), cord);
        // Front kangaroo pocket
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(s * 0.5, s * 0.79), width: s * 0.26, height: s * 0.085),
            Radius.circular(s * 0.03),
          ),
          Paint()..color = outfit.secondaryColor.withOpacity(0.55),
        );
      case PetOutfit.varsity:
        canvas.drawRect(shirtRect, Paint()..color = outfit.primaryColor);
        // Cream varsity sleeves on sides
        canvas.drawRect(Rect.fromLTWH(s * 0.16, shirtTop, s * 0.14, s * 0.25), Paint()..color = outfit.secondaryColor);
        canvas.drawRect(Rect.fromLTWH(s * 0.70, shirtTop, s * 0.14, s * 0.25), Paint()..color = outfit.secondaryColor);
        // White center snap strip + buttons
        canvas.drawLine(
          Offset(s * 0.5, shirtTop),
          Offset(s * 0.5, s * 0.88),
          Paint()
            ..color = outfit.secondaryColor
            ..strokeWidth = s * 0.022,
        );
        for (int i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(s * 0.5, shirtTop + s * (0.045 + i * 0.052)),
            s * 0.011,
            Paint()..color = const Color(0xFFFACC15),
          );
        }
      case PetOutfit.stripes:
        canvas.drawRect(shirtRect, Paint()..color = outfit.secondaryColor);
        for (int i = 0; i < 5; i++) {
          canvas.drawRect(
            Rect.fromLTWH(s * 0.16, shirtTop + i * s * 0.048, s * 0.68, s * 0.022),
            Paint()..color = outfit.primaryColor,
          );
        }
      case PetOutfit.sweater:
        canvas.drawRect(shirtRect, Paint()..color = outfit.primaryColor);
        // Ribbed horizontal accent band
        canvas.drawRect(
          Rect.fromLTWH(s * 0.16, shirtTop + s * 0.06, s * 0.68, s * 0.042),
          Paint()..color = outfit.secondaryColor,
        );
        // Cute golden center star dot
        canvas.drawCircle(
          Offset(s * 0.5, shirtTop + s * 0.081),
          s * 0.022,
          Paint()..color = const Color(0xFFFACC15),
        );
      case PetOutfit.royalCape:
        // Fluffy white ermine fur collar + golden brooch clasp!
        for (int i = -3; i <= 3; i++) {
          canvas.drawCircle(
            Offset(s * (0.5 + i * 0.068), shirtTop + s * 0.012),
            s * 0.045,
            Paint()..color = const Color(0xFFFFFBEB),
          );
        }
        canvas.drawCircle(
          Offset(s * 0.5, shirtTop + s * 0.03),
          s * 0.036,
          Paint()..color = outfit.secondaryColor,
        );
        canvas.drawCircle(
          Offset(s * 0.5, shirtTop + s * 0.03),
          s * 0.018,
          Paint()..color = const Color(0xFFEF4444),
        );
      case PetOutfit.none:
        break;
    }

    // Crisp neckline seam
    if (outfit != PetOutfit.royalCape) {
      canvas.drawLine(
        Offset(s * 0.16, shirtTop),
        Offset(s * 0.84, shirtTop),
        Paint()
          ..color = outlineColor.withOpacity(isBrutal ? 1.0 : 0.65)
          ..strokeWidth = (strokeW * 0.75).clamp(0.9, 2.2),
      );
    }
    canvas.restore();

    // Redraw body outline crisp over outfit edges
    if (strokeW > 0) {
      canvas.drawRRect(
        bodyRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..color = outlineColor,
      );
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
    final flap = energetic ? math.sin(t * 2.0) * 0.42 : 0.0;
    final fill = Paint()..style = PaintingStyle.fill;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..color = outlineColor;

    if (species == PetSpecies.pipo) {
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        final p = Offset(s * (0.5 + side * 0.295), s * 0.61);
        canvas.translate(p.dx, p.dy);
        canvas.rotate(side * (-0.32 + flap));
        final wing = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(side * s * 0.025, s * 0.06), width: s * 0.10, height: s * 0.20),
          Radius.circular(s * 0.06),
        );
        canvas.drawRRect(wing, fill..color = species.bodyColor);
        canvas.drawRRect(wing, outline);
        canvas.restore();
      }
      for (final side in const [-1.0, 1.0]) {
        final foot = Rect.fromCenter(
          center: Offset(s * (0.5 + side * 0.125), s * 0.845),
          width: s * 0.14,
          height: s * 0.072,
        );
        canvas.drawOval(foot, fill..color = species.noseColor);
        canvas.drawOval(foot, outline);
      }
      return;
    }

    // Little expressive side hands/arms when excited or hungry for food
    if (mouthOpenRatio > 0.2 || energetic) {
      for (final side in const [-1.0, 1.0]) {
        final armLift = mouthOpenRatio > 0.2
            ? -s * 0.04 * mouthOpenRatio
            : math.sin(t * 2.0 + (side > 0 ? math.pi : 0)) * s * 0.025;
        final hand = Rect.fromCenter(
          center: Offset(s * (0.5 + side * 0.285), s * 0.67 + armLift),
          width: s * 0.10,
          height: s * 0.085,
        );
        canvas.drawOval(hand, fill..color = species.bodyColor);
        canvas.drawOval(hand, outline);
      }
    }

    // Plump front paws with tiny pink paw pads on hop
    for (final side in const [-1.0, 1.0]) {
      final pawLift = energetic && (side > 0 ? math.sin(t * 2.0) > 0 : math.sin(t * 2.0) < 0)
          ? -s * 0.026
          : 0.0;
      final pawRect = Rect.fromCenter(
        center: Offset(s * (0.5 + side * 0.145), s * 0.84 + pawLift),
        width: s * 0.132,
        height: s * 0.082,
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
    final eyeY = s * 0.515;
    final eyeDx = s * 0.128;
    const eyeDark = Color(0xFF141720);
    final lookX = lookAtOffset.dx.clamp(-1.0, 1.0);
    final lookY = lookAtOffset.dy.clamp(-1.0, 1.0);

    // Rosy glowing cheeks
    final blushAlpha = (mood == PetVisualMood.ecstatic ||
            mood == PetVisualMood.vibing ||
            isChewing)
        ? 0.68
        : (isSick ? 0.18 : 0.42);
    final blushPaint = Paint()..color = species.cheekColor.withOpacity(blushAlpha);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(s * 0.5 + side * (eyeDx + s * 0.068), eyeY + s * 0.068),
          width: s * 0.105,
          height: s * 0.056,
        ),
        blushPaint,
      );
    }

    // Natural periodic blink
    final isBlinking = !isSleeping &&
        mouthOpenRatio < 0.15 &&
        (mood == PetVisualMood.happy ||
            mood == PetVisualMood.cozy ||
            mood == PetVisualMood.dirty) &&
        phase > 0.88 &&
        phase < 0.94;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (s * 0.028).clamp(1.4, 3.8)
      ..color = eyeDark;

    for (final side in const [-1.0, 1.0]) {
      final cx = s * 0.5 + side * eyeDx;
      if (isShakingNo) {
        // Tight '> <' full refusal eyes!
        final p = Path()
          ..moveTo(cx - side * s * 0.04, eyeY - s * 0.03)
          ..lineTo(cx + side * s * 0.032, eyeY)
          ..lineTo(cx - side * s * 0.04, eyeY + s * 0.03);
        canvas.drawPath(p, arcPaint);
      } else if (mood == PetVisualMood.ecstatic || isChewing) {
        // Joyful '^ ^' eyes
        final p = Path()
          ..moveTo(cx - s * 0.052, eyeY + s * 0.018)
          ..quadraticBezierTo(cx, eyeY - s * 0.052, cx + s * 0.052, eyeY + s * 0.018);
        canvas.drawPath(p, arcPaint);
      } else if (isSleeping || isBlinking) {
        // Peaceful closed curved sleeping eyes
        final p = Path()
          ..moveTo(cx - s * 0.050, eyeY - s * 0.004)
          ..quadraticBezierTo(cx, eyeY + s * 0.040, cx + s * 0.050, eyeY - s * 0.004);
        canvas.drawPath(p, arcPaint);
      } else if (mood == PetVisualMood.vibing &&
          mouthOpenRatio < 0.1 &&
          math.sin(t) > 0.62) {
        final p = Path()
          ..moveTo(cx - s * 0.050, eyeY + s * 0.014)
          ..quadraticBezierTo(cx, eyeY - s * 0.046, cx + s * 0.050, eyeY + s * 0.014);
        canvas.drawPath(p, arcPaint);
      } else {
        // ICONIC POU-STYLE BIG LIVING EYES WITH WHITE SCLERA + EYE-TRACKING PUPILS!
        final eyeR = (mood == PetVisualMood.hungry || mouthOpenRatio > 0.2)
            ? s * 0.068
            : s * 0.060;
        // White glossy sclera
        canvas.drawCircle(Offset(cx, eyeY), eyeR, Paint()..color = Colors.white);
        canvas.drawCircle(
          Offset(cx, eyeY),
          eyeR,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (s * 0.014).clamp(0.8, 2.2)
            ..color = eyeDark.withOpacity(0.88),
        );

        // Moving pupil tracking finger / food / soap / ball!
        final maxShift = eyeR * 0.34;
        final px = cx + lookX * maxShift;
        final py = eyeY + lookY * maxShift;
        final pupilR = eyeR * 0.66;
        canvas.drawCircle(Offset(px, py), pupilR, Paint()..color = eyeDark);
        // Subtle warm iris sheen at bottom
        canvas.drawCircle(
          Offset(px, py + pupilR * 0.25),
          pupilR * 0.48,
          Paint()..color = accentColor.withOpacity(0.18),
        );
        // Twin bright catchlights
        canvas.drawCircle(
          Offset(px - pupilR * 0.34, py - pupilR * 0.32),
          pupilR * 0.36,
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(
          Offset(px + pupilR * 0.30, py + pupilR * 0.28),
          pupilR * 0.16,
          Paint()..color = Colors.white.withOpacity(0.85),
        );

        // Half-closed sleepy/sick/dirty eyelids!
        if (mood == PetVisualMood.sleepy || isSick || mood == PetVisualMood.dirty) {
          canvas.save();
          canvas.clipPath(
            Path()..addOval(Rect.fromCircle(center: Offset(cx, eyeY), radius: eyeR + 1)),
          );
          final lidH = mood == PetVisualMood.sleepy ? eyeR * 0.95 : eyeR * 0.58;
          canvas.drawRect(
            Rect.fromLTWH(cx - eyeR - 2, eyeY - eyeR - 2, eyeR * 2 + 4, lidH),
            Paint()
              ..color = species == PetSpecies.pipo
                  ? species.accentMarkColor
                  : species.bodyColor,
          );
          canvas.drawLine(
            Offset(cx - eyeR, eyeY - eyeR + lidH - 1),
            Offset(cx + eyeR, eyeY - eyeR + lidH - 1),
            Paint()
              ..color = eyeDark
              ..strokeWidth = (s * 0.015).clamp(0.9, 2.2),
          );
          canvas.restore();
        }
      }
    }

    // Nose & Dynamic Interactive Mouth
    final noseY = eyeY + s * 0.056;
    if (species == PetSpecies.pipo) {
      if (mouthOpenRatio > 0.12) {
        // Wide open hungry penguin beak!
        final openH = s * (0.04 + mouthOpenRatio * 0.075);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, noseY + openH * 0.35), width: s * 0.115, height: openH),
          Paint()..color = const Color(0xFF881337),
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, noseY + openH * 0.6), width: s * 0.068, height: openH * 0.42),
          Paint()..color = const Color(0xFFFB7185),
        );
      }
      final beak = Path()
        ..moveTo(s * 0.448, noseY - s * 0.012)
        ..quadraticBezierTo(s * 0.5, noseY - s * 0.036, s * 0.552, noseY - s * 0.012)
        ..lineTo(s * 0.5, noseY + (isChewing ? s * (0.032 + math.sin(t * 2).abs() * 0.025) : s * 0.038))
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
      // Cute sculpted nose
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.5, noseY), width: s * 0.050, height: s * 0.032),
        Paint()..color = species.noseColor,
      );
      final mouthPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (s * 0.020).clamp(1.0, 2.8)
        ..color = eyeDark;

      if (mouthOpenRatio > 0.12) {
        // ICONIC POU WIDE OPEN 'O' MOUTH WHEN FOOD APPROACHES!
        final mw = s * (0.068 + mouthOpenRatio * 0.072);
        final mh = s * (0.048 + mouthOpenRatio * 0.095);
        final mRect = Rect.fromCenter(
          center: Offset(s * 0.5, noseY + s * 0.045 + mh * 0.25),
          width: mw,
          height: mh,
        );
        canvas.drawOval(mRect, Paint()..color = const Color(0xFF7F1D1D));
        canvas.save();
        canvas.clipPath(Path()..addOval(mRect));
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(s * 0.5, mRect.bottom - mh * 0.12),
            width: mw * 0.72,
            height: mh * 0.52,
          ),
          Paint()..color = const Color(0xFFFF758F),
        );
        canvas.restore();
        canvas.drawOval(mRect, mouthPaint);
      } else if (isChewing) {
        // Active rhythmic chewing mouth!
        final ch = s * (0.022 + math.sin(t * 2.0).abs() * 0.038);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, noseY + s * 0.055), width: s * 0.095, height: ch),
          Paint()..color = const Color(0xFF9F1239),
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 0.5, noseY + s * 0.055), width: s * 0.095, height: ch),
          mouthPaint,
        );
      } else if (isShakingNo || isSick || mood == PetVisualMood.dirty) {
        // Wavy / sad cute frown
        final frown = Path()
          ..moveTo(s * 0.448, noseY + s * 0.062)
          ..quadraticBezierTo(s * 0.5, noseY + s * 0.028, s * 0.552, noseY + s * 0.062);
        canvas.drawPath(frown, mouthPaint);
      } else if (mood == PetVisualMood.hungry) {
        canvas.drawCircle(Offset(s * 0.5, noseY + s * 0.052), s * 0.024, mouthPaint);
      } else if (isSleeping) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(s * 0.5, noseY + s * 0.048),
            width: s * (0.026 + math.sin(t).abs() * 0.012),
            height: s * (0.020 + math.sin(t).abs() * 0.012),
          ),
          Paint()..color = const Color(0xFFFF758F).withOpacity(0.75),
        );
      } else {
        // Adorable ':3' mouth + happy tongue on ecstatic/vibing
        final wPath = Path()
          ..moveTo(s * 0.445, noseY + s * 0.038)
          ..quadraticBezierTo(s * 0.472, noseY + s * 0.068, s * 0.50, noseY + s * 0.036)
          ..quadraticBezierTo(s * 0.528, noseY + s * 0.068, s * 0.555, noseY + s * 0.038);
        canvas.drawPath(wPath, mouthPaint);
        if (mood == PetVisualMood.ecstatic ||
            (species == PetSpecies.boba && mood == PetVisualMood.vibing)) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(s * 0.5, noseY + s * 0.072), width: s * 0.048, height: s * 0.040),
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
        ..strokeWidth = (s * 0.013).clamp(0.7, 1.8)
        ..color = outlineColor.withOpacity(0.65);
      for (final side in const [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(s * (0.5 + side * 0.225), noseY + s * 0.005),
          Offset(s * (0.5 + side * 0.33), noseY - s * 0.018),
          whPaint,
        );
        canvas.drawLine(
          Offset(s * (0.5 + side * 0.225), noseY + s * 0.036),
          Offset(s * (0.5 + side * 0.33), noseY + s * 0.045),
          whPaint,
        );
      }
    }
  }

  // --- Physical Status Overlays (Mud, Soap Suds, Sick Bandage, Blanket) ---
  void _drawDirtPatches(Canvas canvas, double s, double level) {
    final mud = Paint()..color = const Color(0xFF6B4423).withOpacity((level * 0.68).clamp(0.0, 0.72));
    final mudDark = Paint()..color = const Color(0xFF4A2E17).withOpacity((level * 0.52).clamp(0.0, 0.58));
    canvas.drawOval(Rect.fromCenter(center: Offset(s * 0.33, s * 0.64), width: s * 0.095, height: s * 0.055), mud);
    canvas.drawCircle(Offset(s * 0.36, s * 0.66), s * 0.022, mudDark);
    canvas.drawOval(Rect.fromCenter(center: Offset(s * 0.66, s * 0.42), width: s * 0.085, height: s * 0.050), mud);
    if (level > 0.4) {
      canvas.drawOval(Rect.fromCenter(center: Offset(s * 0.56, s * 0.74), width: s * 0.11, height: s * 0.06), mud);
      canvas.drawCircle(Offset(s * 0.39, s * 0.40), s * 0.032, mudDark);
    }
  }

  void _drawSoapSuds(Canvas canvas, double s, double t, double level) {
    // 11 deterministic bubbles that pop in progressively as soapLevel goes 0 -> 1
    const specs = [
      (0.32, 0.46, 0.060),
      (0.66, 0.48, 0.055),
      (0.49, 0.36, 0.068),
      (0.38, 0.68, 0.065),
      (0.62, 0.70, 0.062),
      (0.28, 0.60, 0.050),
      (0.72, 0.59, 0.052),
      (0.45, 0.77, 0.058),
      (0.57, 0.39, 0.052),
      (0.39, 0.38, 0.048),
      (0.51, 0.69, 0.070),
    ];
    final count = (specs.length * level).ceil().clamp(1, specs.length);
    for (int i = 0; i < count; i++) {
      final sp = specs[i];
      final wobble = math.sin(t * 2.0 + i * 1.1) * s * 0.008;
      final r = s * sp.$3 * (0.75 + 0.25 * level);
      final c = Offset(s * sp.$1 + wobble, s * sp.$2 - wobble * 0.5);
      canvas.drawCircle(
        c,
        r,
        Paint()..color = Colors.white.withOpacity(0.86),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.009).clamp(0.6, 1.5)
          ..color = (i.isEven ? const Color(0xFF7DD3FC) : const Color(0xFFF9A8D4))
              .withOpacity(0.75),
      );
      canvas.drawCircle(
        Offset(c.dx - r * 0.32, c.dy - r * 0.32),
        r * 0.26,
        Paint()..color = Colors.white,
      );
    }
  }

  void _drawSickBandage(Canvas canvas, double s, Color outlineColor, double strokeW) {
    canvas.save();
    canvas.translate(s * 0.58, s * 0.385);
    canvas.rotate(-0.22);
    final bRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: s * 0.15, height: s * 0.068),
      Radius.circular(s * 0.025),
    );
    canvas.drawRRect(bRect, Paint()..color = const Color(0xFFFFFBEB));
    canvas.drawRRect(
      bRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (strokeW * 0.6).clamp(0.7, 1.6)
        ..color = outlineColor,
    );
    // Tiny cute red cross
    final cross = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = (s * 0.015).clamp(1.0, 2.2)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-s * 0.022, 0), Offset(s * 0.022, 0), cross);
    canvas.drawLine(Offset(0, -s * 0.020), Offset(0, s * 0.020), cross);
    canvas.restore();
  }

  void _drawSleepBlanket(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final blanket = RRect.fromRectAndCorners(
      Rect.fromLTWH(s * 0.16, s * 0.68, s * 0.68, s * 0.20),
      topLeft: Radius.circular(s * 0.09),
      topRight: Radius.circular(s * 0.09),
      bottomLeft: Radius.circular(s * 0.16),
      bottomRight: Radius.circular(s * 0.16),
    );
    canvas.drawRRect(
      blanket,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(accentColor, const Color(0xFF6366F1), 0.45)!,
            const Color(0xFF312E81),
          ],
        ).createShader(blanket.outerRect),
    );
    // Soft folded top cuff
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.16, s * 0.675, s * 0.68, s * 0.052),
        Radius.circular(s * 0.04),
      ),
      Paint()..color = const Color(0xFFE0E7FF),
    );
    canvas.drawRRect(
      blanket,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (strokeW * 0.85).clamp(1.0, 2.4)
        ..color = outlineColor,
    );
  }

  // --- Head/Face Accessories ---
  void _drawHeadphones(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final bandArc = Rect.fromCenter(center: Offset(s * 0.5, s * 0.52), width: s * 0.66, height: s * 0.48);
    canvas.drawArc(
      bandArc,
      math.pi * 1.08,
      math.pi * 0.84,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.058
        ..color = const Color(0xFF1F2430),
    );
    canvas.drawArc(
      bandArc,
      math.pi * 1.15,
      math.pi * 0.70,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.026
        ..color = accentColor,
    );
    for (final side in const [-1.0, 1.0]) {
      final cup = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s * (0.5 + side * 0.325), s * 0.535), width: s * 0.11, height: s * 0.195),
        Radius.circular(s * 0.055),
      );
      canvas.drawRRect(cup, Paint()..color = const Color(0xFF1F2430));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(s * (0.5 + side * 0.34), s * 0.535), width: s * 0.044, height: s * 0.13),
          Radius.circular(s * 0.03),
        ),
        Paint()..color = accentColor,
      );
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
    final y = s * 0.515;
    final dark = Paint()..color = const Color(0xFF11131A);
    for (final side in const [-1.0, 1.0]) {
      final lens = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s * (0.5 + side * 0.128), y), width: s * 0.18, height: s * 0.115),
        Radius.circular(s * 0.038),
      );
      canvas.drawRRect(lens, dark);
      canvas.drawLine(
        Offset(s * (0.5 + side * 0.128) - s * 0.045, y + s * 0.028),
        Offset(s * (0.5 + side * 0.128) + s * 0.012, y - s * 0.030),
        Paint()
          ..color = Colors.white.withOpacity(0.44)
          ..strokeWidth = (s * 0.018).clamp(1.0, 2.6)
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawLine(
      Offset(s * 0.455, y - s * 0.01),
      Offset(s * 0.545, y - s * 0.01),
      Paint()
        ..color = const Color(0xFF11131A)
        ..strokeWidth = (s * 0.028).clamp(1.4, 3.2),
    );
  }

  void _drawBeanie(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final dome = Rect.fromCenter(center: Offset(s * 0.5, s * 0.34), width: s * 0.43, height: s * 0.25);
    final out = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.85).clamp(1.0, 2.4)
      ..color = outlineColor;
    canvas.drawArc(dome, math.pi, math.pi, true, Paint()..color = accentColor);
    canvas.drawArc(dome, math.pi, math.pi, true, out);
    canvas.drawCircle(Offset(s * 0.5, s * 0.195), s * 0.056, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(s * 0.5, s * 0.195), s * 0.056, out);
    final cuff = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(s * 0.5, s * 0.345), width: s * 0.47, height: s * 0.078),
      Radius.circular(s * 0.04),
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
      Rect.fromCenter(center: Offset(s * 0.5, s * 0.675), width: s * 0.60, height: s * 0.095),
      Radius.circular(s * 0.05),
    );
    final tail = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.56, s * 0.69, s * 0.12, s * 0.155),
      Radius.circular(s * 0.035),
    );
    canvas.drawRRect(tail, Paint()..color = Color.lerp(accentColor, Colors.black, 0.16)!);
    canvas.drawRRect(tail, out);
    canvas.drawRRect(wrap, Paint()..color = accentColor);
    canvas.drawRRect(wrap, out);
  }

  void _drawStarBow(Canvas canvas, double s, Color outlineColor, double strokeW) {
    const bowColor = Color(0xFFF472B6);
    final out = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.75).clamp(0.9, 2.0)
      ..color = outlineColor;
    canvas.save();
    canvas.translate(s * 0.66, s * 0.33);
    canvas.rotate(0.32);
    for (final side in const [-1.0, 1.0]) {
      final wing = Path()
        ..moveTo(0, 0)
        ..lineTo(side * s * 0.102, -s * 0.058)
        ..lineTo(side * s * 0.095, s * 0.058)
        ..close();
      canvas.drawPath(wing, Paint()..color = bowColor);
      canvas.drawPath(wing, out);
    }
    canvas.drawCircle(Offset.zero, s * 0.034, Paint()..color = const Color(0xFFFFD166));
    canvas.drawCircle(Offset.zero, s * 0.034, out);
    canvas.restore();
  }

  void _drawCrown(Canvas canvas, double s, Color outlineColor, double strokeW) {
    final crown = Path()
      ..moveTo(s * 0.35, s * 0.325)
      ..lineTo(s * 0.33, s * 0.165)
      ..lineTo(s * 0.425, s * 0.24)
      ..lineTo(s * 0.50, s * 0.125)
      ..lineTo(s * 0.575, s * 0.24)
      ..lineTo(s * 0.67, s * 0.165)
      ..lineTo(s * 0.65, s * 0.325)
      ..close();
    canvas.drawPath(crown, Paint()..color = const Color(0xFFFACC15));
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (strokeW * 0.8).clamp(1.0, 2.4)
        ..strokeJoin = StrokeJoin.round
        ..color = outlineColor,
    );
    canvas.drawCircle(Offset(s * 0.5, s * 0.275), s * 0.025, Paint()..color = const Color(0xFFEF4444));
  }

  // --- World Floating Particles ---
  void _drawBuzzingFlies(Canvas canvas, double s, double t) {
    for (int i = 0; i < 2; i++) {
      final a = t * (i == 0 ? 1.0 : -1.0) + i * 2.4;
      final fx = s * 0.5 + math.cos(a) * s * (0.37 + i * 0.04);
      final fy = s * (0.34 + i * 0.18) + math.sin(a * 2.0) * s * 0.05;
      canvas.drawCircle(Offset(fx - s * 0.012, fy - s * 0.012), s * 0.012, Paint()..color = Colors.white70);
      canvas.drawCircle(Offset(fx + s * 0.012, fy - s * 0.012), s * 0.012, Paint()..color = Colors.white70);
      canvas.drawCircle(Offset(fx, fy), s * 0.016, Paint()..color = const Color(0xFF1F2937));
    }
  }

  void _drawCleanSparkles(Canvas canvas, double s, double t) {
    const spots = [(0.18, 0.28), (0.82, 0.24), (0.14, 0.64), (0.86, 0.62)];
    for (int i = 0; i < spots.length; i++) {
      final pulse = (math.sin(t * 2.0 + i * 1.5) * 0.5 + 0.5);
      final r = s * (0.025 + pulse * 0.032);
      final c = Offset(s * spots[i].$1, s * spots[i].$2);
      final p = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
        ..close();
      canvas.drawPath(
        p,
        Paint()..color = const Color(0xFFFDE047).withOpacity(0.55 + pulse * 0.45),
      );
    }
  }

  void _drawFoodCrumbs(Canvas canvas, double s, double t) {
    for (int i = 0; i < 4; i++) {
      final p = (phase + i * 0.25) % 1.0;
      final side = i.isEven ? -1.0 : 1.0;
      final cx = s * 0.5 + side * s * (0.05 + p * 0.14);
      final cy = s * (0.62 - p * 0.05 + p * p * 0.18);
      canvas.drawCircle(
        Offset(cx, cy),
        (s * 0.018 * (1.0 - p * 0.6)).clamp(1.2, 4.0),
        Paint()..color = (i % 2 == 0 ? const Color(0xFFF59E0B) : const Color(0xFFF472B6)).withOpacity(1.0 - p),
      );
    }
  }

  void _drawMoodParticles(Canvas canvas, double s, double t) {
    if (mood == PetVisualMood.vibing && !isSleeping) {
      for (int i = 0; i < 2; i++) {
        final p = (phase + i * 0.5) % 1.0;
        final alpha = math.sin(p * math.pi).clamp(0.0, 1.0);
        final x = s * (i == 0 ? 0.15 : 0.85) + math.sin(p * math.pi * 2) * s * 0.035;
        final y = s * (0.40 - p * 0.28);
        _drawMiniNote(canvas, Offset(x, y), s * 0.09, accentColor.withOpacity(alpha * 0.92));
      }
    } else if (mood == PetVisualMood.ecstatic && !isSleeping) {
      for (int i = 0; i < 2; i++) {
        final p = (phase + i * 0.45) % 1.0;
        final alpha = math.sin(p * math.pi).clamp(0.0, 1.0);
        final x = s * (i == 0 ? 0.18 : 0.82) + math.sin(p * math.pi * 2) * s * 0.03;
        final y = s * (0.36 - p * 0.26);
        _drawMiniHeart(canvas, Offset(x, y), s * 0.072, const Color(0xFFFF5C8A).withOpacity(alpha));
      }
    } else if (isSleeping || mood == PetVisualMood.sleepy) {
      final p = phase;
      final alpha = math.sin(p * math.pi).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: p > 0.5 ? 'Z' : 'z',
          style: TextStyle(
            color: (isLightCanvas && !isSleeping ? const Color(0xFF334155) : const Color(0xFFC7D2FE))
                .withOpacity(alpha * 0.92),
            fontSize: (s * (0.11 + p * 0.055)).clamp(7.0, 26.0),
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(s * (0.69 + p * 0.12), s * (0.30 - p * 0.20)));
    }
  }

  void _drawMiniNote(Canvas canvas, Offset center, double size, Color color) {
    final p = Paint()..color = color;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx - size * 0.18, center.dy + size * 0.26), width: size * 0.46, height: size * 0.34),
      p,
    );
    final stem = Paint()
      ..color = color
      ..strokeWidth = (size * 0.16).clamp(1.1, 2.8)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(center.dx + size * 0.02, center.dy + size * 0.22), Offset(center.dx + size * 0.02, center.dy - size * 0.42), stem);
    canvas.drawLine(Offset(center.dx + size * 0.02, center.dy - size * 0.42), Offset(center.dx + size * 0.36, center.dy - size * 0.24), stem);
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
  // CLASSIC IPOD RETRO PIXEL MODE (18x18 crisp Tamagotchi LCD!)
  // ===========================================================================
  void _paintRetroPixelPet(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final px = s / 18.0;
    final step = (phase * 4).floor() % 2;
    final dxPx = isShakingNo ? (step == 0 ? -1 : 1) : 0;
    final dy = (mood == PetVisualMood.vibing || mood == PetVisualMood.ecstatic)
        ? (step == 0 ? 0 : -1)
        : ((isSleeping || mood == PetVisualMood.sleepy) ? 1 : 0);

    void dot(int x, int y, Color color, {int w = 1, int h = 1}) {
      canvas.drawRect(
        Rect.fromLTWH((x + dxPx) * px, (y + dy) * px, w * px + 0.35, h * px + 0.35),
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

    // Ground pixel shadow
    canvas.drawRect(
      Rect.fromLTWH(5 * px, 15 * px, 8 * px, 1 * px),
      Paint()
        ..color = border.withOpacity(0.24)
        ..isAntiAlias = false,
    );

    if (accessory == PetAccessory.musicAura) {
      final ac = accentColor.withOpacity(step == 0 ? 0.9 : 0.45);
      dot(2, 6, ac);
      dot(15, 6, ac);
      dot(3, 12, ac);
      dot(14, 12, ac);
    }

    // Ears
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

    // Body
    dot(5, 6, border, w: 8, h: 1);
    dot(4, 7, border, w: 10, h: 7);
    dot(5, 14, border, w: 8, h: 1);
    dot(5, 7, body, w: 8, h: 7);

    // Markings
    if (species == PetSpecies.mochi) {
      dot(7, 7, mark, w: 4, h: 1);
      dot(7, 12, Colors.white, w: 4, h: 2);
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
      dot(3, 10 - (mood == PetVisualMood.vibing ? step : 0), body, w: 1, h: 3);
      dot(14, 10 - (mood == PetVisualMood.vibing ? step : 0), body, w: 1, h: 3);
      dot(6, 14, nose, w: 2, h: 1);
      dot(10, 14, nose, w: 2, h: 1);
    }

    // Pixel Outfit
    if (outfit != PetOutfit.none) {
      dot(5, 12, outfit.primaryColor, w: 8, h: 2);
      if (outfit == PetOutfit.stripes) {
        dot(5, 13, outfit.secondaryColor, w: 8, h: 1);
      } else if (outfit == PetOutfit.royalCape) {
        dot(5, 12, const Color(0xFFFFFBEB), w: 8, h: 1);
        dot(8, 12, const Color(0xFFFACC15), w: 2, h: 1);
      } else {
        dot(8, 12, outfit.secondaryColor, w: 2, h: 2);
      }
    }

    // Scarf
    if (accessory == PetAccessory.scarf) {
      dot(4, 12, accentColor, w: 10, h: 1);
      dot(11, 13, accentColor, w: 2, h: 2);
    }

    // Dirt mud pixels
    if (dirtLevel > 0.1) {
      dot(5, 11, const Color(0xFF6B4423));
      dot(11, 8, const Color(0xFF6B4423));
    }

    // Face
    dot(5, 10, cheek);
    dot(12, 10, cheek);
    if (isSleeping || mood == PetVisualMood.sleepy) {
      dot(6, 9, border, w: 2, h: 1);
      dot(10, 9, border, w: 2, h: 1);
    } else if (mood == PetVisualMood.ecstatic || isChewing) {
      dot(6, 9, border);
      dot(7, 8, border);
      dot(10, 8, border);
      dot(11, 9, border);
    } else {
      final exShift = lookAtOffset.dx > 0.4 ? 1 : (lookAtOffset.dx < -0.4 ? -1 : 0);
      dot((6 + exShift).clamp(5, 7), 9, border);
      dot((11 + exShift).clamp(10, 12), 9, border);
    }
    dot(8, 10, nose, w: 2, h: 1);
    if (mouthOpenRatio > 0.2) {
      dot(8, 11, const Color(0xFF7F1D1D), w: 2, h: 2);
    } else if (mood == PetVisualMood.vibing || mood == PetVisualMood.ecstatic || isChewing) {
      dot(8, 11, const Color(0xFFFF758F), w: 2, h: 1);
    }

    // Sick pixel cross
    if (isSick) {
      dot(10, 7, Colors.white, w: 2, h: 1);
      dot(10, 7, const Color(0xFFEF4444));
    }

    // Soap bubbles pixel
    if (soapLevel > 0.1) {
      dot(4, 8, Colors.white, w: 2, h: 2);
      dot(12, 11, Colors.white, w: 2, h: 2);
      if (soapLevel > 0.45) {
        dot(8, 6, const Color(0xFFE0F2FE), w: 2, h: 2);
      }
    }

    // Head accessories
    switch (accessory) {
      case PetAccessory.headphones:
        dot(4, 5, accentColor, w: 10, h: 1);
        dot(3, 8, accentColor, w: 1, h: 3);
        dot(14, 8, accentColor, w: 1, h: 3);
      case PetAccessory.sunglasses:
        dot(5, 9, const Color(0xFF0F172A), w: 8, h: 1);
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

    if (showParticles) {
      if (showFlies) {
        dot(3 + step, 4, border);
      } else if (showSparkles) {
        dot(15, 4 - step, const Color(0xFFFACC15));
        dot(2, 5 + step, const Color(0xFFFACC15));
      } else if (mood == PetVisualMood.vibing && !isSleeping) {
        dot(15, 4 - step, accentColor, w: 1, h: 2);
        dot(14, 6 - step, accentColor);
      } else if (mood == PetVisualMood.ecstatic) {
        dot(14, 4 - step, const Color(0xFFFF5C8A), w: 2, h: 1);
        dot(14, 5 - step, const Color(0xFFFF5C8A));
      } else if (isSleeping || mood == PetVisualMood.sleepy) {
        dot(14, 4 - step, border.withOpacity(0.65), w: 2, h: 1);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ZunifyPetPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.species != species ||
        oldDelegate.accessory != accessory ||
        oldDelegate.outfit != outfit ||
        oldDelegate.mood != mood ||
        oldDelegate.style != style ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.brutalBorderColor != brutalBorderColor ||
        oldDelegate.isLightCanvas != isLightCanvas ||
        oldDelegate.isOled != isOled ||
        oldDelegate.showParticles != showParticles ||
        oldDelegate.lookAtOffset != lookAtOffset ||
        oldDelegate.mouthOpenRatio != mouthOpenRatio ||
        oldDelegate.isChewing != isChewing ||
        oldDelegate.isShakingNo != isShakingNo ||
        oldDelegate.dirtLevel != dirtLevel ||
        oldDelegate.soapLevel != soapLevel ||
        oldDelegate.showFlies != showFlies ||
        oldDelegate.isSick != isSick ||
        oldDelegate.isSleeping != isSleeping ||
        oldDelegate.showBlanket != showBlanket ||
        oldDelegate.showSparkles != showSparkles;
  }
}
