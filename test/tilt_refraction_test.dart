import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/src/widgets/tilt_bend.dart';
import 'package:tilt_shine_card/src/widgets/tilt_refraction.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

/// Run these with `flutter test --enable-impeller` to test the shader; the
/// normal test engine has only the fallback.
final _impeller = ui.ImageFilter.isShaderFilterSupported;

/// Colours that tell where they are: red grows by 1 every 4 pixels to the
/// right, green downward.
class _Coordinates extends CustomPainter {
  const _Coordinates();

  @override
  void paint(Canvas canvas, Size size) {
    for (var x = 0; x < size.width; x += 4) {
      for (var y = 0; y < size.height; y += 4) {
        canvas.drawRect(
          Rect.fromLTWH(x * 1.0, y * 1.0, 4, 4),
          Paint()
            ..isAntiAlias = false
            ..color = Color.fromARGB(255, x ~/ 4, y ~/ 4, 0),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Coordinates oldDelegate) => false;
}

/// Black and white stripes, 4 pixels wide.
class _Stripes extends CustomPainter {
  const _Stripes();

  @override
  void paint(Canvas canvas, Size size) {
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 4, size.height),
        Paint()..isAntiAlias = false,
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes oldDelegate) => false;
}

/// A 200x200 card in the middle of the 800x600 screen.
Widget _app(Widget card, {CustomPainter background = const _Stripes()}) =>
    MaterialApp(
      home: ColoredBox(
        color: Colors.white,
        child: CustomPaint(
          painter: background,
          child: Center(child: SizedBox(width: 200, height: 200, child: card)),
        ),
      ),
    );

/// The colour of the screen at a point in logical pixels.
Future<Color Function(double x, double y)> _screen(WidgetTester tester) async {
  final size = tester.view.physicalSize;
  final data = (await tester.runAsync<ByteData>(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & size);
    final data = await image.toByteData();
    image.dispose();
    return data!;
  }))!;
  final ratio = tester.view.devicePixelRatio;
  return (double x, double y) {
    final i =
        ((y * ratio).floor() * size.width.toInt() + (x * ratio).floor()) * 4;
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  };
}

int _red(Color color) => (color.r * 255).round();
int _green(Color color) => (color.g * 255).round();

GlassLayer _glass(WidgetTester tester) =>
    tester
            .renderObject(
              find.descendant(
                of: find.byType(RefractionSurface),
                matching: find.byWidgetPredicate(
                  (w) => w.runtimeType.toString() == '_Refraction',
                ),
              ),
            )
            .debugLayer!
        as GlassLayer;

/// Glass that adds nothing of its own.
const _clear = RefractionConfig(tint: Color(0x00000000), rim: 0);

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => count++),
  );
}

