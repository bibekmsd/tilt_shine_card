import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../models/light_config.dart';
import '../models/shine_config.dart';
import '../utils/tilt_math.dart';
import '../widgets/tilt_scope.dart';
import 'shader_programs.dart';

/// The pools of the plain [LightConfig.extra] lights, all in one pass. Uses
/// `shaders/card_lights.frag`; where shaders are unavailable, a gradient for
/// the strongest of them. Not exported.
class CardLightsEffect extends ShaderShineEffect {
  /// Creates the effect.
  CardLightsEffect() : super('card_lights');

  /// How many lights the shader has room for.
  static const int maxLights = 4;

  /// The lights of [frame] that put a pool on the face.
  static List<CardLight> lightsOf(TiltFrame frame) => [
    for (final light in frame.lighting?.extra ?? const <CardLight>[])
      if (!light.isRim && light.intensity > 0 && light.color.a > 0) light,
  ];

  /// Where [light] hits the card, like [TiltFrame.light] for the key light.
  static Offset positionOf(CardLight light, TiltFrame frame) =>
      TiltMath.clampTilt(
        frame.turn * light.followTilt + light.position + frame.lightOffset,
      );

  @override
  void setMoreUniforms(
    ui.FragmentShader shader,
    int index,
    TiltFrame frame,
    ShineConfig config,
  ) {
    final lights = lightsOf(frame);
    var i = index;
    for (var k = 0; k < maxLights; k++) {
      final light = k < lights.length ? lights[k] : null;
      final at = light == null ? Offset.zero : positionOf(light, frame);
      for (final value in [
        at.dx,
        at.dy,
        light?.elevation ?? 1,
        light?.size ?? 1,
        light?.color.r ?? 0,
        light?.color.g ?? 0,
        light?.color.b ?? 0,
        light == null ? 0.0 : light.intensity * light.color.a,
      ]) {
        shader.setFloat(i++, value);
      }
    }
  }

  @override
  Shader fallback(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    final light = lightsOf(
      frame,
    ).reduce((a, b) => b.intensity > a.intensity ? b : a);
    final at = positionOf(light, frame);
    Color glow(double k) => light.color.withValues(
      alpha: (light.intensity * light.color.a * k).clamp(0.0, 1.0),
    );
    return RadialGradient(
      center: Alignment(at.dx, at.dy),
      radius: light.size * 1.2,
      colors: [glow(0.7), glow(0.42), glow(0.12), glow(0)],
      stops: const [0, 0.3, 0.7, 1],
    ).createShader(bounds);
  }
}
