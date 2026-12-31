import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../models/environment_map.dart';
import '../models/shine_config.dart';
import '../widgets/tilt_scope.dart';
import 'environment_effect.dart';
import 'security_hologram_effect.dart';
import 'shader_programs.dart';
import 'shine_effect.dart';

/// The base of the material effects: a bundled shader, with a sweep through
/// the material's colours where shaders are unavailable. Not exported.
abstract class MaterialEffect extends ShaderShineEffect {
  /// Creates an effect for the shader `shaders/[programName].frag`.
  MaterialEffect(super.programName);

  @override
  Shader fallback(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final colors = config.effectiveColors;
    final hi = colors.first;
    Color at(Color color, double k) => color.withValues(alpha: opacity * k);
    final center = frame.light * 1.2;
    final d = const Offset(0.8, 0.6) * (0.5 + config.stripeWidth * 2);
    final rest = colors.length > 1 ? colors.sublist(1) : colors;
    return LinearGradient(
      begin: Alignment(center.dx - d.dx, center.dy - d.dy),
      end: Alignment(center.dx + d.dx, center.dy + d.dy),
      colors: [
        for (final c in rest.reversed) at(c, 0.4),
        at(hi, 0.9),
        for (final c in rest) at(c, 0.4),
      ],
      tileMode: TileMode.mirror,
    ).createShader(bounds);
  }
}

/// The effect of [ShineConfig.pearlescent]. Uses `shaders/pearlescent.frag`, or a
/// gradient where shaders are unavailable.
class PearlescentEffect extends MaterialEffect {
  /// Creates the effect.
  PearlescentEffect() : super('pearlescent');
}

/// The effect of [ShineConfig.brushedMetal]. Uses `shaders/brushed_metal.frag`, or a
/// gradient where shaders are unavailable.
class BrushedMetalEffect extends MaterialEffect {
  /// Creates the effect.
  BrushedMetalEffect() : super('brushed_metal');
}

/// The effect of [ShineConfig.crackedIce]. Uses `shaders/cracked_ice.frag`, or a
/// gradient where shaders are unavailable.
class CrackedIceEffect extends MaterialEffect {
  /// Creates the effect.
  CrackedIceEffect() : super('cracked_ice');
}

/// The effect of [ShineConfig.carbonFiber]. Uses `shaders/carbon_fiber.frag`, or a
/// gradient where shaders are unavailable.
class CarbonFiberEffect extends MaterialEffect {
  /// Creates the effect.
  CarbonFiberEffect() : super('carbon_fiber');
}

/// The effect of [ShineConfig.glass]. Uses `shaders/glass.frag`, or a
/// gradient where shaders are unavailable.
class GlassEffect extends MaterialEffect {
  /// Creates the effect.
  GlassEffect() : super('glass');
}

/// The effect of [ShineConfig.embossedFoil]. Uses `shaders/embossed_foil.frag`, or a
/// gradient where shaders are unavailable.
class EmbossedFoilEffect extends MaterialEffect {
  /// Creates the effect.
  EmbossedFoilEffect() : super('embossed_foil');
}

/// The effect of [ShineConfig.diamond]. Uses `shaders/diamond.frag`, or a
/// gradient where shaders are unavailable.
class DiamondEffect extends MaterialEffect {
  /// Creates the effect.
  DiamondEffect() : super('diamond');
}

/// The effect of [ShineConfig.prismatic]. Uses `shaders/prismatic.frag`, or a
/// gradient where shaders are unavailable.
class PrismaticEffect extends MaterialEffect {
  /// Creates the effect.
  PrismaticEffect() : super('prismatic');
}

/// The effect of [ShineConfig.aurora]. Uses `shaders/aurora.frag`, or a
/// gradient where shaders are unavailable.
class AuroraEffect extends MaterialEffect {
  /// Creates the effect.
  AuroraEffect() : super('aurora');
}

