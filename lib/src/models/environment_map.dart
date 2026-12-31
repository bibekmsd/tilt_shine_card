import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// What the environment of an [EnvironmentMap] is made of.
enum EnvironmentKind {
  /// A dark room with softboxes and a strip light. Needs no image.
  studio,

  /// A low sun over the sea. Needs no image.
  sunset,

  /// An equirectangular panorama: 360° wide and 180° high.
  panorama,

  /// Any other picture, which hangs in front of the card and is mirrored at
  /// its borders.
  picture,
}

/// The surroundings that `ShineConfig.environment` reflects, and how
/// polished the card is.
///
/// ```dart
/// ShineConfig.environment(map: EnvironmentMap.sunset(roughness: 0.2))
/// ShineConfig.environment(
///   map: EnvironmentMap.panorama(AssetImage('assets/city_360.jpg')),
/// )
/// ```
@immutable
class EnvironmentMap {
  /// A photo studio: softboxes and a strip light in a dark room.
  const EnvironmentMap.studio({
    this.roughness = 0,
    this.fresnel = 0.6,
    this.distortion = 0.3,
    this.zoom = 1,
  }) : kind = EnvironmentKind.studio,
       image = null,
       assert(roughness >= 0 && roughness <= 1),
       assert(fresnel >= 0 && fresnel <= 1),
       assert(distortion >= 0),
       assert(zoom > 0);

  /// A sunset over the sea.
  const EnvironmentMap.sunset({
    this.roughness = 0,
    this.fresnel = 0.6,
    this.distortion = 0.3,
    this.zoom = 1,
  }) : kind = EnvironmentKind.sunset,
       image = null,
       assert(roughness >= 0 && roughness <= 1),
       assert(fresnel >= 0 && fresnel <= 1),
       assert(distortion >= 0),
       assert(zoom > 0);

  /// Your own equirectangular panorama, twice as wide as it is high. Its
  /// centre shows on a flat card. 1024 x 512 pixels are plenty.
  const EnvironmentMap.panorama(
    ImageProvider this.image, {
    this.roughness = 0,
    this.fresnel = 0.6,
    this.distortion = 0.3,
    this.zoom = 1,
  }) : kind = EnvironmentKind.panorama,
       assert(roughness >= 0 && roughness <= 1),
       assert(fresnel >= 0 && fresnel <= 1),
       assert(distortion >= 0),
       assert(zoom > 0);

  /// Any picture, such as a photo of a room or a painted gradient.
  const EnvironmentMap.picture(
    ImageProvider this.image, {
    this.roughness = 0,
    this.fresnel = 0.6,
    this.distortion = 0.3,
    this.zoom = 1,
  }) : kind = EnvironmentKind.picture,
       assert(roughness >= 0 && roughness <= 1),
       assert(fresnel >= 0 && fresnel <= 1),
       assert(distortion >= 0),
       assert(zoom > 0);

  /// What is reflected.
  final EnvironmentKind kind;

  /// The image of a [EnvironmentKind.panorama] or
  /// [EnvironmentKind.picture]. Until it has loaded, or if it cannot be
  /// loaded, the studio is reflected.
  final ImageProvider? image;

  /// How blurred the reflection is, from 0 (a mirror) to 1 (satin).
  final double roughness;

  /// How much stronger the reflection gets toward the border and as the
  /// card turns away, from 0 (the same everywhere) to 1.
  final double fresnel;

  /// How uneven the surface is. `0` is a perfectly flat mirror; higher
  /// values bend the reflection.
  final double distortion;

  /// Magnifies the reflection: `2` shows half as much of the environment.
  final double zoom;

  /// The colours used unless the shine has its own.
  List<Color> get defaultColors => switch (kind) {
    EnvironmentKind.studio => studioColors,
    EnvironmentKind.sunset => sunsetColors,
    EnvironmentKind.panorama || EnvironmentKind.picture => imageColors,
  };

  /// Default colours of [EnvironmentMap.studio]: the lamps, the walls and
  /// the floor.
  static const List<Color> studioColors = [
    Color(0xFFFFFFFF),
    Color(0xFF5B6675),
    Color(0xFF12161D),
  ];

  /// Default colours of [EnvironmentMap.sunset]: the sun, the horizon, the
  /// sky and the sea.
  static const List<Color> sunsetColors = [
    Color(0xFFFFF1C1),
    Color(0xFFFF7A3D),
    Color(0xFF3B2A78),
    Color(0xFF151A3A),
  ];

  /// Default colours for an image: the first one tints it. The others are
  /// used only where the image cannot be shown.
  static const List<Color> imageColors = [
    Color(0xFFFFFFFF),
    Color(0xFF5B6675),
    Color(0xFF12161D),
  ];

  @override
  bool operator ==(Object other) =>
      other is EnvironmentMap &&
      other.kind == kind &&
      other.image == image &&
      other.roughness == roughness &&
      other.fresnel == fresnel &&
      other.distortion == distortion &&
      other.zoom == zoom;

  @override
  int get hashCode =>
      Object.hash(kind, image, roughness, fresnel, distortion, zoom);
}
