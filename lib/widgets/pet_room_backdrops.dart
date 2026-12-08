import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/pet_model.dart';

/// Hand-crafted, richly illustrated, ambiently animated 5-Room Canvas interiors
/// for the Zunify Music Pet House (`PetRoomScreen`).
class PetRoomBackdropPainter extends CustomPainter {
  final PetWallpaper wallpaper;
  final PetRoomType room;
  final bool isLampOff;
  final bool isMusicPlaying;
  final Color accent;
  final double ambientPhase; // 0..1 continuous smooth loop

  const PetRoomBackdropPainter({
    required this.wallpaper,
    required this.room,
    required this.isLampOff,
    required this.isMusicPlaying,
    required this.accent,
    required this.ambientPhase,
  });

  static const _ink = Color(0xFF1F2433);

  Paint _outline(double w, {double opacity = 0.55}) => Paint()
    ..color = _ink.withOpacity(opacity)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final floorY = switch (room) {
      PetRoomType.kitchen => h * 0.60,
      PetRoomType.bathroom => h * 0.61,
      PetRoomType.bedroom => h * 0.64,
      PetRoomType.gameRoom => h * 0.56,
      PetRoomType.shopLab => h * 0.42,
    };
    final isNight = isLampOff || wallpaper == PetWallpaper.starryNight;

    _paintWallBase(canvas, w, floorY);

    switch (room) {
      case PetRoomType.kitchen:
        _paintKitchenRoom(canvas, w, h, floorY, isNight);
      case PetRoomType.bathroom:
        _paintBathroomRoom(canvas, w, h, floorY, isNight);
      case PetRoomType.bedroom:
        _paintBedroomRoom(canvas, w, h, floorY, isNight);
      case PetRoomType.gameRoom:
        _paintGameRoom(canvas, w, h, floorY, isNight);
      case PetRoomType.shopLab:
        _paintShopLabRoom(canvas, w, h, floorY);
    }

