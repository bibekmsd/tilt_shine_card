import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../effects/environment_effect.dart';
import '../effects/material_effects.dart';
import '../effects/security_hologram_effect.dart';
import '../effects/shine_effect.dart';
import 'environment_map.dart';
import 'material_maps.dart';
import 'security_hologram.dart';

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

  /// An effect created by [ShineConfig.effect]: your own (see
  /// [ShineConfig.custom]) or one of the materials, such as
  /// [ShineConfig.pearlescent]. Also the type of [ShineConfig.layered].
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
    this.maps,
    this.environment,
    this.hologram,
    this.layers,
  }) : assert(intensity >= 0 && intensity <= 1),
       assert(size > 0),
       assert(stripeWidth > 0),
       assert(
         (type == ShineType.custom) == (effect != null || layers != null),
         'Give an effect or layers exactly when type is ShineType.custom.',
       ),
       assert(
         effect == null || layers == null,
         'Give either an effect or layers, not both.',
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

  /// Pearl: milky colours that shift slowly with the angle.
  const ShineConfig.pearlescent({
    double intensity = 0.45,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: PearlescentEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Brushed metal: hairlines that stretch the highlight into a band.
  /// The colours are the highlight, the metal and its shaded side.
  const ShineConfig.brushedMetal({
    double intensity = 0.6,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: BrushedMetalEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Cracked ice: irregular shards of foil that flash one by one.
  const ShineConfig.crackedIce({
    double intensity = 0.6,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: CrackedIceEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Carbon fibre: a woven material that covers the content by [intensity].
  /// The colours are the lit and the shaded side of the threads.
  const ShineConfig.carbonFiber({
    double intensity = 0.85,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: CarbonFiberEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Glass: bright edges and window reflections over clear content. The
  /// edges follow the card's rectangle.
  const ShineConfig.glass({
    double intensity = 0.6,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: GlassEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Embossed foil: a raised ornament that is lit from the light's side.
  /// The colours are the glint, the foil and its shaded side. For relief
  /// from your own artwork, use [ShineConfig.textured].
  const ShineConfig.embossedFoil({
    double intensity = 0.6,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: EmbossedFoilEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Diamond sparkle: cut stones that flash one by one, with a little fire.
  const ShineConfig.diamond({
    double intensity = 0.6,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: DiamondEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Prismatic foil: hard-edged bars that each show a full spectrum.
  const ShineConfig.prismatic({
    double intensity = 0.5,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: PrismaticEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Aurora: curtains of light that wave as the card turns.
  const ShineConfig.aurora({
    double intensity = 0.7,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: AuroraEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Chrome: a mirror of sky, horizon and ground that roll with the tilt.
  /// The colours run from the top of the sky to the bottom of the ground.
  const ShineConfig.chrome({
    double intensity = 0.6,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: ChromeEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Matte metal: a wide, soft highlight with fine grain. The colours are
  /// the highlight, the metal and its shaded side.
  const ShineConfig.matteMetallic({
    double intensity = 0.55,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: MatteMetallicEffect.new,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// A surface made from your own textures: foil, normal, roughness,
  /// metallic and height maps. See [MaterialMaps].
  ///
  /// The [colors] tint the reflections. Where fragment shaders are
  /// unavailable, a gradient in the same colours is used and the maps are
  /// not.
  const ShineConfig.textured(
    MaterialMaps maps, {
    double intensity = 0.9,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: TexturedEffect.new,
         maps: maps,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// A polished surface that reflects its surroundings, which slide past and
  /// bend as the card turns: a built-in studio or sunset, or an image of
  /// your own. See [EnvironmentMap].
  ///
  /// The [colors] paint the built-in surroundings; the first one tints an
  /// image. Where fragment shaders are unavailable, a gradient in the same
  /// colours is used.
  const ShineConfig.environment({
    EnvironmentMap map = const EnvironmentMap.studio(),
    double intensity = 0.7,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: EnvironmentEffect.new,
         environment: map,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// A security hologram: fine guilloche lines and a seal whose colours and
  /// shapes change with the angle, and artwork that shows only at one of
  /// them. See [SecurityHologram].
  ///
  /// Where fragment shaders are unavailable, a gradient in the same colours
  /// is used, and the hidden artwork is not shown at all.
  const ShineConfig.securityHologram({
    SecurityHologram hologram = const SecurityHologram(),
    double intensity = 0.8,
    List<Color>? colors,
    bool useShader = true,
    bool alwaysVisible = true,
  }) : this(
         type: ShineType.custom,
         effect: SecurityHologramEffect.new,
         hologram: hologram,
         intensity: intensity,
         colors: colors,
         useShader: useShader,
         alwaysVisible: alwaysVisible,
       );

  /// Several shines on top of each other, from the bottom up, each with its
  /// own settings and blend mode. [intensity] scales all of them.
  ///
  /// ```dart
  /// ShineConfig.layered([
  ///   const ShineConfig.brushedMetal(),
  ///   const ShineConfig.diamond(intensity: 0.3),
  ///   ShineConfig.glare(alwaysVisible: true),
  /// ])
  /// ```
  ///
  /// Each visible layer costs one more compositing layer, so two or three
  /// are plenty.
  const ShineConfig.layered(List<ShineConfig> layers, {double intensity = 1})
    : this(type: ShineType.custom, layers: layers, intensity: intensity);

  /// Default colours of [ShineConfig.securityHologram].
  static const List<Color> securityHologramColors = [
    Color(0xFF00E5FF),
    Color(0xFF7C4DFF),
    Color(0xFFFF4081),
    Color(0xFFFFD740),
  ];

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

  /// Default colours of [ShineConfig.pearlescent].
  static const List<Color> pearlescentColors = [
    Color(0xFFFFF1F8),
    Color(0xFFB3E5FC),
    Color(0xFFE1BEE7),
    Color(0xFFFFE0B2),
  ];

  /// Default colours of [ShineConfig.brushedMetal].
  static const List<Color> brushedMetalColors = [
    Color(0xFFFFFFFF),
    Color(0xFFB0BEC5),
    Color(0xFF455A64),
  ];

  /// Default colours of [ShineConfig.crackedIce].
  static const List<Color> crackedIceColors = [
    Color(0xFF80D8FF),
    Color(0xFFB388FF),
    Color(0xFF84FFFF),
    Color(0xFFFF80AB),
  ];

  /// Default colours of [ShineConfig.carbonFiber].
  static const List<Color> carbonFiberColors = [
    Color(0xFF9EA7AD),
    Color(0xFF14171A),
  ];

  /// Default colours of [ShineConfig.glass].
  static const List<Color> glassColors = [Color(0xFFFFFFFF), Color(0xFFB3E5FC)];

  /// Default colours of [ShineConfig.embossedFoil].
  static const List<Color> embossedFoilColors = [
    Color(0xFFFFF8E1),
    Color(0xFFE0B04A),
    Color(0xFF6B4A12),
  ];

  /// Default colours of [ShineConfig.diamond].
  static const List<Color> diamondColors = [
    Color(0xFF82B1FF),
    Color(0xFFFF80AB),
    Color(0xFFFFFF8D),
    Color(0xFFA7FFEB),
  ];

  /// Default colours of [ShineConfig.prismatic].
  static const List<Color> prismaticColors = [
    Color(0xFFFF5252),
    Color(0xFFFFEB3B),
    Color(0xFF00E676),
    Color(0xFF2979FF),
  ];

  /// Default colours of [ShineConfig.aurora].
  static const List<Color> auroraColors = [
    Color(0xFF00E676),
    Color(0xFF1DE9B6),
    Color(0xFF2979FF),
    Color(0xFFD500F9),
  ];

  /// Default colours of [ShineConfig.chrome].
  static const List<Color> chromeColors = [
    Color(0xFFFFFFFF),
    Color(0xFF90CAF9),
    Color(0xFF1B2433),
    Color(0xFFCFD8DC),
  ];

  /// Default colours of [ShineConfig.matteMetallic].
  static const List<Color> matteMetallicColors = [
    Color(0xFFFFFFFF),
    Color(0xFFB0BEC5),
    Color(0xFF607D8B),
  ];

  /// Default colours of [ShineConfig.textured].
  static const List<Color> texturedColors = [
    Color(0xFFFFFFFF),
    Color(0xFFFFF3E0),
    Color(0xFFE3F2FD),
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
  /// [ShineType.galaxy], [ShineType.etched] and the materials) may use their
  /// bundled fragment shaders. When `false`, they use their gradient fallbacks.
  final bool useShader;

  /// When `false`, the effect fades in only while the card is tilted or
  /// touched. When `true`, it is always visible and only moves with the tilt.
  final bool alwaysVisible;

  /// Creates the effect for [ShineType.custom]; `null` for every other type
  /// and for [ShineConfig.layered]. See [ShineConfig.custom].
  final ShineEffect Function()? effect;

  /// The textures of [ShineConfig.textured].
  final MaterialMaps? maps;

  /// The surroundings of [ShineConfig.environment].
  final EnvironmentMap? environment;

  /// The pattern of [ShineConfig.securityHologram].
  final SecurityHologram? hologram;

  /// The shines of [ShineConfig.layered], from the bottom up. When set, this
  /// config's own colours, blend mode and other fields besides [intensity]
  /// are not used.
  final List<ShineConfig>? layers;

  /// The colours to paint with, falling back to the defaults of [type].
  List<Color> get effectiveColors {
    final c = colors;
    if (c != null && c.isNotEmpty) return c;
    switch (type) {
      case ShineType.none:
      case ShineType.glare:
        return const [Color(0xFFFFFFFF)];
      case ShineType.custom:
        return environment?.defaultColors ??
            materialDefaults(effect)?.colors ??
            const [Color(0xFFFFFFFF)];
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
        return BlendMode.srcATop;
      case ShineType.custom:
        return materialDefaults(effect)?.blendMode ?? BlendMode.srcATop;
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
  /// Giving an [effect] or [layers] without a [type] makes the copy
  /// [ShineType.custom], and each replaces the other. Changing [type] to
  /// anything else drops both, and the [maps], [environment] and [hologram].
  /// [clearMaps] drops only the [maps]; it wins over them.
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
    MaterialMaps? maps,
    bool clearMaps = false,
    EnvironmentMap? environment,
    SecurityHologram? hologram,
    List<ShineConfig>? layers,
  }) {
    final newType =
        type ??
        (effect != null || layers != null ? ShineType.custom : this.type);
    final custom = newType == ShineType.custom;
    final newLayers = !custom || effect != null
        ? null
        : (layers ?? this.layers);
    return ShineConfig(
      type: newType,
      intensity: intensity ?? this.intensity,
      colors: clearColors ? null : (colors ?? this.colors),
      blendMode: clearBlendMode ? null : (blendMode ?? this.blendMode),
      size: size ?? this.size,
      stripeWidth: stripeWidth ?? this.stripeWidth,
      useShader: useShader ?? this.useShader,
      alwaysVisible: alwaysVisible ?? this.alwaysVisible,
      effect: custom && newLayers == null ? (effect ?? this.effect) : null,
      maps: custom && newLayers == null && !clearMaps
          ? (maps ?? this.maps)
          : null,
      environment: custom && newLayers == null
          ? (environment ?? this.environment)
          : null,
      hologram: custom && newLayers == null
          ? (hologram ?? this.hologram)
          : null,
      layers: newLayers,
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
      other.effect == effect &&
      other.maps == maps &&
      other.environment == environment &&
      other.hologram == hologram &&
      listEquals(other.layers, layers);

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
    maps,
    environment,
    hologram,
    layers == null ? null : Object.hashAll(layers!),
  );
}
