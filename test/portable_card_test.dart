import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

final _base = Uri.parse('https://example.com/card');

const _small = PortableCard(size: Size(320, 200), front: PortableFace());

/// A typical card with two faces.
const _typical = PortableCard(
  size: Size(320, 200),
  shine: ShineConfig.gold(),
  edge: EdgeConfig(thickness: 5, color: Color(0xFFB8860B)),
  front: PortableFace(
    fill: PortableFill([Color(0xFF1B2433), Color(0xFF3A4A6B)], angle: 45),
    elements: [
      PortableShape(
        PortableOutline.star,
        rect: Rect.fromLTWH(24, 24, 36, 36),
        fill: PortableFill([Color(0xFFFFD54F)]),
      ),
      PortableText(
        'Ada Lovelace',
        rect: Rect.fromLTWH(24, 140, 272, 36),
        size: 26,
        weight: FontWeight.w700,
        depth: 12,
      ),
    ],
  ),
  back: PortableFace(
    elements: [
      PortableText(
        'Member since 1843',
        rect: Rect.fromLTWH(24, 90, 272, 20),
        align: TextAlign.center,
      ),
    ],
  ),
);

/// Something other than the default in every field.
const _everything = PortableCard(
  size: Size(300.5, 420),
  shape: PortableOutline.hexagon,
  cornerRadius: 12,
  front: PortableFace(
    fill: PortableFill([Color(0xFF102030)]),
    elements: [
      PortableText(
        'Grüße 👋',
        rect: Rect.fromLTWH(1, 2, 3.5, 4),
        depth: -3,
        rotation: 30,
        size: 20,
        weight: FontWeight.w900,
        color: Color(0x80FF0000),
        align: TextAlign.right,
        letterSpacing: 1.5,
      ),
      PortableImage(
        'https://example.com/a.png?b=c#d',
        fit: BoxFit.contain,
        cornerRadius: 8,
        semanticLabel: 'A',
      ),
      PortableShape(
        PortableOutline.oval,
        cornerRadius: 3,
        stroke: 2,
        fill: PortableFill(
          [Color(0xFF112233), Color(0xFF445566), Color(0x00000000)],
          angle: 10,
          radial: true,
        ),
      ),
      PortableCustom(
        'qr',
        data: {
          'code': 'x',
          'list': [
            1,
            2.5,
            null,
            true,
            {'a': 'b'},
          ],
        },
      ),
    ],
  ),
  back: PortableFace(),
  shine: ShineConfig.layered([
    ShineConfig.chrome(intensity: 0.3),
    ShineConfig.diamond(),
  ], intensity: 0.8),
  backShine: ShineConfig(
    type: ShineType.holographic,
    intensity: 0.7,
    colors: [Color(0xFF00FF00), Color(0xFF0000FF)],
    blendMode: BlendMode.plus,
    size: 0.5,
    stripeWidth: 0.2,
    useShader: false,
  ),
  tilt: TiltConfig(
    maxAngle: 12,
    perspective: 0.002,
    enableTouch: false,
    enableMouse: false,
    resetOnRelease: false,
    axis: TiltAxis.horizontal,
    invert: true,
    hoverScale: 1.1,
    followDuration: Duration(milliseconds: 20),
    resetDuration: Duration(milliseconds: 900),
    releaseSpring: SpringDescription(mass: 1, stiffness: 99, damping: 9),
    pivot: Alignment.topRight,
  ),
  spin: SpinConfig(
    sensitivity: 1,
    momentum: 0.1,
    snapToFace: false,
    spring: SpringDescription(mass: 2, stiffness: 120, damping: 20),
    friction: 0.5,
    direction: SpinDirection.both,
  ),
  edge: EdgeConfig(
    thickness: 9,
    color: Color(0xFF00FFFF),
    shading: 0.1,
    bevel: 2,
    highlight: 0.5,
    texture: EdgeTexture.ridged,
  ),
  shadow: ShadowConfig(
    color: Color(0xFF123456),
    blurRadius: 3,
    spreadRadius: 2,
    offset: Offset(1, 2),
    maxShift: 5,
  ),
  light: LightConfig(
    position: Offset(-0.5, 0.25),
    elevation: 0.9,
    color: Color(0xFFFFE0B2),
    intensity: 1.2,
    followTilt: 0.5,
  ),
  animation: PortableAnimation.sway,
  animationDuration: Duration(milliseconds: 2500),
  semanticLabel: 'A card',
  pose: CardSnapshot(
    tilt: Offset(0.25, -0.5),
    spin: 190,
    spinX: 10,
    frozen: true,
    animationProgress: 0.5,
  ),
  extra: {'id': 42, 'tags': <Object?>[]},
);

