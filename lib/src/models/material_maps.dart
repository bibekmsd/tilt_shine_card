import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Your own textures for `ShineConfig.textured`, for engraved logos,
/// embossed lettering and other surfaces with real relief.
///
/// Every map is optional and stretched over the whole card. Any
/// [ImageProvider] works. Use opaque images: a map's transparency is not
/// read.
///
/// ```dart
/// ShineConfig.textured(
///   const MaterialMaps(
///     normal: AssetImage('assets/crest_normal.png'),
///     metallic: AssetImage('assets/crest_mask.png'),
///   ),
/// )
/// ```
@immutable
class MaterialMaps {
  /// Creates a set of maps.
  const MaterialMaps({
    this.foil,
    this.normal,
    this.roughness,
    this.metallic,
    this.height,
    this.normalStrength = 1,
    this.heightScale = 1,
    this.baseRoughness = 0.35,
  }) : assert(normalStrength >= 0),
       assert(heightScale >= 0),
       assert(baseRoughness >= 0 && baseRoughness <= 1);

  /// The colour of the foil. With it, the foil covers the card's content
  /// (where [metallic] allows); without it, only light and shade are added
  /// to the content.
  final ImageProvider? foil;

  /// A tangent-space normal map in the OpenGL convention (green points up),
  /// the bluish kind that most tools export.
  final ImageProvider? normal;

  /// How rough the surface is: black is a mirror, white is matte. Read from
  /// the red channel.
  final ImageProvider? roughness;

  /// Where the material is: white shows it, black leaves the card's content
  /// untouched. Read from the red channel.
  final ImageProvider? metallic;

  /// A height map: white is raised, black is sunk. Its slopes are added to
  /// those of [normal]. Read from the red channel.
  final ImageProvider? height;

  /// How strongly [normal] bends the light. `1` uses the map as it is.
  final double normalStrength;

  /// How deep the relief of [height] is.
  final double heightScale;

  /// The roughness used without a [roughness] map, from 0 to 1.
  final double baseRoughness;

  /// The maps in the order of the shader's samplers.
  List<ImageProvider?> get images => [
    foil,
    normal,
    roughness,
    metallic,
    height,
  ];

  @override
  bool operator ==(Object other) =>
      other is MaterialMaps &&
      listEquals(other.images, images) &&
      other.normalStrength == normalStrength &&
      other.heightScale == heightScale &&
      other.baseRoughness == baseRoughness;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(images),
    normalStrength,
    heightScale,
    baseRoughness,
  );
}
