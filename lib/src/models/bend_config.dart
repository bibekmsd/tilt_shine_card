import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../widgets/tilt_scope.dart';

/// Makes a card flexible: it curls like paper or a playing card, with its
/// outline, shine and shadow, instead of staying a rigid plate.
///
/// The bend is the sum of a fixed [amount], a part that follows the tilt
/// ([followTilt]) and a value from your own [animation]:
///
/// ```dart
/// TiltShineCard(
///   bend: const BendConfig(followTilt: 0.6),
///   child: MyCustomCard(),
/// )
/// ```
///
/// A card that is not bent at the moment is drawn exactly as one without a
/// [BendConfig]. While it is bent, an image of the card, taken again each
/// time its content changes, is drawn on a curved surface.
///
/// A card with an `edge` is rigid; its [BendConfig] is ignored.
@immutable
class BendConfig {
  /// Creates a bend configuration.
  const BendConfig({
    this.amount = 0,
    this.angle = 0,
    this.followTilt = 0,
    this.animation,
    this.maxAngle = 50,
    this.shading = 0.5,
  }) : assert(amount >= -1 && amount <= 1),
       assert(followTilt >= -1 && followTilt <= 1),
       assert(maxAngle > 0 && maxAngle <= 90),
       assert(shading >= 0 && shading <= 1);

  /// How far the card is bent when it is flat to the viewer, from -1 to 1.
  ///
  /// Positive values curl two opposite sides toward the viewer, negative
  /// values curl them away, so that the middle bulges.
  final double amount;

  /// The direction along which the card curls, in degrees. With `0` the left
  /// and right sides curl, with `90` the top and bottom. In between, the
  /// curl runs diagonally and lifts two corners: `45` the top left and
  /// bottom right ones, `-45` the other two.
  final double angle;

  /// How far the card flexes as it is tilted or spun along [angle], from -1
  /// to 1. This much is added to [amount] at full tilt, or when the card has
  /// spun a quarter turn; a card at rest does not flex.
  final double followTilt;

  /// An optional value added to [amount], for example an
  /// [AnimationController] or a [ValueNotifier]. The card repaints when it
  /// changes, without rebuilding.
  ///
  /// It is yours: the card does not dispose it, and does not hold it still
  /// while frozen or when motion should be reduced.
  final ValueListenable<double>? animation;

  /// How far the two sides turn out of the card's plane at a bend of 1, in
  /// degrees.
  final double maxAngle;

  /// How strongly the light brings out the curve, from 0 (not at all) to 1.
  final double shading;

  /// The bend for a card at [frame], from -1 to 1.
  double amountFor(TiltFrame frame) {
    var bend = amount;
    if (followTilt != 0) {
      final radians = angle * math.pi / 180;
      final turn = frame.turn;
      final along = turn.dx * math.cos(radians) + turn.dy * math.sin(radians);
      bend += followTilt * math.min(1, along.abs());
    }
    final value = animation?.value ?? 0;
    if (value.isFinite) bend += value;
    return bend.clamp(-1.0, 1.0);
  }

  /// Returns a copy with the given fields replaced.
  ///
  /// [clearAnimation] resets [animation] to `null` and wins over it.
  BendConfig copyWith({
    double? amount,
    double? angle,
    double? followTilt,
    ValueListenable<double>? animation,
    bool clearAnimation = false,
    double? maxAngle,
    double? shading,
  }) => BendConfig(
    amount: amount ?? this.amount,
    angle: angle ?? this.angle,
    followTilt: followTilt ?? this.followTilt,
    animation: clearAnimation ? null : animation ?? this.animation,
    maxAngle: maxAngle ?? this.maxAngle,
    shading: shading ?? this.shading,
  );

  @override
  bool operator ==(Object other) =>
      other is BendConfig &&
      other.amount == amount &&
      other.angle == angle &&
      other.followTilt == followTilt &&
      other.animation == animation &&
      other.maxAngle == maxAngle &&
      other.shading == shading;

  @override
  int get hashCode =>
      Object.hash(amount, angle, followTilt, animation, maxAngle, shading);
}
