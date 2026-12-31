import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../controllers/tilt_controller.dart';
import '../models/card_shapes.dart';
import '../models/card_snapshot.dart';
import '../models/edge_config.dart';
import '../models/light_config.dart';
import '../models/shadow_config.dart';
import '../models/shine_config.dart';
import '../models/spin_config.dart';
import '../models/tilt_animation.dart';
import '../models/tilt_config.dart';
import 'portable_codec.dart';

/// A card described by data instead of widgets, so that it can be stored,
/// sent, and opened as a card that the recipient can turn.
///
/// ```dart
/// const card = PortableCard(
///   size: Size(320, 200),
///   shine: ShineConfig.gold(),
///   front: PortableFace(
///     fill: PortableFill([Color(0xFF1B2433), Color(0xFF3A4A6B)], angle: 45),
///     elements: [
///       PortableText(
///         'Ada Lovelace',
///         rect: Rect.fromLTWH(24, 140, 272, 36),
///         size: 26,
///         depth: 12,
///       ),
///     ],
///   ),
/// );
///
/// final link = card.toLink(Uri.parse('https://example.com/card'));
/// // On the other side:
/// PortableCardView(card: PortableCard.fromLink(link));
/// ```
///
/// Show it with `PortableCardView`. The package neither hosts anything nor
/// opens links: a link needs a page or a deep link of your app that shows
/// the view.
///
/// ## Data from others
///
/// [PortableCard.fromJson] and [PortableCard.fromLink] are made for data you
/// do not trust. They throw a [FormatException], and nothing else, for data
/// that is not a card, has a value of the wrong type, exceeds a limit (see
/// [maxElements], [maxTextLength], [maxLayers], [maxLinkDataLength]), has an
/// image that is not from an `https` address, or has a newer [version].
/// Numbers out of range are moved into it. Unknown fields are ignored, an
/// unknown name, such as that of a shine from a later release, gives the
/// default, and an unknown type of element becomes a [PortableCustom], which
/// shows nothing unless your app knows it.
///
/// [toJson] and [toLink] throw an [UnsupportedError] for what they cannot
/// represent, such as [ShineConfig.custom], [ShineConfig.textured] or a
/// [TiltConfig.resetCurve], and for what exceeds a limit or a range.
///
/// ## Format
///
/// The JSON leaves out what has its default. Colours are `"#RRGGBB"` or
/// `"#AARRGGBB"`; lengths are in logical pixels, angles in degrees, times in
/// milliseconds.
///
/// ```json
/// {
///   "v": 1,
///   "size": [320, 200],
///   "shape": "rectangle", "radius": 20,
///   "front": {
///     "fill": "#1B2433",
///     "items": [
///       {"type": "text", "text": "Ada", "rect": [24, 140, 272, 36],
///        "size": 26, "weight": 700, "color": "#FFFFFF", "align": "left",
///        "spacing": 0, "depth": 12, "rotation": 0},
///       {"type": "image", "url": "https://...", "fit": "cover",
///        "radius": 8, "label": "Portrait"},
///       {"type": "shape", "shape": "star", "radius": 0, "stroke": 0,
///        "fill": {"colors": ["#FFD54F", "#B8860B"], "angle": 90}},
///       {"type": "yourOwn", "data": {}}
///     ]
///   },
///   "back": {},
///   "shine": {"name": "gold", "intensity": 0.6},
///   "backShine": {"layers": ["chrome", "diamond"]},
///   "tilt": {"maxAngle": 20}, "swipe": true, "spin": {"direction": "both"},
///   "edge": {"thickness": 6}, "shadow": {},
///   "light": {"x": -0.5, "extra": [{"x": 0.8}, {"rim": true}]},
///   "animation": "orbit", "animationMs": 6000,
///   "label": "Membership card",
///   "pose": {"tiltX": 0.4, "spin": 180},
///   "extra": {}
/// }
/// ```
@immutable
class PortableCard {
  /// Creates a card.
  const PortableCard({
    required this.size,
    required this.front,
    this.back,
    this.shape = PortableOutline.rectangle,
    this.cornerRadius = 20,
    this.shine = const ShineConfig(),
    this.backShine,
    this.tilt = const TiltConfig(),
    this.spin = const SpinConfig(),
    this.edge,
    this.shadow,
    this.light,
    this.animation,
    this.animationDuration,
    this.semanticLabel,
    this.pose,
    this.extra = const {},
  });

