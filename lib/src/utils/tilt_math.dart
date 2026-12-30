import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../models/tilt_config.dart';

/// Pure helpers for converting pointer positions and angles into transforms.
abstract final class TiltMath {
  /// Length of the diagonal of the unit tilt square, `sqrt(2)`.
  static const double maxDistance = math.sqrt2;

  /// Converts a pointer [position] inside a box of [size] into a tilt value
  /// whose components range from -1 (left/top) to 1 (right/bottom).
  static Offset normalize(Offset position, Size size) {
    if (size.isEmpty) return Offset.zero;
    final x = (position.dx / size.width) * 2 - 1;
    final y = (position.dy / size.height) * 2 - 1;
    return Offset(x.clamp(-1.0, 1.0), y.clamp(-1.0, 1.0));
  }

  /// Clamps each component of [tilt] to -1..1.
  static Offset clampTilt(Offset tilt) =>
      Offset(tilt.dx.clamp(-1.0, 1.0), tilt.dy.clamp(-1.0, 1.0));

  /// Applies [TiltConfig.axis] and [TiltConfig.invert] to a raw tilt.
  static Offset applyConfig(Offset tilt, TiltConfig config) {
    var t = tilt;
    switch (config.axis) {
      case TiltAxis.both:
        break;
      case TiltAxis.horizontal:
        t = Offset(t.dx, 0);
      case TiltAxis.vertical:
        t = Offset(0, t.dy);
    }
    return config.invert ? -t : t;
  }

  /// How far from flat [tilt] is, from 0 (flat) to 1 (a corner).
  static double strength(Offset tilt) =>
      (tilt.distance / maxDistance).clamp(0.0, 1.0);

  /// Converts rotation angles in degrees into a tilt value for [maxAngle].
  ///
  /// [x] is the rotation around the horizontal axis (positive lifts the top
  /// edge toward the viewer), [y] around the vertical axis (positive lifts
  /// the right edge).
  static Offset fromAngles({
    required double x,
    required double y,
    required double maxAngle,
  }) {
    if (maxAngle == 0) return Offset.zero;
    return clampTilt(Offset(y / maxAngle, -x / maxAngle));
  }

  /// The rotation, in degrees, that [tilt] represents for [maxAngle].
  /// Returns `(x, y)` in the same convention as [fromAngles].
  static ({double x, double y}) toAngles(Offset tilt, double maxAngle) =>
      (x: -tilt.dy * maxAngle, y: tilt.dx * maxAngle);

  /// Whether a card turned by [spinDegrees] shows its back face.
  ///
  /// [spinDegrees] is the total angle around the vertical axis: the spin plus
  /// the tilt's rotation around that axis.
  static bool showsBack(double spinDegrees) {
    final a = spinDegrees % 360;
    return a > 90 && a < 270;
  }

  /// The nearest face angle (a multiple of 180°) to [degrees].
  static double nearestFace(double degrees) =>
      (degrees / 180).roundToDouble() * 180;

  /// How directly the front of a card faces the viewer: 1 straight on, 0
  /// edge-on, negative when its back shows.
  ///
  /// All angles are in degrees. [angleX] and [angleY] are the tilt, applied
  /// after the spin around the vertical ([spin]) and horizontal ([spinX])
  /// axes, as in [transform].
  static double facing({
    required double angleX,
    required double angleY,
    double spin = 0,
    double spinX = 0,
  }) {
    const rad = math.pi / 180;
    final a = angleX * rad;
    if (spinX == 0) return math.cos(a) * math.cos((angleY + spin) * rad);
    final b = angleY * rad, c = spinX * rad, d = spin * rad;
    return math.cos(a) *
            (math.cos(b) * math.cos(c) * math.cos(d) -
                math.sin(b) * math.sin(d)) -
        math.sin(a) * math.sin(c) * math.cos(d);
  }

  /// The perspective transform for a card at [tilt], spun around its
  /// vertical axis by [spinRadians] and then around its horizontal axis by
  /// [spinXRadians].
  static Matrix4 transform({
    required Offset tilt,
    required double maxAngleRadians,
    required double perspective,
    double scale = 1,
    double spinRadians = 0,
    double spinXRadians = 0,
  }) {
    final m = Matrix4.identity()
      ..setEntry(3, 2, perspective)
      ..rotateX(-tilt.dy * maxAngleRadians);
    if (spinXRadians == 0) {
      m.rotateY(tilt.dx * maxAngleRadians + spinRadians);
    } else {
      m
        ..rotateY(tilt.dx * maxAngleRadians)
        ..rotateX(spinXRadians)
        ..rotateY(spinRadians);
    }
    return m..multiply(Matrix4.diagonal3Values(scale, scale, 1));
  }
}
