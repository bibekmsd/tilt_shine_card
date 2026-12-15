import 'package:flutter/widgets.dart';

import '../widgets/tilt_scope.dart';

/// Moves its child with the enclosing card's tilt to create depth.
///
/// Place several inside a [Stack] in a [TiltShineCard]'s child. Positive
/// [depth] moves the layer toward the pointer, as if it floats above the
/// card; negative depth moves it away, as if it sits behind the surface.
///
/// ```dart
/// Stack(children: [
///   TiltParallax(depth: -12, child: background),
///   TiltParallax(depth: 18, child: character),
///   TiltParallax(depth: 28, child: title),
/// ])
/// ```
class TiltParallax extends StatelessWidget {
  /// Creates a parallax layer.
  const TiltParallax({
    super.key,
    required this.depth,
    this.scale = 1,
    required this.child,
  });

  /// Maximum offset in logical pixels at full tilt.
  final double depth;

  /// Scale applied to the layer. Background layers usually need a little
  /// over-scaling, such as `1.1`, so their edges stay hidden as they move.
  final double scale;

  /// The layer.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tilt = TiltScope.of(context).tilt;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.translationValues(tilt.dx * depth, tilt.dy * depth, 0)
        ..multiply(Matrix4.diagonal3Values(scale, scale, 1)),
      child: child,
    );
  }
}
