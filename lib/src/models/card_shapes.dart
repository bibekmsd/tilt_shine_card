import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// A regular polygon that fills the card, for `TiltShineCard.shape`.
///
/// ```dart
/// TiltShineCard(
///   shape: const PolygonCardBorder.hexagon(cornerRadius: 12),
///   child: MyBadge(),
/// )
/// ```
class PolygonCardBorder extends ShapeBorder {
  /// Creates a polygon with [sides] sides.
  const PolygonCardBorder({
    required this.sides,
    this.cornerRadius = 0,
    this.rotation = 0,
  }) : assert(sides >= 3),
       assert(cornerRadius >= 0);

  /// A hexagon with a corner at the top.
  const PolygonCardBorder.hexagon({double cornerRadius = 0})
    : this(sides: 6, cornerRadius: cornerRadius);

  /// The number of sides.
  final int sides;

  /// How far, in logical pixels, each corner is rounded off.
  final double cornerRadius;

  /// Rotation in degrees. At `0` a corner points up.
  final double rotation;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final unit = [
      for (var i = 0; i < sides; i++)
        Offset.fromDirection(
          -math.pi / 2 + rotation * math.pi / 180 + 2 * math.pi * i / sides,
        ),
    ];
    // Stretch the polygon so that it touches all four sides of [rect].
    final left = unit.map((p) => p.dx).reduce(math.min);
    final right = unit.map((p) => p.dx).reduce(math.max);
    final top = unit.map((p) => p.dy).reduce(math.min);
    final bottom = unit.map((p) => p.dy).reduce(math.max);
    final corners = [
      for (final p in unit)
        Offset(
          rect.left + (p.dx - left) / (right - left) * rect.width,
          rect.top + (p.dy - top) / (bottom - top) * rect.height,
        ),
    ];
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final corner = corners[i];
      final before = corners[(i - 1 + sides) % sides] - corner;
      final after = corners[(i + 1) % sides] - corner;
      Offset along(Offset side) {
        final length = side.distance;
        if (length == 0) return corner;
        return corner + side * (math.min(cornerRadius, length / 2) / length);
      }

      final start = along(before), end = along(after);
      if (i == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      if (cornerRadius > 0) {
        path.quadraticBezierTo(corner.dx, corner.dy, end.dx, end.dy);
      }
    }
    return path..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => PolygonCardBorder(
    sides: sides,
    cornerRadius: cornerRadius * t,
    rotation: rotation,
  );

  @override
  bool operator ==(Object other) =>
      other is PolygonCardBorder &&
      other.sides == sides &&
      other.cornerRadius == cornerRadius &&
      other.rotation == rotation;

  @override
  int get hashCode => Object.hash(sides, cornerRadius, rotation);
}

/// Any outline you can draw, for `TiltShineCard.shape`.
///
/// ```dart
/// Path ticket(Size size) => ...;
///
/// TiltShineCard(shape: const PathCardBorder(ticket), child: ...)
/// ```
///
/// Draw one closed outline. A card's `edge` follows the longest outline and
/// ignores holes. Pass a static or top-level function rather than a closure
/// created in `build`, so that shapes stay equal between builds.
class PathCardBorder extends ShapeBorder {
  /// Creates a shape from [builder].
  const PathCardBorder(this.builder);

  /// Returns the outline for a card of the given size.
  final Path Function(Size size) builder;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      builder(rect.size).shift(rect.topLeft);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;

  @override
  bool operator ==(Object other) =>
      other is PathCardBorder && other.builder == builder;

  @override
  int get hashCode => builder.hashCode;
}
