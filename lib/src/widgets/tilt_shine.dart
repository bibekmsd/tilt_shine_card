import 'package:flutter/widgets.dart';

import '../models/shine_config.dart';
import 'shine_layer.dart';
import 'tilt_scope.dart';

/// Applies a shine to one part of a card, such as a logo, a border, a title
/// or a product image.
///
/// The child's own opaque pixels act as the mask: transparent areas stay
/// untouched. Place it anywhere inside a [TiltShineCard]; it follows that
/// card's tilt.
///
/// ```dart
/// TiltShineCard(
///   shine: ShineConfig.none,
///   child: Stack(children: [
///     background,
///     TiltShine(
///       shine: const ShineConfig.gold(),
///       child: Image.asset('assets/logo.png'),
///     ),
///   ]),
/// )
/// ```
class TiltShine extends StatefulWidget {
  /// Creates a selective shine.
  const TiltShine({
    super.key,
    this.shine = const ShineConfig(
      type: ShineType.metallic,
      intensity: 0.9,
      alwaysVisible: true,
    ),
    required this.child,
  });

  /// The light effect. Its blend mode defaults to [BlendMode.srcATop], which
  /// keeps the light inside the child's opaque pixels.
  final ShineConfig shine;

  /// The widget to shine. It also defines the mask.
  final Widget child;

  @override
  State<TiltShine> createState() => _TiltShineState();
}

class _TiltShineState extends State<TiltShine>
    with ShineEffectStateMixin<TiltShine> {
  @override
  ShineConfig get shineConfig => widget.shine;

  @override
  void initState() {
    super.initState();
    syncShineEffect();
  }

  @override
  void didUpdateWidget(TiltShine oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncShineEffect();
  }

  @override
  Widget build(BuildContext context) {
    final frame = TiltScope.of(context);
    if (widget.shine.type == ShineType.none) return widget.child;
    return ShaderMask(
      blendMode: widget.shine.blendMode ?? BlendMode.srcATop,
      shaderCallback: (bounds) => shineShader(bounds, frame),
      child: widget.child,
    );
  }
}
