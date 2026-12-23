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
