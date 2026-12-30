import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../models/shine_config.dart';
import '../widgets/tilt_scope.dart';
import 'shader_programs.dart';
import 'shine_effect.dart';

/// The base of the material effects: a bundled shader, with a sweep through
/// the material's colours where shaders are unavailable.
abstract class _MaterialEffect extends ShaderShineEffect {
  _MaterialEffect(super.programName);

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
class PearlescentEffect extends _MaterialEffect {
  /// Creates the effect.
  PearlescentEffect() : super('pearlescent');
}

/// The effect of [ShineConfig.brushedMetal]. Uses `shaders/brushed_metal.frag`, or a
/// gradient where shaders are unavailable.
class BrushedMetalEffect extends _MaterialEffect {
  /// Creates the effect.
  BrushedMetalEffect() : super('brushed_metal');
}

/// The effect of [ShineConfig.crackedIce]. Uses `shaders/cracked_ice.frag`, or a
/// gradient where shaders are unavailable.
class CrackedIceEffect extends _MaterialEffect {
  /// Creates the effect.
  CrackedIceEffect() : super('cracked_ice');
}

/// The effect of [ShineConfig.carbonFiber]. Uses `shaders/carbon_fiber.frag`, or a
/// gradient where shaders are unavailable.
class CarbonFiberEffect extends _MaterialEffect {
  /// Creates the effect.
  CarbonFiberEffect() : super('carbon_fiber');
}

/// The effect of [ShineConfig.glass]. Uses `shaders/glass.frag`, or a
/// gradient where shaders are unavailable.
class GlassEffect extends _MaterialEffect {
  /// Creates the effect.
  GlassEffect() : super('glass');
}

/// The effect of [ShineConfig.embossedFoil]. Uses `shaders/embossed_foil.frag`, or a
/// gradient where shaders are unavailable.
class EmbossedFoilEffect extends _MaterialEffect {
  /// Creates the effect.
  EmbossedFoilEffect() : super('embossed_foil');
}

/// The effect of [ShineConfig.diamond]. Uses `shaders/diamond.frag`, or a
/// gradient where shaders are unavailable.
class DiamondEffect extends _MaterialEffect {
  /// Creates the effect.
  DiamondEffect() : super('diamond');
}

/// The effect of [ShineConfig.prismatic]. Uses `shaders/prismatic.frag`, or a
/// gradient where shaders are unavailable.
class PrismaticEffect extends _MaterialEffect {
  /// Creates the effect.
  PrismaticEffect() : super('prismatic');
}

/// The effect of [ShineConfig.aurora]. Uses `shaders/aurora.frag`, or a
/// gradient where shaders are unavailable.
class AuroraEffect extends _MaterialEffect {
  /// Creates the effect.
  AuroraEffect() : super('aurora');
}

/// The effect of [ShineConfig.chrome]. Uses `shaders/chrome.frag`, or a
/// gradient where shaders are unavailable.
class ChromeEffect extends _MaterialEffect {
  /// Creates the effect.
  ChromeEffect() : super('chrome');
}

/// The effect of [ShineConfig.matteMetallic]. Uses `shaders/matte_metallic.frag`, or a
/// gradient where shaders are unavailable.
class MatteMetallicEffect extends _MaterialEffect {
  /// Creates the effect.
  MatteMetallicEffect() : super('matte_metallic');
}

/// The effect of [ShineConfig.textured]: lights your own [MaterialMaps].
/// Uses `shaders/textured.frag`, or a gradient where shaders are
/// unavailable.
class TexturedEffect extends _MaterialEffect {
  /// Creates the effect.
  TexturedEffect() : super('textured');

  static ui.Image? _blank;

  /// Stands in for a missing map: every sampler must have an image.
  static ui.Image get _placeholder => _blank ??= () {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const Color(0xFF808080), BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    return image;
  }();

  /// The loaded images, in the order of [MaterialMaps.images]. An entry is
  /// `null` while its map is loading or if there is none. Set by the card,
  /// which owns them.
  List<ui.Image?> images = const [];

  @override
  void setMoreUniforms(
    ui.FragmentShader shader,
    int index,
    TiltFrame frame,
    ShineConfig config,
  ) {
    final maps = config.maps;
    ui.Image? image(int k) => k < images.length ? images[k] : null;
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
      final map = image(k) ?? _placeholder;
      shader
        ..setFloat(i++, map.width.toDouble())
        ..setFloat(i++, map.height.toDouble())
        ..setImageSampler(k, map);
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
};
