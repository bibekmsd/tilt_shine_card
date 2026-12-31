import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../models/security_hologram.dart';
import '../models/shine_config.dart';
import '../widgets/tilt_scope.dart';
import 'material_effects.dart';
import 'shader_programs.dart';

/// The effect of [ShineConfig.securityHologram]: guilloche lines, a seal and
/// hidden artwork. Uses `shaders/security_hologram.frag`, or a gradient where
/// shaders are unavailable.
class SecurityHologramEffect extends MaterialEffect with ImageShineEffect {
  /// Creates the effect.
  SecurityHologramEffect() : super('security_hologram');

  Size _size = Size.zero;

  @override
  List<ImageProvider?> imagesOf(ShineConfig config) => [
    config.hologram?.artwork,
  ];

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    _size = bounds.size;
    return super.createShader(bounds, frame, config, opacity);
  }

  @override
  void setMoreUniforms(
    ui.FragmentShader shader,
    int index,
    TiltFrame frame,
    ShineConfig config,
  ) {
    final hologram = config.hologram ?? const SecurityHologram();
    final radius = _size.shortestSide * hologram.sealSize / 2;
    // Aligned like a widget of the seal's size, so it stays on the card.
    final corner = hologram.sealAlignment.alongOffset(
      Offset(_size.width - radius * 2, _size.height - radius * 2),
    );
    final artwork = image(0);
    // Until your artwork is there, nothing is hidden: the built-in shield
    // must not flash up in its place.
    final revealed = hologram.artwork != null && artwork == null
        ? 0.0
        : hologram.revealed(frame.light);
    var i = index;
    for (final value in [
      corner.dx + radius,
      corner.dy + radius,
      radius,
      hologram.lineSpacing,
      revealed,
      artwork == null ? 0.0 : 1.0,
    ]) {
      shader.setFloat(i++, value);
    }
    setImage(shader, i, 0, artwork);
  }
}