  /// Reads what [toJson] wrote. Throws a [FormatException] if [json] is not
  /// a card.
  factory PortableCard.fromJson(Map<String, Object?> json) => decodeCard(json);

  /// Reads the card from a link made with [toLink], with the same [key].
  /// Throws a [FormatException] if there is none.
  factory PortableCard.fromLink(Uri link, {String key = 'card'}) =>
      decodeCardLink(link, key);

  /// The version of the format that this release writes, and the newest it
  /// reads. It only goes up when older releases could not make sense of the
  /// data.
  static const int version = 1;

  /// The most elements on one [PortableFace].
  static const int maxElements = 64;

  /// The most characters in one text or label.
  static const int maxTextLength = 1000;

  /// The most characters in the address of an image.
  static const int maxUrlLength = 2048;

  /// The most layers of a [ShineConfig.layered].
  static const int maxLayers = 4;

  /// The most characters that a card takes in a link.
  static const int maxLinkDataLength = 16384;

  /// The size of the card, each side from 16 to 2000 logical pixels.
  final Size size;

  /// The front.
  final PortableFace front;

  /// The back. Without one, the front shows on both sides.
  final PortableFace? back;

  /// The outline of the card.
  final PortableOutline shape;

  /// The radius of the corners. A large one gives round ends.
  final double cornerRadius;

  /// The light effect. All of the package's own can be used, also in a
  /// [ShineConfig.layered], but not [ShineConfig.custom] and
  /// [ShineConfig.textured].
  final ShineConfig shine;

  /// The light effect on the back, if it is another.
  final ShineConfig? backShine;

  /// How the card tilts. A [TiltConfig.resetCurve] other than the default
  /// cannot be written, nor can ignoring the reduce-motion setting.
  final TiltConfig tilt;

  /// How the card is swiped around, or `null` if it cannot be.
  final SpinConfig? spin;

  /// The thickness of the card.
  final EdgeConfig? edge;

  /// The shadow under the card.
  final ShadowConfig? shadow;

  /// The light on the card.
  final LightConfig? light;

  /// What the card does by itself.
  final PortableAnimation? animation;

  /// The duration of the [animation], from 0.2 to 60 seconds. `null` uses
  /// the usual one.
  final Duration? animationDuration;

  /// What screen readers say for the card.
  final String? semanticLabel;

  /// How the card stands when it opens. A frozen one cannot be turned by
  /// the recipient.
  final CardSnapshot? pose;

  /// Data for your app. JSON values only.
  final Map<String, Object?> extra;

  /// The card as JSON-compatible values. Throws an [UnsupportedError] if it
  /// has something that cannot be represented.
  Map<String, Object?> toJson() => encodeCard(this);

  /// A link to the card: [base] with the card's data as [key].
  ///
  /// The data goes into the fragment (`https://example.com/card#card=...`),
  /// which browsers do not send to the server, or with [inQuery] into the
  /// query (`https://example.com/card?card=...`). A fragment that is there
  /// already, such as the route in `https://example.com/#/card`, is kept. On
  /// the web, read `Uri.base` before `runApp`, as your router may change it.
  ///
  /// Numbers are rounded to five digits. A card with a few texts and shapes
  /// makes a link of 500 to 1500 characters, one with a dozen about 2500.
  /// Anyone who has the link can read what is in it: it is not encrypted.
  Uri toLink(Uri base, {String key = 'card', bool inQuery = false}) =>
      encodeCardLink(this, base, key, inQuery: inQuery);

  /// A controller that starts in the card's [pose], to pass to
  /// `PortableCardView`. Dispose it yourself.
  TiltShineController createController() {
    final pose = this.pose ?? const CardSnapshot();
    final controller = TiltShineController(initialTilt: pose.tilt)
      ..spinTo(pose.spin)
      ..spinXTo(pose.spinX);
    if (pose.frozen) controller.freeze();
    return controller;
  }

