import 'dart:convert';
import 'dart:ui' show ColorSpace;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/physics.dart';

import '../models/card_snapshot.dart';
import '../models/edge_config.dart';
import '../models/environment_map.dart';
import '../models/light_config.dart';
import '../models/security_hologram.dart';
import '../models/shadow_config.dart';
import '../models/shine_config.dart';
import '../models/spin_config.dart';
import '../models/tilt_config.dart';
import 'portable_card.dart';

// The JSON format of [PortableCard], documented there. Not exported.
//
// Each kind of object has one function that lists its fields. It is used to
// read and to write, so the two cannot drift apart: a [_Reader] takes the
// fields from JSON and a [_Writer] puts them into JSON, and both return the
// value, from which the object is built. After writing, that object must
// equal the original; if it does not, the original has something that the
// format lacks.

/// The names of the shines in the format. To add one, add a line. Names are
/// part of the format: never change one.
const Map<String, ShineConfig> _shines = {
  'none': ShineConfig.none,
  'glare': ShineConfig(),
  'silver': ShineConfig.silver(),
  'gold': ShineConfig.gold(),
  'holographic': ShineConfig.holographic(),
  'cosmos': ShineConfig.cosmos(),
  'galaxy': ShineConfig.galaxy(),
  'etched': ShineConfig.etched(),
  'pearlescent': ShineConfig.pearlescent(),
  'brushedMetal': ShineConfig.brushedMetal(),
  'crackedIce': ShineConfig.crackedIce(),
  'carbonFiber': ShineConfig.carbonFiber(),
  'glass': ShineConfig.glass(),
  'embossedFoil': ShineConfig.embossedFoil(),
  'diamond': ShineConfig.diamond(),
  'prismatic': ShineConfig.prismatic(),
  'aurora': ShineConfig.aurora(),
  'chrome': ShineConfig.chrome(),
  'matteMetallic': ShineConfig.matteMetallic(),
  'studio': ShineConfig.environment(),
  'sunset': ShineConfig.environment(map: EnvironmentMap.sunset()),
  'securityHologram': ShineConfig.securityHologram(),
};

/// See [PortableCard.toJson].
Map<String, Object?> encodeCard(PortableCard card) =>
    _encode(card, digits: null);

Map<String, Object?> _encode(PortableCard card, {required int? digits}) {
  final writer = _Writer('card', digits)..json['v'] = PortableCard.version;
  _card(writer, card);
  return writer.json;
}

/// See [PortableCard.fromJson].
PortableCard decodeCard(Map<String, Object?> json) {
  final version = json['v'];
  if (version is! num || !(version >= 1)) {
    throw const FormatException('Not a card: it has no version.');
  }
  if (version >= PortableCard.version + 1) {
    throw FormatException(
      'The card has version $version of the format; this release reads '
      'version ${PortableCard.version}.',
    );
  }
  for (final key in ['size', 'front']) {
    if (json[key] == null) throw FormatException('Not a card: it has no $key.');
  }
  return _card(
    _Reader('card', json),
    const PortableCard(size: Size.zero, front: PortableFace()),
  );
}

// ---- Links ----

/// See [PortableCard.toLink].
Uri encodeCardLink(
  PortableCard card,
  Uri base,
  String key, {
  required bool inQuery,
}) {
  _checkKey(key);
  final data = base64Url
      .encode(utf8.encode(jsonEncode(_encode(card, digits: 5))))
      .replaceAll('=', '');
  if (data.length > PortableCard.maxLinkDataLength) {
    throw UnsupportedError(
      'The card takes ${data.length} characters in a link, more than the '
      'limit of ${PortableCard.maxLinkDataLength}.',
    );
  }
  // Sharing on from a link that was opened replaces the card in it.
  final query = _without(base.query, key);
  final (route, rest) = _splitFragment(base.fragment);
  final params = _without(rest, key);
  String add(String params) => '$params${params.isEmpty ? '' : '&'}$key=$data';
  final fragment = inQuery ? params : add(params);
  final link = base.replace(
    query: inQuery ? add(query) : query,
    fragment: [
      if (route.isNotEmpty) route,
      if (fragment.isNotEmpty) fragment,
    ].join('?'),
  );
  // An empty query or fragment would leave its mark behind.
  final text = link.toString();
  return text.endsWith('#') || text.contains('?#') || text.endsWith('?')
      ? Uri.parse(
          text
              .replaceFirst(RegExp(r'#$'), '')
              .replaceFirst(RegExp(r'\?(?=#|$)'), ''),
        )
      : link;
}