Map<String, Object?> _json(Map<String, Object?> more) => {
  'v': 1,
  'size': [320, 200],
  'front': <String, Object?>{},
  ...more,
};

PortableCard _read(Map<String, Object?> more) =>
    PortableCard.fromJson(_json(more));

PortableElement _item(Map<String, Object?> item) => _read({
  'front': {
    'items': [item],
  },
}).front.elements.single;

Uri _link(String json) => Uri.parse(
  'https://example.com/#card=${base64Url.encode(utf8.encode(json))}',
);

final Matcher _refused = throwsFormatException;

Widget _app(Widget child) => MaterialApp(home: Center(child: child));

void main() {
  group('JSON', () {
    test('leaves out defaults', () {
      expect(_small.toJson(), {
        'v': 1,
        'size': [320, 200],
        'front': <String, Object?>{},
      });
    });

    test('keeps every field', () {
      for (final card in [_small, _typical, _everything]) {
        final json = jsonEncode(card);
        final back = PortableCard.fromJson(
          jsonDecode(json) as Map<String, Object?>,
        );
        expect(back, card);
        expect(back.hashCode, card.hashCode);
        expect(jsonEncode(back), json);
      }
      // If this fails after adding a field, add it to _everything too.
      expect(_everything.toJson().keys, hasLength(18));
      expect(
        PortableCard.fromJson(
          _small.copyWith(spin: const SpinConfig()).toJson(),
        ).spin,
        const SpinConfig(),
      );
      const still = PortableCard(
        size: Size(320, 200),
        front: PortableFace(),
        spin: null,
      );
      expect(PortableCard.fromJson(still.toJson()), still);
    });

    test('keeps all the shines of the package', () {
      final shines = [
        ShineConfig.none,
        const ShineConfig(),
        ShineConfig.glare(color: const Color(0xFFFF0000)),
        const ShineConfig.silver(),
        const ShineConfig.gold(intensity: 0.25),
        const ShineConfig.holographic(),
        const ShineConfig.cosmos(),
        const ShineConfig.galaxy(),
        const ShineConfig.etched(),
        const ShineConfig.pearlescent(),
        const ShineConfig.brushedMetal(),
        const ShineConfig.crackedIce(),
        const ShineConfig.carbonFiber(),
        const ShineConfig.glass(),
        const ShineConfig.embossedFoil(),
        const ShineConfig.diamond(),
        const ShineConfig.prismatic(),
        const ShineConfig.aurora(),
        const ShineConfig.chrome(colors: [Color(0xFF123456)]),
        const ShineConfig.matteMetallic(alwaysVisible: false),
        const ShineConfig.environment(),
        const ShineConfig.environment(
          map: EnvironmentMap.sunset(roughness: 0.25, zoom: 2),
          colors: [Color(0xFF123456)],
        ),
        const ShineConfig.securityHologram(),
        const ShineConfig.securityHologram(
          hologram: SecurityHologram(
            sealAlignment: Alignment(0.5, -0.5),
            sealSize: 0.4,
            revealAt: Offset(0.25, 0),
            revealRange: 0.75,
            lineSpacing: 9,
          ),
        ),
        const ShineConfig(type: ShineType.metallic),
        const ShineConfig.layered([]),
      ];
      for (final shine in shines) {
        final card = _small.copyWith(shine: shine, backShine: shine);
        final back = PortableCard.fromJson(card.toJson());
        expect(back.shine, shine);
        expect(back.backShine, shine);
      }
      expect(
        _small.copyWith(shine: const ShineConfig.gold()).toJson()['shine'],
        'gold',
      );
    });

    test('keeps the extra lights', () {
      const light = LightConfig.studio(
        extra: [
          ...LightConfig.studioLights,
          CardLight(size: 2, followTilt: 0.5, color: Color(0xFF00FF00)),
        ],
      );
      final card = _small.copyWith(light: light);
      expect(PortableCard.fromJson(card.toJson()).light, light);
      expect(
        PortableCard.fromLink(
          card.toLink(Uri.parse('https://a.example')),
        ).light,
        light,
      );
    });

    test('limits the lights of others', () {
      final card = _read({
        'light': {
          'extra': [
            {'size': -1, 'elevation': 0, 'intensity': 1e9},
            {'rim': true, 'future': 1},
          ],
        },
      });
      expect(card.light!.extra.first.size, greaterThan(0));
      expect(card.light!.extra.first.elevation, greaterThan(0));
      expect(card.light!.extra.first.intensity, 5);
      expect(card.light!.extra.last, const CardLight.rim());
      for (final extra in [
        1,
        [1],
        List.filled(9, <String, Object?>{}),
      ]) {
        expect(
          () => _read({
            'light': {'extra': extra},
          }),
          throwsFormatException,
        );
      }
    });

    test('fails clearly for what it cannot represent', () {
      void refuses(PortableCard card, String part) => expect(
        card.toJson,
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains(part),
          ),
        ),
        reason: part,
      );
      refuses(
        _small.copyWith(shine: const ShineConfig.custom(MetallicEffect.new)),
        'card.shine',
      );
      refuses(
        _small.copyWith(
          shine: const ShineConfig.environment(
            map: EnvironmentMap.panorama(AssetImage('a')),
          ),
        ),
        'image',
      );
      refuses(
        _small.copyWith(
          shine: const ShineConfig.securityHologram(
            hologram: SecurityHologram(artwork: AssetImage('a')),
          ),
        ),
        'card.shine',
      );
      refuses(
        _small.copyWith(
          backShine: const ShineConfig.layered([
            ShineConfig.textured(MaterialMaps(foil: AssetImage('a'))),
          ]),
        ),
        'card.backShine',
      );
      refuses(
        _small.copyWith(
          shine: const ShineConfig.layered([ShineConfig.layered([])]),
        ),
        'layers',
      );
      refuses(
        _small.copyWith(tilt: const TiltConfig(resetCurve: Curves.linear)),
        'card.tilt',
      );
      refuses(
        _small.copyWith(tilt: const TiltConfig(respectReducedMotion: false)),
        'card.tilt',
      );
      refuses(
        _small.copyWith(edge: const EdgeConfig(thickness: 1000)),
        'thickness',
      );
      refuses(_small.copyWith(size: const Size(double.nan, 5)), 'size');
      refuses(_small.copyWith(extra: {'now': DateTime(2020)}), 'extra');
      refuses(_small.copyWith(semanticLabel: 'x' * 1001), 'label');
      PortableCard on(PortableElement element, [int count = 1]) => _small
          .copyWith(front: PortableFace(elements: List.filled(count, element)));
      refuses(on(const PortableText('x'), 65), 'items');
      refuses(on(const PortableImage('http://example.com/a.png')), 'https');
      refuses(on(const PortableImage('assets/a.png')), 'https');
      refuses(on(const PortableCustom('text')), 'items[0]');
      refuses(on(const PortableText('x', align: TextAlign.justify)), 'align');
      refuses(
        on(const PortableShape(PortableOutline.oval, fill: PortableFill([]))),
        'fill',
      );
    });
  });

  group('reading data from others', () {
    test('ignores what it does not know', () {
      final card = _read({
        'future': {'a': 1},
        'shape': 'dodecahedron',
        'animation': 'moonwalk',
        'shine': {'name': 'plasma', 'intensity': 1},
        'backShine': 'plasma',
        'tilt': {'maxAngle': 10, 'wobble': true},
      });
      expect(
        card,
        _small.copyWith(
          backShine: const ShineConfig(),
          tilt: const TiltConfig(maxAngle: 10),
        ),
      );
      final item = _item({
        'type': 'video',
        'rect': [1, 2, 3, 4],
        'url': 'file:///etc/passwd',
        'data': {'a': 1},
      });
      expect(
        item,
        const PortableCustom(
          'video',
          rect: Rect.fromLTWH(1, 2, 3, 4),
          data: {'a': 1},
        ),
      );
    });

    test('moves numbers into their range', () {
      final card = _read({
        'size': [1e300, -5],
        'radius': double.infinity,
        'edge': {'thickness': 1e9, 'bevel': -1},
        'tilt': {'maxAngle': 400, 'perspective': 9, 'followMs': 1e300},
        'spin': {
          'sensitivity': 0,
          'friction': 0,
          'spring': {'mass': 0, 'stiffness': 1e9, 'damping': 0},
        },
        'light': {'elevation': 0, 'intensity': -1},
        'shine': {'name': 'gold', 'intensity': 7, 'size': 0, 'stripe': 0},
        'animationMs': 0,
        'pose': {'tiltX': 55, 'spin': 1e300},
      });
      expect(card.size, const Size(2000, 16));
      expect(card.cornerRadius, 1000);
      expect(card.edge!.thickness, 100);
      expect(card.tilt.maxAngle, 90);
      expect(card.tilt.followDuration, const Duration(seconds: 5));
      expect(card.spin!.spring.damping, 1);
      expect(card.shine.intensity, 1);
      expect(card.animationDuration, const Duration(milliseconds: 200));
      expect(card.pose!.tilt, const Offset(1, 0));
    });

    test('refuses other versions and what is not a card', () {
      expect(() => PortableCard.fromJson(const {}), _refused);
      for (final v in [null, 0, -1, 2, 1e300, '1', true, double.nan]) {
        expect(() => _read({'v': v}), _refused, reason: '$v');
      }
      expect(() => _read({'size': null}), _refused);
      expect(() => _read({'front': null}), _refused);
    });

    test('refuses values of the wrong type', () {
      for (final MapEntry(:key, :value) in const <String, List<Object?>>{
        'size': [
          1,
          'x',
          [1],
          [1, 2, 3],
          ['a', 'b'],
          [1, double.nan],
        ],
        'front': [
          1,
          [],
          {'fill': 5},
          {'fill': '#12'},
          {'fill': '#+12345'},
          {
            'fill': {'colors': 'red'},
          },
          {'items': {}},
          {
            'items': [1],
          },
          {
            'items': [
              {'type': 3},
            ],
          },
          {
            'items': [{}],
          },
        ],
        'shape': [1],
        'radius': ['1'],
        'shine': [
          1,
          {'name': 4},
          {'layers': 'x'},
          {
            'layers': [
              {'layers': <Object?>[]},
            ],
          },
          {
            'layers': ['gold', 'gold', 'gold', 'gold', 'gold'],
          },
        ],
        'swipe': ['no'],
        'pose': [true],
        'label': [1],
        'extra': [
          [1],
          'x',
        ],
      }.entries) {
        for (final v in value) {
          expect(() => _read({key: v}), _refused, reason: '$key: $v');
        }
      }
    });

    test('refuses pictures that are not from https', () {
      for (final url in [
        null,
        '',
        'http://example.com/a.png',
        'file:///a.png',
        'data:image/png;base64,AAAA',
        'javascript:alert(1)',
        'https:///a.png',
        'https://user:pass@example.com/a.png',
        '//example.com/a.png',
        'https://[',
        'https://example.com/${'a' * 2048}',
      ]) {
        expect(
          () => _item({'type': 'image', 'url': url}),
          _refused,
          reason: url,
        );
      }
      expect(
        _item({'type': 'image', 'url': 'HTTPS://example.com/a.png'}),
        isA<PortableImage>(),
      );
    });

    test('limits texts, elements and data', () {
      Object? items(int count) => {
        'items': List.filled(count, {'type': 'text', 'text': 'x'}),
      };
      expect(_read({'front': items(64)}).front.elements, hasLength(64));
      expect(() => _read({'back': items(65)}), _refused);
      expect(() => _item({'type': 'text', 'text': 'x' * 1001}), _refused);
      expect(() => _item({'type': 'x' * 65}), _refused);
      Object? deep = 1;
      for (var i = 0; i < 9; i++) {
        deep = [deep];
      }
      expect(
        () => _read({
          'extra': {'a': deep},
        }),
        _refused,
      );
      expect(
        () => _read({
          'extra': {'a': List.filled(1000, 1)},
        }),
        _refused,
      );
      expect(
        () => _read({
          'extra': {'a': double.infinity},
        }),
        _refused,
      );
      expect(
        () => _read({
          'extra': <String, Object?>{'a': 'x' * 8193},
        }),
        _refused,
      );
    });

    test('does not hand out its own data', () {
      final list = <Object?>[1];
      final card = _read({
        'extra': {'a': list},
      });
      list.add(2);
      expect(card.extra['a'], [1]);
      expect(
        () => (card.extra['a']! as List<Object?>).add(3),
        throwsA(anything),
      );
    });
  });

  group('links', () {
    test('carry the card in the fragment or the query', () {
      final link = _typical.toLink(_base);
      expect('$link', startsWith('https://example.com/card#card='));
      expect(PortableCard.fromLink(link), _typical);

      final query = _typical.toLink(_base, inQuery: true, key: 'c');
      expect('$query', startsWith('https://example.com/card?c='));
      expect(PortableCard.fromLink(query, key: 'c'), _typical);
      expect(() => PortableCard.fromLink(query), _refused);
    });

    test('stay short', () {
      final length = '${_typical.toLink(_base)}'.length;
      printOnFailure('$length');
      expect(length, inInclusiveRange(500, 1100));
      expect('${_small.toLink(_base)}'.length, lessThan(100));
    });

    test('keep what else is in the address', () {
      final cases = {
        'https://a.b/?x=1&y=%20#top': 'https://a.b/?x=1&y=%20#top?card=',
        'https://a.b/#/view': 'https://a.b/#/view?card=',
        'https://a.b/#/view?x=1': 'https://a.b/#/view?x=1&card=',
        'https://a.b/#x=1': 'https://a.b/#x=1&card=',
        'myapp://card/open': 'myapp://card/open#card=',
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        final link = _small.toLink(Uri.parse(key));
        expect('$link', startsWith(value));
        expect(PortableCard.fromLink(link), _small);
      }
    });

    test('are replaced when an opened one is shared again', () {
      final other = _small.copyWith(cornerRadius: 3);
      for (final before in [true, false]) {
        for (final after in [true, false]) {
          final link = other.toLink(
            _typical.toLink(_base, inQuery: before),
            inQuery: after,
          );
          expect(PortableCard.fromLink(link), other);
          expect('card='.allMatches('$link'), hasLength(1));
          expect('$link', isNot(contains('?#')));
          expect('$link', isNot(endsWith('#')));
        }
      }
    });

    test('round numbers but not the data of the app', () {
      const third = 1 / 3;
      final link = _small
          .copyWith(
            pose: const CardSnapshot(tilt: Offset(third, 0), spin: 1234.5678),
            extra: {'a': third},
          )
          .toLink(_base);
      final card = PortableCard.fromLink(link);
      expect(card.pose!.tilt.dx, 0.33333);
      expect(card.pose!.spin, 1234.6);
      expect(card.extra['a'], third);
    });

    test('have a longest length, both ways', () {
      final long = _small.copyWith(
        extra: {for (var i = 0; i < 3; i++) '$i': 'x' * 5000},
      );
      expect(() => long.toLink(_base), throwsUnsupportedError);
      expect(() => PortableCard.fromLink(_link(jsonEncode(long))), _refused);
    });

    test('refuse anything that is not a card', () {
      for (final link in [
        'https://example.com',
        'https://example.com/#card=',
        'https://example.com/#card=!!!',
        'https://example.com/#card=%FF',
        'https://example.com/?card=%E0%A4%A&x=%',
        'https://example.com/#card=A',
        'https://example.com/#card=gICA',
        'mailto:a@b.c',
        '',
      ]) {
        final uri = Uri.tryParse(link);
        if (uri == null) continue;
        expect(() => PortableCard.fromLink(uri), _refused, reason: link);
      }
      for (final json in ['', '1', 'null', '[]', '"a"', '{', '{}', '{"v":1}']) {
        expect(() => PortableCard.fromLink(_link(json)), _refused);
      }
      expect(() => _small.toLink(_base, key: 'a&b'), throwsArgumentError);
    });

    test('refuse deep nesting without parsing it', () {
      final deep = '{"v":1,"extra":${'[' * 6000}${']' * 6000}}';
      expect(() => PortableCard.fromLink(_link(deep)), _refused);
      // Brackets in a text are none.
      final text = _small.copyWith(semanticLabel: r'\"[[[[[[[[[[[[[[[[[[[[');
      expect(PortableCard.fromLink(text.toLink(_base)), text);
    });
  });

  group('garbage', () {
    final random = math.Random(7);

    Object? junk([int depth = 0]) {
      switch (random.nextInt(depth > 2 ? 8 : 10)) {
        case 0:
          return null;
        case 1:
          return random.nextBool();
        case 2:
          return random.nextInt(1 << 30) - (1 << 29);
        case 3:
          return [
            double.infinity,
            double.negativeInfinity,
            double.nan,
            1e308,
            -0.0,
            5e-324,
          ][random.nextInt(6)];
        case 4:
          return (random.nextDouble() - 0.5) * 100;
        case 5:
          return String.fromCharCodes([
            for (var i = random.nextInt(9); i > 0; i--) random.nextInt(0x10000),
          ]);
        case 6:
          return ['#FFFFFF', 'gold', 'text', 'star', 'https://a.b/c'][random
              .nextInt(5)];
        case 7:
          return <Object?>[];
        case 8:
          return [for (var i = random.nextInt(5); i > 0; i--) junk(depth + 1)];
        default:
          return {
            for (var i = random.nextInt(4); i > 0; i--)
              ['type', 'rect', 'colors', 'layers', 'x'][random.nextInt(5)]:
                  junk(depth + 1),
          };
      }
    }

    /// A copy of [value] with junk in about one of [odds] places.
    Object? spoil(Object? value, int odds) {
      if (random.nextInt(odds) == 0) return junk();
      return switch (value) {
        final Map<String, Object?> map => {
          for (final MapEntry(:key, :value) in map.entries)
            if (random.nextInt(odds) > 0) key: spoil(value, odds),
        },
        final List<Object?> list => [for (final v in list) spoil(v, odds)],
        _ => value,
      };
    }

    test('only ever gives a FormatException', () {
      var read = 0, refused = 0;
      void attempt(PortableCard Function() decode) {
        try {
          final card = decode();
          // Whatever was read can be written again.
          final json = jsonEncode(card);
          final again = PortableCard.fromJson(
            jsonDecode(json) as Map<String, Object?>,
          );
          expect(jsonEncode(again), json);
          read++;
        } on FormatException {
          refused++;
        }
      }

      for (var i = 0; i < 6000; i++) {
        final json = spoil(_everything.toJson(), 20 + random.nextInt(200));
        if (json is Map<String, Object?>) {
          attempt(() => PortableCard.fromJson(json));
        }
      }
      expect(read, greaterThan(500));
      expect(refused, greaterThan(500));

      final good = '${_typical.toLink(_base)}';
      final start = good.indexOf('=') + 1;
      const alphabet =
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_=%&?#/ ';
      for (var i = 0; i < 6000; i++) {
        final chars = good.split('');
        for (var k = 1 + random.nextInt(4); k > 0; k--) {
          chars[start + random.nextInt(chars.length - start)] =
              alphabet[random.nextInt(alphabet.length)];
        }
        final uri = Uri.tryParse(
          chars.take(start + random.nextInt(chars.length - start)).join(),
        );
        if (uri != null) attempt(() => PortableCard.fromLink(uri));
        final bytes = [
          for (var k = random.nextInt(60); k > 0; k--) random.nextInt(256),
        ];
        attempt(
          () => PortableCard.fromLink(
            Uri.parse('https://a.b/#card=${base64Url.encode(bytes)}'),
          ),
        );
      }
    });

    testWidgets('that is read can be shown', (tester) async {
      var shown = 0;
      while (shown < 150) {
        final json = spoil(_everything.toJson(), 60);
        if (json is! Map<String, Object?>) continue;
        final PortableCard card;
        try {
          card = PortableCard.fromJson(json);
        } on FormatException {
          continue;
        }
        shown++;
        await tester.pumpWidget(_app(PortableCardView(card: card)));
        await tester.pump(const Duration(milliseconds: 300));
        final error = tester.takeException();
        expect(error, isNull, reason: jsonEncode(card));
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('with broken Unicode is painted', (tester) async {
      final json = jsonDecode(
        r'{"v":1,"size":[200,100],"label":"\uDC00","front":'
        r'{"items":[{"type":"text","text":"a\uD800b"}]}}',
      );
      final card = PortableCard.fromJson(json as Map<String, Object?>);
      await tester.pumpWidget(_app(PortableCardView(card: card)));
      expect(tester.takeException(), isNull);
      expect(find.text('a\uFFFDb'), findsOneWidget);
    });
  });

  group('PortableCardView', () {
    TiltShineCard inner(WidgetTester tester) =>
        tester.widget(find.byType(TiltShineCard));

    testWidgets('shows both faces and can be turned', (tester) async {
      final controller = TiltShineController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(PortableCardView(card: _typical, controller: controller)),
      );
      expect(tester.getSize(find.byType(PortableCardView)), _typical.size);
      expect(find.text('Ada Lovelace'), findsOneWidget);
      await tester.fling(
        find.byType(TiltShineCard),
        const Offset(-150, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(controller.showsBack, isTrue);
      expect(find.text('Member since 1843'), findsOneWidget);
    });

    testWidgets('passes the card on to TiltShineCard', (tester) async {
      await tester.pumpWidget(_app(const PortableCardView(card: _everything)));
      final card = inner(tester);
      expect(card.tilt, _everything.tilt);
      expect(card.shine, _everything.shine);
      expect(card.backShine, _everything.backShine);
      expect(card.spin, _everything.spin);
      expect(card.edge, _everything.edge);
      expect(card.shadow, _everything.shadow);
      expect(card.light, _everything.light);
      expect(card.semanticLabel, 'A card');
      expect(card.shape, const PolygonCardBorder.hexagon(cornerRadius: 12));
      expect(
        card.animation,
        const TiltAnimation.sway(duration: Duration(milliseconds: 2500)),
      );
    });

    testWidgets('starts in the pose, and follows a new one', (tester) async {
      await tester.pumpWidget(_app(const PortableCardView(card: _everything)));
      var controller = inner(tester).controller!;
      expect(controller.spin, 190);
      expect(controller.spinX, 10);
      expect(controller.isFrozen, isTrue);

      final flat = _everything.copyWith(clearPose: true);
      await tester.pumpWidget(_app(PortableCardView(card: flat)));
      controller = inner(tester).controller!;
      expect(controller.spin, 0);
      expect(controller.isFrozen, isFalse);

      // A controller of the app is left alone, unless made from the card.
      final own = TiltShineController();
      final posed = _everything.createController();
      addTearDown(own.dispose);
      addTearDown(posed.dispose);
      await tester.pumpWidget(
        _app(PortableCardView(card: _everything, controller: own)),
      );
      expect(own.spin, 0);
      await tester.pumpWidget(
        _app(PortableCardView(card: _everything, controller: posed)),
      );
      expect(posed.spin, 190);
      await tester.pumpWidget(_app(PortableCardView(card: flat)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('loads pictures only through the builder', (tester) async {
      const card = PortableCard(
        size: Size(200, 200),
        front: PortableFace(
          elements: [
            PortableImage('https://good.example/a.png', semanticLabel: 'Good'),
            PortableImage('https://bad.example/a.png'),
          ],
        ),
      );
      await tester.pumpWidget(_app(const PortableCardView(card: card)));
      expect(find.byType(Image), findsNothing);

      final asked = <String>[];
      await tester.pumpWidget(
        _app(
          PortableCardView(
            card: card,
            imageBuilder: (context, image) {
              asked.add(image.uri.host);
              return image.uri.host == 'good.example'
                  ? const Text('loaded')
                  : null;
            },
          ),
        ),
      );
      expect(asked, ['good.example', 'bad.example']);
      expect(find.text('loaded'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Good')), findsOneWidget);

      await tester.pumpWidget(
        _app(
          const PortableCardView(
            card: card,
            imageBuilder: PortableCardView.networkImage,
          ),
        ),
      );
      expect(find.byType(Image), findsNWidgets(2));
    });

    testWidgets('lets the app build elements', (tester) async {
      const card = PortableCard(
        size: Size(200, 200),
        front: PortableFace(
          elements: [
            PortableCustom(
              'qr',
              rect: Rect.fromLTWH(10, 20, 50, 60),
              data: {'code': 'abc'},
            ),
            PortableCustom('unknown'),
            PortableText('as usual'),
          ],
        ),
      );
      await tester.pumpWidget(_app(const PortableCardView(card: card)));
      expect(find.text('as usual'), findsOneWidget);
      await tester.pumpWidget(
        _app(
          PortableCardView(
            card: card,
            elementBuilder: (context, element) => switch (element) {
              PortableCustom(type: 'qr', :final data) => ColoredBox(
                key: const Key('qr'),
                color: Colors.white,
                child: Text('code ${data['code']}'),
              ),
              _ => null,
            },
          ),
        ),
      );
      expect(find.text('code abc'), findsOneWidget);
      expect(find.text('as usual'), findsOneWidget);
      expect(tester.getSize(find.byKey(const Key('qr'))), const Size(50, 60));
    });

    testWidgets('scales down to a small screen, and shrinks long texts', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 160,
            child: PortableCardView(
              card: _typical.copyWith(
                front: PortableFace(
                  elements: [
                    PortableText(
                      'word ' * 150,
                      rect: const Rect.fromLTWH(20, 20, 280, 60),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(PortableCardView)),
        const Size(160, 100),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.textContaining('word')).height,
        lessThan(30.5),
      );
    });

    testWidgets('works in the inspector', (tester) async {
      await tester.pumpWidget(
        _app(
          CardInspector(
            initialZoom: 2,
            builder: (context, controller) =>
                PortableCardView(card: _typical, controller: controller),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(TiltShineCard)).width, 640);
    });
  });
}
