import 'package:flutter/painting.dart';

import '../models/shine_config.dart';
import '../utils/tilt_math.dart';
import '../widgets/tilt_scope.dart';
import 'holographic_effect.dart';

/// Paints a light effect for a given tilt.
///
/// Effects return a [Shader] that is composited over the card's content with
/// [ShineConfig.effectiveBlendMode].
///
/// To add your own, extend this class and pass a factory to
/// [ShineConfig.custom]:
///
/// ```dart
/// class ScanlineEffect extends ShineEffect {
///   @override
///   Shader createShader(Rect bounds, TiltFrame frame, ShineConfig config,
///       double opacity) {
///     return LinearGradient(
///       begin: Alignment(0, frame.light.dy - 0.2),
///       end: Alignment(0, frame.light.dy + 0.2),
///       colors: [
///         const Color(0x00FFFFFF),
///         Color.fromRGBO(255, 255, 255, opacity),
///         const Color(0x00FFFFFF),
///       ],
///     ).createShader(bounds);
///   }
/// }
///
/// TiltShineCard(
///   shine: const ShineConfig.custom(ScanlineEffect.new),
///   child: ...,
/// )
/// ```
///
/// Each card creates its own instance and calls [dispose] when the card is
/// removed or its [ShineConfig] changes to another effect, so an effect may
/// hold resources such as a `FragmentShader`.
abstract class ShineEffect {
  /// Const constructor for subclasses.
  const ShineEffect();

  /// Creates the effect for [config]: [ShineConfig.effect] for
  /// [ShineType.custom], otherwise the built-in effect for its type.
  static ShineEffect forConfig(ShineConfig config) =>
      config.effect?.call() ?? forType(config.type);

  /// Returns the built-in effect for [type]. [ShineType.custom] has no
  /// built-in effect and returns a [NoShineEffect]; use [forConfig].
  static ShineEffect forType(ShineType type) {
    switch (type) {
      case ShineType.custom:
      case ShineType.none:
        return const NoShineEffect();
      case ShineType.glare:
        return const GlareEffect();
      case ShineType.metallic:
        return const MetallicEffect();
      case ShineType.holographic:
        return HolographicEffect();
      case ShineType.cosmos:
        return CosmosEffect();
      case ShineType.galaxy:
        return GalaxyEffect();
      case ShineType.etched:
        return EtchedEffect();
    }
  }

  /// How visible the effect should be for [frame], from 0 to 1, before
  /// [ShineConfig.intensity] is applied.
  static double visibility(TiltFrame frame, ShineConfig config) {
    if (config.alwaysVisible) return 1;
    final strength = TiltMath.strength(frame.turn);
    final v = frame.presence > strength ? frame.presence : strength;
    return v.clamp(0.0, 1.0);
  }

  /// The effective opacity for [frame]: the intensities of the shine and of
  /// the light multiplied by the visibility.
  static double opacity(TiltFrame frame, ShineConfig config) =>
      (config.intensity *
              (frame.lighting?.intensity ?? 1) *
              visibility(frame, config))
          .clamp(0.0, 1.0);

  /// Creates the shader for one frame. [bounds] starts at the origin.
  /// [opacity] already combines the intensity and visibility.
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  );

  /// Releases resources such as fragment shaders.
  void dispose() {}
}

/// A transparent shader used for [ShineType.none] and invisible frames.
class NoShineEffect extends ShineEffect {
  /// Creates the no-op effect.
  const NoShineEffect();

  /// A shader that paints nothing.
  static Shader transparent(Rect bounds) => const LinearGradient(
    colors: [Color(0x00000000), Color(0x00000000)],
  ).createShader(bounds);

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) => transparent(bounds);
}

/// A soft radial spot of light that follows the pointer.
class GlareEffect extends ShineEffect {
  /// Creates the glare effect.
  const GlareEffect();

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final color = config.effectiveColors.first;
    return RadialGradient(
      center: Alignment(frame.light.dx, frame.light.dy),
      radius: config.size,
      colors: [
        color.withValues(alpha: opacity),
        color.withValues(alpha: opacity * 0.35),
        color.withValues(alpha: 0),
      ],
      stops: const [0, 0.45, 1],
    ).createShader(bounds);
  }
}

/// A reflective band that sweeps diagonally across the surface.
class MetallicEffect extends ShineEffect {
  /// Creates the metallic effect.
  const MetallicEffect();

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final colors = config.effectiveColors;
    final hi = colors.first;
    final mid = colors.length > 1 ? colors[1] : hi;
    final lo = colors.length > 2 ? colors[2] : mid;

    // The band centre travels with the tilt, across the whole diagonal.
    final c = Offset(frame.light.dx, frame.light.dy) * 1.3;
    final w = config.stripeWidth * 2.2;
    final dir = const Offset(1, 0.75) / const Offset(1, 0.75).distance * w;

    return LinearGradient(
      begin: Alignment(c.dx - dir.dx, c.dy - dir.dy),
      end: Alignment(c.dx + dir.dx, c.dy + dir.dy),
      colors: [
        lo.withValues(alpha: opacity * 0.25),
        mid.withValues(alpha: opacity * 0.55),
        hi.withValues(alpha: opacity),
        mid.withValues(alpha: opacity * 0.55),
        lo.withValues(alpha: opacity * 0.25),
      ],
      stops: const [0, 0.3, 0.5, 0.7, 1],
      tileMode: TileMode.mirror,
    ).createShader(bounds);
  }
}