/// See [PortableCard.fromLink].
PortableCard decodeCardLink(Uri link, String key) {
  _checkKey(key);
  final data =
      _param(link.query, key) ?? _param(_splitFragment(link.fragment).$2, key);
  if (data == null || data.isEmpty) {
    throw const FormatException('The link has no card.');
  }
  if (data.length > PortableCard.maxLinkDataLength) {
    throw FormatException(
      'The card in the link is too long: ${data.length} characters.',
    );
  }
  final text = utf8.decode(base64Url.decode(base64Url.normalize(data)));
  _checkNesting(text);
  final json = jsonDecode(text);
  if (json is! Map<String, Object?>) {
    throw const FormatException('Not a card.');
  }
  return decodeCard(json);
}

void _checkKey(String key) {
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(key)) {
    throw ArgumentError.value(key, 'key', 'Use letters and digits only');
  }
}

/// The route and the parameters in `/route?a=b`, `/route` or `a=b`.
(String, String) _splitFragment(String fragment) {
  final at = fragment.indexOf('?');
  if (at >= 0) return (fragment.substring(0, at), fragment.substring(at + 1));
  return fragment.startsWith('/') || !fragment.contains('=')
      ? (fragment, '')
      : ('', fragment);
}

// By hand, as the parameters of others may not be valid: Uri then throws
// something else than a FormatException.
String? _param(String params, String key) {
  for (final param in params.split('&')) {
    if (param.startsWith('$key=')) return param.substring(key.length + 1);
  }
  return null;
}

String _without(String params, String key) => [
  for (final param in params.split('&'))
    if (param.isNotEmpty && !param.startsWith('$key=')) param,
].join('&');

const int _maxNesting = 16;

/// JSON that is nested deeply can exhaust the stack of the parser.
void _checkNesting(String json) {
  var depth = 0;
  var inString = false;
  for (var i = 0; i < json.length; i++) {
    switch (json.codeUnitAt(i)) {
      case 0x5C when inString: // A backslash escapes the next character.
        i++;
      case 0x22:
        inString = !inString;
      case 0x5B || 0x7B when !inString:
        if (++depth > _maxNesting) {
          throw const FormatException('The card is nested too deeply.');
        }
      case 0x5D || 0x7D when !inString:
        depth--;
    }
  }
}

// ---- The objects ----

PortableCard _card(_Fields f, PortableCard v) {
  final swipe = f.flag('swipe', true, v.spin != null);
  return PortableCard(
    size: f.size('size', v.size, 16, 2000),
    shape: f.name(
      'shape',
      PortableOutline.values,
      PortableOutline.rectangle,
      v.shape,
    ),
    cornerRadius: f.number('radius', 20, v.cornerRadius, 0, 1000),
    front: f.optional('front', const PortableFace(), v.front, _face)!,
    back: f.optional('back', const PortableFace(), v.back, _face),
    shine: f.shine('shine', v.shine) ?? const ShineConfig(),
    backShine: f.shine('backShine', v.backShine),
    tilt: f.object('tilt', const TiltConfig(), v.tilt, _tilt),
    spin: swipe
        ? f.object(
            'spin',
            const SpinConfig(),
            v.spin ?? const SpinConfig(),
            _spin,
          )
        : null,
    edge: f.optional('edge', const EdgeConfig(), v.edge, _edge),
    shadow: f.optional('shadow', const ShadowConfig(), v.shadow, _shadow),
    light: f.optional('light', const LightConfig(), v.light, _light),
    animation: f.optionalName(
      'animation',
      PortableAnimation.values,
      null,
      v.animation,
    ),
    animationDuration: f.optionalTime(
      'animationMs',
      v.animationDuration,
      200,
      60000,
    ),
    semanticLabel: f.optionalText(
      'label',
      v.semanticLabel,
      PortableCard.maxTextLength,
    ),
    pose: f.optional('pose', const CardSnapshot(), v.pose, _pose),
    extra: f.data('extra', v.extra),
  );
}

PortableFace _face(_Fields f, PortableFace d, PortableFace v) => PortableFace(
  fill: f.fill('fill', d.fill, v.fill),
  elements: f.elements('items', v.elements),
);

PortableFill _gradient(_Fields f, PortableFill d, PortableFill v) =>
    PortableFill(
      f.colors('colors', d.colors, v.colors) ?? d.colors,
      angle: f.number('angle', d.angle, v.angle, -360, 360),
      radial: f.flag('radial', d.radial, v.radial),
    );

TiltConfig _tilt(_Fields f, TiltConfig d, TiltConfig v) => TiltConfig(
  maxAngle: f.number('maxAngle', d.maxAngle, v.maxAngle, 0, 90),
  perspective: f.number('perspective', d.perspective, v.perspective, 0, 0.01),
  enableTouch: f.flag('touch', d.enableTouch, v.enableTouch),
  enableMouse: f.flag('mouse', d.enableMouse, v.enableMouse),
  resetOnRelease: f.flag('reset', d.resetOnRelease, v.resetOnRelease),
  axis: f.name('axis', TiltAxis.values, d.axis, v.axis),
  invert: f.flag('invert', d.invert, v.invert),
  hoverScale: f.number('hoverScale', d.hoverScale, v.hoverScale, 0.5, 2),
  followDuration: f.time('followMs', d.followDuration, v.followDuration, 5000),
  resetDuration: f.time('resetMs', d.resetDuration, v.resetDuration, 10000),
  releaseSpring: f.optional(
    'releaseSpring',
    TiltConfig.bouncySpring,
    v.releaseSpring,
    _spring,
  ),
  pivot: Alignment(
    f.number('pivotX', d.pivot.x, v.pivot.x, -2, 2),
    f.number('pivotY', d.pivot.y, v.pivot.y, -2, 2),
  ),
);

