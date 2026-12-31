import 'package:flutter/widgets.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

/// Something the playground can switch to, and the code that creates it.
typedef Option<T> = ({String label, T value, String code});

/// Every shine and material. The first is the design's own; see
/// `CardDesign.shineConfig`.
const shineOptions = <Option<ShineConfig>>[
  (label: 'None', value: ShineConfig.none, code: 'none'),
  (label: 'Glare', value: ShineConfig(), code: ''),
  (label: 'Silver', value: ShineConfig.silver(), code: 'silver'),
  (label: 'Gold', value: ShineConfig.gold(), code: 'gold'),
  (label: 'Holo', value: ShineConfig.holographic(), code: 'holographic'),
  (label: 'Cosmos', value: ShineConfig.cosmos(), code: 'cosmos'),
  (label: 'Galaxy', value: ShineConfig.galaxy(), code: 'galaxy'),
  (label: 'Etched', value: ShineConfig.etched(), code: 'etched'),
  (label: 'Pearl', value: ShineConfig.pearlescent(), code: 'pearlescent'),
  (label: 'Brushed', value: ShineConfig.brushedMetal(), code: 'brushedMetal'),
  (label: 'Cracked ice', value: ShineConfig.crackedIce(), code: 'crackedIce'),
  (label: 'Carbon', value: ShineConfig.carbonFiber(), code: 'carbonFiber'),
  (label: 'Glass', value: ShineConfig.glass(), code: 'glass'),
  (label: 'Embossed', value: ShineConfig.embossedFoil(), code: 'embossedFoil'),
  (label: 'Diamond', value: ShineConfig.diamond(), code: 'diamond'),
  (label: 'Prismatic', value: ShineConfig.prismatic(), code: 'prismatic'),
  (label: 'Aurora', value: ShineConfig.aurora(), code: 'aurora'),
  (label: 'Chrome', value: ShineConfig.chrome(), code: 'chrome'),
  (label: 'Matte', value: ShineConfig.matteMetallic(), code: 'matteMetallic'),
  (label: 'Studio', value: ShineConfig.environment(), code: 'environment'),
  (
    label: 'Hologram',
    value: ShineConfig.securityHologram(),
    code: 'securityHologram',
  ),
];

/// The looping animations.
const animationOptions = <Option<TiltAnimation?>>[
  (label: 'Still', value: null, code: ''),
  (label: 'Orbit', value: TiltAnimation.orbit(), code: 'orbit'),
  (label: 'Float', value: TiltAnimation.float(), code: 'float'),
  (label: 'Sway', value: TiltAnimation.sway(), code: 'sway'),
  (label: 'Breathe', value: TiltAnimation.breathe(), code: 'breathe'),
  (label: 'Showcase', value: TiltAnimation.showcase(), code: 'showcase'),
  (label: 'Shine sweep', value: TiltAnimation.shineSweep(), code: 'shineSweep'),
];

/// The code for the card that the playground shows.
String cardCode({
  required Option<ShineConfig> shine,
  required double intensity,
  required Option<TiltAnimation?> animation,
  required double maxAngle,
  required Size size,
  required double radius,
  required bool round,
  required double thickness,
  required double bevel,
  required bool twoSided,
}) {
  final amount = intensity.toStringAsFixed(2);
  final shineCode = switch (shine.code) {
    'none' => 'ShineConfig.none',
    '' => 'const ShineConfig(intensity: $amount)',
    final name => 'const ShineConfig.$name(intensity: $amount)',
  };
  return [
    'SizedBox(',
    '  width: ${size.width.round()},',
    '  height: ${size.height.round()},',
    '  child: TiltShineCard(',
    '    tilt: const TiltConfig(maxAngle: ${maxAngle.round()}),',
    '    shine: $shineCode,',
    '    shadow: const ShadowConfig(),',
    if (thickness > 0)
      '    edge: const EdgeConfig(thickness: ${thickness.round()}'
          '${bevel > 0 ? ', bevel: ${bevel.round()}, highlight: 0.8' : ''}),',
    if (animation.value != null)
      '    animation: const TiltAnimation.${animation.code}(),',
    if (round)
      '    shape: const CircleBorder(),'
    else
      '    borderRadius: BorderRadius.circular(${radius.round()}),',
    '    spin: const SpinConfig(),',
    if (twoSided) '    back: const MyCardBack(),',
    '    child: const MyCard(),',
    '  ),',
    ')',
  ].join('\n');
}