void main() {
  // Real screens are 1 to 4 pixels per logical pixel; 2 catches mix-ups that
  // the default 3 on an 800x600 view would catch as well, but faster.
  void useView(WidgetTester tester, {double ratio = 1}) {
    tester.view
      ..devicePixelRatio = ratio
      ..physicalSize = const Size(800, 600) * ratio;
    addTearDown(tester.view.reset);
  }

  test('RefractionConfig has value equality and copyWith', () {
    const config = RefractionConfig(blur: 2);
    expect(config.copyWith(), config);
    expect(config.copyWith().hashCode, config.hashCode);
    for (final other in [
      config.copyWith(thickness: 1),
      config.copyWith(bevel: 1),
      config.copyWith(blur: 1),
      config.copyWith(tint: const Color(0xFF000000)),
      config.copyWith(dispersion: 1),
      config.copyWith(rim: 1),
      config.copyWith(useShader: false),
    ]) {
      expect(other, isNot(config));
    }
  });

  test('the outline of circles and capsules is rounded', () {
    const size = Size(200, 100);
    RRect outline(ShapeBorder? shape) => GlassOutline(
      shape: shape,
      borderRadius: BorderRadius.circular(12),
      textDirection: TextDirection.ltr,
    ).rounded(size);
    expect(outline(null).tlRadiusX, 12);
    expect(outline(const StadiumBorder()).tlRadiusX, 50);
    expect(outline(const StadiumBorder()).width, 200);
    expect(outline(const CircleBorder()).width, 100);
    expect(outline(const CircleBorder()).blRadiusY, 50);
    expect(
      outline(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(500)),
      ).tlRadiusX,
      50,
    );
    expect(outline(const StarBorder()).tlRadiusX, 0);
  });

  testWidgets('a card without refraction has no glass', (tester) async {
    await tester.pumpWidget(
      _app(const TiltShineCard(shadow: ShadowConfig(), child: _Counter())),
    );
    expect(find.byType(RefractionSurface), findsNothing);
    expect(find.byType(GlassShadow), findsNothing);
  });

  group('Frosted glass', () {
    const frosted = RefractionConfig(
      tint: Color(0x00FFFFFF),
      rim: 0,
      blur: 6,
      useShader: false,
    );

    void expectGrey(Color color) =>
        expect(_red(color), inInclusiveRange(100, 155));

    testWidgets('blurs what is behind the card, and nothing beside it', (
      tester,
    ) async {
      useView(tester);
      for (final clip in [Clip.antiAlias, Clip.none]) {
        for (final tilt in [Offset.zero, const Offset(1, 0.5)]) {
          final controller = TiltShineController()
            ..setTilt(tilt, animate: false);
          await tester.pumpWidget(
            _app(
              TiltShineCard(
                key: UniqueKey(),
                controller: controller,
                refraction: frosted,
                clipBehavior: clip,
                shine: ShineConfig.none,
                child: const _Counter(),
              ),
            ),
          );
          final at = await _screen(tester);
          expectGrey(at(400, 300));
          expectGrey(at(403, 330));
          expect(_red(at(202, 300)), 0);
          expect(_red(at(206, 300)), 255);
          expect(_red(at(602, 300)), 0);
          controller.dispose();
        }
      }
    });

    testWidgets('also under a shine and a running animation', (tester) async {
      useView(tester);
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            refraction: frosted,
            shine: ShineConfig.custom(_NoEffect.new, alwaysVisible: true),
            animation: TiltAnimation.float(),
            child: _Counter(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final at = await _screen(tester);
      expectGrey(at(400, 300));
      expectGrey(at(403, 300));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('has no shadow behind it', (tester) async {
      useView(tester);
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            refraction: frosted,
            shadow: ShadowConfig(color: Color(0xFF000000), blurRadius: 0),
            child: _Counter(),
          ),
          background: const _White(),
        ),
      );
      final at = await _screen(tester);
      expect(_red(at(400, 300)), 255);
      expect(_red(at(400, 394)), 255);
      expect(_red(at(400, 405)), 0);
    });

    testWidgets('is lit all over by a glare', (tester) async {
      useView(tester);
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            refraction: frosted,
            shine: ShineConfig.glare(
              intensity: 1,
              size: 2,
              color: const Color(0xFFFF0000),
              alwaysVisible: true,
            ),
            child: const _Counter(),
          ),
          background: const _White(),
        ),
      );
      final at = await _screen(tester);
      expect(_red(at(400, 300)), greaterThan(250));
      expect(_green(at(400, 300)), lessThan(200));
    });
  });

  testWidgets('glass keeps the state and hits of its child, and ignores a '
      'bend', (tester) async {
    Widget card(RefractionConfig? refraction, {EdgeConfig? edge}) => _app(
      TiltShineCard(
        refraction: refraction,
        bend: refraction == null ? null : const BendConfig(amount: 1),
        edge: edge,
        child: const _Counter(),
      ),
    );
    await tester.pumpWidget(card(null));
    final state = tester.state<_CounterState>(find.byType(_Counter));
    await tester.pumpWidget(card(const RefractionConfig()));
    expect(find.byType(BendSurface), findsNothing);
    await tester.tapAt(const Offset(400, 300));
    expect(state.count, 1);
    await tester.pumpWidget(
      card(const RefractionConfig(), edge: const EdgeConfig(bevel: 2)),
    );
    expect(tester.state(find.byType(_Counter)), same(state));
    await tester.pumpWidget(card(null));
    expect(tester.state(find.byType(_Counter)), same(state));
    await tester.pumpAndSettle();
  });

  testWidgets('glass survives every angle, shape and size', (tester) async {
    final controller = TiltShineController();
    addTearDown(controller.dispose);
    for (final (size, shape, edge) in const [
      (Size(200, 200), null, null),
      (Size(200, 120), CircleBorder(), EdgeConfig(thickness: 10)),
      (Size(120, 200), StarBorder(), null),
      (Size(2, 2), null, null),
      (Size.zero, null, null),
      (Size(100, 0), null, null),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.fromSize(
              size: size,
              child: TiltShineCard(
                controller: controller,
                refraction: const RefractionConfig(blur: 1, bevel: 500),
                shadow: const ShadowConfig(),
                shape: shape,
                edge: edge,
                child: const _Counter(),
              ),
            ),
          ),
        ),
      );
      for (final spin in [0.0, 89.9, 90.0, 135.0, 180.0, 270.0]) {
        controller.spinTo(spin, animate: false);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('an export of glass has no background', (tester) async {
    final controller = TiltShineController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          refraction: _clear,
          child: const Center(child: SizedBox.square(dimension: 20)),
        ),
      ),
    );
    final image = (await tester.runAsync(
      () => controller.captureImage(pixelRatio: 1, padding: EdgeInsets.zero),
    ))!;
    final data = (await tester.runAsync(image.toByteData))!;
    expect(data.getUint8((50 * 200 + 50) * 4 + 3), lessThan(3));
    image.dispose();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  group('The lens', () {
    setUpAll(() async {
      GlassLayer.debugRefractInImages = true;
      // Loads started by the tests above never end, in their fake time.
      ShaderPrograms.reset('refraction');
      expect(await ShaderPrograms.load('refraction'), isNotNull);
    });
    tearDownAll(() => GlassLayer.debugRefractInImages = false);

    /// Where the background seen at a point comes from, by its colour.
    Offset source(Color color) =>
        Offset(_red(color) * 4 + 2, _green(color) * 4 + 2);

    Widget card(TiltShineController controller) => TiltShineCard(
      controller: controller,
      refraction: _clear.copyWith(dispersion: 0),
      shine: ShineConfig.none,
      child: const _Counter(),
    );

    testWidgets('sits on the card at any pixel ratio', (tester) async {
      final controller = TiltShineController();
      addTearDown(controller.dispose);
      for (final ratio in [1.0, 2.0]) {
        useView(tester, ratio: ratio);
        await tester.pumpWidget(
          _app(card(controller), background: const _Coordinates()),
        );
        expect(_glass(tester).refracts, isTrue);
        final at = await _screen(tester);
        void expectSource(Offset point, Offset expected) => expect(
          (source(at(point.dx, point.dy)) - expected).distance,
          lessThan(6),
          reason: '$point at $ratio',
        );
        // The card spans x 300-500 and y 200-400, its flat part 324-476.
        expectSource(const Offset(400, 300), const Offset(400, 300));
        expectSource(const Offset(330, 370), const Offset(330, 370));
        expectSource(const Offset(290, 300), const Offset(290, 300));
        // Close to the border the background comes from further inside, and
        // by the same distance on all sides.
        final left = source(at(302, 300)) - const Offset(302, 300);
        final right = source(at(497, 300)) - const Offset(497, 300);
        final top = source(at(400, 202)) - const Offset(400, 202);
        final bottom = source(at(400, 397)) - const Offset(400, 397);
        expect(left.dx, inInclusiveRange(10, 26));
        expect(right.dx, closeTo(-left.dx, 5));
        expect(top.dy, closeTo(left.dx, 5));
        expect(bottom.dy, closeTo(-left.dx, 5));
      }
    }, skip: !_impeller);

    testWidgets('moves the background with the tilt', (tester) async {
      useView(tester);
      final controller = TiltShineController()
        ..setTilt(const Offset(1, 0), animate: false);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(card(controller), background: const _Coordinates()),
      );
      final at = await _screen(tester);
      final moved = source(at(400, 300)) - const Offset(400, 300);
      expect(moved.dx, closeTo(12, 5));
      expect(moved.dy, closeTo(0, 4));
    }, skip: !_impeller);

    testWidgets('stays on the card as a list scrolls', (tester) async {
      useView(tester);
      final controller = TiltShineController();
      final scroll = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: CustomPaint(
            painter: const _Coordinates(),
            child: ListView(
              controller: scroll,
              children: [
                const SizedBox(height: 300),
                Center(
                  child: SizedBox.square(
                    dimension: 200,
                    child: card(controller),
                  ),
                ),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      );
      for (final offset in [0.0, 150.0]) {
        scroll.jumpTo(offset);
        await tester.pump();
        expect(_glass(tester).refracts, isTrue);
        final at = await _screen(tester);
        final top = 300 - offset;
        final center = Offset(400, top + 100);
        expect(
          (source(at(center.dx, center.dy)) - center).distance,
          lessThan(6),
        );
        final border = source(at(400, top + 2)).dy - (top + 2);
        expect(border, inInclusiveRange(10, 26));
      }
    }, skip: !_impeller);

    testWidgets('gives way to the blur where it cannot see the background', (
      tester,
    ) async {
      GlassLayer.debugRefractInImages = false;
      addTearDown(() => GlassLayer.debugRefractInImages = true);
      useView(tester);
      final controller = TiltShineController();
      addTearDown(controller.dispose);
      for (final (opacity, refracts) in const [
        (1.0, true),
        (0.5, false),
        (1.0, true),
      ]) {
        await tester.pumpWidget(
          _app(Opacity(opacity: opacity, child: card(controller))),
        );
        expect(_glass(tester).refracts, refracts);
        expect(tester.takeException(), isNull);
      }
      // An image of a part of the screen does not say where that part is.
      final image = await tester.runAsync(
        () => controller.captureImage(pixelRatio: 1),
      );
      image!.dispose();
      expect(_glass(tester).refracts, isFalse);
      controller.setTilt(const Offset(0.5, 0), animate: false);
      await tester.pump();
      expect(_glass(tester).refracts, isTrue);
    }, skip: !_impeller);

    testWidgets('is not used at low quality', (tester) async {
      for (final quality in [TiltQuality.high, TiltQuality.low]) {
        await tester.pumpWidget(
          _app(
            TiltShineCard(
              refraction: _clear,
              quality: quality,
              child: const _Counter(),
            ),
          ),
        );
        expect(_glass(tester).refracts, quality == TiltQuality.high);
      }
    }, skip: !_impeller);

    testWidgets('is not used without support for it', (tester) async {
      final controller = TiltShineController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(card(controller)));
      expect(_glass(tester).refracts, isFalse);
      expect(_glass(tester).program, isNull);
      expect(tester.takeException(), isNull);
    }, skip: _impeller);
  });
}

class _White extends CustomPainter {
  const _White();

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(_White oldDelegate) => false;
}

/// A shine that shows nothing but still needs its own buffer.
class _NoEffect extends ShineEffect {
  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) => const LinearGradient(
    colors: [Color(0x00000000), Color(0x00000000)],
  ).createShader(bounds);
}