SpinConfig _spin(_Fields f, SpinConfig d, SpinConfig v) => SpinConfig(
  sensitivity: f.number('sensitivity', d.sensitivity, v.sensitivity, 0.01, 10),
  momentum: f.number('momentum', d.momentum, v.momentum, 0, 5),
  snapToFace: f.flag('snap', d.snapToFace, v.snapToFace),
  spring: f.object('spring', d.spring, v.spring, _spring),
  friction: f.number('friction', d.friction, v.friction, 0.0001, 0.99),
  direction: f.name(
    'direction',
    SpinDirection.values,
    d.direction,
    v.direction,
  ),
);

// The ranges keep it from swinging for minutes.
SpringDescription _spring(
  _Fields f,
  SpringDescription d,
  SpringDescription v,
) => SpringDescription(
  mass: f.number('mass', d.mass, v.mass, 0.1, 5),
  stiffness: f.number('stiffness', d.stiffness, v.stiffness, 1, 2000),
  damping: f.number('damping', d.damping, v.damping, 1, 200),
);

EdgeConfig _edge(_Fields f, EdgeConfig d, EdgeConfig v) => EdgeConfig(
  thickness: f.number('thickness', d.thickness, v.thickness, 0, 100),
  color: f.color('color', d.color, v.color),
  shading: f.number('shading', d.shading, v.shading, 0, 1),
  bevel: f.number('bevel', d.bevel, v.bevel, 0, 50),
  highlight: f.number('highlight', d.highlight, v.highlight, 0, 1),
  texture: f.name('texture', EdgeTexture.values, d.texture, v.texture),
);

ShadowConfig _shadow(_Fields f, ShadowConfig d, ShadowConfig v) => ShadowConfig(
  color: f.color('color', d.color, v.color),
  blurRadius: f.number('blur', d.blurRadius, v.blurRadius, 0, 200),
  spreadRadius: f.number('spread', d.spreadRadius, v.spreadRadius, -200, 200),
  offset: Offset(
    f.number('x', d.offset.dx, v.offset.dx, -500, 500),
    f.number('y', d.offset.dy, v.offset.dy, -500, 500),
  ),
  maxShift: f.number('shift', d.maxShift, v.maxShift, -200, 200),
);

LightConfig _light(_Fields f, LightConfig d, LightConfig v) => LightConfig(
  position: Offset(
    f.number('x', d.position.dx, v.position.dx, -5, 5),
    f.number('y', d.position.dy, v.position.dy, -5, 5),
  ),
  elevation: f.number('elevation', d.elevation, v.elevation, 0.01, 10),
  color: f.color('color', d.color, v.color),
  intensity: f.number('intensity', d.intensity, v.intensity, 0, 5),
  followTilt: f.number('follow', d.followTilt, v.followTilt, 0, 5),
  extra: f.objects('extra', const CardLight(), v.extra, 8, _extraLight),
);

CardLight _extraLight(_Fields f, CardLight _, CardLight v) {
  final d = f.flag('rim', false, v.isRim)
      ? const CardLight.rim()
      : const CardLight();
  return d.copyWith(
    position: Offset(
      f.number('x', d.position.dx, v.position.dx, -5, 5),
      f.number('y', d.position.dy, v.position.dy, -5, 5),
    ),
    elevation: f.number('elevation', d.elevation, v.elevation, 0.01, 10),
    color: f.color('color', d.color, v.color),
    intensity: f.number('intensity', d.intensity, v.intensity, 0, 5),
    size: f.number('size', d.size, v.size, 0.001, 10),
    followTilt: f.number('follow', d.followTilt, v.followTilt, 0, 5),
  );
}

/// The settings of a built-in environment. One with an image does not equal
/// what this returns, so it is refused.
EnvironmentMap _environment(_Fields f, EnvironmentMap d, EnvironmentMap v) {
  final roughness = f.number('roughness', d.roughness, v.roughness, 0, 1);
  final fresnel = f.number('fresnel', d.fresnel, v.fresnel, 0, 1);
  final distortion = f.number('distortion', d.distortion, v.distortion, 0, 10);
  final zoom = f.number('zoom', d.zoom, v.zoom, 0.05, 20);
  return d.kind == EnvironmentKind.sunset
      ? EnvironmentMap.sunset(
          roughness: roughness,
          fresnel: fresnel,
          distortion: distortion,
          zoom: zoom,
        )
      : EnvironmentMap.studio(
          roughness: roughness,
          fresnel: fresnel,
          distortion: distortion,
          zoom: zoom,
        );
}

