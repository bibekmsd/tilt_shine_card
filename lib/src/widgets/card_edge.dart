import 'dart:math' as math;
import 'dart:ui' show PathMetric, PointMode;

import 'package:flutter/rendering.dart';

import '../models/edge_config.dart';
import '../models/light_config.dart';

/// Paints the side walls of a card with thickness.
///
/// The card is a prism: its outline is extruded from `-thickness / 2` to
/// `thickness / 2` along the z axis, and the whole of it is projected with
/// [transform]. With a bevel, the outline shrinks toward both faces along a
/// quarter circle, which gives a few more rings of walls.
///
/// Only the walls that face the viewer are painted; the visible face is
/// painted on top of them by the card. The walls of a convex outline that
/// face the viewer never overlap, so their order does not matter. Those of
/// a [shape] may, so they are painted from the back.
///
/// [transform] is the card's transform around [pivot], as given to a
/// [Transform] with that alignment, and must be a perspective projection of
/// a rotation and scale, like the one `TiltMath.transform` builds.
class CardEdgePainter extends CustomPainter {
  /// Creates an edge painter.
  CardEdgePainter({
    required this.transform,
    required this.perspective,
    required this.edge,
    required this.borderRadius,
    this.shape,
    this.outlines,
    this.textDirection,
    this.light,
    this.pivot = Alignment.center,
  });

  /// The card's transform around [pivot].
  final Matrix4 transform;

  /// The perspective entry of [transform], used to find the viewer.
  final double perspective;

  /// The thickness and look of the edge.
  final EdgeConfig edge;

  /// The card's corners, used without a [shape].
  final BorderRadius borderRadius;

  /// The card's shape, if it is not a rounded rectangle.
  final ShapeBorder? shape;

  /// Remembers the outline of [shape] between frames.
  final ShapeOutlineCache? outlines;

  /// The direction for shapes that depend on it.
  final TextDirection? textDirection;

  /// The card's light, or `null` for one from the top left.
  final LightConfig? light;

  /// The point that [transform] keeps in place.
  final Alignment pivot;

  /// Steps of the quarter circle of a bevel.
  static const int _bevelSteps = 4;

