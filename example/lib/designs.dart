import 'package:flutter/material.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'cards.dart';

/// A card design shown in the gallery and selectable in the playground.
class CardDesign {
  const CardDesign({
    required this.name,
    required this.description,
    required this.front,
    this.back,
    this.shine = ShineType.glare,
    this.intensity = 0.4,
    this.metalColors = ShineConfig.goldColors,
    this.maxAngle = 20,
    this.radius = 20,
  });

  final String name;
  final String description;
  final Widget front;
  final Widget? back;

  /// The shine this design looks best with.
  final ShineType shine;
  final double intensity;

  /// Colours used when the shine is metallic.
  final List<Color> metalColors;
  final double maxAngle;
  final double radius;

  ShineConfig shineConfig({ShineType? type, double? intensity}) {
    final t = type ?? shine;
    return ShineConfig(
      type: t,
      intensity: intensity ?? this.intensity,
      colors: t == ShineType.metallic ? metalColors : null,
      alwaysVisible: t != ShineType.glare,
    );
  }
}

const cardDesigns = <CardDesign>[
  CardDesign(
    name: 'Nebula Drake',
    description: 'Holographic shader, two-sided',
    front: CollectibleCard(),
    back: CardBack(),
    shine: ShineType.holographic,
    intensity: 0.55,
  ),
  CardDesign(
    name: 'Premium',
    description: 'Simple glare',
    front: PremiumCard(),
    intensity: 0.5,
    radius: 24,
  ),
  CardDesign(
    name: 'Aurum',
    description: 'Gold metallic, two-sided',
    front: MembershipCard(),
    back: MembershipCardBack(),
    shine: ShineType.metallic,
    intensity: 0.6,
    radius: 18,
  ),
  CardDesign(
    name: 'Alpenglow',
    description: 'Parallax layers',
    front: ParallaxCard(),
    intensity: 0.25,
    maxAngle: 14,
  ),
  CardDesign(
    name: 'Emblem',
    description: 'Selective shine on parts',
    front: SelectiveShineCard(),
    shine: ShineType.none,
  ),
];
