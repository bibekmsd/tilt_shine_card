import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../utils/tilt_math.dart';

/// A snapshot of a card's tilt, handed to effects and descendants.
@immutable
class TiltFrame {
  /// Creates a tilt snapshot.
  const TiltFrame({
    this.tilt = Offset.zero,
    this.presence = 0,
    this.maxAngle = 0,
    this.spin = 0,
  });

  /// A flat card that is not being interacted with.
  static const TiltFrame zero = TiltFrame();

  /// Current tilt. Each component ranges from -1 to 1; `(1, 0)` means the
  /// pointer is at the right edge.
  final Offset tilt;

  /// How "active" the card is, from 0 (idle) to 1 (pointer on the card).
  /// Animates smoothly in and out.
  final double presence;

  /// The card's maximum angle in degrees.
  final double maxAngle;

  /// How far the card has been spun around its vertical axis, in degrees.
  /// Not wrapped: two full turns is 720.
  final double spin;

  /// Whether the back face is currently facing the viewer, counting both the
  /// [spin] and the [tilt].
  bool get showsBack => TiltMath.showsBack(spin + angleY);

  /// Where light hits the card, combining [tilt] with the [spin], so
  /// reflections sweep across the surface as the card turns. Each component
  /// ranges from -1 to 1.
  Offset get light {
    if (spin == 0) return tilt;
    final s = math.sin(spin * math.pi / 180);
    return Offset((tilt.dx + s).clamp(-1.0, 1.0), tilt.dy);
  }

  /// How far the card is from flat, from 0 to 1.
  double get strength => TiltMath.strength(tilt);

  /// Rotation around the horizontal axis, in degrees.
  double get angleX => -tilt.dy * maxAngle;

  /// Rotation around the vertical axis, in degrees.
  double get angleY => tilt.dx * maxAngle;

  @override
  bool operator ==(Object other) =>
      other is TiltFrame &&
      other.tilt == tilt &&
      other.presence == presence &&
      other.maxAngle == maxAngle &&
      other.spin == spin;

  @override
  int get hashCode => Object.hash(tilt, presence, maxAngle, spin);

  @override
  String toString() =>
      'TiltFrame(tilt: $tilt, presence: ${presence.toStringAsFixed(2)}, '
      'spin: ${spin.toStringAsFixed(1)})';
}

/// Exposes the enclosing card's [TiltFrame] to its descendants.
///
/// [TiltShineCard] inserts one of these above its child. Widgets such as
/// [TiltParallax] and [TiltShine] read it, and your own widgets can too:
///
/// ```dart
/// final frame = TiltScope.of(context);
/// ```
class TiltScope extends InheritedWidget {
  /// Creates a scope. Usually created by [TiltShineCard] for you.
  const TiltScope({super.key, required this.frame, required super.child});

  /// The current tilt.
  final TiltFrame frame;

  /// The nearest card's tilt, or [TiltFrame.zero] if there is none.
  /// Registers [context] to rebuild when the tilt changes.
  static TiltFrame of(BuildContext context) =>
      maybeOf(context) ?? TiltFrame.zero;

  /// The nearest card's tilt, or `null` if there is none.
  static TiltFrame? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TiltScope>()?.frame;

  @override
  bool updateShouldNotify(TiltScope oldWidget) => oldWidget.frame != frame;
}
