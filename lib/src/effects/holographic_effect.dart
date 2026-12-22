import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../models/shine_config.dart';
import '../widgets/tilt_scope.dart';
import 'shader_programs.dart';

/// Loads and caches the bundled holographic fragment shader.
///
/// The other shader effects load their own shaders the same way, on first
/// use.
abstract final class HolographicShader {
  static const String _name = 'holographic';

  /// The loaded program, or `null` if it is not (or cannot be) loaded.
  static ui.FragmentProgram? get program => ShaderPrograms.get(_name);

  /// Loads the shader once. Completes with `null` on platforms that do not
  /// support fragment shaders; effects then fall back to gradients.
  static Future<ui.FragmentProgram?> load() => ShaderPrograms.load(_name);

  /// Clears the cache. For tests.
  @visibleForTesting
  static void reset() => ShaderPrograms.reset(_name);
}

/// Iridescent foil: rainbow bands, a glare spot and glitter. Uses
/// `shaders/holographic.frag` when it is loaded and [ShineConfig.useShader]
/// is true, otherwise a repeating gradient.
class HolographicEffect extends ShaderShineEffect {
  /// Creates the holographic effect.
  HolographicEffect() : super('holographic');

  @override
  Shader fallback(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final base = config.effectiveColors;
    // Close the loop so the repeating gradient has no hard seam.
    final colors = [
      for (final c in base) c.withValues(alpha: opacity),
      base.first.withValues(alpha: opacity),
    ];
    final w = config.stripeWidth * 2;
    final shift = Offset(frame.light.dx * 0.9, frame.light.dy * 0.6);
    return LinearGradient(
      begin: Alignment(-1 + shift.dx, -1 + shift.dy),
      end: Alignment(-1 + shift.dx + w, -1 + shift.dy + w * 0.75),
      colors: colors,
      tileMode: TileMode.repeated,
    ).createShader(bounds);
  }
}

/// A glowing nebula with twinkling starbursts. Uses `shaders/cosmos.frag`
/// when it is loaded and [ShineConfig.useShader] is true, otherwise a soft
/// radial glow that follows the light.
class CosmosEffect extends ShaderShineEffect {
  /// Creates the cosmos effect.
  CosmosEffect() : super('cosmos');

  @override
  Shader fallback(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final c = config.effectiveColors;
    Color at(int i, double a) =>
        c[i % c.length].withValues(alpha: (opacity * a).clamp(0.0, 1.0));
    return RadialGradient(
      center: Alignment(frame.light.dx * 0.8, frame.light.dy * 0.8),
      radius: 0.6 + config.size * 0.5,
      colors: [at(0, 0.9), at(1, 0.65), at(2, 0.45), at(3, 0.3)],
      stops: const [0, 0.35, 0.7, 1],
      tileMode: TileMode.mirror,
    ).createShader(bounds);
  }
}

/// A smooth holographic sweep under a dense field of glitter. Uses
/// `shaders/galaxy.frag` when it is loaded and [ShineConfig.useShader] is
/// true, otherwise a wide mirrored gradient sweep.
class GalaxyEffect extends ShaderShineEffect {
  /// Creates the galaxy foil effect.
  GalaxyEffect() : super('galaxy');

  @override
  Shader fallback(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final colors = [
      for (final c in config.effectiveColors) c.withValues(alpha: opacity),
    ];
    final w = config.stripeWidth * 4;
    final shift = Offset(frame.light.dx * 1.1, -frame.light.dy * 0.8);
    return LinearGradient(
      begin: Alignment(-1 + shift.dx, 1 + shift.dy),
      end: Alignment(-1 + shift.dx + w * 0.8, 1 + shift.dy - w),
      colors: colors.length == 1 ? [colors.first, colors.first] : colors,
      tileMode: TileMode.mirror,
    ).createShader(bounds);
  }
}

/// Finely etched metal: micro ridges that split the light into colour, with
/// crisp highlight lines that move with the angle. Uses
/// `shaders/etched.frag` when it is loaded and [ShineConfig.useShader] is
/// true, otherwise a band of sharp highlight lines.
class EtchedEffect extends ShaderShineEffect {
  /// Creates the etched effect.
  EtchedEffect() : super('etched');

  @override
  Shader fallback(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final c = config.effectiveColors;
    final hi = c.first;
    final tint = c.length > 1 ? c[1] : hi;
    final light = frame.light * 1.2;
    final w = config.stripeWidth * 2.2;
    const d = Offset(0.8, 0.6);
    Color a(Color color, double k) => color.withValues(alpha: opacity * k);
    return LinearGradient(
      begin: Alignment(light.dx - d.dx * w, light.dy - d.dy * w),
      end: Alignment(light.dx + d.dx * w, light.dy + d.dy * w),
      colors: [
        a(tint, 0),
        a(tint, 0.25),
        a(hi, 0.9),
        a(tint, 0.2),
        a(hi, 1),
        a(tint, 0.2),
        a(hi, 0.9),
        a(tint, 0.25),
        a(tint, 0),
      ],
      stops: const [0, 0.38, 0.42, 0.46, 0.5, 0.54, 0.58, 0.62, 1],
    ).createShader(bounds);
  }
}
