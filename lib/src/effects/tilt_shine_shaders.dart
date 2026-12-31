import 'package:flutter/widgets.dart';

import '../models/light_config.dart';
import '../models/refraction_config.dart';
import '../models/shine_config.dart';
import 'card_lights_effect.dart';
import 'shader_programs.dart';
import '../widgets/tilt_scope.dart';
import 'shine_effect.dart';

/// Loads the bundled fragment shaders ahead of time, so that the first
/// frame of a card already shows them.
///
/// Cards load what they need on their own. Without preloading, they paint
/// gradients for the frame or two that this takes.
///
/// ```dart
/// Future<void> main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   await TiltShineShaders.preload(const [
///     ShineConfig.holographic(),
///     ShineConfig.chrome(),
///   ]);
///   runApp(const MyApp());
/// }
/// ```
abstract final class TiltShineShaders {
  /// Loads the shaders of [shines], also of those inside
  /// [ShineConfig.layered]. Ones that need no shader, such as
  /// [ShineConfig.gold], and [ShineConfig.none] are fine and do nothing.
  ///
  /// Give the [light] of your cards if it has [LightConfig.extra] lights,
  /// whose pools have a shader too, and their [refraction] if they are of
  /// glass. With a [context], the images of the
  /// shines, such as [ShineConfig.maps], are loaded into the image cache as
  /// well.
  ///
  /// Never throws: completes with whether every shader has loaded. `false`
  /// means the platform does not support them, or on the web that the
  /// download failed; the cards then show gradients. Each shader is loaded
  /// only once, but one that failed is tried again.
  static Future<bool> preload(
    Iterable<ShineConfig> shines, {
    LightConfig? light,
    RefractionConfig? refraction,
    BuildContext? context,
  }) {
    final names = <String>{};
    final images = <ImageProvider>{};
    void add(ShineConfig shine) {
      final layers = shine.layers;
      if (layers != null) return layers.forEach(add);
      if (!shine.useShader) return;
      final effect = ShineEffect.forConfig(shine);
      if (effect is ShaderShineEffect) names.add(effect.programName);
      if (effect is ImageShineEffect) {
        images.addAll(effect.imagesOf(shine).nonNulls);
      }
      effect.dispose();
    }

    shines.forEach(add);
    if (light != null &&
        CardLightsEffect.lightsOf(TiltFrame(lighting: light)).isNotEmpty) {
      names.add('card_lights');
    }
    if (refraction != null && refraction.useShader) names.add('refraction');
    return _load(names, [
      if (context != null)
        for (final image in images)
          // A missing image is reported by the card that uses it.
          precacheImage(image, context, onError: (_, _) {}),
    ]);
  }

  /// Loads every bundled shader. See [preload].
  static Future<bool> preloadAll() => _load(ShaderPrograms.names, const []);

  static Future<bool> _load(
    Iterable<String> names,
    List<Future<void>> images,
  ) async {
    final programs = await Future.wait([
      for (final name in names) ShaderPrograms.load(name, retry: true),
    ]);
    await Future.wait(images);
    return programs.every((program) => program != null);
  }
}