  /// The rings of the edge from the front face to the back face: how far
  /// each is inset from the outline, and its depth.
  static List<(double inset, double z)> rings(EdgeConfig edge) {
    final half = edge.thickness / 2;
    final bevel = edge.effectiveBevel;
    if (bevel <= 0) return [(0, -half), (0, half)];
    final front = [
      for (var k = 0; k <= _bevelSteps; k++)
        (
          bevel * (1 - math.sin(math.pi / 2 * k / _bevelSteps)),
          -half + bevel * (1 - math.cos(math.pi / 2 * k / _bevelSteps)),
        ),
    ];
    return [
      ...front,
      // With the largest bevel, the two halves meet in one ring.
      for (final (inset, z) in front.reversed)
        if (z < -1e-9) (inset, -z),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final thickness = edge.thickness;
    if (thickness <= 0 || size.isEmpty || edge.color.a == 0) return;
    final shape = this.shape;
    final outline = shape == null
        ? cardOutline(size, borderRadius)
        : (outlines ?? ShapeOutlineCache()).get(shape, size, textDirection);
    final n = outline.length;
    if (n < 3) return;

    // View space, with y down and the viewer toward -z.
    final light = this.light;
    final lx = light?.position.dx ?? -0.45;
    final ly = light?.position.dy ?? -0.65;
    final lz = -(light?.elevation ?? 0.6);
    final lLength = math.sqrt(lx * lx + ly * ly + lz * lz);
    // Halfway between the light and the viewer.
    final hx = lx / lLength, hy = ly / lLength, hz = lz / lLength - 1;
    final hLength = math.sqrt(hx * hx + hy * hy + hz * hz);
    final color = light == null
        ? edge.color
        : _multiply(edge.color, light.color);
    final glint = light?.color ?? const Color(0xFFFFFFFF);
    final power = light?.intensity ?? 1;

    final m = transform.storage;
    final origin = pivot.alongSize(size);
    // The card's centre as seen from the pivot.
    final ox = size.width / 2 - origin.dx, oy = size.height / 2 - origin.dy;

    // The outline of each ring in the card's space, around the pivot, and
    // projected onto the screen. Insets scale the outline, so that rings
    // keep matching points and never cross, whatever the shape.
    final profile = rings(edge);
    final points = <List<Offset>>[];
    final projected = <List<Offset>>[];
    for (final (inset, z) in profile) {
      final sx = math.max(0.0, 1 - 2 * inset / size.width);
      final sy = math.max(0.0, 1 - 2 * inset / size.height);
      final ring = <Offset>[];
      final onScreen = <Offset>[];
      for (final p in outline) {
        final x = p.dx * sx + ox, y = p.dy * sy + oy;
        final w = m[3] * x + m[7] * y + m[11] * z + m[15];
        // Behind the viewer.
        if (w <= 1e-6) return;
        ring.add(Offset(x, y));
        onScreen.add(
          Offset(
            (m[0] * x + m[4] * y + m[8] * z + m[12]) / w + origin.dx,
            (m[1] * x + m[5] * y + m[9] * z + m[13]) / w + origin.dy,
          ),
        );
      }
      points.add(ring);
      projected.add(onScreen);
    }

    final walls = <_Wall>[];
    final all = Path();
    for (var r = 0; r + 1 < profile.length; r++) {
      final (inset0, z0) = profile[r];
      final (inset1, z1) = profile[r + 1];
      final near = projected[r], far = projected[r + 1];
      final a3 = points[r], b3 = points[r + 1];
      // How far the wall leans outward and toward the back.
      final dz = z1 - z0, dOut = inset0 - inset1;
      final lean = math.sqrt(dz * dz + dOut * dOut);
      if (lean == 0) continue;
      final outward = dz / lean, back = -dOut / lean;
      for (var i = 0; i < n; i++) {
        final j = (i + 1) % n;
        final dx = outline[j].dx - outline[i].dx;
        final dy = outline[j].dy - outline[i].dy;
        if (dx == 0 && dy == 0) continue;
        final side = math.sqrt(dx * dx + dy * dy);
        // The outline runs clockwise on screen, so (dy, -dx) points out.
        final nx = dy / side * outward, ny = -dx / side * outward, nz = back;

        // Rows 0 to 2 of the transform are the rotation and scale; the
        // perspective only changes row 3. So they give view space.
        final vnx = m[0] * nx + m[4] * ny + m[8] * nz;
        final vny = m[1] * nx + m[5] * ny + m[9] * nz;
        final vnz = m[2] * nx + m[6] * ny + m[10] * nz;
        final qx = (a3[i].dx + a3[j].dx + b3[i].dx + b3[j].dx) / 4;
        final qy = (a3[i].dy + a3[j].dy + b3[i].dy + b3[j].dy) / 4;
        final qz = (z0 + z1) / 2;
        final px = m[0] * qx + m[4] * qy + m[8] * qz + m[12];
        final py = m[1] * qx + m[5] * qy + m[9] * qz + m[13];
        final pz = m[2] * qx + m[6] * qy + m[10] * qz + m[14];
        // The viewer sits where w is 0, at z = -1 / perspective, or
        // infinitely far toward -z without perspective.
        final facing = perspective == 0
            ? -vnz
            : vnx * -px + vny * -py + vnz * (-1 / perspective - pz);
        if (facing <= 0) continue;

        final length = math.sqrt(vnx * vnx + vny * vny + vnz * vnz);
        final lambert = length == 0
            ? 0.0
            : ((vnx * lx + vny * ly + vnz * lz) / (length * lLength)).clamp(
                0.0,
                1.0,
              );
        final shade = (1 - edge.shading * (1 - lambert)) * power;
        var wallColor = _scale(color, shade);
        if (edge.highlight > 0 && length > 0 && hLength > 0) {
          final mirror = math.max(
            0.0,
            (vnx * hx + vny * hy + vnz * hz) / (length * hLength),
          );
          wallColor = Color.lerp(
            wallColor,
            glint.withValues(alpha: wallColor.a),
            (math.pow(mirror, 18) * edge.highlight * power).clamp(0.0, 1.0),
          )!;
        }
        final quad = Path()
          ..addPolygon([near[i], near[j], far[j], far[i]], true);
        all.addPath(quad, Offset.zero);
        walls.add(_Wall(quad, wallColor, pz, r, i, j, side));
      }
    }
    if (walls.isEmpty) return;
    if (shape != null) walls.sort((a, b) => b.depth.compareTo(a.depth));

    // One fill under the walls, so the antialiased seams between them show
    // a colour close to theirs instead of the background.
    final paint = Paint()
      ..color = _scale(color, (1 - edge.shading / 2) * power);
    canvas.drawPath(all, paint);
    for (final wall in walls) {
      canvas.drawPath(wall.quad, paint..color = wall.color);
      if (edge.texture != EdgeTexture.smooth) {
        _paintTexture(
          canvas,
          wall,
          projected[wall.ring],
          projected[wall.ring + 1],
          profile[wall.ring + 1].$2 - profile[wall.ring].$2,
        );
      }
    }
  }

  void _paintTexture(
    Canvas canvas,
    _Wall wall,
    List<Offset> near,
    List<Offset> far,
    double depth,
  ) {
    final a = near[wall.from], b = near[wall.to];
    final c = far[wall.from], d = far[wall.to];
    final dark = <Offset>[], bright = <Offset>[];
    switch (edge.texture) {
      case EdgeTexture.smooth:
        return;
      case EdgeTexture.ridged:
        // A groove about every 3 px, with its lit flank next to it.
        final count = math.max(1, (wall.width / 3).round());
        for (var k = 0; k < count; k++) {
          for (final (lines, at) in [(dark, 0.3), (bright, 0.7)]) {
            final t = (k + at) / count;
            lines
              ..add(Offset.lerp(a, b, t)!)
              ..add(Offset.lerp(c, d, t)!);
          }
        }
      case EdgeTexture.brushed:
        // Lines along the edge, at uneven but fixed depths.
        final count = math.max(1, (depth / 1.4).round());
        for (var k = 0; k < count; k++) {
          final uneven = (math.sin((wall.ring * 7 + k) * 12.9898) + 1) / 2;
          final t = (k + 0.2 + 0.6 * uneven) / count;
          (k.isEven ? dark : bright)
            ..add(Offset.lerp(a, c, t)!)
            ..add(Offset.lerp(b, d, t)!);
        }
    }
    final paint = Paint()..strokeWidth = 0.9;
    final alpha = wall.color.a;
    canvas
      ..drawPoints(
        PointMode.lines,
        dark,
        paint..color = _scale(wall.color, 0.62).withValues(alpha: 0.75 * alpha),
      )
      ..drawPoints(
        PointMode.lines,
        bright,
        paint
          ..color = Color.from(alpha: 0.22 * alpha, red: 1, green: 1, blue: 1),
      );
  }

  static Color _scale(Color c, double f) => Color.from(
    alpha: c.a,
    red: math.min(c.r * f, 1),
    green: math.min(c.g * f, 1),
    blue: math.min(c.b * f, 1),
  );

  static Color _multiply(Color c, Color by) => Color.from(
    alpha: c.a,
    red: c.r * by.r,
    green: c.g * by.g,
    blue: c.b * by.b,
  );

  @override
  bool shouldRepaint(CardEdgePainter oldDelegate) =>
      oldDelegate.transform != transform ||
      oldDelegate.perspective != perspective ||
      oldDelegate.edge != edge ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.shape != shape ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.light != light ||
      oldDelegate.pivot != pivot;

  @override
  bool? hitTest(Offset position) => false;
}

/// A visible piece of the edge, between two rings and two outline points.
class _Wall {
  _Wall(
    this.quad,
    this.color,
    this.depth,
    this.ring,
    this.from,
    this.to,
    this.width,
  );

