import 'package:flutter/foundation.dart';

/// Lets the user turn a focused card with the arrow keys.
///
/// ```dart
/// TiltShineCard(
///   focusable: true,
///   keyboardRotation: const KeyboardRotation(),
///   child: MyCustomCard(),
/// )
/// ```
///
/// | Key | Without a `SpinConfig` | With a `SpinConfig` |
/// | --- | --- | --- |
/// | Arrows | Tilt the card by [tiltStep] | Along the `SpinConfig.direction`, spin it by [spinStep]; the others tilt it |
/// | Escape, Home | Back to its front, flat | The same |
///
/// A tilt lifts the side the arrow points to, as a pointer there does, and a
/// spin goes the way a swipe in the arrow's direction does. Holding a key
/// down repeats it. The card stays where the keys left it until Escape or
/// Home is pressed or it loses focus; it then moves to rest as after a
/// touch, if `TiltConfig.resetOnRelease` and `SpinConfig.snapToFace` say so.
///
/// Keys the card has no use for are left to the rest of the app: arrows
/// across a locked `TiltConfig.axis`, Escape and Home while the card is at
/// rest, all keys while it is frozen or something inside it has the focus,
/// and those pressed together with Control, Alt or Command.
///
/// Screen readers get the same movements as custom actions, named by the
/// labels here.
@immutable
class KeyboardRotation {
  /// Creates a keyboard configuration.
  const KeyboardRotation({
    this.tiltStep = 0.25,
    this.spinStep = 30,
    this.duration = const Duration(milliseconds: 160),
    this.leftLabel = 'Turn left',
    this.rightLabel = 'Turn right',
    this.upLabel = 'Turn up',
    this.downLabel = 'Turn down',
    this.resetLabel = 'Show front',
  }) : assert(tiltStep > 0 && tiltStep <= 1),
       assert(spinStep > 0);

  /// How far one key press tilts the card, where `1` is the card's
  /// `TiltConfig.maxAngle`.
  final double tiltStep;

  /// How far one key press spins the card, in degrees.
  final double spinStep;

  /// How long one step takes. Steps are instant when motion should be
  /// reduced.
  final Duration duration;

  /// The name of the accessibility action that does what the left arrow
  /// key does. Translate it, like the others, for your app's languages.
  final String leftLabel;

  /// The name of the action for the right arrow key.
  final String rightLabel;

  /// The name of the action for the up arrow key.
  final String upLabel;

  /// The name of the action for the down arrow key.
  final String downLabel;

  /// The name of the action for the Escape key.
  final String resetLabel;

  /// Returns a copy with the given fields replaced.
  KeyboardRotation copyWith({
    double? tiltStep,
    double? spinStep,
    Duration? duration,
    String? leftLabel,
    String? rightLabel,
    String? upLabel,
    String? downLabel,
    String? resetLabel,
  }) => KeyboardRotation(
    tiltStep: tiltStep ?? this.tiltStep,
    spinStep: spinStep ?? this.spinStep,
    duration: duration ?? this.duration,
    leftLabel: leftLabel ?? this.leftLabel,
    rightLabel: rightLabel ?? this.rightLabel,
    upLabel: upLabel ?? this.upLabel,
    downLabel: downLabel ?? this.downLabel,
    resetLabel: resetLabel ?? this.resetLabel,
  );

  @override
  bool operator ==(Object other) =>
      other is KeyboardRotation &&
      other.tiltStep == tiltStep &&
      other.spinStep == spinStep &&
      other.duration == duration &&
      other.leftLabel == leftLabel &&
      other.rightLabel == rightLabel &&
      other.upLabel == upLabel &&
      other.downLabel == downLabel &&
      other.resetLabel == resetLabel;

  @override
  int get hashCode => Object.hash(
    tiltStep,
    spinStep,
    duration,
    leftLabel,
    rightLabel,
    upLabel,
    downLabel,
    resetLabel,
  );
}