/// The settings of a hologram, without artwork, which is refused likewise.
SecurityHologram _hologram(_Fields f, SecurityHologram d, SecurityHologram v) =>
    SecurityHologram(
      sealAlignment: Alignment(
        f.number('x', d.sealAlignment.x, v.sealAlignment.x, -2, 2),
        f.number('y', d.sealAlignment.y, v.sealAlignment.y, -2, 2),
      ),
      sealSize: f.number('size', d.sealSize, v.sealSize, 0, 5),
      revealAt: Offset(
        f.number('revealX', d.revealAt.dx, v.revealAt.dx, -5, 5),
        f.number('revealY', d.revealAt.dy, v.revealAt.dy, -5, 5),
      ),
      revealRange: f.number('range', d.revealRange, v.revealRange, 0.01, 10),
      lineSpacing: f.number('lines', d.lineSpacing, v.lineSpacing, 1, 1000),
    );

// The names are those of CardSnapshot.toJson.
CardSnapshot _pose(_Fields f, CardSnapshot d, CardSnapshot v) => CardSnapshot(
  tilt: Offset(
    f.number('tiltX', d.tilt.dx, v.tilt.dx, -1, 1),
    f.number('tiltY', d.tilt.dy, v.tilt.dy, -1, 1),
  ),
  spin: f.number('spin', d.spin, v.spin, -1e6, 1e6),
  spinX: f.number('spinX', d.spinX, v.spinX, -1e6, 1e6),
  frozen: f.flag('frozen', d.frozen, v.frozen),
  animationProgress: f.optionalNumber(
    'animationProgress',
    v.animationProgress,
    0,
    1,
  ),
);

/// The fields of a shine that is one of [_shines], [d].
ShineConfig _shineFields(_Fields f, ShineConfig d, ShineConfig v) {
  final colors = f.colors('colors', d.colors, v.colors);
  final blendMode = f.optionalName(
    'blend',
    BlendMode.values,
    d.blendMode,
    v.blendMode,
  );
  final environment = d.environment, hologram = d.hologram;
  return d.copyWith(
    environment: environment == null
        ? null
        : f.object('map', environment, v.environment!, _environment),
    hologram: hologram == null
        ? null
        : f.object('seal', hologram, v.hologram!, _hologram),
    intensity: f.number('intensity', d.intensity, v.intensity, 0, 1),
    colors: colors,
    clearColors: colors == null,
    blendMode: blendMode,
    clearBlendMode: blendMode == null,
    size: f.number('size', d.size, v.size, 0.01, 10),
    stripeWidth: f.number('stripe', d.stripeWidth, v.stripeWidth, 0.01, 10),
    useShader: f.flag('shader', d.useShader, v.useShader),
    alwaysVisible: f.flag('always', d.alwaysVisible, v.alwaysVisible),
  );
}

const List<TextAlign> _aligns = [
  TextAlign.left,
  TextAlign.center,
  TextAlign.right,
];

PortableElement _element(_Fields f, String type, PortableElement? v) {
  final rect = f.rect('rect', v?.rect);
  final depth = f.number('depth', 0, v?.depth ?? 0, -100, 100);
  final rotation = f.number('rotation', 0, v?.rotation ?? 0, -360, 360);
  switch (type) {
    case 'text':
      const d = PortableText('');
      final t = v is PortableText ? v : d;
      return PortableText(
        f.text('text', t.text, PortableCard.maxTextLength),
        rect: rect,
        depth: depth,
        rotation: rotation,
        size: f.number('size', d.size, t.size, 1, 1000),
        weight: f.weight('weight', d.weight, t.weight),
        color: f.color('color', d.color, t.color),
        align: f.name('align', _aligns, d.align, t.align),
        letterSpacing: f.number('spacing', 0, t.letterSpacing, -50, 200),
      );
    case 'image':
      const d = PortableImage('');
      final i = v is PortableImage ? v : d;
      return PortableImage(
        f.url('url', i.url),
        rect: rect,
        depth: depth,
        rotation: rotation,
        fit: f.name('fit', BoxFit.values, d.fit, i.fit),
        cornerRadius: f.number('radius', 0, i.cornerRadius, 0, 1000),
        semanticLabel: f.optionalText(
          'label',
          i.semanticLabel,
          PortableCard.maxTextLength,
        ),
      );
    case 'shape':
      const d = PortableShape(PortableOutline.rectangle);
      final s = v is PortableShape ? v : d;
      return PortableShape(
        f.name('shape', PortableOutline.values, d.shape, s.shape),
        rect: rect,
        depth: depth,
        rotation: rotation,
        fill: f.fill('fill', d.fill, s.fill),
        cornerRadius: f.number('radius', 0, s.cornerRadius, 0, 1000),
        stroke: f.number('stroke', 0, s.stroke, 0, 100),
      );
    default:
      return PortableCustom(
        type,
        rect: rect,
        depth: depth,
        rotation: rotation,
        data: f.data('data', v is PortableCustom ? v.data : const {}),
      );
  }
}

