import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../effects/card_lights_effect.dart';
import '../effects/shader_programs.dart';
import '../effects/shine_effect.dart';
import '../models/shine_config.dart';
import '../models/tilt_quality.dart';
import 'tilt_scope.dart';

/// One shader blended over the child of a [ShineMask].
@immutable
class ShinePass {
  /// Creates a pass.
  const ShinePass(this.shaderCallback, this.blendMode);

  /// Creates the shader for the child's bounds.
  final ShaderCallback shaderCallback;

  /// How the shader is blended over what is below it.
  final BlendMode blendMode;
}

/// The effects behind a [ShineConfig]: one, or several for
/// [ShineConfig.layered]. Creates them, loads their fragment shaders and
/// textures on demand and disposes them.
class ShineStack {
  /// Creates an empty stack. [onChanged] is called when a shader or texture
  /// has loaded and the shine must be painted again.
  ShineStack(this.onChanged);

  /// See [ShineStack.new].
  final VoidCallback onChanged;

  final List<_ShineSlot> _slots = [];

  // The pools of the extra lights, created when there are any.
  _ShineSlot? _lights;
  bool _useShaders = true;
  bool _disposed = false;

  /// Follows [config], limited to what [quality] allows.
  void update(ShineConfig config, {TiltQuality quality = TiltQuality.high}) {
    var layers = _flatten(config, 1).toList();
    _useShaders = quality != TiltQuality.low;
    switch (quality) {
      case TiltQuality.high:
      case TiltQuality.adaptive:
        break;
      case TiltQuality.medium:
        layers = layers.take(2).toList();
      case TiltQuality.low:
        layers = [
          for (final layer in layers.take(1)) layer.copyWith(useShader: false),
        ];
    }
    while (_slots.length > layers.length) {
      _slots.removeLast().dispose();
    }
    for (var i = 0; i < layers.length; i++) {
      if (i == _slots.length) _slots.add(_ShineSlot(this));
      _slots[i].update(layers[i]);
    }
  }

  static Iterable<ShineConfig> _flatten(
    ShineConfig config,
    double intensity,
  ) sync* {
    final layers = config.layers;
    if (layers != null) {
      for (final layer in layers) {
        yield* _flatten(layer, intensity * config.intensity);
      }
    } else if (config.type != ShineType.none) {
      yield intensity == 1
          ? config
          : config.copyWith(intensity: config.intensity * intensity);
    }
  }

  /// Loads the textures of the effects. Call from `didChangeDependencies`
  /// and after every [update].
  void resolveImages(BuildContext context) {
    for (final slot in _slots) {
      slot.resolveImages(context);
    }
  }

  /// The passes that show anything for [frame], from the bottom up. While
  /// there are none, the card has no extra compositing layers.
  ///
  /// [defaultBlendMode] replaces the default blend mode of each effect, but
  /// not one set in its config.
  ///
  /// With [lights], a last pass adds the pools of the [LightConfig.extra]
  /// lights, if there are any.
  List<ShinePass> passes(
    TiltFrame frame, {
    BlendMode? defaultBlendMode,
    bool lights = false,
  }) => [
    for (final slot in _slots)
      if (ShineEffect.opacity(frame, slot.config) > 0.001)
        ShinePass(
          (bounds) => slot.shader(bounds, frame),
          slot.config.blendMode ??
              defaultBlendMode ??
              slot.config.effectiveBlendMode,
        ),
    if (lights && CardLightsEffect.lightsOf(frame).isNotEmpty)
      ShinePass(
        (bounds) => _lightSlot().shader(bounds, frame),
        BlendMode.srcATop,
      ),
  ];

  _ShineSlot _lightSlot() => (_lights ??= _ShineSlot(this))
    ..update(
      ShineConfig(
        type: ShineType.custom,
        effect: CardLightsEffect.new,
        alwaysVisible: true,
        useShader: _useShaders,
      ),
    );

  /// Releases the effects.
  void dispose() {
    _disposed = true;
    for (final slot in _slots) {
      slot.dispose();
    }
    _slots.clear();
    _lights?.dispose();
    _lights = null;
  }
}