    // Soft top vignette so the Pou HUD rings & coin counter always pop crisply!
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.22),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(wallpaper.isDark ? 0.45 : 0.22),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.22)),
    );
  }

  void _paintWallBase(Canvas canvas, double w, double floorY) {
    final Color topCol;
    final Color botCol;
    switch (room) {
      case PetRoomType.kitchen:
        topCol = Color.lerp(wallpaper.wallTop, const Color(0xFFFFF3C4), wallpaper.isDark ? 0.14 : 0.34)!;
        botCol = Color.lerp(wallpaper.wallBottom, const Color(0xFFFDE68A), wallpaper.isDark ? 0.10 : 0.26)!;
      case PetRoomType.bathroom:
        topCol = Color.lerp(wallpaper.wallTop, const Color(0xFF7DD3FC), wallpaper.isDark ? 0.22 : 0.46)!;
        botCol = Color.lerp(wallpaper.wallBottom, const Color(0xFFE0F2FE), wallpaper.isDark ? 0.16 : 0.50)!;
      case PetRoomType.bedroom:
        topCol = Color.lerp(wallpaper.wallTop, const Color(0xFFDDD6FE), wallpaper.isDark ? 0.14 : 0.22)!;
        botCol = wallpaper.wallBottom;
      case PetRoomType.gameRoom:
        topCol = Color.lerp(wallpaper.wallTop, accent, wallpaper.isDark ? 0.22 : 0.16)!;
        botCol = Color.lerp(wallpaper.wallBottom, const Color(0xFF312E81), wallpaper.isDark ? 0.28 : 0.08)!;
      case PetRoomType.shopLab:
        topCol = Color.lerp(wallpaper.wallTop, const Color(0xFFFED7AA), wallpaper.isDark ? 0.12 : 0.24)!;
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

    if (room == PetRoomType.bathroom) {
      // Staggered beveled ceramic subway tiles
      const tileW = 48.0;
      const tileH = 26.0;
      final grout = Paint()
        ..color = Colors.white.withOpacity(wallpaper.isDark ? 0.12 : 0.52)
        ..strokeWidth = 1.4;
      final bevel = Paint()
        ..color = Colors.black.withOpacity(wallpaper.isDark ? 0.14 : 0.045);
      int row = 0;
      for (double y = 0; y < floorY; y += tileH) {
        final offset = (row.isOdd) ? tileW * 0.5 : 0.0;
        canvas.drawLine(Offset(0, y), Offset(w, y), grout);
        for (double x = -offset; x < w; x += tileW) {
          canvas.drawLine(Offset(x, y), Offset(x, math.min(y + tileH, floorY)), grout);
          if ((row + (x ~/ tileW)) % 5 == 0) {
            canvas.drawRect(
              Rect.fromLTWH(
                x + 2,
                y + 2,
                tileW - 4,
                math.max(0.0, math.min(tileH - 4.0, floorY - y)),
              ),
              bevel,
            );
          }
        }
        row++;
      }
    } else if (wallpaper == PetWallpaper.retroPixel) {
      // Subtle crisp grid lines for retro LCD wallpaper
      final g = Paint()
        ..color = const Color(0xFF2563EB).withOpacity(0.08)
        ..strokeWidth = 1.0;
      for (double x = 0; x < w; x += 28) {
        canvas.drawLine(Offset(x, 0), Offset(x, floorY), g);
      }
      for (double y = 0; y < floorY; y += 28) {
        canvas.drawLine(Offset(0, y), Offset(w, y), g);
      }
    } else {
      // Cozy wallpaper vertical stripes + diamond/polka watermark
      final stripe = Paint()
        ..color = (wallpaper.isDark ? Colors.white : Colors.black).withOpacity(0.045);
      for (double x = 0; x < w; x += 44) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 20, floorY), stripe);
      }
      final dot = Paint()
        ..color = (wallpaper.isDark ? Colors.white : wallpaper.trimColor).withOpacity(0.06);
      for (double y = 42; y < floorY - 30; y += 52) {
        for (double x = 32; x < w; x += 44) {
          canvas.drawCircle(Offset(x, y), 2.4, dot);
        }
      }
    }

    // Wall ambient corner shading for cozy 3D room depth!
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w * 0.16, floorY),
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.black.withOpacity(0.14), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, w * 0.16, floorY)),
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.84, 0, w * 0.16, floorY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [Colors.black.withOpacity(0.14), Colors.transparent],
        ).createShader(Rect.fromLTWH(w * 0.84, 0, w * 0.16, floorY)),
    );
  }

  void _paintSkyInsideWindow(Canvas canvas, Rect rect, bool isNight) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isNight
              ? const [Color(0xFF070B1E), Color(0xFF1E1B4B), Color(0xFF3730A3)]
              : const [Color(0xFF0EA5E9), Color(0xFF7DD3FC), Color(0xFFE0F2FE)],
        ).createShader(rect),
    );
    if (isNight) {
      // Glowing crescent moon
      final mc = Offset(rect.left + rect.width * 0.72, rect.top + rect.height * 0.28);
      canvas.drawCircle(mc, 22, Paint()..color = const Color(0xFFFEF08A).withOpacity(0.20));
      canvas.drawCircle(mc, 13, Paint()..color = const Color(0xFFFEF08A));
      canvas.drawCircle(mc + const Offset(5, -3), 11.5, Paint()..color = const Color(0xFF1E1B4B));
      // Twinkling stars
      const stars = [
        (0.18, 0.22, 2.2),
        (0.35, 0.18, 1.8),
        (0.48, 0.36, 2.5),
        (0.24, 0.56, 1.9),
        (0.60, 0.58, 2.1),
        (0.82, 0.52, 1.7),
        (0.40, 0.72, 2.0),
      ];
      for (int i = 0; i < stars.length; i++) {
        final s = stars[i];
        final tw = 0.45 + 0.55 * math.sin(ambientPhase * math.pi * 2 * 2 + i * 1.4).abs();
        canvas.drawCircle(
          Offset(rect.left + rect.width * s.$1, rect.top + rect.height * s.$2),
          s.$3 * (0.7 + 0.4 * tw),
          Paint()..color = Colors.white.withOpacity(tw),
        );
      }
      // Subtle shooting star periodic flash!
      final st = (ambientPhase * 1.0) % 1.0;
      if (st < 0.16) {
        final p = st / 0.16;
        final sx = rect.left + rect.width * (0.15 + p * 0.45);
        final sy = rect.top + rect.height * (0.15 + p * 0.28);
        canvas.drawLine(
          Offset(sx - 18, sy - 10),
          Offset(sx, sy),
          Paint()
            ..color = Colors.white.withOpacity((1.0 - p) * 0.9)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
      // Distant dark rolling hill
      canvas.drawOval(
        Rect.fromLTWH(rect.left - 20, rect.bottom - 20, rect.width * 0.85, 36),
        Paint()..color = const Color(0xFF0F172A),
      );
      canvas.drawOval(
        Rect.fromLTWH(rect.left + rect.width * 0.35, rect.bottom - 16, rect.width * 0.8, 32),
        Paint()..color = const Color(0xFF1E293B),
      );
    } else {
      // Warm sun glow corner
      final sun = Offset(rect.left + rect.width * 0.78, rect.top + rect.height * 0.24);
      canvas.drawCircle(sun, 22, Paint()..color = const Color(0xFFFEF08A).withOpacity(0.35));
      canvas.drawCircle(sun, 11.5, Paint()..color = const Color(0xFFFDE047));
      // Drifting fluffy clouds
      final drift = math.sin(ambientPhase * math.pi * 2) * 14.0;
      void cloud(double cx, double cy, double sc) {
        final cp = Paint()..color = Colors.white.withOpacity(0.92);
        canvas.drawCircle(Offset(cx - 11 * sc, cy + 2 * sc), 9 * sc, cp);
        canvas.drawCircle(Offset(cx, cy - 2 * sc), 12 * sc, cp);
        canvas.drawCircle(Offset(cx + 12 * sc, cy + 2 * sc), 8.5 * sc, cp);
      }
      cloud(rect.left + rect.width * 0.32 + drift, rect.top + rect.height * 0.36, 1.0);
      cloud(rect.left + rect.width * 0.66 - drift * 0.6, rect.top + rect.height * 0.58, 0.72);
      // Distant green hills visible outside!
      canvas.drawOval(
        Rect.fromLTWH(rect.left - 18, rect.bottom - 22, rect.width * 0.82, 40),
        Paint()..color = const Color(0xFF4ADE80),
      );
      canvas.drawOval(
        Rect.fromLTWH(rect.left + rect.width * 0.36, rect.bottom - 17, rect.width * 0.82, 34),
        Paint()..color = const Color(0xFF22C55E),
      );
    }
  }

  void _paintWoodPlankFloor(Canvas canvas, double w, double h, double floorY, Color base) {
    final dark = Color.lerp(base, Colors.black, 0.34)!;
    final light = Color.lerp(base, Colors.white, 0.10)!;
    canvas.drawRect(
      Rect.fromLTWH(0, floorY, w, h - floorY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, base, dark],
        ).createShader(Rect.fromLTWH(0, floorY, w, h - floorY)),
    );
    // Perspective plank seams converging subtly toward horizon!
    final seam = Paint()
      ..color = Colors.black.withOpacity(0.14)
      ..strokeWidth = 1.25;
    for (int i = -4; i <= 4; i++) {
      final topX = w * 0.5 + i * (w * 0.14);
      final botX = w * 0.5 + i * (w * 0.25);
      canvas.drawLine(Offset(topX, floorY), Offset(botX, h), seam);
    }
    // Horizontal board joints
    for (final t in const [0.16, 0.38, 0.65]) {
      final y = floorY + (h - floorY) * t;
      canvas.drawLine(Offset(0, y), Offset(w, y), seam..color = Colors.black.withOpacity(0.08));
    }
    // Shadow cast right under baseboard
    canvas.drawRect(
      Rect.fromLTWH(0, floorY, w, 14),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withOpacity(0.24), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, floorY, w, 14)),
    );
    // Molded baseboard trim
    canvas.drawRect(
      Rect.fromLTWH(0, floorY - 12, w, 13),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(wallpaper.trimColor, Colors.white, 0.24)!,
            wallpaper.trimColor,
            Color.lerp(wallpaper.trimColor, Colors.black, 0.20)!,
          ],
        ).createShader(Rect.fromLTWH(0, floorY - 12, w, 13)),
    );
    canvas.drawLine(Offset(0, floorY - 12), Offset(w, floorY - 12), _outline(1.5, opacity: 0.4));
    canvas.drawLine(Offset(0, floorY + 1), Offset(w, floorY + 1), _outline(1.5, opacity: 0.45));
  }

  // ===========================================================================
  // 1. DAPUR (KITCHEN) — Cabinets, Arched Window w/ Curtains, Fridge, Clock, Stove!
  // ===========================================================================
  void _paintKitchenRoom(Canvas canvas, double w, double h, double floorY, bool isNight) {
    // Checkered pastel ceramic backsplash strip along lower wall
    final backTop = floorY - 82;
    const sq = 16.0;
    for (double y = backTop; y < floorY; y += sq) {
      for (double x = 0; x < w; x += sq) {
        final odd = ((x ~/ sq) + (y ~/ sq)).isOdd;
        canvas.drawRect(
          Rect.fromLTWH(x, y, sq, math.min(sq, floorY - y)),
          Paint()
            ..color = (odd
                    ? (wallpaper.isDark ? const Color(0xFF334155) : const Color(0xFFFED7AA))
                    : (wallpaper.isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFBEB)))
                .withOpacity(0.75),
        );
      }
    }
    // Backsplash upper wood rail
    canvas.drawRect(
      Rect.fromLTWH(0, backTop - 6, w, 7),
      Paint()..color = const Color(0xFFB45309).withOpacity(0.82),
    );

    // Center arched kitchen window with tied-back gingham curtains
    final winW = (w * 0.40).clamp(132.0, 200.0);
    final winH = (floorY * 0.34).clamp(112.0, 175.0);
    final winRect = Rect.fromCenter(
      center: Offset(w * 0.5, floorY * 0.57),
      width: winW,
      height: winH,
    );
    final winRRect = RRect.fromRectAndCorners(
      winRect,
      topLeft: Radius.circular(winW * 0.32),
      topRight: Radius.circular(winW * 0.32),
      bottomLeft: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
    );
    canvas.save();
    canvas.clipRRect(winRRect);
    _paintSkyInsideWindow(canvas, winRect, isNight);
    // Warm left & right tied-back curtains!
    final curtainCol = const Color(0xFFFB7185);
    final lCurt = Path()
      ..moveTo(winRect.left, winRect.top)
      ..lineTo(winRect.left + winW * 0.30, winRect.top)
      ..quadraticBezierTo(winRect.left + winW * 0.24, winRect.center.dy, winRect.left + winW * 0.08, winRect.bottom)
      ..lineTo(winRect.left, winRect.bottom)
      ..close();
    final rCurt = Path()
      ..moveTo(winRect.right, winRect.top)
      ..lineTo(winRect.right - winW * 0.30, winRect.top)
      ..quadraticBezierTo(winRect.right - winW * 0.24, winRect.center.dy, winRect.right - winW * 0.08, winRect.bottom)
      ..lineTo(winRect.right, winRect.bottom)
      ..close();
    canvas.drawPath(lCurt, Paint()..color = curtainCol.withOpacity(0.90));
    canvas.drawPath(rCurt, Paint()..color = curtainCol.withOpacity(0.90));
    // Cute white stripes on curtains
    final cDot = Paint()..color = Colors.white.withOpacity(0.32);
    for (double y = winRect.top + 10; y < winRect.bottom; y += 16) {
      canvas.drawCircle(Offset(winRect.left + 10, y), 3, cDot);
      canvas.drawCircle(Offset(winRect.right - 10, y), 3, cDot);
    }
    canvas.restore();

    // Window muntins & frame
    final frame = Paint()
      ..color = const Color(0xFFFFFBF0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5;
    canvas.drawLine(
      Offset(winRect.center.dx, winRect.top),
      Offset(winRect.center.dx, winRect.bottom),
      frame..strokeWidth = 3.5,
    );
    canvas.drawLine(
      Offset(winRect.left, winRect.center.dy + 4),
      Offset(winRect.right, winRect.center.dy + 4),
      frame,
    );
    canvas.drawRRect(winRRect, frame..strokeWidth = 6.5);
    canvas.drawRRect(winRRect, _outline(1.8, opacity: 0.45));
    // Wooden windowsill ledge
    final sill = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, winRect.bottom + 4), width: winW + 22, height: 11),
      const Radius.circular(4),
    );
    canvas.drawRRect(sill, Paint()..color = const Color(0xFFD97706));
    canvas.drawRRect(sill, _outline(1.5, opacity: 0.45));
    // Potted basil herb on right side of windowsill!
    final potX = winRect.right - 22;
    final potY = winRect.bottom - 1;
    final pot = Path()
      ..moveTo(potX - 9, potY - 12)
      ..lineTo(potX + 9, potY - 12)
      ..lineTo(potX + 6, potY)
      ..lineTo(potX - 6, potY)
      ..close();
    canvas.drawCircle(Offset(potX - 5, potY - 18), 6, Paint()..color = const Color(0xFF22C55E));
    canvas.drawCircle(Offset(potX + 5, potY - 17), 5.5, Paint()..color = const Color(0xFF16A34A));
    canvas.drawCircle(Offset(potX, potY - 22), 6, Paint()..color = const Color(0xFF4ADE80));
    canvas.drawPath(pot, Paint()..color = const Color(0xFFEA580C));
    canvas.drawPath(pot, _outline(1.3));

    // Upper left wooden hanging cabinet with glass pane & mugs
    final cabW = (w * 0.21).clamp(62.0, 96.0);
    final cabH = 74.0;
    final cabY = winRect.top - 10;
    void drawCabinet(double left, bool isLeft) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(left, cabY, cabW, cabH), const Radius.circular(8));
      canvas.drawRRect(r.shift(const Offset(0, 4)), Paint()..color = Colors.black.withOpacity(0.14));
      canvas.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFD99B66), Color(0xFFB4733D)],
          ).createShader(r.outerRect),
      );
      canvas.drawRRect(r, _outline(1.6, opacity: 0.45));
      // Glass inner pane
      final glass = Rect.fromLTWH(left + 8, cabY + 9, cabW - 16, cabH - 18);
      canvas.drawRRect(
        RRect.fromRectAndRadius(glass, const Radius.circular(4)),
        Paint()..color = const Color(0xFFE0F2FE).withOpacity(wallpaper.isDark ? 0.22 : 0.65),
      );
      // Shelf + cute colorful dishes inside
      final sy = glass.center.dy + 4;
      canvas.drawLine(Offset(glass.left, sy), Offset(glass.right, sy), Paint()..color = const Color(0xFF92400E)..strokeWidth = 2.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(glass.left + 6, sy - 11, 14, 10), const Radius.circular(3)),
        Paint()..color = isLeft ? const Color(0xFFF472B6) : const Color(0xFF38BDF8),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(glass.left + 25, sy - 9, 13, 8), const Radius.circular(3)),
        Paint()..color = isLeft ? const Color(0xFFFACC15) : const Color(0xFF4ADE80),
      );
      // Gold knob
      canvas.drawCircle(
        Offset(isLeft ? left + cabW - 5.5 : left + 5.5, cabY + cabH * 0.56),
        3.2,
        Paint()..color = const Color(0xFFFDE047),
      );
    }
    drawCabinet(10, true);
    drawCabinet(w - cabW - 10, false);

    // Retro pastel mint mini-fridge on bottom-left
    final fW = (w * 0.19).clamp(58.0, 88.0);
    final fH = 112.0;
    final fridge = RRect.fromRectAndCorners(
      Rect.fromLTWH(10, floorY - fH, fW, fH),
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
    );
    canvas.drawRRect(
      fridge,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFA7F3D0), Color(0xFF6EE7B7), Color(0xFF34D399)],
        ).createShader(fridge.outerRect),
    );
    canvas.drawRRect(fridge, _outline(1.7, opacity: 0.45));
    // Freezer split + chrome handles
    canvas.drawLine(Offset(10, floorY - fH + 34), Offset(10 + fW, floorY - fH + 34), _outline(1.5, opacity: 0.4));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(10 + fW - 12, floorY - fH + 14, 5, 14), const Radius.circular(3)),
      Paint()..color = Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(10 + fW - 12, floorY - fH + 46, 5, 22), const Radius.circular(3)),
      Paint()..color = Colors.white,
    );
    // Cute sticky note & red heart magnet on fridge door
    canvas.drawRect(Rect.fromLTWH(20, floorY - fH + 48, 16, 15), Paint()..color = const Color(0xFFFEF08A));
    canvas.drawCircle(Offset(28, floorY - fH + 48), 3, Paint()..color = const Color(0xFFEF4444));

    // Hanging copper utensils & steaming kettle on right side!
    final rackL = w - cabW - 4;
    final rackY = cabY + cabH + 16;
    canvas.drawLine(
      Offset(rackL, rackY),
      Offset(w - 14, rackY),
      Paint()..color = const Color(0xFF64748B)..strokeWidth = 3..strokeCap = StrokeCap.round,
    );
    // Tiny copper skillet hanging
    final panX = rackL + 16;
    canvas.drawLine(Offset(panX, rackY), Offset(panX, rackY + 18), Paint()..color = const Color(0xFF475569)..strokeWidth = 3);
    canvas.drawCircle(Offset(panX, rackY + 26), 11, Paint()..color = const Color(0xFFEA580C));
    canvas.drawCircle(Offset(panX, rackY + 26), 11, _outline(1.4));
    // Cute stove/counter on right with animated steam wisps!
    final stX = w - fW - 10;
    final stove = RRect.fromRectAndCorners(
      Rect.fromLTWH(stX, floorY - 64, fW, 64),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
    );
    canvas.drawRRect(stove, Paint()..color = const Color(0xFFF8FAFC));
    canvas.drawRRect(stove, _outline(1.6, opacity: 0.45));
    // Oven window
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(stX + 9, floorY - 40, fW - 18, 28), const Radius.circular(5)),
      Paint()..color = const Color(0xFF334155),
    );
    // Red kettle on top of stove
    final kx = stX + fW * 0.5;
    final ky = floorY - 64;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset(kx, ky - 10), width: 26, height: 19),
        topLeft: const Radius.circular(11),
        topRight: const Radius.circular(11),
      ),
      Paint()..color = const Color(0xFFEF4444),
    );
    // Animated rising steam wisps!
    for (int i = 0; i < 3; i++) {
      final p = (ambientPhase * 1.4 + i / 3.0) % 1.0;
      final sy = ky - 22 - p * 28;
      final sx = kx + math.sin(p * math.pi * 3 + i) * 5;
      canvas.drawCircle(
        Offset(sx, sy),
        3.0 + p * 3.8,
        Paint()..color = Colors.white.withOpacity((1.0 - p) * 0.42),
      );
    }

    // Round wall clock above window!
    final clkC = Offset(w * 0.5, winRect.top - 22);
    if (clkC.dy > 44) {
      canvas.drawCircle(clkC, 15, Paint()..color = Colors.white);
      canvas.drawCircle(clkC, 15, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFEA580C));
      canvas.drawLine(clkC, clkC + const Offset(0, -8), Paint()..color = _ink..strokeWidth = 2..strokeCap = StrokeCap.round);
      final secA = ambientPhase * math.pi * 2 - math.pi / 2;
      canvas.drawLine(
        clkC,
        clkC + Offset(math.cos(secA) * 10, math.sin(secA) * 10),
        Paint()..color = const Color(0xFFEF4444)..strokeWidth = 1.3..strokeCap = StrokeCap.round,
      );
    }

    // Sunlight diagonal shaft in daytime
    if (!isNight) {
      final ray = Path()
        ..moveTo(winRect.left + 10, winRect.top + 10)
        ..lineTo(winRect.right - 10, winRect.top + 10)
        ..lineTo(winRect.right + 48, floorY + 90)
        ..lineTo(winRect.left - 48, floorY + 90)
        ..close();
      canvas.drawPath(
        ray,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFEF9C3).withOpacity(0.18),
              const Color(0xFFFEF9C3).withOpacity(0.0),
            ],
          ).createShader(Rect.fromLTWH(0, winRect.top, w, floorY - winRect.top + 90)),
      );
    }

    // Warm wooden dining countertop/floor
    _paintWoodPlankFloor(canvas, w, h, floorY, wallpaper.floorColor);

    // Cute woven oval picnic placemat under pet!
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, floorY + 34), width: w * 0.58, height: 42),
      Paint()..color = const Color(0xFFFFFBEB).withOpacity(0.82),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, floorY + 34), width: w * 0.54, height: 35),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = const Color(0xFFFB7185).withOpacity(0.65),
    );
  }

  // ===========================================================================
  // 2. KAMAR MANDI (BATHROOM) — Bathtub, Rubber Ducky, Mirror, Towel, Bubbles!
  // ===========================================================================
  void _paintBathroomRoom(Canvas canvas, double w, double h, double floorY, bool isNight) {
    // Decorative turquoise mosaic accent tile band
    final bandY = floorY * 0.68;
    const mSq = 12.0;
    const cols = [Color(0xFF0EA5E9), Color(0xFF38BDF8), Color(0xFF7DD3FC), Color(0xFFE0F2FE)];
    for (int r = 0; r < 2; r++) {
      for (double x = 0; x < w; x += mSq) {
        final ci = ((x ~/ mSq) + r * 2) % cols.length;
        canvas.drawRect(
          Rect.fromLTWH(x, bandY + r * mSq, mSq - 1, mSq - 1),
          Paint()..color = cols[ci].withOpacity(0.85),
        );
      }
    }

    // Center glowing oval vanity mirror!
    final mirW = (w * 0.34).clamp(112.0, 160.0);
    final mirH = (floorY * 0.31).clamp(112.0, 152.0);
    final mirRect = Rect.fromCenter(center: Offset(w * 0.5, floorY * 0.49), width: mirW, height: mirH);
    canvas.drawOval(mirRect.inflate(7), Paint()..color = const Color(0xFFFDE68A));
    canvas.drawOval(mirRect.inflate(7), _outline(2.0, opacity: 0.45));
    canvas.save();
    canvas.clipPath(Path()..addOval(mirRect));
    canvas.drawRect(
      mirRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE0F2FE), Color(0xFFBAE6FD), Color(0xFF7DD3FC)],
        ).createShader(mirRect),
    );
    // Diagonal glossy glass reflection streaks
    final streak = Paint()..color = Colors.white.withOpacity(0.55);
    canvas.save();
    canvas.translate(mirRect.center.dx, mirRect.center.dy);
    canvas.rotate(-0.55);
    canvas.drawRect(Rect.fromLTWH(-mirW * 0.24, -mirH, 16, mirH * 2), streak);
    canvas.drawRect(Rect.fromLTWH(-mirW * 0.02, -mirH, 7, mirH * 2), streak);
    canvas.restore();
    canvas.restore();
    // Twin vanity sconce bulbs on mirror sides
    for (final side in const [-1.0, 1.0]) {
      final bx = mirRect.center.dx + side * (mirW * 0.5 + 22);
      final by = mirRect.center.dy - 14;
      canvas.drawCircle(Offset(bx, by), 18, Paint()..color = const Color(0xFFFEF08A).withOpacity(isNight ? 0.42 : 0.24));
      canvas.drawCircle(Offset(bx, by), 7.5, Paint()..color = const Color(0xFFFEF9C3));
      canvas.drawCircle(Offset(bx, by), 7.5, _outline(1.4));
    }

    // Floating marble shelf below mirror with toiletries!
    final shY = mirRect.bottom + 14;
    final shelf = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, shY), width: mirW * 0.92, height: 8),
      const Radius.circular(4),
    );
    canvas.drawRRect(shelf, Paint()..color = Colors.white);
    canvas.drawRRect(shelf, _outline(1.4));
    // Pink shampoo bottle + yellow pump + toothbrush cup
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.5 - 38, shY - 22, 13, 21), const Radius.circular(4)),
      Paint()..color = const Color(0xFFF472B6),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.5 - 20, shY - 17, 11, 16), const Radius.circular(4)),
      Paint()..color = const Color(0xFF34D399),
    );
    // Toothbrush cup
    canvas.drawLine(
      Offset(w * 0.5 + 26, shY - 25),
      Offset(w * 0.5 + 30, shY - 10),
      Paint()..color = const Color(0xFF38BDF8)..strokeWidth = 3..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.5 + 22, shY - 16, 14, 15), const Radius.circular(3)),
      Paint()..color = const Color(0xFFFEF08A),
    );

    // Round porthole window on upper-left!
    final phC = Offset(w * 0.16, floorY * 0.36);
    const phR = 26.0;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: phC, radius: phR)));
    _paintSkyInsideWindow(canvas, Rect.fromCircle(center: phC, radius: phR), isNight);
    canvas.restore();
    canvas.drawCircle(phC, phR, Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = Colors.white);
    canvas.drawCircle(phC, phR + 2.5, _outline(1.4, opacity: 0.4));

    // Towel rack with fluffy folded striped towel on right!
    final trX = w * 0.78;
    final trY = floorY * 0.56;
    canvas.drawLine(
      Offset(trX - 24, trY),
      Offset(trX + 24, trY),
      Paint()..color = const Color(0xFFCBD5E1)..strokeWidth = 4.5..strokeCap = StrokeCap.round,
    );
    final towel = RRect.fromRectAndRadius(Rect.fromLTWH(trX - 18, trY, 36, 48), const Radius.circular(7));
    canvas.drawRRect(towel, Paint()..color = const Color(0xFFFBCFE8));
    canvas.drawRect(Rect.fromLTWH(trX - 17, trY + 30, 34, 6), Paint()..color = const Color(0xFFF472B6));
    canvas.drawRect(Rect.fromLTWH(trX - 17, trY + 40, 34, 3), Paint()..color = Colors.white);
    canvas.drawRRect(towel, _outline(1.5, opacity: 0.45));

    // Classic white porcelain bathtub curve behind the pet!
    final tubW = w * 0.86;
    final tubTop = floorY - 34;
    // Brass faucet tap on left of tub rim
    final fx = w * 0.16;
    final faucet = Path()
      ..moveTo(fx, tubTop)
      ..lineTo(fx, tubTop - 22)
      ..quadraticBezierTo(fx + 8, tubTop - 32, fx + 18, tubTop - 22);
    canvas.drawPath(
      faucet,
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    // Tub rim
    final tubRim = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, tubTop + 8), width: tubW, height: 18),
      const Radius.circular(12),
    );
    final tubBody = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(w * 0.5, tubTop + 28), width: tubW - 14, height: 34),
      bottomLeft: const Radius.circular(24),
      bottomRight: const Radius.circular(24),
    );
    canvas.drawRRect(
      tubBody,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFCBD5E1)],
        ).createShader(tubBody.outerRect),
    );
    canvas.drawRRect(tubBody, _outline(1.7, opacity: 0.4));
    canvas.drawRRect(tubRim, Paint()..color = Colors.white);
    canvas.drawRRect(tubRim, _outline(1.7, opacity: 0.4));

    // Cute yellow Rubber Ducky perched on right edge of bathtub!
    final dx = w * 0.80;
    final dy = tubTop - 2;
    canvas.drawOval(Rect.fromCenter(center: Offset(dx, dy - 4), width: 22, height: 14), Paint()..color = const Color(0xFFFACC15));
    canvas.drawCircle(Offset(dx - 6, dy - 13), 7.5, Paint()..color = const Color(0xFFFACC15));
    // Orange beak
    canvas.drawOval(Rect.fromCenter(center: Offset(dx - 13, dy - 12), width: 7, height: 4.5), Paint()..color = const Color(0xFFF97316));
    canvas.drawCircle(Offset(dx - 8, dy - 14), 1.6, Paint()..color = _ink);

    // Tiled aqua perspective floor
    canvas.drawRect(
      Rect.fromLTWH(0, floorY, w, h - floorY),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7DD3FC), Color(0xFF0EA5E9), Color(0xFF0369A1)],
        ).createShader(Rect.fromLTWH(0, floorY, w, h - floorY)),
    );
    final fGrid = Paint()..color = Colors.white.withOpacity(0.28)..strokeWidth = 1.4;
    for (int i = -4; i <= 4; i++) {
      canvas.drawLine(Offset(w * 0.5 + i * 48, floorY), Offset(w * 0.5 + i * 94, h), fGrid);
    }
    for (final t in const [0.16, 0.36, 0.62]) {
      final y = floorY + (h - floorY) * t;
      canvas.drawLine(Offset(0, y), Offset(w, y), fGrid);
    }

    // Fluffy cloud-like pastel bathmat!
    final matC = Offset(w * 0.5, floorY + 42);
    canvas.drawOval(
      Rect.fromCenter(center: matC, width: w * 0.64, height: 48),
      Paint()..color = const Color(0xFFFDF2F8).withOpacity(0.92),
    );
    canvas.drawOval(
      Rect.fromCenter(center: matC, width: w * 0.56, height: 38),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xFFF472B6).withOpacity(0.55),
    );

    // Floating iridescent ambient bubbles!
    const bubs = [(0.12, 0.0, 9.0), (0.28, 0.35, 6.5), (0.74, 0.18, 10.0), (0.87, 0.62, 7.5), (0.42, 0.78, 5.5)];
    for (int i = 0; i < bubs.length; i++) {
      final b = bubs[i];
      final p = (ambientPhase + b.$2) % 1.0;
      final bx = w * b.$1 + math.sin(p * math.pi * 4 + i) * 9;
      final by = floorY - p * (floorY * 0.78);
      final r = b.$3;
      canvas.drawCircle(Offset(bx, by), r, Paint()..color = Colors.white.withOpacity(0.26));
      canvas.drawCircle(
        Offset(bx, by),
        r,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = Colors.white.withOpacity(0.75),
      );
      canvas.drawCircle(Offset(bx - r * 0.3, by - r * 0.3), r * 0.25, Paint()..color = Colors.white.withOpacity(0.9));
    }
  }

  // ===========================================================================
  // 3. KAMAR TIDUR (BEDROOM) — Bed Headboard, Fairy Lights, Vinyl Posters, Moon!
  // ===========================================================================
  void _paintBedroomRoom(Canvas canvas, double w, double h, double floorY, bool isNight) {
    // Large panoramic arched bedroom window
    final winW = (w * 0.46).clamp(150.0, 226.0);
    final winH = (floorY * 0.35).clamp(118.0, 178.0);
    final winRect = Rect.fromCenter(center: Offset(w * 0.5, floorY * 0.51), width: winW, height: winH);
    final winRRect = RRect.fromRectAndRadius(winRect, const Radius.circular(20));
    canvas.save();
    canvas.clipRRect(winRRect);
    _paintSkyInsideWindow(canvas, winRect, isNight);
    canvas.restore();
    // Window crossbars & frame
    final wf = Paint()..color = Colors.white.withOpacity(wallpaper.isDark ? 0.55 : 0.94)..style = PaintingStyle.stroke..strokeWidth = 4;
    canvas.drawLine(Offset(winRect.center.dx, winRect.top), Offset(winRect.center.dx, winRect.bottom), wf);
    canvas.drawLine(Offset(winRect.left, winRect.center.dy), Offset(winRect.right, winRect.center.dy), wf);
    canvas.drawRRect(winRRect, wf..strokeWidth = 6.5);
    // Flowing purple velvet curtains on outside edges
    final curtainPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
      ).createShader(winRect.inflate(26));
    final lc = RRect.fromRectAndRadius(
      Rect.fromLTWH(winRect.left - 18, winRect.top - 8, 28, winH + 22),
      const Radius.circular(10),
    );
    final rc = RRect.fromRectAndRadius(
      Rect.fromLTWH(winRect.right - 10, winRect.top - 8, 28, winH + 22),
      const Radius.circular(10),
    );
    canvas.drawRRect(lc, curtainPaint);
    canvas.drawRRect(rc, curtainPaint);
    // Curtain rod
    canvas.drawLine(
      Offset(winRect.left - 24, winRect.top - 8),
      Offset(winRect.right + 24, winRect.top - 8),
      Paint()..color = const Color(0xFFFDE047)..strokeWidth = 4.5..strokeCap = StrokeCap.round,
    );

    // Framed vinyl record posters on left & right walls!
    void drawPoster(double cx, double cy, Color bg, Color discCol) {
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: 42, height: 48), const Radius.circular(5));
      canvas.drawRRect(r.shift(const Offset(0, 3)), Paint()..color = Colors.black26);
      canvas.drawRRect(r, Paint()..color = bg);
      canvas.drawRRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFFEF3C7));
      canvas.drawCircle(Offset(cx, cy), 12, Paint()..color = const Color(0xFF111827));
      canvas.drawCircle(Offset(cx, cy), 4.5, Paint()..color = discCol);
    }
    drawPoster(w * 0.12, floorY * 0.44, const Color(0xFFF472B6).withOpacity(0.85), const Color(0xFFFACC15));
    drawPoster(w * 0.88, floorY * 0.44, const Color(0xFF38BDF8).withOpacity(0.85), const Color(0xFFF472B6));

    // Catenary string of glowing warm fairy lights across upper wall!
    final wire = Path()
      ..moveTo(0, floorY * 0.20)
      ..quadraticBezierTo(w * 0.25, floorY * 0.30, w * 0.5, floorY * 0.22)
      ..quadraticBezierTo(w * 0.75, floorY * 0.30, w, floorY * 0.20);
    canvas.drawPath(wire, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = const Color(0xFF334155).withOpacity(0.55));
    for (int i = 1; i <= 11; i++) {
      final t = i / 12.0;
      final x = w * t;
      final sag = math.sin((t * 2 % 1.0) * math.pi) * (floorY * 0.055);
      final y = floorY * 0.21 + sag;
      final glow = 0.55 + 0.45 * math.sin(ambientPhase * math.pi * 2 * 2 + i * 0.9);
      final bCol = i.isEven ? const Color(0xFFFEF08A) : const Color(0xFFFDE68A);
      canvas.drawCircle(Offset(x, y), isNight ? 13 * glow : 8, Paint()..color = bCol.withOpacity(isNight ? 0.38 : 0.24));
      canvas.drawCircle(Offset(x, y), 3.6, Paint()..color = Colors.white);
    }

    // Moonbeam / Sunlight diagonal cone
    final beam = Path()
      ..moveTo(winRect.left + 8, winRect.top + 8)
      ..lineTo(winRect.right - 8, winRect.top + 8)
      ..lineTo(winRect.right + 62, floorY + 110)
      ..lineTo(winRect.left - 62, floorY + 110)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            (isNight ? const Color(0xFFC7D2FE) : const Color(0xFFFEF9C3))
                .withOpacity(isNight ? 0.16 : 0.18),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, winRect.top, w, floorY - winRect.top + 110)),
    );

    // Nightstand on left with mini warm lamp & alarm clock
    final nsX = w * 0.04;
    final nsW = (w * 0.15).clamp(44.0, 68.0);
    final ns = RRect.fromRectAndRadius(Rect.fromLTWH(nsX, floorY - 52, nsW, 52), const Radius.circular(6));
    canvas.drawRRect(ns, Paint()..color = const Color(0xFF92400E));
    canvas.drawRRect(ns, _outline(1.5, opacity: 0.45));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(nsX + 6, floorY - 42, nsW - 12, 16), const Radius.circular(3)),
      Paint()..color = const Color(0xFFB45309),
    );
    canvas.drawCircle(Offset(nsX + nsW * 0.5, floorY - 34), 2.5, Paint()..color = const Color(0xFFFDE047));
    // Twin-bell alarm clock on nightstand
    final ac = Offset(nsX + nsW * 0.5, floorY - 62);
    canvas.drawCircle(ac + const Offset(-7, -8), 4.5, Paint()..color = const Color(0xFFFACC15));
    canvas.drawCircle(ac + const Offset(7, -8), 4.5, Paint()..color = const Color(0xFFFACC15));
    canvas.drawCircle(ac, 9.5, Paint()..color = const Color(0xFFEF4444));
    canvas.drawCircle(ac, 7, Paint()..color = Colors.white);

    // Plush tufted bed headboard + 2 fluffy pillows behind pet!
    final bedW = w * 0.62;
    final hb = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(w * 0.5, floorY - 38), width: bedW, height: 84),
      topLeft: const Radius.circular(26),
      topRight: const Radius.circular(26),
    );
    canvas.drawRRect(
      hb,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF818CF8), Color(0xFF4F46E5)],
        ).createShader(hb.outerRect),
    );
    canvas.drawRRect(hb, _outline(2.0, opacity: 0.5));
    // Tufted button indentations
    for (final dx in const [-0.28, 0.0, 0.28]) {
      canvas.drawCircle(Offset(w * 0.5 + bedW * dx, floorY - 54), 3.6, Paint()..color = const Color(0xFF312E81).withOpacity(0.55));
    }
    // Fluffy side pillows
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(w * 0.5 + side * (bedW * 0.24), floorY - 12);
      canvas.rotate(side * 0.08);
      final pil = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: bedW * 0.40, height: 34),
        const Radius.circular(14),
      );
      canvas.drawRRect(pil, Paint()..color = const Color(0xFFFFFBEB));
      canvas.drawRRect(pil, _outline(1.5, opacity: 0.4));
      canvas.restore();
    }

    // Hardwood floor + plush starry circular rug
    _paintWoodPlankFloor(canvas, w, h, floorY, wallpaper.floorColor);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, floorY + 52), width: w * 0.74, height: 64),
      Paint()..color = const Color(0xFF6366F1).withOpacity(0.38),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, floorY + 52), width: w * 0.58, height: 48),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFEF08A).withOpacity(0.55),
    );
  }

  // ===========================================================================
  // 4. RUANG MAIN (GAME ROOM) — Arcade Cabinet, Pulsing Speakers, Neon Sign!
  // ===========================================================================
  void _paintGameRoom(Canvas canvas, double w, double h, double floorY, bool isNight) {
    // Sweeping translucent concert spotlights from top corners!
    final sway = math.sin(ambientPhase * math.pi * 2) * 0.22;
    void spotlight(Offset origin, double targetX, Color col) {
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(targetX - 72, floorY + 80)
        ..lineTo(targetX + 72, floorY + 80)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [col.withOpacity(isMusicPlaying ? 0.24 : 0.13), Colors.transparent],
          ).createShader(Rect.fromLTWH(0, 0, w, floorY + 80)),
      );
    }
    spotlight(Offset(w * 0.12, 0), w * (0.42 + sway), accent);
    spotlight(Offset(w * 0.88, 0), w * (0.58 - sway), const Color(0xFFF472B6));

    // Colorful triangular party pennant bunting banner!
    final bColors = [
      const Color(0xFFEF4444),
      const Color(0xFFFACC15),
      const Color(0xFF38BDF8),
      const Color(0xFF4ADE80),
      const Color(0xFFA78BFA),
      const Color(0xFFF472B6),
    ];
    final byBase = floorY * 0.25;
    const count = 9;
    for (int i = 0; i < count; i++) {
      final x0 = w * (i / count);
      final x1 = w * ((i + 1) / count);
      final mid = (x0 + x1) * 0.5;
      final sag = math.sin(((i + 0.5) / count) * math.pi) * 26;
      final tri = Path()
        ..moveTo(x0 + 2, byBase + sag * 0.85)
        ..lineTo(x1 - 2, byBase + sag * 0.85)
        ..lineTo(mid, byBase + sag + 24)
        ..close();
      canvas.drawPath(tri, Paint()..color = bColors[i % bColors.length].withOpacity(0.92));
      canvas.drawPath(tri, _outline(1.2, opacity: 0.35));
    }

    // Center glowing neon music sign + trophy display shelf!
    final signRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, floorY * 0.44), width: 132, height: 42),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      signRect.inflate(4),
      Paint()..color = accent.withOpacity(0.24),
    );
    canvas.drawRRect(signRect, Paint()..color = const Color(0xFF0F172A).withOpacity(0.88));
    canvas.drawRRect(signRect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = accent);
    final tp = TextPainter(
      text: TextSpan(
        text: '♪ ARCADE ♪',
        style: TextStyle(
          color: const Color(0xFFFEF08A),
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
          shadows: [Shadow(color: accent, blurRadius: 10)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(w * 0.5 - tp.width / 2, floorY * 0.44 - tp.height / 2));

    // Floating trophy wall shelf below sign
    final tsY = floorY * 0.59;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(w * 0.5, tsY), width: 120, height: 8), const Radius.circular(4)),
      Paint()..color = const Color(0xFF78350F),
    );
    // Golden trophy cup on shelf!
    final tx = w * 0.5 - 28;
    canvas.drawRect(Rect.fromCenter(center: Offset(tx, tsY - 6), width: 12, height: 4), Paint()..color = const Color(0xFF451A03));
    canvas.drawRect(Rect.fromCenter(center: Offset(tx, tsY - 11), width: 4, height: 8), Paint()..color = const Color(0xFFFACC15));
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset(tx, tsY - 20), width: 15, height: 13),
        bottomLeft: const Radius.circular(7),
        bottomRight: const Radius.circular(7),
      ),
      Paint()..color = const Color(0xFFFACC15),
    );
    // Mini gamepad on right side of shelf
    final gx = w * 0.5 + 26;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(gx, tsY - 11), width: 22, height: 12), const Radius.circular(6)),
      Paint()..color = const Color(0xFF38BDF8),
    );
    canvas.drawCircle(Offset(gx + 5, tsY - 11), 2, Paint()..color = const Color(0xFFFACC15));

    // Twin studio speaker stacks pulsing to the beat!
    final beat = isMusicPlaying
        ? (0.5 + 0.5 * math.sin(ambientPhase * math.pi * 2 * 6))
        : (0.5 + 0.5 * math.sin(ambientPhase * math.pi * 2 * 1.5)) * 0.35;
    void drawSpeaker(double left) {
      const spW = 46.0;
      const spH = 92.0;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(left, floorY - spH, spW, spH), const Radius.circular(10));
      canvas.drawRRect(r, Paint()..color = const Color(0xFF1E293B));
      canvas.drawRRect(r, _outline(1.8, opacity: 0.65));
      // Tweeter & bouncing woofer cones
      final topC = Offset(left + spW / 2, floorY - spH + 26);
      final botC = Offset(left + spW / 2, floorY - spH + 63);
      canvas.drawCircle(topC, 11 + beat * 1.5, Paint()..color = const Color(0xFF0F172A));
      canvas.drawCircle(topC, 11 + beat * 1.5, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = accent);
      canvas.drawCircle(topC, 4, Paint()..color = const Color(0xFF64748B));

      canvas.drawCircle(botC, 16 + beat * 2.8, Paint()..color = const Color(0xFF0F172A));
      canvas.drawCircle(botC, 16 + beat * 2.8, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = const Color(0xFFF472B6));
      canvas.drawCircle(botC, 6 + beat * 1.2, Paint()..color = accent.withOpacity(0.85));
    }
    drawSpeaker(10);
    drawSpeaker(w - 56);

    // Hardwood floor + concentric playful star rug!
    _paintWoodPlankFloor(canvas, w, h, floorY, wallpaper.floorColor);
    final rc = Offset(w * 0.5, floorY + 52);
    canvas.drawOval(Rect.fromCenter(center: rc, width: w * 0.78, height: 68), Paint()..color = accent.withOpacity(0.42));
    canvas.drawOval(Rect.fromCenter(center: rc, width: w * 0.60, height: 50), Paint()..color = const Color(0xFFFACC15).withOpacity(0.35));
    canvas.drawOval(Rect.fromCenter(center: rc, width: w * 0.42, height: 34), Paint()..color = Colors.white.withOpacity(0.22));
  }

  // ===========================================================================
  // 5. TOKO & LAB (SHOP & LAB) — Striped Market Awning, Bubbling Potion Shelves!
  // ===========================================================================
  void _paintShopLabRoom(Canvas canvas, double w, double h, double floorY) {
    // Alchemist wooden potion shelves on left & right walls!
    void drawPotionShelf(double left, double width, double y) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left, y, width, 8), const Radius.circular(3)),
        Paint()..color = const Color(0xFF78350F),
      );
      const pCols = [Color(0xFF22C55E), Color(0xFF38BDF8), Color(0xFFF472B6), Color(0xFFFACC15)];
      for (int i = 0; i < 3; i++) {
        final fx = left + 12 + i * ((width - 24) / 2);
        final col = pCols[(i + (left > w * 0.5 ? 1 : 0)) % pCols.length];
        final bob = math.sin(ambientPhase * math.pi * 2 * 2 + i) * 1.5;
        canvas.drawCircle(Offset(fx, y - 10), 11, Paint()..color = col.withOpacity(0.22));
        canvas.drawCircle(Offset(fx, y - 9), 7.5, Paint()..color = col);
        canvas.drawRect(Rect.fromCenter(center: Offset(fx, y - 18), width: 6, height: 6), Paint()..color = Colors.white70);
        canvas.drawCircle(Offset(fx, y - 22), 2.6, Paint()..color = const Color(0xFFD97706));
        canvas.drawCircle(Offset(fx - 2, y - 10 + bob), 1.8, Paint()..color = Colors.white70);
      }
    }
    final shW = (w * 0.25).clamp(72.0, 108.0);
    drawPotionShelf(12, shW, floorY - 36);
    drawPotionShelf(12, shW, floorY - 82);
    drawPotionShelf(w - shW - 12, shW, floorY - 36);
    drawPotionShelf(w - shW - 12, shW, floorY - 82);

    // Classic scalloped boutique striped awning across top edge!
    const stripeCount = 9;
    final sw = w / stripeCount;
    const awTop = 0.0;
    final awBot = floorY * 0.14;
    for (int i = 0; i < stripeCount; i++) {
      final isEven = i.isEven;
      final col = isEven ? const Color(0xFFEF4444) : const Color(0xFFFFFBEB);
      final x = i * sw;
      canvas.drawRect(Rect.fromLTWH(x, awTop, sw + 0.5, awBot), Paint()..color = col.withOpacity(0.32));
      canvas.drawCircle(Offset(x + sw / 2, awBot), sw / 2, Paint()..color = col.withOpacity(0.32));
    }

    // Polished wood boutique floor & display spotlight pedestal under pet!
    _paintWoodPlankFloor(canvas, w, h, floorY, wallpaper.floorColor);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, floorY + 8), width: 162, height: 32),
      Paint()..color = const Color(0xFFFACC15).withOpacity(0.34),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, floorY + 8), width: 132, height: 22),
      Paint()..color = Colors.white.withOpacity(0.28),
    );
  }

  @override
  bool shouldRepaint(covariant PetRoomBackdropPainter oldDelegate) =>
      oldDelegate.wallpaper != wallpaper ||
      oldDelegate.room != room ||
      oldDelegate.isLampOff != isLampOff ||
      oldDelegate.isMusicPlaying != isMusicPlaying ||
      oldDelegate.accent != accent ||
      oldDelegate.ambientPhase != ambientPhase;
}

