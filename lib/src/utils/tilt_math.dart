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

  /// The perspective transform for a card at [tilt].
  static Matrix4 transform({
    required Offset tilt,
    required double maxAngleRadians,
    required double perspective,
    double scale = 1,
  }) {
    return Matrix4.identity()
      ..setEntry(3, 2, perspective)
      ..rotateX(-tilt.dy * maxAngleRadians)
      ..rotateY(tilt.dx * maxAngleRadians)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1));
  }
}
