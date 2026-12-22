import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../effects/shine_effect.dart';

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

  /// A glowing nebula with twinkling starbursts that slide apart as the card
  /// tilts. Uses a GLSL fragment shader when available and falls back to a
  /// radial glow elsewhere.
  cosmos,

  /// Galaxy foil: a smooth holographic sweep under dense glitter whose
  /// flakes flash at different angles. Uses a GLSL fragment shader when
  /// available and falls back to a gradient sweep elsewhere.
  galaxy,

  /// Etched metal: fine ridges that split the light into colour, with crisp
  /// highlight lines that move with the angle. Uses a GLSL fragment shader
  /// when available and falls back to a band of highlight lines elsewhere.
  etched,

  /// Your own [ShineEffect], created by [ShineConfig.effect]. See
  /// [ShineConfig.custom].
  custom,
}

/// Describes the light effect painted over a `TiltShineCard` or `TiltShine`.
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
    this.effect,
  }) : assert(intensity >= 0 && intensity <= 1),
       assert(size > 0),
       assert(stripeWidth > 0),
       assert(
         (type == ShineType.custom) == (effect != null),
         'Give an effect exactly when type is ShineType.custom.',
       );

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

  /// Cosmic nebula with twinkling starbursts.
  ///
  /// Uses the bundled `shaders/cosmos.frag` and the first four [colors]
  /// (default [cosmosColors]). With `useShader: false`, or where fragment
  /// shaders are unavailable, a radial glow in the same colours is used.
  const ShineConfig.cosmos({
    double intensity = 0.55,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.cosmos,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Galaxy foil: a holographic sweep under dense glitter.
  ///
  /// Uses the bundled `shaders/galaxy.frag` and the first four [colors]
  /// (default [galaxyColors]). With `useShader: false`, or where fragment
  /// shaders are unavailable, a gradient sweep in the same colours is used.
  const ShineConfig.galaxy({
    double intensity = 0.5,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.galaxy,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Etched metal with fine diffraction ridges and crisp highlight lines.
  ///
  /// Uses the bundled `shaders/etched.frag` and the first four [colors]
  /// (default [etchedColors]: the first is the highlight, the others tint
  /// the diffraction). With `useShader: false`, or where fragment shaders
  /// are unavailable, a band of highlight lines is used.
  const ShineConfig.etched({
    double intensity = 0.6,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.etched,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Paints your own [ShineEffect].
  ///
  /// [effect] creates the effect. Each card or `TiltShine` calls it once,
  /// owns the result and disposes it, so a config can be shared by many
  /// cards. Pass a constructor or a static function, not a closure created
  /// in `build`: configs are compared with `==`, and a new closure is a
  /// different factory, which makes the card replace its effect.
  ///
  /// ```dart
  /// const ShineConfig.custom(ScanlineEffect.new, intensity: 0.6)
  /// ```
  ///
  /// The other fields are handed to [ShineEffect.createShader]; the effect
  /// decides which ones it uses.
  const ShineConfig.custom(
    ShineEffect Function() effect, {
    double intensity = 0.4,
    List<Color>? colors,
    BlendMode? blendMode,
    double size = 0.8,
    double stripeWidth = 0.35,
    bool alwaysVisible = false,
  }) : this(
         type: ShineType.custom,
         effect: effect,
         intensity: intensity,
         colors: colors,
         blendMode: blendMode,
         size: size,
         stripeWidth: stripeWidth,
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

  /// Default colours of [ShineType.cosmos].
  static const List<Color> cosmosColors = [
    Color(0xFF7C4DFF),
    Color(0xFF2979FF),
    Color(0xFFE040FB),
    Color(0xFF18FFFF),
  ];

  /// Default colours of [ShineType.galaxy].
  static const List<Color> galaxyColors = [
    Color(0xFF64FFDA),
    Color(0xFF448AFF),
    Color(0xFFEA80FC),
    Color(0xFFFFD740),
  ];

  /// Default colours of [ShineType.etched].
  static const List<Color> etchedColors = [
    Color(0xFFFFFFFF),
    Color(0xFF80DEEA),
    Color(0xFFF48FB1),
    Color(0xFFFFE082),
  ];

  /// The effect to paint.
  final ShineType type;

  /// Peak opacity of the effect, from `0` to `1`.
  final double intensity;

  /// Colours used by the effect. `null` or empty uses the effect's defaults.
  /// The shader effects use at most the first four colours.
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

  /// Whether the shader effects ([ShineType.holographic], [ShineType.cosmos],
  /// [ShineType.galaxy] and [ShineType.etched]) may use their bundled
  /// fragment shaders. When `false`, they use their gradient fallbacks.
  final bool useShader;

  /// When `false`, the effect fades in only while the card is tilted or
  /// touched. When `true`, it is always visible and only moves with the tilt.
  final bool alwaysVisible;

  /// Creates the effect for [ShineType.custom]; `null` for every other type.
  /// See [ShineConfig.custom].
  final ShineEffect Function()? effect;

  /// The colours to paint with, falling back to the defaults of [type].
  List<Color> get effectiveColors {
    final c = colors;
    if (c != null && c.isNotEmpty) return c;
    switch (type) {
      case ShineType.none:
      case ShineType.glare:
      case ShineType.custom:
        return const [Color(0xFFFFFFFF)];
      case ShineType.metallic:
        return silverColors;
      case ShineType.holographic:
        return holographicColors;
      case ShineType.cosmos:
        return cosmosColors;
      case ShineType.galaxy:
        return galaxyColors;
      case ShineType.etched:
        return etchedColors;
    }
  }

  /// The blend mode used on a whole card.
  BlendMode get effectiveBlendMode {
    if (blendMode != null) return blendMode!;
    switch (type) {
      case ShineType.none:
      case ShineType.glare:
      case ShineType.custom:
        return BlendMode.srcATop;
      case ShineType.metallic:
      case ShineType.cosmos:
      case ShineType.galaxy:
      case ShineType.etched:
        return BlendMode.screen;
      case ShineType.holographic:
        return BlendMode.overlay;
    }
  }

  /// Returns a copy with the given fields replaced.
  ///
  /// [clearColors] and [clearBlendMode] reset those fields to `null`, so the
  /// defaults of [type] apply again; they win over [colors] and [blendMode].
  ///
  /// Giving an [effect] without a [type] makes the copy [ShineType.custom].
  /// Changing [type] to anything else drops the effect.
  ShineConfig copyWith({
    ShineType? type,
    double? intensity,
    List<Color>? colors,
    bool clearColors = false,
    BlendMode? blendMode,
    bool clearBlendMode = false,
    double? size,
    double? stripeWidth,
    bool? useShader,
    bool? alwaysVisible,
    ShineEffect Function()? effect,
  }) {
    final newType = type ?? (effect != null ? ShineType.custom : this.type);
    return ShineConfig(
      type: newType,
      intensity: intensity ?? this.intensity,
      colors: clearColors ? null : (colors ?? this.colors),
      blendMode: clearBlendMode ? null : (blendMode ?? this.blendMode),
      size: size ?? this.size,
      stripeWidth: stripeWidth ?? this.stripeWidth,
      useShader: useShader ?? this.useShader,
      alwaysVisible: alwaysVisible ?? this.alwaysVisible,
      effect: newType == ShineType.custom ? (effect ?? this.effect) : null,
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
      other.alwaysVisible == alwaysVisible &&
      other.effect == effect;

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
    effect,
  );
}