/// Lush multi-layer animated shower water spray & bouncing splash mist!
class PouShowerSprayPainter extends CustomPainter {
  final Offset origin;
  final double phase;

  const PouShowerSprayPainter({required this.origin, required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    // Soft translucent aqua mist cone
    final cone = Path()
      ..moveTo(origin.dx - 16, origin.dy + 12)
      ..lineTo(origin.dx + 16, origin.dy + 12)
      ..lineTo(origin.dx + 76, origin.dy + 250)
      ..lineTo(origin.dx - 76, origin.dy + 250)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFBAE6FD).withOpacity(0.32),
            const Color(0xFF38BDF8).withOpacity(0.0),
          ],
        ).createShader(Rect.fromLTWH(origin.dx - 80, origin.dy, 160, 260)),
    );

    final dropPaint = Paint()
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    for (int col = -4; col <= 4; col++) {
      for (int row = 0; row < 7; row++) {
        final p = (phase + row / 7.0 + (col.abs() * 0.065)) % 1.0;
        final x = origin.dx + col * (4.5 + p * 12.5);
        final y = origin.dy + 16.0 + p * 235.0;
        final op = ((1.0 - p * 0.58) * 0.94).clamp(0.0, 1.0);
        canvas.drawLine(
          Offset(x, y),
          Offset(x + col * 1.5, y + 17.0),
          dropPaint..color = (row.isEven ? const Color(0xFFE0F2FE) : const Color(0xFF7DD3FC)).withOpacity(op),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant PouShowerSprayPainter oldDelegate) =>
      oldDelegate.origin != origin || oldDelegate.phase != phase;
}
