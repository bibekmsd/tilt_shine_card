/// Card faces for the media: shapes, icons and short labels only.
library;

import 'package:flutter/material.dart';

/// A dark card face with an emblem and a name, used to show off a shine.
class ShowcaseFace extends StatelessWidget {
  /// Creates a face.
  const ShowcaseFace({
    super.key,
    required this.name,
    required this.icon,
    required this.colors,
    this.accent = Colors.white,
    this.light = false,
  });

  /// Short label at the top.
  final String name;

  /// The emblem.
  final IconData icon;

  /// Background gradient, top left to bottom right.
  final List<Color> colors;

  /// Colour of the emblem and the details.
  final Color accent;

  /// Whether the face is light, so the text is dark.
  final bool light;

  @override
  Widget build(BuildContext context) {
    final ink = light ? const Color(0xFF1B1F2A) : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  name.toUpperCase(),
                  style: TextStyle(
                    color: ink.withValues(alpha: 0.9),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
                const Spacer(),
                Icon(Icons.blur_on, size: 18, color: accent),
              ],
            ),
            Expanded(
              child: Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent.withValues(alpha: 0.6)),
                    color: Colors.black.withValues(alpha: light ? 0.08 : 0.25),
                  ),
                  child: Icon(icon, size: 56, color: accent),
                ),
              ),
            ),
            Container(
              width: 44,
              height: 6,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: 92,
              height: 6,
              decoration: BoxDecoration(
                color: ink.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A card face that lays itself out for any size, from a badge to a banner.
class AdaptiveFace extends StatelessWidget {
  /// Creates a face.
  const AdaptiveFace({
    super.key,
    this.name,
    required this.icon,
    required this.colors,
    this.accent = Colors.white,
  });

  /// Short label at the top left; leave it out on small cards.
  final String? name;

  /// The emblem.
  final IconData icon;

  /// Background gradient, top left to bottom right.
  final List<Color> colors;

  /// Colour of the emblem and the details.
  final Color accent;

  Widget _bar(double width, Color color) => Container(
    width: width,
    height: 6,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final wide = size.width > size.height * 1.3;
      final emblem = size.shortestSide * (name == null ? 0.6 : 0.5);
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: Stack(
          children: [
            Align(
              alignment: wide ? const Alignment(0.86, 0) : Alignment.center,
              child: Container(
                width: emblem,
                height: emblem,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withValues(alpha: 0.6)),
                  color: Colors.black.withValues(alpha: 0.25),
                ),
                child: Icon(icon, size: emblem * 0.58, color: accent),
              ),
            ),
            if (name case final name?) ...[
              Positioned(
                left: 16,
                top: 16,
                child: Text(
                  name.toUpperCase(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
              ),
              Positioned(
                left: 16,
                bottom: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bar(44, accent.withValues(alpha: 0.85)),
                    const SizedBox(height: 8),
                    _bar(80, Colors.white.withValues(alpha: 0.35)),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

/// Diagonal stripes, to look at through a glass card.
class StripesPainter extends CustomPainter {
  /// Creates the stripes.
  const StripesPainter();

  static const _colors = [
    Color(0xFF26547C),
    Color(0xFFEF476F),
    Color(0xFFFFD166),
    Color(0xFF06D6A0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const step = 26.0;
    for (var i = 0; i * step < size.width + size.height + step; i++) {
      final x = i * step;
      canvas.drawLine(
        Offset(x + step, -step),
        Offset(x - size.height - step, size.height + step),
        Paint()
          ..color = _colors[i % _colors.length]
          ..strokeWidth = step * 0.75,
      );
    }
  }

  @override
  bool shouldRepaint(StripesPainter oldDelegate) => false;
}
