import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The pattern of `ShineConfig.securityHologram`: fine guilloche lines and a
/// seal, with artwork that shows only while the card is held at a certain
/// angle.
///
/// ```dart
/// ShineConfig.securityHologram(
///   hologram: SecurityHologram(
///     artwork: AssetImage('assets/crest_mask.png'),
///     revealAt: Offset(0.7, 0),   // tilted to the right
///   ),
/// )
/// ```
@immutable
class SecurityHologram {
  /// Creates a security hologram.
  const SecurityHologram({
    this.artwork,
    this.sealAlignment = Alignment.center,
    this.sealSize = 0.62,
    this.revealAt = const Offset(0.65, -0.35),
    this.revealRange = 0.5,
    this.lineSpacing = 7,
  }) : assert(sealSize >= 0),
       assert(revealRange > 0),
       assert(lineSpacing > 0);

  /// The hidden artwork: white shows, black and transparent pixels stay
  /// hidden. It is fitted into the seal. `null` hides a shield with a check
  /// mark.
  final ImageProvider? artwork;

  /// Where the seal is on the card.
  final Alignment sealAlignment;

  /// The diameter of the seal, as a fraction of the card's shorter side.
  /// `0` leaves out the seal and the hidden artwork.
  final double sealSize;

  /// The tilt at which the hidden artwork shows, on the scale of
  /// `TiltFrame.light`: each axis from -1 to 1, as the pointer position.
  final Offset revealAt;

  /// How far from [revealAt] the artwork fades out completely. The largest
  /// tilt is 1 on each axis, so `0.5` is about a quarter of the way across.
  final double revealRange;

  /// The distance between the guilloche lines, in logical pixels.
  final double lineSpacing;

  /// How visible the hidden artwork is while the light is at [light], from
  /// 0 to 1.
  double revealed(Offset light) {
    final t = ((light - revealAt).distance / revealRange - 0.45) / 0.55;
    final x = 1 - t.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  @override
  bool operator ==(Object other) =>
      other is SecurityHologram &&
      other.artwork == artwork &&
      other.sealAlignment == sealAlignment &&
      other.sealSize == sealSize &&
      other.revealAt == revealAt &&
      other.revealRange == revealRange &&
      other.lineSpacing == lineSpacing;

  @override
  int get hashCode => Object.hash(
    artwork,
    sealAlignment,
    sealSize,
    revealAt,
    revealRange,
    lineSpacing,
  );
}