class _ShineSlot {
  _ShineSlot(this.stack);

  final ShineStack stack;
  late ShineConfig config;
  ShineEffect? _effect;
  ShineType? _effectType;
  ShineEffect Function()? _effectFactory;
  _ShineImages? _images;

  // The last shader and what it was made for. A repaint with the same
  // inputs, for example while the content changes but the card does not
  // move, reuses it instead of building a new gradient.
  Shader? _lastShader;
  Rect? _lastBounds;
  TiltFrame? _lastFrame;
  ShineConfig? _lastConfig;
  bool? _lastUsedShader;

  void update(ShineConfig value) {
    config = value;
    if (_effectType != value.type || _effectFactory != value.effect) {
      _effect?.dispose();
      _effect = ShineEffect.forConfig(value);
      _effectType = value.type;
      _effectFactory = value.effect;
      // The next effect must not start with the images of this one.
      _images?.dispose();
      _images = null;
      _lastShader = null;
    }
    final effect = _effect;
    if (value.useShader &&
        effect is ShaderShineEffect &&
        ShaderPrograms.get(effect.programName) == null) {
      ShaderPrograms.load(effect.programName).then((program) {
        if (program != null) _changed();
      });
    }
  }

  void resolveImages(BuildContext context) {
    final effect = _effect;
    final providers = config.useShader && effect is ImageShineEffect
        ? effect.imagesOf(config)
        : const <ImageProvider?>[];
    if (providers.every((provider) => provider == null)) {
      _images?.dispose();
      _images = null;
    } else {
      (_images ??= _ShineImages(_changed)).resolve(providers, context);
    }
  }

  void _changed() {
    _lastShader = null;
    if (stack._disposed) return;
    if (this == stack._lights || stack._slots.contains(this)) {
      stack.onChanged();
    }
  }

  Shader shader(Rect bounds, TiltFrame frame) {
    final effect = _effect;
    // The extra lights have their own strength, whatever the key light's is.
    final opacity = effect is CardLightsEffect
        ? 1.0
        : ShineEffect.opacity(frame, config);
    if (effect == null || opacity <= 0.001) {
      return NoShineEffect.transparent(bounds);
    }
    // A shader effect paints with its gradient fallback until the program
    // has loaded; the switch must not be hidden by the cache.
    final usesShader =
        config.useShader &&
        effect is ShaderShineEffect &&
        ShaderPrograms.get(effect.programName) != null;
    final last = _lastShader;
    final lastFrame = _lastFrame;
    if (last != null &&
        bounds == _lastBounds &&
        lastFrame != null &&
        sameSurface(frame, lastFrame) &&
        usesShader == _lastUsedShader &&
        config == _lastConfig) {
      return last;
    }
    _lastBounds = bounds;
    _lastFrame = frame;
    _lastConfig = config;
    _lastUsedShader = usesShader;
    if (effect is ImageShineEffect) effect.images = _images?.images ?? const [];
    return _lastShader = effect.createShader(
      bounds,
      frame,
      usesShader ? config : _tinted(frame),
      opacity,
    );
  }

  /// [config] with its colours under the card's light. The fragment shaders
  /// do this themselves.
  ShineConfig _tinted(TiltFrame frame) {
    final light = frame.lighting?.color;
    if (light == null || light == const Color(0xFFFFFFFF)) return config;
    return config.copyWith(
      colors: [
        for (final c in config.effectiveColors)
          Color.from(
            alpha: c.a,
            red: c.r * light.r,
            green: c.g * light.g,
            blue: c.b * light.b,
          ),
      ],
    );
  }

  void dispose() {
    _effect?.dispose();
    _effect = null;
    _images?.dispose();
    _images = null;
    _lastShader = null;
  }
}

/// Resolves and holds the images of an [ImageShineEffect]. An image that
/// fails to load is reported like any other image error and then left out.
class _ShineImages {
  _ShineImages(this.onChanged);

  final VoidCallback onChanged;
  final List<ImageStream?> _streams = [];
  final List<ImageInfo?> _infos = [];
  final List<ImageStreamListener> _listeners = [];

