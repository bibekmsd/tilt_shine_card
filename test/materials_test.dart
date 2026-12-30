import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/src/widgets/card_edge.dart';
import 'package:tilt_shine_card/src/widgets/shine_layer.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _bounds = Rect.fromLTWH(0, 0, 200, 300);
const _frame = TiltFrame(tilt: Offset(0.4, -0.3), presence: 1, maxAngle: 20);

const _materials = <String, ShineConfig>{
  'pearlescent': ShineConfig.pearlescent(),
  'brushed_metal': ShineConfig.brushedMetal(),
  'cracked_ice': ShineConfig.crackedIce(),
  'carbon_fiber': ShineConfig.carbonFiber(),
  'glass': ShineConfig.glass(),
  'embossed_foil': ShineConfig.embossedFoil(),
  'diamond': ShineConfig.diamond(),
  'prismatic': ShineConfig.prismatic(),
  'aurora': ShineConfig.aurora(),
  'chrome': ShineConfig.chrome(),
  'matte_metallic': ShineConfig.matteMetallic(),
  'textured': ShineConfig.textured(MaterialMaps()),
};

Widget _app(Widget card) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: RepaintBoundary(
      key: const Key('scene'),
      child: ColoredBox(
        color: const Color(0xFF000000),
        child: Padding(
          padding: const EdgeInsets.all(50),
          child: SizedBox(width: 100, height: 140, child: card),
        ),
      ),
    ),
  ),
);

RenderShineMask _mask(WidgetTester tester) =>
    tester.renderObject<RenderShineMask>(find.byType(ShineMask).first);

/// Reads the scene and returns a function giving the colour of a pixel.
Future<Color Function(int x, int y)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('scene')),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = (await image.toByteData())!;
    final width = image.width;
    image.dispose();
    return (int x, int y) {
      final i = (y * width + x) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    };
  }))!;
}

/// An image painted by [paint], as a provider.
Future<MemoryImage> _image(
  WidgetTester tester,
  void Function(Canvas canvas) paint, {
  int size = 32,
}) async => (await tester.runAsync(() async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return MemoryImage(png!.buffer.asUint8List());
}))!;