// ---- Reading and writing ----

typedef _Object<T> = T Function(_Fields f, T standard, T value);

/// The fields of one JSON object. Each method takes the value it has when it
/// is missing, `standard`, and the one to write, `value`, which is not used
/// when reading. Numbers are kept between `min` and `max`.
abstract class _Fields {
  _Fields(this.path);

  /// Where the object is, for messages.
  final String path;

  double number(
    String key,
    double standard,
    double value,
    double min,
    double max,
  );
  double? optionalNumber(String key, double? value, double min, double max);
  bool flag(String key, bool standard, bool value);
  T? optionalName<T extends Enum>(
    String key,
    List<T> values,
    T? standard,
    T? value,
  );
  String? optionalText(String key, String? value, int maxLength);
  String url(String key, String value);
  Color color(String key, Color standard, Color value);
  List<Color>? colors(String key, List<Color>? standard, List<Color>? value);
  FontWeight weight(String key, FontWeight standard, FontWeight value);
  Size size(String key, Size value, double min, double max);
  Rect? rect(String key, Rect? value);
  T? optional<T extends Object>(
    String key,
    T standard,
    T? value,
    _Object<T> fields,
  );
  T object<T extends Object>(
    String key,
    T standard,
    T value,
    _Object<T> fields,
  );
  List<T> objects<T extends Object>(
    String key,
    T standard,
    List<T> value,
    int maxLength,
    _Object<T> fields,
  );
  PortableFill fill(String key, PortableFill standard, PortableFill value);
  ShineConfig? shine(String key, ShineConfig? value);
  List<PortableElement> elements(String key, List<PortableElement> value);
  Map<String, Object?> data(String key, Map<String, Object?> value);

  T name<T extends Enum>(String key, List<T> values, T standard, T value) =>
      optionalName(key, values, standard, value) ?? standard;

  String text(String key, String value, int maxLength) =>
      optionalText(key, value.isEmpty ? null : value, maxLength) ?? '';

  Duration time(String key, Duration standard, Duration value, double max) =>
      _duration(number(key, _ms(standard), _ms(value), 0, max));

  Duration? optionalTime(String key, Duration? value, double min, double max) {
    final ms = optionalNumber(key, value == null ? null : _ms(value), min, max);
    return ms == null ? null : _duration(ms);
  }

  static double _ms(Duration duration) => duration.inMicroseconds / 1000;
  static Duration _duration(double ms) =>
      Duration(microseconds: (ms * 1000).round());
}

const double _maxCoordinate = 4096;
const int _maxColors = 8;
const int _maxTypeLength = 64;
// For data of the app.
const int _maxValues = 1000;
const int _maxStringLength = 8192;

bool _isHttps(String url) {
  final uri = Uri.tryParse(url);
  return uri != null &&
      uri.isScheme('https') &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty;
}

class _Reader extends _Fields {
  _Reader(super.path, this.json);

  final Map<Object?, Object?> json;

  Never _fail(String key, String expected) =>
      throw FormatException('$path.$key: expected $expected.');

  double _toDouble(String key, Object? value, double min, double max) {
    if (value is! num || value.isNaN) _fail(key, 'a number');
    return value.clamp(min, max).toDouble();
  }

  String _toText(String key, Object? value, int maxLength) {
    if (value is! String) _fail(key, 'a text');
    if (value.length > maxLength) _fail(key, 'at most $maxLength characters');
    return _wellFormed(value);
  }

  /// Half of a surrogate pair by itself, which JSON may contain, would make
  /// painting the text throw. Encoding replaces it.
  static String _wellFormed(String text) => utf8.decode(utf8.encode(text));

  Color _toColor(String key, Object? value) {
    if (value is String &&
        RegExp(r'^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$').hasMatch(value)) {
      final argb = int.parse(value.substring(1), radix: 16);
      return Color(value.length == 7 ? 0xFF000000 | argb : argb);
    }
    _fail(key, 'a colour such as "#FFD54F"');
  }

  List<Object?> _toList(String key, Object? value, int maxLength) {
    if (value is! List<Object?>) _fail(key, 'a list');
    if (value.length > maxLength) _fail(key, 'at most $maxLength entries');
    return value;
  }

  _Reader _nested(String key, Object? value) => value is Map<Object?, Object?>
      ? _Reader('$path.$key', value)
      : _fail(key, 'an object');

  @override
  double number(
    String key,
    double standard,
    double value,
    double min,
    double max,
  ) => optionalNumber(key, null, min, max) ?? standard;

