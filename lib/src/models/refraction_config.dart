import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Makes a card a plate of clear glass: what is behind the card shows
/// through it, bent by the rounded border and displaced as the card tilts.
///
/// The card's content is drawn on the glass, so give it a transparent or
/// translucent background:
///
/// ```dart
/// TiltShineCard(
///   refraction: const RefractionConfig(blur: 2),
///   child: const Center(child: Text('Glass')),
/// )
/// ```
///
/// The bending needs Flutter's Impeller renderer, the default on iOS and
/// Android. Elsewhere, such as on the web, the card falls back to frosted
/// glass: a blurred background with the same [tint] and [rim]. So does a
/// card with a low `quality`, one that is fading, and one inside a widget
/// that paints it into a buffer of its own, such as an `Opacity`.
///
/// Glass is stiff: a card with a [RefractionConfig] ignores its `bend`.
@immutable
class RefractionConfig {
  /// Creates a refraction configuration.
  const RefractionConfig({
    this.thickness = 24,
    this.bevel = 24,
    this.blur = 0,
    this.tint = const Color(0x14FFFFFF),
    this.dispersion = 0.2,
    this.rim = 0.6,
    this.useShader = true,
  }) : assert(thickness >= 0),
       assert(bevel > 0),
       assert(blur >= 0),
       assert(dispersion >= 0 && dispersion <= 1),
       assert(rim >= 0 && rim <= 1);

  /// How thick the glass is, in logical pixels. Thicker glass displaces the
  /// background further: by about this much right at the border, and by up
  /// to half of it everywhere as the card tilts.
  ///
  /// This is only how the glass bends light. Use the card's `edge` to show
  /// a side.
  final double thickness;

  /// The width of the rounded border in which the background is bent, in
  /// logical pixels. At most half the card's shorter side is used.
  final double bevel;

  /// How much the background is blurred, as the sigma of a Gaussian blur in
  /// logical pixels. `0` is clear glass.
  ///
  /// Where the background cannot be bent, at least [fallbackBlur] is used,
  /// so that the card still reads as glass.
  final double blur;

  /// The least [blur] where the background cannot be bent.
  static const double fallbackBlur = 3;

  /// A colour laid over the background. Its alpha sets how strong it is.
  final Color tint;

  /// How far the border splits the background into colours, from 0 to 1.
  final double dispersion;

  /// The strength of the light caught by the border, from 0 to 1. It moves
  /// with the card's light.
  final double rim;

  /// Whether to bend the background where that is supported. `false` always
  /// uses the frosted fallback, which is cheaper.
  final bool useShader;

  /// Returns a copy with the given fields replaced.
  RefractionConfig copyWith({
    double? thickness,
    double? bevel,
    double? blur,
    Color? tint,
    double? dispersion,
    double? rim,
    bool? useShader,
  }) => RefractionConfig(
    thickness: thickness ?? this.thickness,
    bevel: bevel ?? this.bevel,
    blur: blur ?? this.blur,
    tint: tint ?? this.tint,
    dispersion: dispersion ?? this.dispersion,
    rim: rim ?? this.rim,
    useShader: useShader ?? this.useShader,
  );

  @override
  bool operator ==(Object other) =>
      other is RefractionConfig &&
      other.thickness == thickness &&
      other.bevel == bevel &&
      other.blur == blur &&
      other.tint == tint &&
      other.dispersion == dispersion &&
      other.rim == rim &&
      other.useShader == useShader;

  @override
  int get hashCode =>
      Object.hash(thickness, bevel, blur, tint, dispersion, rim, useShader);
}