  /// Returns a copy with the given fields replaced. [clearPose] removes the
  /// [pose].
  PortableCard copyWith({
    Size? size,
    PortableFace? front,
    PortableFace? back,
    PortableOutline? shape,
    double? cornerRadius,
    ShineConfig? shine,
    ShineConfig? backShine,
    TiltConfig? tilt,
    SpinConfig? spin,
    EdgeConfig? edge,
    ShadowConfig? shadow,
    LightConfig? light,
    PortableAnimation? animation,
    Duration? animationDuration,
    String? semanticLabel,
    CardSnapshot? pose,
    bool clearPose = false,
    Map<String, Object?>? extra,
  }) => PortableCard(
    size: size ?? this.size,
    front: front ?? this.front,
    back: back ?? this.back,
    shape: shape ?? this.shape,
    cornerRadius: cornerRadius ?? this.cornerRadius,
    shine: shine ?? this.shine,
    backShine: backShine ?? this.backShine,
    tilt: tilt ?? this.tilt,
    spin: spin ?? this.spin,
    edge: edge ?? this.edge,
    shadow: shadow ?? this.shadow,
    light: light ?? this.light,
    animation: animation ?? this.animation,
    animationDuration: animationDuration ?? this.animationDuration,
    semanticLabel: semanticLabel ?? this.semanticLabel,
    pose: clearPose ? null : (pose ?? this.pose),
    extra: extra ?? this.extra,
  );

  @override
  bool operator ==(Object other) =>
      other is PortableCard &&
      other.size == size &&
      other.front == front &&
      other.back == back &&
      other.shape == shape &&
      other.cornerRadius == cornerRadius &&
      other.shine == shine &&
      other.backShine == backShine &&
      other.tilt == tilt &&
      other.spin == spin &&
      other.edge == edge &&
      other.shadow == shadow &&
      other.light == light &&
      other.animation == animation &&
      other.animationDuration == animationDuration &&
      other.semanticLabel == semanticLabel &&
      other.pose == pose &&
      _jsonEquals(other.extra, extra);

  @override
  int get hashCode => Object.hash(
    size,
    front,
    back,
    shape,
    cornerRadius,
    shine,
    backShine,
    tilt,
    spin,
    edge,
    shadow,
    light,
    animation,
    animationDuration,
    semanticLabel,
    pose,
    _jsonHash(extra),
  );
}

/// One side of a [PortableCard]: a background with elements on it.
@immutable
class PortableFace {
  /// Creates a face.
  const PortableFace({
    this.fill = const PortableFill([Color(0xFF1B2433)]),
    this.elements = const [],
  });

  /// The background.
  final PortableFill fill;

  /// What is on the face, from the bottom up. At most
  /// [PortableCard.maxElements].
  final List<PortableElement> elements;

  @override
  bool operator ==(Object other) =>
      other is PortableFace &&
      other.fill == fill &&
      listEquals(other.elements, elements);

  @override
  int get hashCode => Object.hash(fill, Object.hashAll(elements));
}

/// A colour, or a gradient of two to eight.
@immutable
class PortableFill {
  /// Creates a fill. One colour fills evenly.
  const PortableFill(this.colors, {this.angle = 90, this.radial = false});

  /// The colours, evenly spaced.
  final List<Color> colors;

  /// The direction in which the colours follow each other, in degrees: `0`
  /// from left to right, `90` from top to bottom, `45` from corner to corner.
  final double angle;

  /// Whether the colours follow each other from the middle outwards instead.
  final bool radial;

  @override
  bool operator ==(Object other) =>
      other is PortableFill &&
      listEquals(other.colors, colors) &&
      other.angle == angle &&
      other.radial == radial;

  @override
  int get hashCode => Object.hash(Object.hashAll(colors), angle, radial);
}

