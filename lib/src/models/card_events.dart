import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A side of a card.
enum CardSide {
  /// The side showing `TiltShineCard.child`.
  front,

  /// The side showing `TiltShineCard.back`, or the front again without one.
  back,
}

/// A vibration or click played by [CardHaptics].
enum HapticType {
  /// Nothing.
  none,

  /// A light tick, as when moving through a picker.
  selection,

  /// A light impact.
  light,

  /// A medium impact.
  medium,

  /// A heavy impact.
  heavy;

  /// Plays the feedback. Does nothing on devices without it.
  Future<void> play() => switch (this) {
    none => Future.value(),
    selection => HapticFeedback.selectionClick(),
    light => HapticFeedback.lightImpact(),
    medium => HapticFeedback.mediumImpact(),
    heavy => HapticFeedback.heavyImpact(),
  };
}

/// Haptic feedback for a card, given to `TiltShineCard.haptics`.
///
/// It is played for movement by the user or the controller, not for a
/// `TiltAnimation`, so a card that turns by itself does not keep buzzing.
@immutable
class CardHaptics {
  /// Creates a haptics configuration.
  const CardHaptics({
    this.onFlip = HapticType.selection,
    this.onSettle = HapticType.light,
  });

  /// Played each time the card turns past its edge to its other side.
  final HapticType onFlip;

  /// Played when the card comes to rest after a spin or flip.
  final HapticType onSettle;

  @override
  bool operator ==(Object other) =>
      other is CardHaptics &&
      other.onFlip == onFlip &&
      other.onSettle == onSettle;

  @override
  int get hashCode => Object.hash(onFlip, onSettle);
}