  void _add() {
    final i = _streams.length;
    _streams.add(null);
    _infos.add(null);
    _listeners.add(
      ImageStreamListener((info, _) {
        _infos[i]?.dispose();
        _infos[i] = info;
        onChanged();
      }),
    );
  }

  List<ui.Image?> get images => [for (final info in _infos) info?.image];

  void resolve(List<ImageProvider?> providers, BuildContext context) {
    final configuration = createLocalImageConfiguration(context);
    while (_streams.length < providers.length) {
      _add();
    }
    for (var i = 0; i < _streams.length; i++) {
      final provider = i < providers.length ? providers[i] : null;
      final stream = provider?.resolve(configuration);
      final old = _streams[i];
      if (stream?.key == old?.key) continue;
      _streams[i] = stream;
      if (stream == null) {
        _infos[i]?.dispose();
        _infos[i] = null;
        onChanged();
      }
      // Until the new image is there, the old one stays.
      stream?.addListener(_listeners[i]);
      old?.removeListener(_listeners[i]);
    }
  }

  void dispose() {
    for (var i = 0; i < _streams.length; i++) {
      _streams[i]?.removeListener(_listeners[i]);
      _streams[i] = null;
      _infos[i]?.dispose();
      _infos[i] = null;
    }
  }
}

/// Blends [passes] over its child, like nested [ShaderMask]s. While there
/// are none it paints its child as is, without an extra compositing layer,
/// and the widget tree keeps its shape so the child keeps its state.
class ShineMask extends SingleChildRenderObjectWidget {
  /// Creates a mask.
  const ShineMask({super.key, required this.passes, super.child});

  /// The shaders to blend over the child, from the bottom up.
  final List<ShinePass> passes;

  @override
  RenderShineMask createRenderObject(BuildContext context) =>
      RenderShineMask(passes: passes);

  @override
  void updateRenderObject(BuildContext context, RenderShineMask renderObject) =>
      renderObject.passes = passes;
}

/// Render object of [ShineMask].
class RenderShineMask extends RenderProxyBox {
  /// Creates the render object.
  RenderShineMask({required List<ShinePass> passes}) : _passes = passes;

  // The layers of all passes but the last, whose layer is [layer].
  final List<LayerHandle<ShaderMaskLayer>> _inner = [];

  /// See [ShineMask.passes].
  List<ShinePass> get passes => _passes;
  List<ShinePass> _passes;
  set passes(List<ShinePass> value) {
    if (identical(value, _passes) || (value.isEmpty && _passes.isEmpty)) {
      return;
    }
    final wasActive = active;
    _passes = value;
    if (wasActive != active) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  /// Whether there is anything to blend over the child.
  bool get active => _passes.isNotEmpty;

  @override
  bool get alwaysNeedsCompositing => child != null && active;

  @override
  void paint(PaintingContext context, Offset offset) {
    final innerCount = child == null || !active ? 0 : _passes.length - 1;
    while (_inner.length > innerCount) {
      _inner.removeLast().layer = null;
    }
    if (child == null || !active) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    while (_inner.length < innerCount) {
      _inner.add(LayerHandle<ShaderMaskLayer>());
    }
    final outer = (layer as ShaderMaskLayer?) ?? ShaderMaskLayer();
    layer = outer;
    _paintPass(context, offset, _passes.length - 1, outer);
  }

  /// Paints pass [index] over the passes below it, down to the child.
  void _paintPass(
    PaintingContext context,
    Offset offset,
    int index,
    ShaderMaskLayer mask,
  ) {
    final pass = _passes[index];
    mask
      ..shader = pass.shaderCallback(Offset.zero & size)
      ..maskRect = offset & size
      ..blendMode = pass.blendMode;
    context.pushLayer(mask, (context, offset) {
      if (index == 0) {
        super.paint(context, offset);
        return;
      }
      final handle = _inner[index - 1];
      _paintPass(
        context,
        offset,
        index - 1,
        handle.layer ??= ShaderMaskLayer(),
      );
    }, offset);
  }

  @override
  void dispose() {
    for (final handle in _inner) {
      handle.layer = null;
    }
    _inner.clear();
    super.dispose();
  }
}
