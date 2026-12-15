import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';

/// Lets the user spin a card around its vertical axis by swiping sideways.
///
/// The card follows the finger or mouse while dragging, keeps spinning with
/// momentum after a fling, and settles facing the front or the back.
@immutable
class SpinConfig {
  /// Creates a spin configuration.
  const SpinConfig({
    this.sensitivity = 0.5,
    this.momentum = 0.35,
    this.snapToFace = true,
    this.spring = const SpringDescription(mass: 1, stiffness: 120, damping: 16),
    this.friction = 0.08,
  }) : assert(sensitivity > 0),
       assert(momentum >= 0),
       assert(friction > 0 && friction < 1);

  /// Degrees of rotation per logical pixel dragged.
  final double sensitivity;

  /// How far a fling carries the card before it settles on a face, in
  /// seconds of release velocity. `0` settles on the face nearest to where
  /// the finger lifts; larger values let fast flings spin several turns.
  /// Used when [snapToFace] is set.
  final double momentum;

  /// Whether the card settles exactly on its front or back (multiples of
  /// 180°). When `false` it glides to a stop at any angle.
  final bool snapToFace;

  /// The spring used to settle on a face when [snapToFace] is set.
  final SpringDescription spring;

  /// Fraction of velocity kept after one second when [snapToFace] is off.
  final double friction;

  /// Returns a copy with the given fields replaced.
  SpinConfig copyWith({
    double? sensitivity,
    double? momentum,
    bool? snapToFace,
    SpringDescription? spring,
    double? friction,
  }) {
    return SpinConfig(
      sensitivity: sensitivity ?? this.sensitivity,
      momentum: momentum ?? this.momentum,
      snapToFace: snapToFace ?? this.snapToFace,
      spring: spring ?? this.spring,
      friction: friction ?? this.friction,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SpinConfig &&
      other.sensitivity == sensitivity &&
      other.momentum == momentum &&
      other.snapToFace == snapToFace &&
      other.spring.mass == spring.mass &&
      other.spring.stiffness == spring.stiffness &&
      other.spring.damping == spring.damping &&
      other.friction == friction;

  @override
  int get hashCode => Object.hash(
    sensitivity,
    momentum,
    snapToFace,
    spring.mass,
    spring.stiffness,
    spring.damping,
    friction,
  );
}
