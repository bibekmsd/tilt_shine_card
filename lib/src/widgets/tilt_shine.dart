import 'package:flutter/widgets.dart';

import '../models/shine_config.dart';
import '../models/tilt_quality.dart';
import 'shine_layer.dart';
import 'tilt_scope.dart';

/// Applies a shine to one part of a card, such as a logo, a border, a title
/// or a product image.
///
/// The child's own opaque pixels act as the mask: transparent areas stay
/// untouched. Place it anywhere inside a [TiltShineCard]; it follows that
/// card's tilt and its [TiltShineCard.quality].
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

class _TiltShineState extends State<TiltShine> {
  late final ShineStack _shine = ShineStack(() {
    if (mounted) setState(() {});
  });

  // What the stack was last given. `null` before the first build.
  TiltQuality? _quality;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Also called on every frame that the card moves in.
    final quality = TiltQualityScope.of(context);
    if (quality != _quality) {
      _quality = quality;
      _shine.update(widget.shine, quality: quality);
    }
    _shine.resolveImages(context);
  }

  @override
  void didUpdateWidget(TiltShine oldWidget) {
    super.didUpdateWidget(oldWidget);
    _shine
      ..update(widget.shine, quality: _quality ?? TiltQuality.high)
      ..resolveImages(context);
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ShineMask(
    passes: _shine.passes(
      TiltScope.of(context),
      defaultBlendMode: BlendMode.srcATop,
    ),
    child: widget.child,
  );
}