/// Something on a [PortableFace].
///
/// More kinds may be added, so give a `switch` over them a default.
@immutable
abstract final class PortableElement {
  const PortableElement({this.rect, this.depth = 0, this.rotation = 0});

  /// Where the element is on the card. `null` covers the whole card.
  final Rect? rect;

  /// How far the element moves as the card tilts, from -100 to 100, as in
  /// `TiltParallax`. One that covers the whole card is enlarged a little so
  /// that its edges stay hidden.
  final double depth;

  /// The rotation around the middle of [rect], in degrees clockwise.
  final double rotation;

  @override
  bool operator ==(Object other) =>
      other is PortableElement &&
      other.runtimeType == runtimeType &&
      other.rect == rect &&
      other.depth == depth &&
      other.rotation == rotation &&
      _jsonEquals(other._props, _props);

  @override
  int get hashCode =>
      Object.hash(runtimeType, rect, depth, rotation, _jsonHash(_props));

  List<Object?> get _props;
}

/// Text on a [PortableFace].
///
/// It wraps at the width of its [rect], starting at the top, and is made
/// smaller if it is still too large: fonts differ between devices.
final class PortableText extends PortableElement {
  /// Creates a text.
  const PortableText(
    this.text, {
    super.rect,
    super.depth,
    super.rotation,
    this.size = 16,
    this.weight = FontWeight.w400,
    this.color = const Color(0xFFFFFFFF),
    this.align = TextAlign.left,
    this.letterSpacing = 0,
  });

  /// The text, at most [PortableCard.maxTextLength] characters.
  final String text;

  /// The font size.
  final double size;

  /// The font weight.
  final FontWeight weight;

  /// The colour.
  final Color color;

  /// The alignment: left, center or right.
  final TextAlign align;

  /// Extra space between the letters.
  final double letterSpacing;

  @override
  List<Object?> get _props => [text, size, weight, color, align, letterSpacing];
}

/// A picture from the network on a [PortableFace].
///
/// `PortableCardView` loads none by itself: see its `imageBuilder`.
final class PortableImage extends PortableElement {
  /// Creates a picture.
  const PortableImage(
    this.url, {
    super.rect,
    super.depth,
    super.rotation,
    this.fit = BoxFit.cover,
    this.cornerRadius = 0,
    this.semanticLabel,
  });

  /// The address, which must start with `https://`. For pictures from
  /// elsewhere, such as your app's assets, use a [PortableCustom].
  final String url;

  /// The [url], for example to check its host.
  Uri get uri => Uri.parse(url);

  /// How the picture fills its [rect].
  final BoxFit fit;

  /// The radius of the corners.
  final double cornerRadius;

  /// What screen readers say for the picture.
  final String? semanticLabel;

  @override
  List<Object?> get _props => [url, fit, cornerRadius, semanticLabel];
}

/// A filled or outlined shape on a [PortableFace].
final class PortableShape extends PortableElement {
  /// Creates a shape.
  const PortableShape(
    this.shape, {
    super.rect,
    super.depth,
    super.rotation,
    this.fill = const PortableFill([Color(0xFFFFFFFF)]),
    this.cornerRadius = 0,
    this.stroke = 0,
  });

  /// The outline.
  final PortableOutline shape;

  /// The colours.
  final PortableFill fill;

  /// The radius of the corners.
  final double cornerRadius;

  /// The width of the line drawn along the inside of the outline. `0` fills
  /// the shape.
  final double stroke;

  @override
  List<Object?> get _props => [shape, fill, cornerRadius, stroke];
}

/// An element that your app draws, in the `elementBuilder` of
/// `PortableCardView`.
///
/// Elements of a [type] this release does not know are read as these too.
/// Without a builder for them, they show nothing.
final class PortableCustom extends PortableElement {
  /// Creates an element of your own. [type] must not be `text`, `image` or
  /// `shape`.
  const PortableCustom(
    this.type, {
    super.rect,
    super.depth,
    super.rotation,
    this.data = const {},
  });

  /// What it is.
  final String type;

  /// Your data. JSON values only. When it was read, it may come from anyone:
  /// check it before you use it.
  final Map<String, Object?> data;

