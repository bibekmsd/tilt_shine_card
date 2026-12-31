import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The light that a card reflects: where it is, its colour and how strong
/// it is.
///
/// Without one, the light follows the tilt, as if it were fixed in the room
/// straight in front of the card. With one, the shine, the shadow and the
/// `edge` are all lit from the same place.
///
/// ```dart
/// TiltShineCard(
///   light: const LightConfig(
///     position: Offset(-0.5, -0.6),   // from the top left
///     color: Color(0xFFFFE0B2),       // warm
///     intensity: 1.2,
///   ),
///   child: MyCustomCard(),
/// )
/// ```
///
/// This is the key light. Add more with [extra], or start from
/// [LightConfig.studio]:
///
/// ```dart
/// const LightConfig(
///   position: Offset(-0.5, -0.6),
///   extra: [
///     CardLight(position: Offset(0.8, 0.5), color: Color(0xFF80B4FF)),
///     CardLight.rim(position: Offset(0.7, -0.7), color: Color(0xFFFF80AB)),
///   ],
/// )
/// ```
@immutable
class LightConfig {
  /// Creates a light.
  const LightConfig({
    this.position = Offset.zero,
    this.elevation = 0.6,
    this.color = const Color(0xFFFFFFFF),
    this.intensity = 1,
    this.followTilt = 1,
    this.extra = const [],
  }) : assert(elevation > 0),
       assert(intensity >= 0),
       assert(followTilt >= 0);

  /// Three-point lighting as in a photo studio: a warm key light from the
  /// top left, a weak cool fill from the bottom right and a rim light from
  /// behind the top right corner.
  const LightConfig.studio({
    Offset position = const Offset(-0.45, -0.5),
    double elevation = 0.7,
    Color color = const Color(0xFFFFF3E0),
    double intensity = 1,
    double followTilt = 1,
    List<CardLight> extra = studioLights,
  }) : this(
         position: position,
         elevation: elevation,
         color: color,
         intensity: intensity,
         followTilt: followTilt,
         extra: extra,
       );

  /// The fill and rim light of [LightConfig.studio].
  static const List<CardLight> studioLights = [
    CardLight(
      position: Offset(0.75, 0.6),
      color: Color(0xFF7FB2FF),
      intensity: 0.45,
      size: 1.3,
    ),
    CardLight.rim(position: Offset(0.75, -0.65), color: Color(0xFFE3F0FF)),
  ];

  /// Where the light hits a flat card, each axis from -1 (left, top) to 1
  /// (right, bottom).
  final Offset position;

  /// How far the light is in front of the card, on the scale of [position].
  /// A low light grazes the surface: it shades the `edge` more and brings
  /// out the relief of `ShineConfig.textured`.
  final double elevation;

  /// The colour of the light. It multiplies the colours of the shine and of
  /// the edge.
  final Color color;

  /// The strength of the light. Multiplies [ShineConfig.intensity], whose
  /// result is limited to 1.
  final double intensity;

  /// How far reflections move as the card turns. `0` pins them to
  /// [position], `1` moves them as far as a card without a light does.
  final double followTilt;

  /// More lights, each with its own position, colour and strength, such as
  /// a fill and a rim light. See [CardLight] for what they light.
  ///
  /// The pattern of the shine and the shadow follow only the key light.
  final List<CardLight> extra;

  /// Returns a copy with the given fields replaced.
  LightConfig copyWith({
    Offset? position,
    double? elevation,
    Color? color,
    double? intensity,
    double? followTilt,
    List<CardLight>? extra,
  }) => LightConfig(
    position: position ?? this.position,
    elevation: elevation ?? this.elevation,
    color: color ?? this.color,
    intensity: intensity ?? this.intensity,
    followTilt: followTilt ?? this.followTilt,
    extra: extra ?? this.extra,
  );

  @override
  bool operator ==(Object other) =>
      other is LightConfig &&
      other.position == position &&
      other.elevation == elevation &&
      other.color == color &&
      other.intensity == intensity &&
      other.followTilt == followTilt &&
      listEquals(other.extra, extra);

  @override
  int get hashCode => Object.hash(
    position,
    elevation,
    color,
    intensity,
    followTilt,
    Object.hashAll(extra),
  );
}

/// One more light on a card, besides the key light. See
/// [LightConfig.extra].
///
/// A plain [CardLight] stands in front of the card, like the key light. It
/// adds a pool of its colour to the face, over whatever shine the card has,
/// and shines on the `edge`. The pool shows also while the shine is faded
/// out, and with [ShineConfig.none].
///
/// A [CardLight.rim] stands behind the card. It draws a glowing line along
/// the border of the face on the light's side, following the card's
/// `borderRadius` or `shape`, and lights the walls of the `edge` there.
///
/// Both also light the relief of a `TiltEmboss`.
///
/// All plain lights together cost one compositing layer. Rim lights are
/// drawn directly and cost none.
@immutable
class CardLight {
  /// Creates a light in front of the card, such as a fill light.
  const CardLight({
    this.position = Offset.zero,
    this.elevation = 0.6,
    this.color = const Color(0xFFFFFFFF),
    this.intensity = 0.6,
    this.size = 1,
    this.followTilt = 1,
  }) : isRim = false,
       assert(elevation > 0),
       assert(intensity >= 0),
       assert(size > 0),
       assert(followTilt >= 0);

  /// Creates a light behind the card, on the side of [position].
  const CardLight.rim({
    this.position = const Offset(0.7, -0.7),
    this.elevation = 0.5,
    this.color = const Color(0xFFFFFFFF),
    this.intensity = 0.9,
    this.size = 0.09,
  }) : isRim = true,
       followTilt = 1,
       assert(elevation > 0),
       assert(intensity >= 0),
       assert(size > 0);

  /// Whether the light stands behind the card.
  final bool isRim;

  /// Where the light is, each axis from -1 (left, top) to 1 (right, bottom).
  final Offset position;

  /// How far the light is in front of the card, or behind it for a rim
  /// light, on the scale of [position].
  final double elevation;

  /// The colour of the light.
  final Color color;

  /// The strength of the light, from 0. Independent of
  /// [LightConfig.intensity].
  final double intensity;

  /// The radius of the pool, or how far a rim light reaches in from the
  /// border, as a fraction of the card's shorter side.
  final double size;

  /// How far the pool moves as the card turns, like
  /// [LightConfig.followTilt]. A rim light always follows the turned card.
  final double followTilt;

  /// Returns a copy with the given fields replaced.
  CardLight copyWith({
    Offset? position,
    double? elevation,
    Color? color,
    double? intensity,
    double? size,
    double? followTilt,
  }) => isRim
      ? CardLight.rim(
          position: position ?? this.position,
          elevation: elevation ?? this.elevation,
          color: color ?? this.color,
          intensity: intensity ?? this.intensity,
          size: size ?? this.size,
        )
      : CardLight(
          position: position ?? this.position,
          elevation: elevation ?? this.elevation,
          color: color ?? this.color,
          intensity: intensity ?? this.intensity,
          size: size ?? this.size,
          followTilt: followTilt ?? this.followTilt,
        );

  @override
  bool operator ==(Object other) =>
      other is CardLight &&
      other.isRim == isRim &&
      other.position == position &&
      other.elevation == elevation &&
      other.color == color &&
      other.intensity == intensity &&
      other.size == size &&
      other.followTilt == followTilt;

  @override
  int get hashCode => Object.hash(
    isRim,
    position,
    elevation,
    color,
    intensity,
    size,
    followTilt,
  );
}