/// Lets textures decode and the card repaint.
Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(ShaderPrograms.reset);

  group('materials', () {
    test('have their own colours and blend mode, also in custom()', () {
      _materials.forEach((name, config) {
        expect(config.type, ShineType.custom, reason: name);
        expect(config.effectiveColors.length, greaterThan(1), reason: name);
        expect(config.effectiveColors.length, lessThanOrEqualTo(4));
        expect(
          ShineConfig.custom(config.effect!).effectiveColors,
          config.effectiveColors,
        );
        expect(
          config.copyWith(colors: const [Colors.red]).effectiveColors,
          const [Colors.red],
        );
      });
      expect(const ShineConfig.aurora().effectiveBlendMode, BlendMode.screen);
    });

    testWidgets('every shader loads and paints, with any number of colours', (
      tester,
    ) async {
      for (final MapEntry(key: name, value: config) in _materials.entries) {
        await tester.runAsync(() => ShaderPrograms.load(name));
        expect(ShaderPrograms.get(name), isNotNull, reason: name);
        final effect = ShineEffect.forConfig(config);
        for (var n = 1; n <= 4; n++) {
          final c = config.copyWith(colors: Colors.primaries.take(n).toList());
          expect(
            effect.createShader(_bounds, _frame, c, 0.5),
            isA<ui.FragmentShader>(),
            reason: name,
          );
          expect(
            effect.createShader(
              _bounds,
              _frame,
              c.copyWith(useShader: false),
              0.5,
            ),
            isA<ui.Gradient>(),
            reason: name,
          );
        }
        effect.dispose();
      }
    });
  });

  group('ShineConfig', () {
    test('copyWith keeps effect, layers and maps apart', () {
      const layered = ShineConfig.layered([
        ShineConfig.gold(),
        ShineConfig.diamond(),
      ], intensity: 0.5);
      expect(layered.type, ShineType.custom);
      expect(layered.copyWith(intensity: 0.2).layers, layered.layers);
      expect(layered.copyWith(type: ShineType.glare).layers, isNull);
      final glass = layered.copyWith(effect: GlassEffect.new);
      expect(glass.layers, isNull);
      expect(glass.effect, GlassEffect.new);

      const textured = ShineConfig.textured(MaterialMaps(normalStrength: 2));
      expect(textured.copyWith(intensity: 0.1).maps, textured.maps);
      expect(textured.copyWith(type: ShineType.metallic).maps, isNull);
      expect(textured.copyWith(layers: const []).effect, isNull);
    });

    test('equality includes layers and maps', () {
      // Not const, to compare by value.
      ShineConfig layered(double intensity) => ShineConfig.layered([
        const ShineConfig.gold(),
        ShineConfig.diamond(intensity: intensity),
      ]);
      expect(layered(0.5), layered(0.5));
      expect(layered(0.5).hashCode, layered(0.5).hashCode);
      expect(layered(0.5), isNot(layered(0.6)));
      expect(
        const ShineConfig.textured(MaterialMaps(heightScale: 2)),
        isNot(const ShineConfig.textured(MaterialMaps())),
      );
    });
  });

  group('layers', () {
    testWidgets('are stacked in order and scaled together', (tester) async {
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            shine: ShineConfig.layered([
              ShineConfig.custom(_Solid.red, intensity: 1, alwaysVisible: true),
              // Nested layers are flattened.
              ShineConfig.layered([
                ShineConfig.custom(
                  _Solid.blue,
                  intensity: 1,
                  alwaysVisible: true,
                ),
              ], intensity: 0.5),
              ShineConfig.none,
            ]),
            child: ColoredBox(color: Color(0xFF00FF00)),
          ),
        ),
      );
      expect(_mask(tester).passes, hasLength(2));
      final color = (await _pixels(tester))(100, 120);
      // Red covers the green child, then half of the blue covers the red.
      expect(color.r, closeTo(0.5, 0.02));
      expect(color.g, 0);
      expect(color.b, closeTo(0.5, 0.02));
    });

    testWidgets('may come and go while the child keeps its state', (
      tester,
    ) async {
      const child = _Counter();
      for (final count in [1, 3, 0, 2, 1]) {
        await tester.pumpWidget(
          _app(
            TiltShineCard(
              shine: ShineConfig.layered([
                for (var i = 0; i < count; i++) const ShineConfig.gold(),
              ]),
              child: child,
            ),
          ),
        );
        expect(_mask(tester).passes, hasLength(count));
        await tester.pump();
      }
      expect(tester.state<_CounterState>(find.byType(_Counter)).builds, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('stay inside the child of a TiltShine', (tester) async {
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            shine: ShineConfig.none,
            child: Align(
              alignment: Alignment.topLeft,
              child: TiltShine(
                shine: ShineConfig.layered([
                  ShineConfig.aurora(intensity: 1, useShader: false),
                  ShineConfig.gold(intensity: 1),
                ]),
                child: Padding(
                  padding: EdgeInsets.only(bottom: 40),
                  child: SizedBox(
                    width: 60,
                    height: 40,
                    child: ColoredBox(color: Color(0xFF102030)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final pixel = await _pixels(tester);
      expect(pixel(80, 70), isNot(const Color(0xFF102030)));
      // The transparent part of the child stays transparent.
      expect(pixel(80, 110), const Color(0xFF000000));
    });
  });

  testWidgets('each face has its own shine', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          shine: const ShineConfig.custom(
            _Solid.red,
            intensity: 1,
            alwaysVisible: true,
          ),
          backShine: const ShineConfig.custom(
            _Solid.blue,
            intensity: 1,
            alwaysVisible: true,
          ),
          back: const ColoredBox(color: Colors.white),
          child: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    expect((await _pixels(tester))(100, 120), const Color(0xFFFF0000));
    controller.spinTo(180, animate: false);
    await tester.pump();
    expect((await _pixels(tester))(100, 120), const Color(0xFF0000FF));
  });

  group('light', () {
    test('moves, pins and scales the reflection', () {
      TiltFrame frame(LightConfig? light, [Offset tilt = Offset.zero]) =>
          TiltFrame(tilt: tilt, lighting: light);
      const side = Offset(-0.5, 0.25);
      expect(frame(const LightConfig(position: side)).light, side);
      expect(
        frame(
          const LightConfig(position: side, followTilt: 0),
          const Offset(1, 1),
        ).light,
        side,
      );
      expect(
        frame(const LightConfig(), const Offset(0.3, 0.1)).light,
        frame(null, const Offset(0.3, 0.1)).light,
      );

      const shine = ShineConfig(intensity: 0.4, alwaysVisible: true);
      expect(
        ShineEffect.opacity(frame(const LightConfig(intensity: 2)), shine),
        closeTo(0.8, 1e-9),
      );
      // A light off centre does not light up a shine that hides at rest.
      expect(
        ShineEffect.opacity(
          frame(const LightConfig(position: side)),
          const ShineConfig(),
        ),
        0,
      );
    });

    testWidgets('colours gradients and shaders alike', (tester) async {
      for (final useShader in [false, true]) {
        await tester.runAsync(() => ShaderPrograms.load('aurora'));
        await tester.pumpWidget(
          _app(
            TiltShineCard(
              key: ValueKey(useShader),
              light: const LightConfig(color: Color(0xFFFF0000)),
              shine: ShineConfig.aurora(intensity: 1, useShader: useShader),
              child: const ColoredBox(color: Color(0xFF000000)),
            ),
          ),
        );
        await tester.pump();
        final pixel = await _pixels(tester);
        var red = 0.0, other = 0.0;
        for (var y = 60; y < 180; y += 4) {
          for (var x = 60; x < 140; x += 4) {
            final c = pixel(x, y);
            red += c.r;
            other += c.g + c.b;
          }
        }
        expect(red, greaterThan(1), reason: 'shader: $useShader');
        expect(other, 0, reason: 'shader: $useShader');
      }
    });
  });

  group('textures', () {
    testWidgets('foil covers only where the metallic mask allows', (
      tester,
    ) async {
      await tester.runAsync(() => ShaderPrograms.load('textured'));
      final foil = await _image(
        tester,
        (c) => c.drawColor(const Color(0xFFFF0000), BlendMode.src),
      );
      final mask = await _image(tester, (c) {
        c
          ..drawColor(const Color(0xFF000000), BlendMode.src)
          ..drawRect(
            const Rect.fromLTWH(16, 0, 16, 32),
            Paint()..color = const Color(0xFFFFFFFF),
          );
      });
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            shine: ShineConfig.textured(
              MaterialMaps(foil: foil, metallic: mask),
              intensity: 1,
            ),
            child: const ColoredBox(color: Color(0xFF0000FF)),
          ),
        ),
      );
      await _load(tester);
      final pixel = await _pixels(tester);
      expect(pixel(70, 160), const Color(0xFF0000FF));
      final right = pixel(130, 160);
      expect(right.r, greaterThan(0.5));
      expect(right.b, lessThan(0.4));
    });

    testWidgets('relief is lit from the side of the light', (tester) async {
      await tester.runAsync(() => ShaderPrograms.load('textured'));
      // A ridge along the middle, raised toward x = 16.
      final height = await _image(tester, (c) {
        c.drawRect(
          const Rect.fromLTWH(0, 0, 32, 32),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset.zero,
              const Offset(32, 0),
              const [Color(0xFF000000), Color(0xFFFFFFFF), Color(0xFF000000)],
              const [0.2, 0.5, 0.8],
            ),
        );
      });
      Future<(double, double)> flanks(Offset light) async {
        await tester.pumpWidget(
          _app(
            TiltShineCard(
              light: LightConfig(position: light, followTilt: 0),
              shine: ShineConfig.textured(
                MaterialMaps(height: height, heightScale: 6),
                intensity: 1,
              ),
              child: const ColoredBox(color: Color(0xFF808080)),
            ),
          ),
        );
        await _load(tester);
        final pixel = await _pixels(tester);
        return (
          pixel(85, 120).computeLuminance(),
          pixel(115, 120).computeLuminance(),
        );
      }

      final fromLeft = await flanks(const Offset(-1, 0));
      expect(fromLeft.$1, greaterThan(fromLeft.$2 + 0.05));
      final fromRight = await flanks(const Offset(1, 0));
      expect(fromRight.$2, greaterThan(fromRight.$1 + 0.05));
    });

    testWidgets('a map that fails to load is reported and left out', (
      tester,
    ) async {
      await tester.runAsync(() => ShaderPrograms.load('textured'));
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            shine: ShineConfig.textured(
              MaterialMaps(foil: AssetImage('no/such/image.png')),
            ),
            child: ColoredBox(color: Color(0xFF0000FF)),
          ),
        ),
      );
      await _load(tester);
      expect(tester.takeException(), isNotNull);
      expect(find.byType(TiltShineCard), findsOneWidget);
      expect((await _pixels(tester))(60, 180).b, greaterThan(0.5));
    });

    testWidgets('maps can be swapped and removed, and the card disposed', (
      tester,
    ) async {
      await tester.runAsync(() => ShaderPrograms.load('textured'));
      final a = await _image(tester, (c) => c.drawPaint(Paint()));
      final b = await _image(
        tester,
        (c) => c.drawColor(const Color(0xFFFFFFFF), BlendMode.src),
      );
      for (final maps in [
        MaterialMaps(foil: a, height: b),
        MaterialMaps(foil: b),
        const MaterialMaps(),
        MaterialMaps(normal: a),
      ]) {
        await tester.pumpWidget(
          _app(
            TiltShineCard(
              shine: ShineConfig.textured(maps),
              child: const ColoredBox(color: Colors.indigo),
            ),
          ),
        );
        await _load(tester);
      }
      await tester.pumpWidget(_app(const TiltShineCard(child: SizedBox())));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('shape', () {
    test('outlines are clockwise, tight and small', () {
      double area(List<Offset> points) {
        var sum = 0.0;
        for (var i = 0; i < points.length; i++) {
          final a = points[i], b = points[(i + 1) % points.length];
          sum += a.dx * b.dy - b.dx * a.dy;
        }
        return sum / 2;
      }

      const size = Size(100, 100);
      final circle = shapeOutline(const CircleBorder(), size, null);
      expect(area(circle), closeTo(3.14159 * 2500, 30));
      expect(circle.length, lessThan(150));
      final hexagon = shapeOutline(
        const PolygonCardBorder.hexagon(),
        size,
        null,
      );
      // A regular hexagon stretched to fill the square.
      expect(area(hexagon), closeTo(7500, 60));
      expect(hexagon.length, lessThan(20));
      // Drawn anticlockwise, it is turned round.
      final drawn = shapeOutline(
        const PathCardBorder(_anticlockwise),
        size,
        null,
      );
      expect(area(drawn), closeTo(10000, 200));
      expect(shapeOutline(const PathCardBorder(_nothing), size, null), isEmpty);
    });

    testWidgets('clips the child and extrudes the edge', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            shine: ShineConfig.none,
            shape: const CircleBorder(),
            edge: const EdgeConfig(
              thickness: 20,
              color: Color(0xFFFF0000),
              shading: 0,
            ),
            child: const ColoredBox(color: Color(0xFF0000FF)),
          ),
        ),
      );
      var pixel = await _pixels(tester);
      expect(pixel(100, 120), const Color(0xFF0000FF));
      // The corner of the rectangle is outside the circle.
      expect(pixel(54, 54), const Color(0xFF000000));

      controller.spinTo(90, animate: false);
      await tester.pump();
      pixel = await _pixels(tester);
      // Edge-on, a strip as high as the circle.
      expect(pixel(100, 120), const Color(0xFFFF0000));
      expect(pixel(100, 54), const Color(0xFF000000));
    });

    test('equality', () {
      expect(
        const PolygonCardBorder.hexagon(cornerRadius: 4),
        const PolygonCardBorder(sides: 6, cornerRadius: 4),
      );
      expect(
        const PathCardBorder(_nothing),
        isNot(const PathCardBorder(_anticlockwise)),
      );
      expect(
        const PolygonCardBorder.hexagon(cornerRadius: 4).scale(2),
        const PolygonCardBorder.hexagon(cornerRadius: 8),
      );
    });
  });

  group('bevel', () {
    test('rings run from face to face and never leave the edge', () {
      expect(CardEdgePainter.rings(const EdgeConfig(thickness: 8)), [
        (0.0, -4.0),
        (0.0, 4.0),
      ]);
      for (final bevel in [2.0, 4.0, 50.0]) {
        final edge = EdgeConfig(thickness: 8, bevel: bevel);
        expect(edge.effectiveBevel, bevel == 2 ? 2 : 4);
        final rings = CardEdgePainter.rings(edge);
        expect(rings.first.$1, closeTo(edge.effectiveBevel, 1e-9));
        expect(rings.first.$2, closeTo(-4, 1e-9));
        expect(rings.last.$1, closeTo(edge.effectiveBevel, 1e-9));
        expect(rings.last.$2, closeTo(4, 1e-9));
        for (var i = 1; i < rings.length; i++) {
          expect(rings[i].$2, greaterThan(rings[i - 1].$2));
        }
      }
    });

    testWidgets('shows around the face of a flat card', (tester) async {
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            shine: ShineConfig.none,
            borderRadius: BorderRadius.zero,
            tilt: TiltConfig(perspective: 0),
            edge: EdgeConfig(
              thickness: 20,
              bevel: 10,
              color: Color(0xFFFF0000),
              shading: 0,
            ),
            child: ColoredBox(color: Color(0xFF0000FF)),
          ),
        ),
      );
      final pixel = await _pixels(tester);
      expect(pixel(100, 120), const Color(0xFF0000FF));
      expect(pixel(63, 120), const Color(0xFF0000FF));
      expect(pixel(55, 120), const Color(0xFFFF0000));
      expect(pixel(145, 120), const Color(0xFFFF0000));
      expect(pixel(47, 120), const Color(0xFF000000));
    });
  });

  group('quality', () {
    const shine = ShineConfig.layered([
      ShineConfig.brushedMetal(),
      ShineConfig.diamond(),
      ShineConfig.gold(),
    ]);
    testWidgets('limits layers and shaders', (tester) async {
      await tester.runAsync(
        () => Future.wait([
          ShaderPrograms.load('brushed_metal'),
          ShaderPrograms.load('diamond'),
        ]),
      );
      Future<List<Shader>> shaders(TiltQuality quality) async {
        await tester.pumpWidget(
          _app(
            TiltShineCard(
              shine: shine,
              quality: quality,
              child: const ColoredBox(color: Colors.indigo),
            ),
          ),
        );
        return [
          for (final pass in _mask(tester).passes) pass.shaderCallback(_bounds),
        ];
      }

      expect(await shaders(TiltQuality.high), hasLength(3));
      expect(await shaders(TiltQuality.medium), [
        isA<ui.FragmentShader>(),
        isA<ui.FragmentShader>(),
      ]);
      expect(await shaders(TiltQuality.low), [isA<ui.Gradient>()]);
      expect(await shaders(TiltQuality.adaptive), hasLength(3));
      await tester.pumpWidget(const SizedBox());
    });
  });
}

Path _anticlockwise(Size size) => Path()
  ..lineTo(0, size.height)
  ..lineTo(size.width, size.height)
  ..lineTo(size.width, 0)
  ..close();

Path _nothing(Size size) => Path();

/// Covers everything with one colour.
class _Solid extends ShineEffect {
  _Solid(this.color);
  _Solid.red() : this(const Color(0xFFFF0000));
  _Solid.blue() : this(const Color(0xFF0000FF));

  final Color color;

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) => LinearGradient(
    colors: [
      color.withValues(alpha: opacity),
      color.withValues(alpha: opacity),
    ],
  ).createShader(bounds);
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int builds = 0;

  @override
  Widget build(BuildContext context) {
    builds++;
    return const ColoredBox(color: Colors.indigo);
  }
}
