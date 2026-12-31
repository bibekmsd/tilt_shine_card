import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../models/shine_config.dart';
import '../widgets/tilt_scope.dart';
import 'shine_effect.dart';

/// Loads and caches the package's bundled fragment programs by name, such
/// as `holographic` for `shaders/holographic.frag`. Not exported.
abstract final class ShaderPrograms {
  static final Map<String, ui.FragmentProgram> _programs = {};
  static final Map<String, Future<ui.FragmentProgram?>> _loading = {};

  /// The names of all bundled programs.
  static const List<String> names = [
    'aurora',
    'brushed_metal',
    'carbon_fiber',
    'card_lights',
    'chrome',
    'cosmos',
    'cracked_ice',
    'diamond',
    'embossed_foil',
    'environment',
    'etched',
    'galaxy',
    'glass',
    'holographic',
    'matte_metallic',
    'pearlescent',
    'prismatic',
    'refraction',
    'security_hologram',
    'textured',
  ];

  /// The loaded program called [name], or `null` if it is not (or cannot
  /// be) loaded.
  static ui.FragmentProgram? get(String name) => _programs[name];

  /// Loads the program called [name] once. Completes with `null` where
  /// fragment shaders are unsupported; effects then use gradients.
  ///
  /// A failure is remembered, because cards ask on every rebuild. With
  /// [retry], a program that failed before is tried once more: on the web
  /// it may have been the network.
  static Future<ui.FragmentProgram?> load(String name, {bool retry = false}) {
    if (retry && _failed.remove(name)) _loading.remove(name);
    return _loading[name] ??= _load(name);
  }

  static final Set<String> _failed = {};

  static Future<ui.FragmentProgram?> _load(String name) async {
    for (final key in [
      'packages/tilt_shine_card/shaders/$name.frag',
      // Used when running this package's own tests.
      'shaders/$name.frag',
    ]) {
      try {
        final program = await ui.FragmentProgram.fromAsset(key);
        _programs[name] = program;
        return program;
      } catch (_) {
        // Try the next key, then fall back to gradients.
      }
    }
    _failed.add(name);
    return null;
  }

  /// Clears the cache for [name], or for every program. For tests.
  static void reset([String? name]) {
    if (name == null) {
      _programs.clear();
      _loading.clear();
      _failed.clear();
    } else {
      _programs.remove(name);
      _loading.remove(name);
      _failed.remove(name);
    }
  }
}

/// A [ShineEffect] painted by one of the bundled fragment shaders, with a
/// gradient [fallback] where shaders are unavailable or
/// [ShineConfig.useShader] is false.
///
/// All bundled shaders share one uniform layout: size, light, opacity,
/// stripe width, four colours, the colour count and the light's colour.
abstract class ShaderShineEffect extends ShineEffect {
  /// Creates an effect for the shader `shaders/[programName].frag`.
  ShaderShineEffect(this.programName);

  /// The shader's file name without extension.
  final String programName;

  ui.FragmentShader? _shader;

  /// Whether the next frame will be painted with the fragment shader.
  bool get usesShader =>
      _shader != null || ShaderPrograms.get(programName) != null;

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final program = config.useShader ? ShaderPrograms.get(programName) : null;
    if (program == null) return fallback(bounds, frame, config, opacity);
    final shader = _shader ??= program.fragmentShader();
    final colors = config.effectiveColors.take(4).toList();
    final light = frame.light;
    var i = 0;
    shader
      ..setFloat(i++, bounds.width)
      ..setFloat(i++, bounds.height)
      ..setFloat(i++, light.dx)
      ..setFloat(i++, light.dy)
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
    final lightColor = frame.lighting?.color ?? const Color(0xFFFFFFFF);
    shader
      ..setFloat(i++, colors.length.toDouble())
      ..setFloat(i++, lightColor.r)
      ..setFloat(i++, lightColor.g)
      ..setFloat(i++, lightColor.b);
    setMoreUniforms(shader, i, frame, config);
    return shader;
  }

  /// Sets the uniforms and samplers a shader has besides the shared ones.
  /// The next float uniform is at [index].
  void setMoreUniforms(
    ui.FragmentShader shader,
    int index,
    TiltFrame frame,
    ShineConfig config,
  ) {}

  /// The gradient used without the fragment shader.
  Shader fallback(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  );

  @override
  void dispose() {
    _shader?.dispose();
    _shader = null;
  }
}

/// A shader effect that samples images from its [ShineConfig]. The card
/// loads them, keeps them up to date and disposes them. Not exported.
mixin ImageShineEffect on ShaderShineEffect {
  static ui.Image? _blank;

  /// Stands in for a missing image: every sampler must have one.
  static ui.Image get _placeholder => _blank ??= () {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const Color(0xFF808080), BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    return image;
  }();

  /// The images that [config] needs. An entry is `null` if it has none.
  List<ImageProvider?> imagesOf(ShineConfig config);

  /// The loaded images, in the order of [imagesOf]. An entry is `null`
  /// while its image is loading or if there is none. Set by the card, which
  /// owns them.
  List<ui.Image?> images = const [];

  /// The loaded image at [index], or `null`.
  ui.Image? image(int index) => index < images.length ? images[index] : null;

  /// Sets the size uniform at [index] and the sampler [slot] to [image], or
  /// to a grey pixel without one. Returns the index of the next uniform.
  int setImage(ui.FragmentShader shader, int index, int slot, ui.Image? image) {
    final map = image ?? _placeholder;
    shader
      ..setFloat(index, map.width.toDouble())
      ..setFloat(index + 1, map.height.toDouble())
      ..setImageSampler(slot, map);
    return index + 2;
  }
}
