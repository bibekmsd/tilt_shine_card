import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../effects/shader_programs.dart';
import '../effects/shine_effect.dart';
import '../models/shine_config.dart';
import 'tilt_scope.dart';

/// Manages a [ShineEffect] for a [State]: creates it for the current
/// [ShineConfig] (calling [ShineConfig.effect] for custom effects), loads
/// its fragment shader on demand and disposes it.
mixin ShineEffectStateMixin<T extends StatefulWidget> on State<T> {
  ShineEffect? _effect;
  ShineType? _effectType;
  ShineEffect Function()? _effectFactory;

  // The last shader and what it was made for. A repaint with the same
  // inputs, for example while the content changes but the card does not
  // move, reuses it instead of building a new gradient.
  Shader? _lastShader;
  Rect? _lastBounds;
  TiltFrame? _lastFrame;
  ShineConfig? _lastConfig;
  bool? _lastUsedShader;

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
      _lastShader = null;
    }
    final effect = _effect;
    if (config.useShader &&
        effect is ShaderShineEffect &&
        ShaderPrograms.get(effect.programName) == null) {
      ShaderPrograms.load(effect.programName).then((program) {
        if (mounted && program != null) setState(() {});
      });
    }
  }

  /// Whether the shine shows anything for [frame]. While it does not, the
  /// card skips the mask, and its compositing layer, entirely.
  bool shineVisible(TiltFrame frame) {
    final config = shineConfig;
    return _effect != null &&
        config.type != ShineType.none &&
        ShineEffect.opacity(frame, config) > 0.001;
  }

  /// The shader for [frame], or a transparent one if nothing is visible.
  Shader shineShader(Rect bounds, TiltFrame frame) {
    final config = shineConfig;
    final opacity = ShineEffect.opacity(frame, config);
    final effect = _effect;
    if (effect == null || opacity <= 0.001) {
      return NoShineEffect.transparent(bounds);
    }
    // A shader effect paints with its gradient fallback until the program
    // has loaded; the switch must not be hidden by the cache.
    final usesShader =
        effect is ShaderShineEffect &&
        ShaderPrograms.get(effect.programName) != null;
    final last = _lastShader;
    if (last != null &&
        bounds == _lastBounds &&
        frame == _lastFrame &&
        usesShader == _lastUsedShader &&
        config == _lastConfig) {
      return last;
    }
    _lastBounds = bounds;
    _lastFrame = frame;
    _lastConfig = config;
    _lastUsedShader = usesShader;
    return _lastShader = effect.createShader(bounds, frame, config, opacity);
  }

  @override
  void dispose() {
    _effect?.dispose();
    _effect = null;
    _lastShader = null;
    super.dispose();
  }
}

/// A [ShaderMask] that can be switched off. While [active] is false it
/// paints its child as is, without the extra compositing layer, and the
/// widget tree keeps its shape so the child keeps its state.
class ShineMask extends SingleChildRenderObjectWidget {
  /// Creates a mask.
  const ShineMask({
    super.key,
    required this.active,
    required this.shaderCallback,
    required this.blendMode,
    super.child,
  });

  /// Whether to apply the shader.
  final bool active;

  /// Creates the shader for the child's bounds.
  final ShaderCallback shaderCallback;

  /// How the shader is blended over the child.
  final BlendMode blendMode;

  @override
  RenderShineMask createRenderObject(BuildContext context) => RenderShineMask(
    active: active,
    shaderCallback: shaderCallback,
    blendMode: blendMode,
  );

  @override
  void updateRenderObject(BuildContext context, RenderShineMask renderObject) {
    renderObject
      ..active = active
      ..shaderCallback = shaderCallback
      ..blendMode = blendMode;
  }
}

/// Render object of [ShineMask].
class RenderShineMask extends RenderProxyBox {
  /// Creates the render object.
  RenderShineMask({
    required bool active,
    required ShaderCallback shaderCallback,
    required BlendMode blendMode,
  }) : _active = active,
       _shaderCallback = shaderCallback,
       _blendMode = blendMode;

  /// See [ShineMask.active].
  bool get active => _active;
  bool _active;
  set active(bool value) {
    if (value == _active) return;
    _active = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  /// See [ShineMask.shaderCallback].
  ShaderCallback get shaderCallback => _shaderCallback;
  ShaderCallback _shaderCallback;
  set shaderCallback(ShaderCallback value) {
    if (identical(value, _shaderCallback)) return;
    _shaderCallback = value;
    if (_active) markNeedsPaint();
  }

  /// See [ShineMask.blendMode].
  BlendMode get blendMode => _blendMode;
  BlendMode _blendMode;
  set blendMode(BlendMode value) {
    if (value == _blendMode) return;
    _blendMode = value;
    if (_active) markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _active;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || !_active) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final mask = (layer as ShaderMaskLayer?) ?? ShaderMaskLayer();
    mask
      ..shader = _shaderCallback(Offset.zero & size)
      ..maskRect = offset & size
      ..blendMode = _blendMode;
    layer = mask;
    context.pushLayer(mask, super.paint, offset);
  }
}
