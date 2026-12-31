import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// A burst of four-pointed stars that fly out from behind a card and fade.
class SparklePainter extends CustomPainter {
  /// Creates a burst at [progress], from 0 to 1.
  const SparklePainter(
    this.progress, {
    this.colors = const [
      Color(0xFFFFFFFF),
      Color(0xFFFFE082),
      Color(0xFF80DEEA),
      Color(0xFFF48FB1),
    ],
  });

  /// How far the burst is. Nothing shows at 0 and 1.
  final double progress;

  /// The colours of the stars.
  final List<Color> colors;

  static const int _count = 34;

  /// How far the stars can reach beyond each side of a card of [size]: the
  /// largest values that [paint] can come up with.
  static Size overflow(Size size) {
    final side = size.shortestSide;
    return Size(
      size.width * (1.5 * 1.15 - 1) / 2 + side * 0.055,
      size.height * (1.5 * 1.15 - 1) / 2 + side * (0.055 + 0.08),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1 || size.isEmpty) return;
    // The same seed every time, so frames belong together.
    final random = math.Random(7);
    final center = size.center(Offset.zero);
    final paint = Paint();
    for (var i = 0; i < _count; i++) {
      final angle = 2 * math.pi * (i + random.nextDouble()) / _count;
      final start = random.nextDouble() * 0.3;
      final reach = 1.05 + random.nextDouble() * 0.45;
      final radius = size.shortestSide * (0.02 + random.nextDouble() * 0.035);
      final turn = random.nextDouble() * math.pi;
      final t = ((progress - start) / (1 - start)).clamp(0.0, 1.0);
      if (t == 0 || t == 1) continue;
      final out = 1 - math.pow(1 - t, 3);
      final distance = 0.55 + (reach - 0.55) * out;
      final at =
          center +
          Offset(
            math.cos(angle) * size.width / 2 * distance * 1.15,
            math.sin(angle) * size.height / 2 * distance * 1.15 +
                size.shortestSide * 0.08 * t * t,
          );
      // Stars swell, then fade while they twinkle.
      final life = math.sin(math.pi * t);
      final twinkle = 0.75 + 0.25 * math.sin(t * 22 + i);
      paint.color = colors[i % colors.length].withValues(
        alpha: (life * twinkle).clamp(0.0, 1.0),
      );
      canvas.drawPath(_star(at, radius * (0.4 + 0.6 * life), turn + t), paint);
    }
  }

  static Path _star(Offset center, double radius, double turn) {
    final path = Path();
    for (var k = 0; k < 8; k++) {
      final r = k.isEven ? radius : radius * 0.28;
      final p = center + Offset.fromDirection(turn + k * math.pi / 4, r);
      k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(SparklePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.colors != colors;

  @override
  bool? hitTest(Offset position) => false;
}
