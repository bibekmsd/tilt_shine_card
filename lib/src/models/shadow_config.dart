import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A drop shadow that shifts opposite to the tilt, as if lit from the front.
@immutable
class ShadowConfig {
  /// Creates a shadow configuration.
  const ShadowConfig({
    this.color = const Color(0x59000000),
    this.blurRadius = 28,
    this.spreadRadius = -4,
    this.offset = const Offset(0, 14),
    this.maxShift = 14,
  });

  /// Shadow colour.
  final Color color;

  /// Shadow blur.
  final double blurRadius;

  /// Shadow spread.
  final double spreadRadius;

  /// Offset of the shadow when the card is flat.
  final Offset offset;

  /// How far the shadow moves, in logical pixels, at full tilt.
  final double maxShift;

  /// The shadow for a card at [tilt], where each axis ranges from -1 to 1.
  /// A light that is off centre adds its position to the tilt.
  BoxShadow toBoxShadow(Offset tilt) => BoxShadow(
    color: color,
    blurRadius: blurRadius,
    spreadRadius: spreadRadius,
    offset: offset - tilt * maxShift,
  );

  @override
  bool operator ==(Object other) =>
      other is ShadowConfig &&
      other.color == color &&
      other.blurRadius == blurRadius &&
      other.spreadRadius == spreadRadius &&
      other.offset == offset &&
      other.maxShift == maxShift;

  @override
  int get hashCode =>
      Object.hash(color, blurRadius, spreadRadius, offset, maxShift);
}
