import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

/// Where a card is: its angles, and whether it is frozen. Taken with
/// `TiltShineController.snapshot` and put back with
/// `TiltShineController.restore`.
///
/// It can be stored or sent as JSON:
///
/// ```dart
/// final json = jsonEncode(controller.snapshot());
/// await controller.restore(CardSnapshot.fromJson(jsonDecode(json)));
/// ```
@immutable
class CardSnapshot {
  /// Creates a snapshot. Without arguments, the card is flat on its front.
  const CardSnapshot({
    this.tilt = Offset.zero,
    this.spin = 0,
    this.spinX = 0,
    this.frozen = false,
    this.animationProgress,
  });

  /// Reads what [toJson] wrote. Fields that are missing or not finite
  /// numbers get their default, so data from elsewhere is safe to pass in.
  factory CardSnapshot.fromJson(Map<String, Object?> json) {
    double? number(String key) => switch (json[key]) {
      final num n when n.isFinite => n.toDouble(),
      _ => null,
    };
    return CardSnapshot(
      tilt: Offset(
        (number('tiltX') ?? 0).clamp(-1.0, 1.0),
        (number('tiltY') ?? 0).clamp(-1.0, 1.0),
      ),
      spin: number('spin') ?? 0,
      spinX: number('spinX') ?? 0,
      frozen: json['frozen'] == true,
      animationProgress: number('animationProgress')?.clamp(0.0, 1.0),
    );
  }

  /// The tilt, each axis from -1 to 1.
  final Offset tilt;

  /// Spin around the vertical axis, in degrees. `180` shows the back.
  final double spin;

  /// Spin around the horizontal axis, in degrees.
  final double spinX;

  /// Whether the card ignores input.
  final bool frozen;

  /// How far the card's animation is through its current run, from 0 to 1,
  /// or `null` if none was running.
  final double? animationProgress;

  /// The snapshot as JSON-compatible values.
  Map<String, Object?> toJson() => {
    'tiltX': tilt.dx,
    'tiltY': tilt.dy,
    'spin': spin,
    'spinX': spinX,
    'frozen': frozen,
    if (animationProgress != null) 'animationProgress': animationProgress,
  };

  @override
  bool operator ==(Object other) =>
      other is CardSnapshot &&
      other.tilt == tilt &&
      other.spin == spin &&
      other.spinX == spinX &&
      other.frozen == frozen &&
      other.animationProgress == animationProgress;

  @override
  int get hashCode => Object.hash(tilt, spin, spinX, frozen, animationProgress);
}
