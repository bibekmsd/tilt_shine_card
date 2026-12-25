import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// Paints the side walls of a card with thickness.
///
/// The card is a prism: its outline, a rounded rectangle of the painted
/// size, is extruded from `-thickness / 2` to `thickness / 2` along the z
/// axis, and the whole of it is projected with [transform]. Only the walls
/// that face the viewer are painted; the visible face is painted on top of
/// them by the card. The walls of a convex prism that face the viewer never
/// overlap, so their order does not matter.
///
/// [transform] is the card's transform around its centre, as given to a
/// [Transform] with [Alignment.center], and must be a perspective projection
/// of a rotation and scale, like the one `TiltMath.transform` builds.
class CardEdgePainter extends CustomPainter {
  /// Creates an edge painter.
  CardEdgePainter({
    required this.transform,
    required this.perspective,
    required this.thickness,
    required this.borderRadius,
    required this.color,
    required this.shading,
  });

  /// The card's transform around its centre.
  final Matrix4 transform;

  /// The perspective entry of [transform], used to find the viewer.
  final double perspective;

  /// Distance between the faces.
  final double thickness;

  /// The card's corners.
  final BorderRadius borderRadius;

  /// Colour of a fully lit wall.
  final Color color;

  /// How much walls turned away from the light darken, from 0 to 1.
  final double shading;

  // Light from the top left, in front of the card. View space has y down
  // and the viewer toward -z.
  static const double _lx = -0.45, _ly = -0.65, _lz = -0.6;
  static final double _lLength = math.sqrt(_lx * _lx + _ly * _ly + _lz * _lz);

  @override
  void paint(Canvas canvas, Size size) {
    if (thickness <= 0 || size.isEmpty || color.a == 0) return;
    final outline = cardOutline(size, borderRadius);
    final n = outline.length;
    if (n < 3) return;

    final m = transform.storage;
    final cx = size.width / 2, cy = size.height / 2;
    final zNear = -thickness / 2, zFar = thickness / 2;

    // Projects a point relative to the card's centre, or returns null for
    // one behind the viewer.
    Offset? project(Offset p, double z) {
      final x = p.dx, y = p.dy;
      final w = m[3] * x + m[7] * y + m[11] * z + m[15];
      if (w <= 1e-6) return null;
      return Offset(
        (m[0] * x + m[4] * y + m[8] * z + m[12]) / w + cx,
        (m[1] * x + m[5] * y + m[9] * z + m[13]) / w + cy,
      );
    }

    final near = <Offset>[];
    final far = <Offset>[];
    for (final p in outline) {
      final a = project(p, zNear), b = project(p, zFar);
      if (a == null || b == null) return;
      near.add(a);
      far.add(b);
    }

    final walls = <(Path, Color)>[];
    final all = Path();
    for (var i = 0; i < n; i++) {
      final j = (i + 1) % n;
      final a = outline[i], b = outline[j];
      final dx = b.dx - a.dx, dy = b.dy - a.dy;
      if (dx == 0 && dy == 0) continue;
      // The outline runs clockwise on screen, so (dy, -dx) points out.
      final nx = dy, ny = -dx;

      // Rows 0 to 2 of the transform are the rotation and scale; the
      // perspective only changes row 3. So they give view space.
      final vnx = m[0] * nx + m[4] * ny;
      final vny = m[1] * nx + m[5] * ny;
      final vnz = m[2] * nx + m[6] * ny;
      final qx = (a.dx + b.dx) / 2, qy = (a.dy + b.dy) / 2;
      final px = m[0] * qx + m[4] * qy + m[12];
      final py = m[1] * qx + m[5] * qy + m[13];
      final pz = m[2] * qx + m[6] * qy + m[14];
      // The viewer sits where w is 0, at z = -1 / perspective, or infinitely
      // far toward -z without perspective.
      final facing = perspective == 0
          ? -vnz
          : vnx * -px + vny * -py + vnz * (-1 / perspective - pz);
      if (facing <= 0) continue;

      final length = math.sqrt(vnx * vnx + vny * vny + vnz * vnz);
      final lambert = length == 0
          ? 0.0
          : ((vnx * _lx + vny * _ly + vnz * _lz) / (length * _lLength)).clamp(
              0.0,
              1.0,
            );
      final shade = 1 - shading * (1 - lambert);
      final quad = Path()..addPolygon([near[i], near[j], far[j], far[i]], true);
      all.addPath(quad, Offset.zero);
      walls.add((quad, _scale(color, shade)));
    }
    if (walls.isEmpty) return;

    // One fill under the walls, so the antialiased seams between them show
    // a colour close to theirs instead of the background.
    final paint = Paint()..color = _scale(color, 1 - shading / 2);
    canvas.drawPath(all, paint);
    for (final (quad, wallColor) in walls) {
      canvas.drawPath(quad, paint..color = wallColor);
    }
  }

  static Color _scale(Color c, double f) =>
      Color.from(alpha: c.a, red: c.r * f, green: c.g * f, blue: c.b * f);

  @override
  bool shouldRepaint(CardEdgePainter oldDelegate) =>
      oldDelegate.transform != transform ||
      oldDelegate.perspective != perspective ||
      oldDelegate.thickness != thickness ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.color != color ||
      oldDelegate.shading != shading;

  @override
  bool? hitTest(Offset position) => false;
}

/// The outline of a card of [size] with [borderRadius], relative to its
/// centre and clockwise on screen, with the corners as polygons.
List<Offset> cardOutline(Size size, BorderRadius borderRadius) {
  final rrect = RRect.fromRectAndCorners(
    Offset(-size.width / 2, -size.height / 2) & size,
    topLeft: borderRadius.topLeft,
    topRight: borderRadius.topRight,
    bottomRight: borderRadius.bottomRight,
    bottomLeft: borderRadius.bottomLeft,
  ).scaleRadii();
  final points = <Offset>[];
  void corner(double cx, double cy, Radius r, double start) {
    final rx = math.max(r.x, 0.0), ry = math.max(r.y, 0.0);
    if (rx == 0 || ry == 0) {
      // A sharp corner: the point where the two edges meet.
      final a = start + math.pi / 4;
      points.add(
        Offset(cx + math.cos(a).sign * rx, cy + math.sin(a).sign * ry),
      );
      return;
    }
    final segments = (math.max(rx, ry) / 2).ceil().clamp(3, 16);
    for (var k = 0; k <= segments; k++) {
      final a = start + math.pi / 2 * k / segments;
      points.add(Offset(cx + rx * math.cos(a), cy + ry * math.sin(a)));
    }
  }

  corner(
    rrect.left + rrect.tlRadiusX,
    rrect.top + rrect.tlRadiusY,
    rrect.tlRadius,
    math.pi,
  );
  corner(
    rrect.right - rrect.trRadiusX,
    rrect.top + rrect.trRadiusY,
    rrect.trRadius,
    math.pi * 1.5,
  );
  corner(
    rrect.right - rrect.brRadiusX,
    rrect.bottom - rrect.brRadiusY,
    rrect.brRadius,
    0,
  );
  corner(
    rrect.left + rrect.blRadiusX,
    rrect.bottom - rrect.blRadiusY,
    rrect.blRadius,
    math.pi / 2,
  );
  return points;
}
