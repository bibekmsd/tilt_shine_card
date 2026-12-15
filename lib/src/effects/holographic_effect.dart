import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../models/shine_config.dart';
import '../widgets/tilt_scope.dart';
import 'shine_effect.dart';

/// Loads and caches the bundled holographic fragment shader.
abstract final class HolographicShader {
  static const List<String> _assetKeys = [
    'packages/tilt_shine_card/shaders/holographic.frag',
    // Used when running this package's own tests.
    'shaders/holographic.frag',
  ];

  static ui.FragmentProgram? _program;
  static Future<ui.FragmentProgram?>? _loading;

  /// The loaded program, or `null` if it is not (or cannot be) loaded.
  static ui.FragmentProgram? get program => _program;

  /// Loads the shader once. Completes with `null` on platforms that do not
  /// support fragment shaders; effects then fall back to gradients.
  static Future<ui.FragmentProgram?> load() => _loading ??= _load();

  static Future<ui.FragmentProgram?> _load() async {
    for (final key in _assetKeys) {
      try {
        return _program = await ui.FragmentProgram.fromAsset(key);
      } catch (_) {
        // Try the next key, then fall back to gradients.
      }
    }
    return null;
  }

  /// Clears the cache. For tests.
  @visibleForTesting
  static void reset() {
    _program = null;
    _loading = null;
  }
}

/// Iridescent foil. Uses [HolographicShader] when it is loaded and
/// [ShineConfig.useShader] is true, otherwise a repeating gradient.
class HolographicEffect extends ShineEffect {
  /// Creates the holographic effect.
  HolographicEffect();

  ui.FragmentShader? _shader;

  /// Whether the next frame will be painted with the fragment shader.
  bool get usesShader => _shader != null || HolographicShader.program != null;

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final program = config.useShader ? HolographicShader.program : null;
    if (program != null) {
      final shader = _shader ??= program.fragmentShader();
      _setUniforms(shader, bounds, frame, config, opacity);
      return shader;
    }
    return _gradient(bounds, frame, config, opacity);
  }

  void _setUniforms(
    ui.FragmentShader shader,
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final colors = config.effectiveColors.take(4).toList();
    var i = 0;
    shader
      ..setFloat(i++, bounds.width)
      ..setFloat(i++, bounds.height)
      ..setFloat(i++, frame.light.dx)
      ..setFloat(i++, frame.light.dy)
      ..setFloat(i++, opacity)
      ..setFloat(i++, config.stripeWidth);
    for (var c = 0; c < 4; c++) {
      final color = colors[c < colors.length ? c : colors.length - 1];
      shader
        ..setFloat(i++, color.r)
        ..setFloat(i++, color.g)
        ..setFloat(i++, color.b)
        ..setFloat(i++, color.a);
    }
    shader.setFloat(i, colors.length.toDouble());
  }

  Shader _gradient(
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

  @override
  void dispose() {
    _shader?.dispose();
    _shader = null;
  }
}
