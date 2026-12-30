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
@immutable
class LightConfig {
  /// Creates a light.
  const LightConfig({
    this.position = Offset.zero,
    this.elevation = 0.6,
    this.color = const Color(0xFFFFFFFF),
    this.intensity = 1,
    this.followTilt = 1,
  }) : assert(elevation > 0),
       assert(intensity >= 0),
       assert(followTilt >= 0);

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

  /// Returns a copy with the given fields replaced.
  LightConfig copyWith({
    Offset? position,
    double? elevation,
    Color? color,
    double? intensity,
    double? followTilt,
  }) => LightConfig(
    position: position ?? this.position,
    elevation: elevation ?? this.elevation,
    color: color ?? this.color,
    intensity: intensity ?? this.intensity,
    followTilt: followTilt ?? this.followTilt,
  );

  @override
  bool operator ==(Object other) =>
      other is LightConfig &&
      other.position == position &&
      other.elevation == elevation &&
      other.color == color &&
      other.intensity == intensity &&
      other.followTilt == followTilt;

  @override
  int get hashCode =>
      Object.hash(position, elevation, color, intensity, followTilt);
}
