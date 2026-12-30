import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The surface of a card's edge.
enum EdgeTexture {
  /// Plain.
  smooth,

  /// Fine lines along the edge, like brushed metal or a stack of paper.
  brushed,

  /// Grooves across the edge, like the rim of a coin.
  ridged,
}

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
    this.bevel = 0,
    this.highlight = 0,
    this.texture = EdgeTexture.smooth,
  }) : assert(thickness >= 0),
       assert(shading >= 0 && shading <= 1),
       assert(bevel >= 0),
       assert(highlight >= 0 && highlight <= 1);

  /// The distance between the front and back faces, in logical pixels.
  /// `0` draws no edge.
  ///
  /// Values up to about a tenth of the card's shorter side look natural.
  final double thickness;

  /// The colour of the edge, as seen where light hits it fully.
  final Color color;

  /// How much darker the sides turned away from the light get, from 0 (one
  /// flat colour) to 1. The light comes from the top left, in front of the
  /// card, unless the card has a `light`.
  final double shading;

  /// The radius, in logical pixels, by which the rims between the edge and
  /// the faces are rounded off. At most half the [thickness] is used.
  ///
  /// The bevel is cut from the faces, so it covers this much of the border
  /// of the card's content.
  final double bevel;

  /// How strongly the parts of the edge that mirror the light toward the
  /// viewer glint, from 0 to 1. Shows best on a [bevel].
  final double highlight;

  /// The surface of the edge.
  final EdgeTexture texture;

  /// The [bevel] that fits the [thickness].
  double get effectiveBevel => bevel < thickness / 2 ? bevel : thickness / 2;

  /// Returns a copy with the given fields replaced.
  EdgeConfig copyWith({
    double? thickness,
    Color? color,
    double? shading,
    double? bevel,
    double? highlight,
    EdgeTexture? texture,
  }) => EdgeConfig(
    thickness: thickness ?? this.thickness,
    color: color ?? this.color,
    shading: shading ?? this.shading,
    bevel: bevel ?? this.bevel,
    highlight: highlight ?? this.highlight,
    texture: texture ?? this.texture,
  );

  @override
  bool operator ==(Object other) =>
      other is EdgeConfig &&
      other.thickness == thickness &&
      other.color == color &&
      other.shading == shading &&
      other.bevel == bevel &&
      other.highlight == highlight &&
      other.texture == texture;

  @override
  int get hashCode =>
      Object.hash(thickness, color, shading, bevel, highlight, texture);
}
