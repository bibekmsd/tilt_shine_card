import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../models/environment_map.dart';
import '../models/shine_config.dart';
import '../utils/tilt_math.dart';
import '../widgets/tilt_scope.dart';
import 'material_effects.dart';
import 'shader_programs.dart';

/// The effect of [ShineConfig.environment]: reflects an [EnvironmentMap].
/// Uses `shaders/environment.frag`, or a gradient where shaders are
/// unavailable.
class EnvironmentEffect extends MaterialEffect with ImageShineEffect {
  /// Creates the effect.
  EnvironmentEffect() : super('environment');

  // The blurred copy of [_source] for [_roughness].
  ui.Image? _blurred;
  ui.Image? _source;

  // The first version of [_blurred], which the last shader may still use.
  ui.Image? _spare;
  double _roughness = 0;

  @override
  List<ImageProvider?> imagesOf(ShineConfig config) => [
    config.environment?.image,
  ];

  @override
  void setMoreUniforms(
    ui.FragmentShader shader,
    int index,
    TiltFrame frame,
    ShineConfig config,
  ) {
    final map = config.environment ?? const EnvironmentMap.studio();
    final source = image(0);
    final picture = source == null
        ? null
        : _rough(
            source,
            map.roughness,
            wraps: map.kind == EnvironmentKind.panorama,
          );
    final m = TiltMath.transform(
      tilt: frame.tilt,
      maxAngleRadians: frame.maxAngle * math.pi / 180,
      perspective: 0,
      spinRadians: frame.spin * math.pi / 180,
      spinXRadians: frame.spinX * math.pi / 180,
    ).storage;
    // A light that is moved takes the room with it, an animated one further.
    final shift =
        (frame.lighting?.position ?? Offset.zero) * -0.2 +
        frame.lightOffset * -0.5;
    var i = index;
    for (final value in [
      for (final k in const [0, 1, 2, 4, 5, 6]) m[k],
      shift.dx,
      shift.dy,
      switch (map.kind) {
        EnvironmentKind.panorama when picture != null => 2.0,
        EnvironmentKind.picture when picture != null => 3.0,
        EnvironmentKind.sunset => 1.0,
        _ => 0.0,
      },
      map.roughness,
      map.fresnel,
      map.distortion,
      map.zoom,
    ]) {
      shader.setFloat(i++, value);
    }
    setImage(shader, i, 0, picture);
  }

  /// [source] as a surface with [roughness] reflects it. Blurred once, not
  /// for every frame.
  ui.Image _rough(ui.Image source, double roughness, {required bool wraps}) {
    if (roughness <= 0) {
      _forget();
      return source;
    }
    final cached = _blurred;
    if (cached != null && source == _source && roughness == _roughness) {
      return cached;
    }
    _forget();
    // Blurring hides detail, so a small copy will do.
    final shrink = math.min(
      1.0,
      (640 - 384 * roughness) / math.max(source.width, source.height),
    );
    final width = math.max(1, (source.width * shrink).round());
    final height = math.max(1, (source.height * shrink).round());
    final w = width.toDouble(), h = height.toDouble();
    final sigma = roughness * roughness * w * (wraps ? 0.045 : 0.09) + 0.4;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, Offset.zero & Size(w, h))
      ..saveLayer(
        null,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.decal,
          ),
      );
    // With the neighbours that the shader shows next to the image, so the
    // blur has no seams: a panorama goes round, a picture is mirrored.
    final from =
        Offset.zero & Size(source.width.toDouble(), source.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var y = -1; y <= 1; y++) {
      for (var x = -1; x <= 1; x++) {
        canvas
          ..save()
          ..translate((x + 0.5) * w, (y + 0.5) * h)
          ..scale(wraps || x == 0 ? 1 : -1, y == 0 ? 1 : -1)
          ..drawImageRect(
            source,
            from,
            Rect.fromCenter(center: Offset.zero, width: w, height: h),
            paint,
          )
          ..restore();
      }
    }
    canvas.restore();
    final picture = recorder.endRecording();
    final image = _blurred = picture.toImageSync(width, height);
    _source = source;
    _roughness = roughness;
    // That one may live only on the GPU, which some devices reset while the
    // app is in the background. This copy does not.
    picture
        .toImage(width, height)
        .then((copy) {
          if (identical(_blurred, image)) {
            _blurred = copy;
            _spare = image;
          } else {
            copy.dispose();
          }
        }, onError: (_) {})
        .whenComplete(picture.dispose);
    return image;
  }

  void _forget() {
    _blurred?.dispose();
    _spare?.dispose();
    _blurred = _spare = null;
    _source = null;
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }
}