  @override
  double? optionalNumber(String key, double? value, double min, double max) =>
      json[key] == null ? null : _toDouble(key, json[key], min, max);

  @override
  bool flag(String key, bool standard, bool value) => switch (json[key]) {
    null => standard,
    final bool b => b,
    _ => _fail(key, 'true or false'),
  };

  @override
  T? optionalName<T extends Enum>(
    String key,
    List<T> values,
    T? standard,
    T? value,
  ) {
    final name = json[key];
    if (name == null) return standard;
    if (name is! String) _fail(key, 'a name');
    for (final v in values) {
      if (v.name == name) return v;
    }
    return standard;
  }

  @override
  String? optionalText(String key, String? value, int maxLength) =>
      json[key] == null ? null : _toText(key, json[key], maxLength);

  @override
  String url(String key, String value) {
    final url = _toText(key, json[key], PortableCard.maxUrlLength);
    return _isHttps(url) ? url : _fail(key, 'an address with https');
  }

  @override
  Color color(String key, Color standard, Color value) =>
      json[key] == null ? standard : _toColor(key, json[key]);

  @override
  List<Color>? colors(String key, List<Color>? standard, List<Color>? value) {
    if (json[key] == null) return standard;
    final list = _toList(key, json[key], _maxColors);
    // An empty list stands for the colours of the effect.
    return list.isEmpty
        ? null
        : List.unmodifiable([for (final c in list) _toColor(key, c)]);
  }

  @override
  FontWeight weight(String key, FontWeight standard, FontWeight value) {
    final weight = optionalNumber(key, null, 100, 900);
    return weight == null
        ? standard
        : FontWeight.values[(weight / 100).round() - 1];
  }

  @override
  Size size(String key, Size value, double min, double max) {
    final list = _toList(key, json[key], 2);
    if (list.length != 2) _fail(key, 'a width and a height');
    return Size(
      _toDouble(key, list[0], min, max),
      _toDouble(key, list[1], min, max),
    );
  }

  @override
  Rect? rect(String key, Rect? value) {
    if (json[key] == null) return null;
    final list = _toList(key, json[key], 4);
    if (list.length != 4) _fail(key, 'left, top, width and height');
    return Rect.fromLTWH(
      _toDouble(key, list[0], -_maxCoordinate, _maxCoordinate),
      _toDouble(key, list[1], -_maxCoordinate, _maxCoordinate),
      _toDouble(key, list[2], 0, _maxCoordinate),
      _toDouble(key, list[3], 0, _maxCoordinate),
    );
  }

  @override
  T? optional<T extends Object>(
    String key,
    T standard,
    T? value,
    _Object<T> fields,
  ) => json[key] == null
      ? null
      : fields(_nested(key, json[key]), standard, standard);

  @override
  T object<T extends Object>(
    String key,
    T standard,
    T value,
    _Object<T> fields,
  ) => optional(key, standard, null, fields) ?? standard;

  @override
  List<T> objects<T extends Object>(
    String key,
    T standard,
    List<T> value,
    int maxLength,
    _Object<T> fields,
  ) => json[key] == null
      ? const []
      : List.unmodifiable([
          for (final (i, item) in _toList(key, json[key], maxLength).indexed)
            fields(_nested('$key[$i]', item), standard, standard),
        ]);

  @override
  PortableFill fill(String key, PortableFill standard, PortableFill value) =>
      json[key] is String
      ? PortableFill([_toColor(key, json[key])])
      : object(key, standard, value, _gradient);

  @override
  ShineConfig? shine(String key, ShineConfig? value) =>
      json[key] == null ? null : _shine(key, json[key], layer: false);

  ShineConfig _shine(String key, Object? value, {required bool layer}) {
    if (value is String) return _shines[value] ?? const ShineConfig();
    final f = _nested(key, value);
    if (f.json['layers'] != null) {
      if (layer) _fail(key, 'no layers within layers');
      final layers = _toList(key, f.json['layers'], PortableCard.maxLayers);
      return ShineConfig.layered(
        List.unmodifiable([
          for (final l in layers) _shine('$key.layers', l, layer: true),
        ]),
        intensity: f.number('intensity', 1, 1, 0, 1),
      );
    }
    final standard = _shines[f.optionalText('name', null, _maxTypeLength)];
    // The fields of an unknown shine were chosen for that one.
    return standard == null
        ? const ShineConfig()
        : _shineFields(f, standard, standard);
  }

  @override
  List<PortableElement> elements(String key, List<PortableElement> value) {
    if (json[key] == null) return const [];
    final list = _toList(key, json[key], PortableCard.maxElements);
    return List.unmodifiable([
      for (final (i, item) in list.indexed) _readElement('$key[$i]', item),
    ]);
  }

  PortableElement _readElement(String key, Object? value) {
    final f = _nested(key, value);
    return _element(f, f._toText('type', f.json['type'], _maxTypeLength), null);
  }

