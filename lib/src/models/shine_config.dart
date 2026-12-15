import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The kind of light effect painted over a card.
enum ShineType {
  /// No light effect.
  none,

  /// A soft spot of light that follows the pointer.
  glare,

  /// A bright reflective band that sweeps across the surface, like brushed
  /// silver or gold.
  metallic,

  /// Iridescent rainbow foil. Uses a GLSL fragment shader when available and
  /// falls back to gradients elsewhere.
  holographic,
}

/// Describes the light effect painted over a [TiltShineCard] or [TiltShine].
@immutable
class ShineConfig {
  /// Creates a shine configuration.
  const ShineConfig({
    this.type = ShineType.glare,
    this.intensity = 0.4,
    this.colors,
    this.blendMode,
    this.size = 0.8,
    this.stripeWidth = 0.35,
    this.useShader = true,
    this.alwaysVisible = false,
  }) : assert(intensity >= 0 && intensity <= 1),
       assert(size > 0),
       assert(stripeWidth > 0);

  /// A white glare that follows the pointer.
  ShineConfig.glare({
    double intensity = 0.4,
    Color color = const Color(0xFFFFFFFF),
    double size = 0.8,
    bool alwaysVisible = false,
  }) : this(
         type: ShineType.glare,
         intensity: intensity,
         colors: [color],
         size: size,
         alwaysVisible: alwaysVisible,
       );

  /// Silver metallic sheen.
  const ShineConfig.silver({double intensity = 0.55, bool alwaysVisible = true})
    : this(
        type: ShineType.metallic,
        intensity: intensity,
        colors: silverColors,
        alwaysVisible: alwaysVisible,
      );

  /// Gold metallic sheen.
  const ShineConfig.gold({double intensity = 0.6, bool alwaysVisible = true})
    : this(
        type: ShineType.metallic,
        intensity: intensity,
        colors: goldColors,
        alwaysVisible: alwaysVisible,
      );

  /// Rainbow holographic foil.
  const ShineConfig.holographic({
    double intensity = 0.5,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.holographic,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Disables the light effect.
  static const ShineConfig none = ShineConfig(type: ShineType.none);

  /// Default colours of [ShineType.metallic].
  static const List<Color> silverColors = [
    Color(0xFFFFFFFF),
    Color(0xFFCFD8DC),
    Color(0xFF90A4AE),
  ];

  /// Gold palette for [ShineType.metallic].
  static const List<Color> goldColors = [
    Color(0xFFFFF8E1),
    Color(0xFFFFD54F),
    Color(0xFFB8860B),
  ];

  /// Default colours of [ShineType.holographic].
  static const List<Color> holographicColors = [
    Color(0xFF00E5FF),
    Color(0xFFD500F9),
    Color(0xFFFFEA00),
    Color(0xFF00E676),
  ];

  /// The effect to paint.
  final ShineType type;

  /// Peak opacity of the effect, from `0` to `1`.
  final double intensity;

  /// Colours used by the effect. `null` or empty uses the effect's defaults.
  /// The holographic shader uses at most the first four colours.
  final List<Color>? colors;

  /// How the light is composited onto the content. `null` uses a sensible
  /// default per [type]. Inside a [TiltShine] the default is always
  /// [BlendMode.srcATop], which keeps the light inside the child's opaque
  /// pixels.
  final BlendMode? blendMode;

  /// Radius of the glare as a fraction of the card's shortest side.
  final double size;

  /// Width of each metallic or holographic band, as a fraction of the card.
  final double stripeWidth;

  /// Whether [ShineType.holographic] may use the bundled fragment shader.
  final bool useShader;

  /// When `false`, the effect fades in only while the card is tilted or
  /// touched. When `true`, it is always visible and only moves with the tilt.
  final bool alwaysVisible;

  /// The colours to paint with, falling back to the defaults of [type].
  List<Color> get effectiveColors {
    final c = colors;
    if (c != null && c.isNotEmpty) return c;
    switch (type) {
      case ShineType.none:
      case ShineType.glare:
        return const [Color(0xFFFFFFFF)];
      case ShineType.metallic:
        return silverColors;
      case ShineType.holographic:
        return holographicColors;
    }
  }

  /// The blend mode used on a whole card.
  BlendMode get effectiveBlendMode {
    if (blendMode != null) return blendMode!;
    switch (type) {
      case ShineType.none:
      case ShineType.glare:
        return BlendMode.srcATop;
      case ShineType.metallic:
        return BlendMode.screen;
      case ShineType.holographic:
        return BlendMode.overlay;
    }
  }

  /// Returns a copy with the given fields replaced.
  ShineConfig copyWith({
    ShineType? type,
    double? intensity,
    List<Color>? colors,
    BlendMode? blendMode,
    double? size,
    double? stripeWidth,
    bool? useShader,
    bool? alwaysVisible,
  }) {
    return ShineConfig(
      type: type ?? this.type,
      intensity: intensity ?? this.intensity,
      colors: colors ?? this.colors,
      blendMode: blendMode ?? this.blendMode,
      size: size ?? this.size,
      stripeWidth: stripeWidth ?? this.stripeWidth,
      useShader: useShader ?? this.useShader,
      alwaysVisible: alwaysVisible ?? this.alwaysVisible,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShineConfig &&
      other.type == type &&
      other.intensity == intensity &&
      listEquals(other.colors, colors) &&
      other.blendMode == blendMode &&
      other.size == size &&
      other.stripeWidth == stripeWidth &&
      other.useShader == useShader &&
      other.alwaysVisible == alwaysVisible;

  @override
  int get hashCode => Object.hash(
    type,
    intensity,
    colors == null ? null : Object.hashAll(colors!),
    blendMode,
    size,
    stripeWidth,
    useShader,
    alwaysVisible,
  );
}