  final Path quad;
  final Color color;
  final double depth;
  final int ring;
  final int from;
  final int to;
  final double width;
}

/// Keeps the last outline of a shape, which takes a while to trace.
class ShapeOutlineCache {
  ShapeBorder? _shape;
  Size? _size;
  TextDirection? _direction;
  List<Offset> _outline = const [];

  /// The outline of [shape], as [shapeOutline] returns it.
  List<Offset> get(ShapeBorder shape, Size size, TextDirection? direction) {
    if (shape != _shape || size != _size || direction != _direction) {
      _shape = shape;
      _size = size;
      _direction = direction;
      _outline = shapeOutline(shape, size, direction);
    }
    return _outline;
  }
}

/// The longest outline of [shape] on a card of [size], relative to its
/// centre and clockwise on screen, as a polygon within a fraction of a pixel
/// of the true shape.
List<Offset> shapeOutline(
  ShapeBorder shape,
  Size size,
  TextDirection? direction,
) {
  final path = shape.getOuterPath(Offset.zero & size, textDirection: direction);
  PathMetric? longest;
  for (final metric in path.computeMetrics()) {
    if (longest == null || metric.length > longest.length) longest = metric;
  }
  if (longest == null || longest.length < 3) return const [];
  final center = size.center(Offset.zero);
  final count = longest.length.ceil().clamp(12, 4000);
  final dense = [
    for (var i = 0; i < count; i++)
      longest.getTangentForOffset(longest.length * i / count)!.position -
          center,
  ];
  // Simplify each half between two far apart points, which both stay.
  final half = count ~/ 2;
  final outline = [
    ..._simplify(dense.sublist(0, half + 1))..removeLast(),
    ..._simplify([...dense.sublist(half), dense.first])..removeLast(),
  ];
  var area = 0.0;
  for (var i = 0; i < outline.length; i++) {
    final a = outline[i], b = outline[(i + 1) % outline.length];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  return area < 0 ? outline.reversed.toList() : outline;
}

/// Drops the points of an open [line] that are within a tenth of a pixel of
/// the line without them (the Ramer-Douglas-Peucker algorithm).
List<Offset> _simplify(List<Offset> line) {
  final keep = List.filled(line.length, false);
  keep.first = keep.last = true;
  final ranges = [(0, line.length - 1)];
  while (ranges.isNotEmpty) {
    final (from, to) = ranges.removeLast();
    final a = line[from], d = line[to] - a;
    final length = d.distance;
    var worst = 0.1;
    var at = -1;
    for (var i = from + 1; i < to; i++) {
      final p = line[i] - a;
      final distance = length == 0
          ? p.distance
          : (p.dx * d.dy - p.dy * d.dx).abs() / length;
      if (distance > worst) {
        worst = distance;
        at = i;
      }
    }
    if (at < 0) continue;
    keep[at] = true;
    ranges
      ..add((from, at))
      ..add((at, to));
  }
  return [
    for (var i = 0; i < line.length; i++)
      if (keep[i]) line[i],
  ];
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