  @override
  List<Object?> get _props => [type, data];
}

/// The outline of a [PortableCard] or a [PortableShape]. It touches all
/// sides of its rectangle.
enum PortableOutline {
  /// A rectangle.
  rectangle,

  /// An ellipse. A circle if it is as wide as it is high.
  oval,

  /// A triangle with a corner at the top.
  triangle,

  /// A hexagon with a corner at the top.
  hexagon,

  /// A star with five points. Its corners are not rounded.
  star;

  /// The outline as a border, for `TiltShineCard.shape`.
  ShapeBorder toBorder({double cornerRadius = 0}) => switch (this) {
    rectangle => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(cornerRadius),
    ),
    oval => const OvalBorder(),
    triangle => PolygonCardBorder(sides: 3, cornerRadius: cornerRadius),
    hexagon => PolygonCardBorder.hexagon(cornerRadius: cornerRadius),
    star => const PathCardBorder(_star),
  };

  static Path _star(Size size) {
    final points = [
      for (var i = 0; i < 10; i++)
        Offset.fromDirection(
          math.pi * (i / 5 - 0.5),
          i.isEven ? 1 : 0.382, // As in a star drawn with five straight lines.
        ),
    ];
    final x = points.map((p) => p.dx), y = points.map((p) => p.dy);
    final left = x.reduce(math.min), top = y.reduce(math.min);
    final width = x.reduce(math.max) - left, height = y.reduce(math.max) - top;
    return Path()..addPolygon([
      for (final p in points)
        Offset(
          (p.dx - left) / width * size.width,
          (p.dy - top) / height * size.height,
        ),
    ], true);
  }
}

/// What a [PortableCard] does by itself: one of the package's animations.
enum PortableAnimation {
  /// [TiltAnimation.orbit].
  orbit(TiltAnimation.orbit()),

  /// [TiltAnimation.float].
  float(TiltAnimation.float()),

  /// [TiltAnimation.sway].
  sway(TiltAnimation.sway()),

  /// [TiltAnimation.breathe].
  breathe(TiltAnimation.breathe()),

  /// [TiltAnimation.showcase].
  showcase(TiltAnimation.showcase()),

  /// [TiltAnimation.shineSweep].
  shineSweep(TiltAnimation.shineSweep()),

  /// [TiltAnimation.reveal]. Runs once, when the card opens.
  reveal(TiltAnimation.reveal()),

  /// [TiltAnimation.celebrate]. Runs once, when the card opens.
  celebrate(TiltAnimation.celebrate());

  const PortableAnimation(this._usual);

  final TiltAnimation _usual;

  /// The animation, for `TiltShineCard.animation`.
  TiltAnimation toAnimation([Duration? duration]) => duration == null
      ? _usual
      : switch (this) {
          orbit => TiltAnimation.orbit(duration: duration),
          float => TiltAnimation.float(duration: duration),
          sway => TiltAnimation.sway(duration: duration),
          breathe => TiltAnimation.breathe(duration: duration),
          showcase => TiltAnimation.showcase(duration: duration),
          shineSweep => TiltAnimation.shineSweep(duration: duration),
          reveal => TiltAnimation.reveal(duration: duration),
          celebrate => TiltAnimation.celebrate(duration: duration),
        };
}

bool _jsonEquals(Object? a, Object? b) => switch ((a, b)) {
  (final Map<Object?, Object?> a, final Map<Object?, Object?> b) =>
    a.length == b.length &&
        a.keys.every((k) => b.containsKey(k) && _jsonEquals(a[k], b[k])),
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length &&
        Iterable<int>.generate(a.length).every((i) => _jsonEquals(a[i], b[i])),
  _ => a == b,
};

int _jsonHash(Object? value) => switch (value) {
  final Map<Object?, Object?> map => Object.hashAllUnordered([
    for (final MapEntry(:key, :value) in map.entries)
      Object.hash(key, _jsonHash(value)),
  ]),
  final List<Object?> list => Object.hashAll(list.map(_jsonHash)),
  _ => value.hashCode,
};
