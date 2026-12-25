import 'package:flutter/widgets.dart';

import '../models/edge_config.dart';
import '../models/shine_config.dart';
import '../models/tilt_config.dart';
import 'tilt_shine_card.dart';

/// A simple tilt card with a glare, configured with plain values.
///
/// This is a shortcut for the most common setup. Use [TiltShineCard] for
/// metallic and holographic shine, shadows, edge shading and a controller.
class TiltCard extends StatelessWidget {
  /// Creates a simple tilt card.
  const TiltCard({
    super.key,
    required this.child,
    this.maxTilt = 0.35,
    this.perspective = 0.0015,
    this.shineIntensity = 0.4,
    this.borderRadius = 20,
    this.animationDuration = const Duration(milliseconds: 300),
    this.thickness = 0,
    this.edgeColor = const Color(0xFFD9D9D9),
  }) : assert(thickness >= 0);

  /// The card's content.
  final Widget child;

  /// Maximum rotation in radians.
  final double maxTilt;

  /// Strength of the perspective projection.
  final double perspective;

  /// Peak opacity of the glare, from 0 to 1.
  final double shineIntensity;

  /// Corner radius.
  final double borderRadius;

  /// Duration of the animation back to flat after release.
  final Duration animationDuration;

  /// How thick the card is, in logical pixels. `0` keeps it flat; larger
  /// values give it a solid edge that shows as it tilts.
  final double thickness;

  /// The colour of the edge when [thickness] is above 0.
  final Color edgeColor;

  @override
  Widget build(BuildContext context) {
    return TiltShineCard(
      tilt: TiltConfig(
        maxAngle: maxTilt * 57.29577951308232,
        perspective: perspective,
        resetDuration: animationDuration,
      ),
      shine: ShineConfig(intensity: shineIntensity),
      edge: thickness > 0
          ? EdgeConfig(thickness: thickness, color: edgeColor)
          : null,
      borderRadius: BorderRadius.circular(borderRadius),
      child: child,
    );
  }
}
