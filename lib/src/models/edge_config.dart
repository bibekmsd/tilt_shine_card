import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Gives a card thickness: a solid edge between its front and back faces,
/// like the side of a real card, coin or tile.
///
/// The edge is seen as the card tilts and spins, and edge-on it shows as a
/// strip [thickness] pixels wide. It follows the card's `borderRadius`.
///
/// ```dart
/// TiltShineCard(
///   edge: const EdgeConfig(thickness: 8, color: Color(0xFFC9A227)),
///   child: MyCustomCard(),
/// )
/// ```
@immutable
class EdgeConfig {
  /// Creates an edge configuration.
  const EdgeConfig({
    this.thickness = 6,
    this.color = const Color(0xFFD9D9D9),
    this.shading = 0.45,
  }) : assert(thickness >= 0),
       assert(shading >= 0 && shading <= 1);

  /// The distance between the front and back faces, in logical pixels.
  /// `0` draws no edge.
  ///
  /// Values up to about a tenth of the card's shorter side look natural.
  final double thickness;

  /// The colour of the edge, as seen where light hits it fully.
  final Color color;

  /// How much darker the sides turned away from the light get, from 0 (one
  /// flat colour) to 1. The light comes from the top left, in front of the
  /// card.
  final double shading;

  @override
  bool operator ==(Object other) =>
      other is EdgeConfig &&
      other.thickness == thickness &&
      other.color == color &&
      other.shading == shading;

  @override
  int get hashCode => Object.hash(thickness, color, shading);
}