/// The effect of [ShineConfig.chrome]. Uses `shaders/chrome.frag`, or a
/// gradient where shaders are unavailable.
class ChromeEffect extends MaterialEffect {
  /// Creates the effect.
  ChromeEffect() : super('chrome');
}

/// The effect of [ShineConfig.matteMetallic]. Uses `shaders/matte_metallic.frag`, or a
/// gradient where shaders are unavailable.
class MatteMetallicEffect extends MaterialEffect {
  /// Creates the effect.
  MatteMetallicEffect() : super('matte_metallic');
}

/// The effect of [ShineConfig.textured]: lights your own [MaterialMaps].
/// Uses `shaders/textured.frag`, or a gradient where shaders are
/// unavailable.
class TexturedEffect extends MaterialEffect with ImageShineEffect {
  /// Creates the effect.
  TexturedEffect() : super('textured');

  @override
  List<ImageProvider?> imagesOf(ShineConfig config) =>
      config.maps?.images ?? const [];

  @override
  void setMoreUniforms(
    ui.FragmentShader shader,
    int index,
    TiltFrame frame,
    ShineConfig config,
  ) {
    final maps = config.maps;
    var i = index;
    shader.setFloat(i++, frame.lighting?.elevation ?? 0.6);
    for (var k = 0; k < 5; k++) {
      shader.setFloat(i++, image(k) == null ? 0 : 1);
    }
    shader
      ..setFloat(i++, maps?.normalStrength ?? 1)
      ..setFloat(i++, maps?.heightScale ?? 1)
      ..setFloat(i++, maps?.baseRoughness ?? 0.35);
    for (var k = 0; k < 5; k++) {
      i = setImage(shader, i, k, image(k));
    }
  }
}

/// The default colours and blend mode of a bundled material, or `null` for
/// your own effects. Not exported.
({List<Color> colors, BlendMode blendMode})? materialDefaults(
  ShineEffect Function()? effect,
) => _defaults[effect];

final Map<ShineEffect Function()?, ({List<Color> colors, BlendMode blendMode})>
_defaults = {
  PearlescentEffect.new: (
    colors: ShineConfig.pearlescentColors,
    blendMode: BlendMode.screen,
  ),
  BrushedMetalEffect.new: (
    colors: ShineConfig.brushedMetalColors,
    blendMode: BlendMode.hardLight,
  ),
  CrackedIceEffect.new: (
    colors: ShineConfig.crackedIceColors,
    blendMode: BlendMode.screen,
  ),
  CarbonFiberEffect.new: (
    colors: ShineConfig.carbonFiberColors,
    blendMode: BlendMode.srcATop,
  ),
  GlassEffect.new: (
    colors: ShineConfig.glassColors,
    blendMode: BlendMode.srcATop,
  ),
  EmbossedFoilEffect.new: (
    colors: ShineConfig.embossedFoilColors,
    blendMode: BlendMode.srcATop,
  ),
  DiamondEffect.new: (
    colors: ShineConfig.diamondColors,
    blendMode: BlendMode.screen,
  ),
  PrismaticEffect.new: (
    colors: ShineConfig.prismaticColors,
    blendMode: BlendMode.screen,
  ),
  AuroraEffect.new: (
    colors: ShineConfig.auroraColors,
    blendMode: BlendMode.screen,
  ),
  ChromeEffect.new: (
    colors: ShineConfig.chromeColors,
    blendMode: BlendMode.hardLight,
  ),
  MatteMetallicEffect.new: (
    colors: ShineConfig.matteMetallicColors,
    blendMode: BlendMode.hardLight,
  ),
  TexturedEffect.new: (
    colors: ShineConfig.texturedColors,
    blendMode: BlendMode.srcATop,
  ),
  EnvironmentEffect.new: (
    colors: EnvironmentMap.studioColors,
    blendMode: BlendMode.srcATop,
  ),
  SecurityHologramEffect.new: (
    colors: ShineConfig.securityHologramColors,
    blendMode: BlendMode.srcATop,
  ),
};
