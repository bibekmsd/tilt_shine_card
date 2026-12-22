import 'package:flutter/widgets.dart';

import '../effects/holographic_effect.dart';
import '../effects/shine_effect.dart';
import '../models/shine_config.dart';
import 'tilt_scope.dart';

/// Manages a [ShineEffect] for a [State]: creates it for the current
/// [ShineConfig] (calling [ShineConfig.effect] for custom effects), loads the holographic shader on demand and disposes it.
mixin ShineEffectStateMixin<T extends StatefulWidget> on State<T> {
  ShineEffect? _effect;
  ShineType? _effectType;
  ShineEffect Function()? _effectFactory;

  /// The configuration the effect should follow.
  ShineConfig get shineConfig;

  /// Call from [initState] and [didUpdateWidget].
  void syncShineEffect() {
    final config = shineConfig;
    if (_effectType != config.type || _effectFactory != config.effect) {
      _effect?.dispose();
      _effect = ShineEffect.forConfig(config);
      _effectType = config.type;
      _effectFactory = config.effect;
    }
    if (config.type == ShineType.holographic &&
        config.useShader &&
        HolographicShader.program == null) {
      HolographicShader.load().then((program) {
        if (mounted && program != null) setState(() {});
      });
    }
  }

  /// The shader for [frame], or a transparent one if nothing is visible.
  Shader shineShader(Rect bounds, TiltFrame frame) {
    final config = shineConfig;
    final opacity = ShineEffect.opacity(frame, config);
    final effect = _effect;
    if (effect == null || opacity <= 0.001) {
      return NoShineEffect.transparent(bounds);
    }
    return effect.createShader(bounds, frame, config, opacity);
  }

  @override
  void dispose() {
    _effect?.dispose();
    _effect = null;
    super.dispose();
  }
}