  @override
  Map<String, Object?> data(String key, Map<String, Object?> value) {
    final data = json[key];
    if (data == null) return const {};
    if (data is! Map<Object?, Object?>) _fail(key, 'an object');
    return _copyData(data, (problem) => _fail(key, problem));
  }
}

class _Writer extends _Fields {
  _Writer(super.path, this.digits);

  /// Round numbers to this many digits.
  final int? digits;

  final Map<String, Object?> json = {};

  Never _fail(String key, String problem) =>
      throw UnsupportedError('A PortableCard cannot have $path.$key $problem.');

  num _number(String key, double value, double min, double max) {
    // Also fails for NaN.
    if (!(value >= min && value <= max)) {
      _fail(key, '$value: it must be from $min to $max');
    }
    final rounded = digits == null
        ? value
        : double.parse(value.toStringAsPrecision(digits!));
    final whole = rounded.truncate();
    return whole == rounded ? whole : rounded;
  }

  static double _micro(double value) =>
      value.isFinite ? (value * 1e6).roundToDouble() / 1e6 : value;

  String _text(String key, String value, int maxLength) =>
      value.length > maxLength
      ? _fail(key, 'with more than $maxLength characters')
      : value;

  static String _hex(Color color) {
    final srgb = color.withValues(colorSpace: ColorSpace.sRGB).toARGB32();
    final hex = srgb.toRadixString(16).padLeft(8, '0').toUpperCase();
    return '#${hex.startsWith('FF') ? hex.substring(2) : hex}';
  }

  /// The JSON of [value], which must be all of it.
  Map<String, Object?> _write<T extends Object>(
    String key,
    T standard,
    T value,
    _Object<T> fields,
  ) {
    final writer = _Writer('$path.$key', digits);
    final written = fields(writer, standard, value);
    // Springs have no `==`.
    if (written != value && value is! SpringDescription) {
      _fail(key, 'as it is: it has a setting that cannot be shared');
    }
    return writer.json;
  }

  @override
  double number(
    String key,
    double standard,
    double value,
    double min,
    double max,
  ) {
    if (value != standard) json[key] = _number(key, value, min, max);
    return value;
  }

  @override
  double? optionalNumber(String key, double? value, double min, double max) {
    if (value != null) json[key] = _number(key, value, min, max);
    return value;
  }

  @override
  bool flag(String key, bool standard, bool value) {
    if (value != standard) json[key] = value;
    return value;
  }

  @override
  T? optionalName<T extends Enum>(
    String key,
    List<T> values,
    T? standard,
    T? value,
  ) {
    if (value != standard && value != null) {
      if (!values.contains(value)) _fail(key, value.name);
      json[key] = value.name;
    }
    return value;
  }

  @override
  String? optionalText(String key, String? value, int maxLength) {
    if (value != null) json[key] = _text(key, value, maxLength);
    return value;
  }

  @override
  String url(String key, String value) {
    if (!_isHttps(value)) {
      _fail(key, '"$value": pictures must have an https address');
    }
    json[key] = _text(key, value, PortableCard.maxUrlLength);
    return value;
  }

  @override
  Color color(String key, Color standard, Color value) {
    if (value != standard) json[key] = _hex(value);
    return value;
  }

  @override
  List<Color>? colors(String key, List<Color>? standard, List<Color>? value) {
    if (value != null && value.length > _maxColors) {
      _fail(key, 'with more than $_maxColors entries');
    }
    final hex = value?.map(_hex).toList() ?? const <String>[];
    if (!listEquals(hex, standard?.map(_hex).toList() ?? const <String>[])) {
      json[key] = hex;
    }
    return value;
  }

  @override
  FontWeight weight(String key, FontWeight standard, FontWeight value) {
    if (!FontWeight.values.contains(value)) _fail(key, '$value');
    if (value != standard) {
      json[key] = (FontWeight.values.indexOf(value) + 1) * 100;
    }
    return value;
  }

  @override
  Size size(String key, Size value, double min, double max) {
    json[key] = [
      _number(key, value.width, min, max),
      _number(key, value.height, min, max),
    ];
    return value;
  }

  @override
  Rect? rect(String key, Rect? value) {
    if (value != null) {
      json[key] = [
        _number(key, value.left, -_maxCoordinate, _maxCoordinate),
        _number(key, value.top, -_maxCoordinate, _maxCoordinate),
        // A Rect stores its right and bottom, so its size is not exact.
        _number(key, _micro(value.width), 0, _maxCoordinate),
        _number(key, _micro(value.height), 0, _maxCoordinate),
      ];
    }
    return value;
  }

  @override
  T? optional<T extends Object>(
    String key,
    T standard,
    T? value,
    _Object<T> fields,
  ) {
    if (value != null) json[key] = _write(key, standard, value, fields);
    return value;
  }

  @override
  T object<T extends Object>(
    String key,
    T standard,
    T value,
    _Object<T> fields,
  ) {
    final written = _write(key, standard, value, fields);
    if (written.isNotEmpty) json[key] = written;
    return value;
  }

  @override
  List<T> objects<T extends Object>(
    String key,
    T standard,
    List<T> value,
    int maxLength,
    _Object<T> fields,
  ) {
    if (value.length > maxLength) {
      _fail(key, 'with more than $maxLength entries');
    }
    if (value.isNotEmpty) {
      json[key] = [
        for (final (i, item) in value.indexed)
          _write('$key[$i]', standard, item, fields),
      ];
    }
    return value;
  }

  @override
  PortableFill fill(String key, PortableFill standard, PortableFill value) {
    if (value.colors.isEmpty) _fail(key, 'without colours');
    if (value.colors.length == 1) {
      final hex = _hex(value.colors.single);
      if (hex != _hex(standard.colors.single)) json[key] = hex;
      return value;
    }
    return object(key, standard, value, _gradient);
  }

  @override
  ShineConfig? shine(String key, ShineConfig? value) {
    // The default is left out of the front only: without one, the back has
    // that of the front.
    if (value != null && (key != 'shine' || value != const ShineConfig())) {
      json[key] = _shine(key, value, layer: false);
    }
    return value;
  }

  Object _shine(String key, ShineConfig value, {required bool layer}) {
    final layers = value.layers;
    if (layers != null) {
      if (layer) _fail(key, 'with layers within layers');
      if (layers.length > PortableCard.maxLayers) {
        _fail(key, 'with more than ${PortableCard.maxLayers} layers');
      }
      return {
        'layers': [for (final l in layers) _shine(key, l, layer: true)],
        if (value.intensity != 1)
          'intensity': _number(key, value.intensity, 0, 1),
      };
    }
    final alike = _shines.entries.where(
      (e) =>
          e.value.type == value.type &&
          e.value.effect == value.effect &&
          e.value.environment?.kind == value.environment?.kind,
    );
    if (alike.isEmpty || value.maps != null) {
      _fail(
        key,
        'made with ShineConfig.custom, ShineConfig.textured or an image: only '
        "the package's own effects can be shared",
      );
    }
    // Silver and gold differ in their colours only.
    final entry = alike.firstWhere(
      (e) => listEquals(e.value.effectiveColors, value.effectiveColors),
      orElse: () => alike.first,
    );
    final fields = _write(key, entry.value, value, _shineFields);
    return fields.isEmpty ? entry.key : {'name': entry.key, ...fields};
  }

  @override
  List<PortableElement> elements(String key, List<PortableElement> value) {
    if (value.length > PortableCard.maxElements) {
      _fail(key, 'with more than ${PortableCard.maxElements} entries');
    }
    if (value.isNotEmpty) {
      json[key] = [
        for (final (i, element) in value.indexed)
          _writeElement('$key[$i]', element),
      ];
    }
    return value;
  }

  Map<String, Object?> _writeElement(String key, PortableElement element) {
    final type = switch (element) {
      PortableText() => 'text',
      PortableImage() => 'image',
      PortableShape() => 'shape',
      PortableCustom(type: 'text' || 'image' || 'shape') => _fail(
        key,
        'as a PortableCustom with the type of a built-in element',
      ),
      PortableCustom(:final type) => _text(key, type, _maxTypeLength),
      _ => _fail(key, 'of an unknown kind'),
    };
    final writer = _Writer('$path.$key', digits)..json['type'] = type;
    _element(writer, type, element);
    return writer.json;
  }

  @override
  Map<String, Object?> data(String key, Map<String, Object?> value) {
    if (value.isNotEmpty) {
      json[key] = _copyData(value, (problem) => _fail(key, 'without $problem'));
    }
    return value;
  }
}

/// A copy of [data], checked to be JSON of a reasonable size. Calls [fail]
/// with what it should have been.
Map<String, Object?> _copyData(
  Map<Object?, Object?> data,
  Never Function(String expected) fail,
) {
  var count = 0;
  String text(String value) => value.length > _maxStringLength
      ? fail('texts of at most $_maxStringLength characters')
      : _Reader._wellFormed(value);
  Object? copy(Object? value, int depth) {
    if (++count > _maxValues) fail('at most $_maxValues values');
    if (depth > 8) fail('at most 8 levels');
    return switch (value) {
      null || bool() => value,
      num() => value.isFinite ? value : fail('finite numbers'),
      String() => text(value),
      List<Object?>() => List<Object?>.unmodifiable([
        for (final v in value) copy(v, depth + 1),
      ]),
      Map<Object?, Object?>() => Map<String, Object?>.unmodifiable({
        for (final MapEntry(:key, :value) in value.entries)
          key is String ? text(key) : fail('names that are texts'): copy(
            value,
            depth + 1,
          ),
      }),
      _ => fail('JSON values only'),
    };
  }

  return copy(data, 0)! as Map<String, Object?>;
}
