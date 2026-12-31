import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/widgets/tilt_bend.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

final _scene = GlobalKey();

/// A white scene with a 200x300 card in the middle of the 800x600 screen.
Widget _app(Widget card) => MaterialApp(
  home: RepaintBoundary(
    key: _scene,
    child: ColoredBox(
      color: Colors.white,
      child: Center(child: SizedBox(width: 200, height: 300, child: card)),
    ),
  ),
);

Future<ByteData> _pixels(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final boundary =
          _scene.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final data = await image.toByteData();
      image.dispose();
      return data!;
    }))!;

/// The colour at a point of the 800x600 screen, without its alpha.
int _at(ByteData pixels, double x, double y) =>
    pixels.getUint32((y.floor() * 800 + x.floor()) * 4) >> 8;

RenderBendSurface _surface(WidgetTester tester) =>
    tester.renderObject(find.byType(BendSurface));

class _Counter extends StatefulWidget {
  const _Counter({this.onTap});

  final ValueChanged<Offset>? onTap;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTapUp: (details) {
      setState(() => count++);
      widget.onTap?.call(details.localPosition);
    },
    child: ColoredBox(
      color: count.isEven ? const Color(0xFF0000FF) : const Color(0xFF00FF00),
      child: const SizedBox.expand(),
    ),
  );
}

/// Paints a layer that, like a platform view, cannot become an image.
class _FakePlatformView extends LeafRenderObjectWidget {
  const _FakePlatformView();

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFake();
}

class _RenderFake extends RenderBox {
  @override
  bool get sizedByParent => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.addLayer(_FakeLayer(offset & size));
}

class _FakeLayer extends PictureLayer {
  _FakeLayer(super.canvasBounds) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(canvasBounds, Paint()..color = Colors.red);
    picture = recorder.endRecording();
  }

  @override
  bool supportsRasterization() => false;
}

void main() {
  group('BendConfig', () {
    test('has value equality and copyWith', () {
      final animation = ValueNotifier(0.0);
      addTearDown(animation.dispose);
      final config = BendConfig(amount: 0.5, animation: animation);
      expect(const BendConfig(), const BendConfig());
      expect(config.copyWith(), config);
      expect(config.copyWith().hashCode, config.hashCode);
      expect(config.copyWith(amount: 0.4), isNot(config));
      expect(config.copyWith(angle: 1), isNot(config));
      expect(config.copyWith(followTilt: 1), isNot(config));
      expect(config.copyWith(maxAngle: 1), isNot(config));
      expect(config.copyWith(shading: 1), isNot(config));
      expect(config.copyWith(clearAnimation: true).animation, isNull);
    });

    test('adds up its parts and stays within -1 to 1', () {
      final animation = ValueNotifier(0.25);
      addTearDown(animation.dispose);
      const right = TiltFrame(tilt: Offset(1, 0));
      const left = TiltFrame(tilt: Offset(-0.5, 0));
      expect(const BendConfig().amountFor(right), 0);
      expect(const BendConfig(followTilt: 0.5).amountFor(right), 0.5);
      expect(const BendConfig(followTilt: 0.5).amountFor(left), 0.25);
      expect(
        const BendConfig(followTilt: 0.5, angle: 90).amountFor(right),
        closeTo(0, 1e-12),
      );
      expect(
        const BendConfig(followTilt: -1).amountFor(const TiltFrame(spin: 90)),
        -1,
      );
      expect(
        BendConfig(amount: 0.5, animation: animation).amountFor(right),
        0.75,
      );
      animation.value = 9;
      expect(BendConfig(animation: animation).amountFor(right), 1);
      animation.value = double.nan;
      expect(
        BendConfig(animation: animation, amount: 0.1).amountFor(left),
        0.1,
      );
    });
  });

  group('BendGeometry', () {
    const size = Size(200, 300);
    BendGeometry geometry(double bend, {double direction = 0, Matrix4? m}) =>
        BendGeometry(
          size: size,
          transform: m ?? Matrix4.identity(),
          direction: direction,
          bend: bend,
        );

    test('leaves a flat card alone', () {
      final (x, y, z) = geometry(0).project(12, 34);
      expect((x, y, z), (12, 34, 0));
    });

    test('keeps lengths along the curve', () {
      final g = geometry(1);
      var length = 0.0;
      var last = g.project(0, 150);
      for (var x = 1; x <= 200; x++) {
        final next = g.project(x.toDouble(), 150);
        length += math.sqrt(
          math.pow(next.$1 - last.$1, 2) + math.pow(next.$3 - last.$3, 2),
        );
        last = next;
      }
      expect(length, closeTo(200, 0.01));
    });

    test('curls the sides toward the viewer for a positive bend', () {
      expect(geometry(0.8).project(0, 150).$3, isNegative);
      expect(geometry(0.8).project(100, 150).$3, isPositive);
      expect(geometry(-0.8).project(0, 150).$3, isPositive);
      // Along the other direction, the middles of the sides stay level.
      final vertical = geometry(0.8, direction: math.pi / 2);
      expect(vertical.project(0, 150).$3, isPositive);
      expect(vertical.project(100, 0).$3, isNegative);
    });

    test('finds the flat position under a point of the bent card', () {
      final transform = Matrix4.identity()
        ..setEntry(3, 2, 0.001)
        ..rotateY(0.3)
        ..rotateX(0.2);
      for (final direction in [0.0, 0.7, math.pi / 2]) {
        final g = geometry(0.8, direction: direction, m: transform);
        for (final flat in const [Offset(10, 20), Offset(150, 270)]) {
          final (x, y, _) = g.project(flat.dx, flat.dy);
          final found = g.mesh.transformAt(Offset(x, y))!..invert();
          final back = MatrixUtils.transformPoint(found, Offset(x, y));
          expect((back - flat).distance, lessThan(0.5));
        }
        expect(g.mesh.transformAt(const Offset(-200, 0)), isNull);
      }
    });

    test('paints the far side first where the card hides itself', () {
      final turned = Matrix4.identity()
        ..setEntry(3, 2, 0.001)
        ..rotateY(math.pi / 2)
        ..multiply(Matrix4.translationValues(-100, -150, 0));
      final mesh = geometry(0.9, m: turned).mesh;
      expect(mesh.narrowest, 0);
      expect(mesh.indices, hasLength(mesh.columns * mesh.rows * 6));
      expect(geometry(0.9).mesh.narrowest, greaterThan(0.3));
    });
  });

  group('A TiltShineCard with a bend', () {
    testWidgets('of nothing looks like one without', (tester) async {
      final controller = TiltShineController()
        ..setTilt(const Offset(0.6, -0.4), animate: false);
      addTearDown(controller.dispose);
      Widget card(BendConfig? bend) => _app(
        TiltShineCard(
          controller: controller,
          bend: bend,
          shadow: const ShadowConfig(),
          shine: const ShineConfig.gold(),
          child: const _Counter(),
        ),
      );
      debugDisableShadows = false;
      await tester.pumpWidget(card(null));
      final plain = await _pixels(tester);
      await tester.pumpWidget(card(const BendConfig(followTilt: 0)));
      final flat = await _pixels(tester);
      debugDisableShadows = true;
      expect(_surface(tester).bent, isFalse);
      expect(_surface(tester).debugLayer, isNot(isA<BendLayer>()));
      expect(flat.buffer.asUint8List(), plain.buffer.asUint8List());
    });

    testWidgets('has a curved outline', (tester) async {
      Future<ByteData> at(double amount) async {
        await tester.pumpWidget(
          _app(
            TiltShineCard(
              bend: BendConfig(amount: amount),
              borderRadius: BorderRadius.zero,
              child: const _Counter(),
            ),
          ),
        );
        return _pixels(tester);
      }

      const white = 0xFFFFFF;
      // The card spans x 300-500 and y 150-450.
      final flat = await at(0);
      expect(_at(flat, 303, 300), isNot(white));
      expect(_at(flat, 400, 148), white);
      // Cupped: narrower, and the sides, being nearer, are taller.
      final cupped = await at(1);
      expect(_at(cupped, 303, 300), white);
      expect(_at(cupped, 320, 148), isNot(white));
      expect(_at(cupped, 400, 151), white);
      // Bulging: the middle is taller.
      final bulging = await at(-1);
      expect(_at(bulging, 400, 148), isNot(white));
      expect(_at(bulging, 322, 151), white);
    });

    testWidgets('shows changes of its content, behind a repaint boundary too', (
      tester,
    ) async {
      final color = ValueNotifier(const Color(0xFF0000FF));
      addTearDown(color.dispose);
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            bend: const BendConfig(amount: 0.6, shading: 0),
            child: RepaintBoundary(
              child: ValueListenableBuilder(
                valueListenable: color,
                builder: (_, value, _) => ColoredBox(color: value),
              ),
            ),
          ),
        ),
      );
      expect(_at(await _pixels(tester), 400, 300), 0x0000FF);
      color.value = const Color(0xFF00FF00);
      await tester.pump();
      expect(_at(await _pixels(tester), 400, 300), 0x00FF00);
    });

    testWidgets('is hit where it is seen', (tester) async {
      final taps = <Offset>[];
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            tilt: const TiltConfig(enableTouch: false),
            bend: const BendConfig(amount: 1),
            child: _Counter(onTap: taps.add),
          ),
        ),
      );
      await tester.tapAt(const Offset(400, 300));
      expect(taps.single.dx, closeTo(100, 0.5));
      // The left side has moved in: what is seen at x 320 is nearer to the
      // side than 20 pixels, and nothing is seen at x 303.
      await tester.tapAt(const Offset(320, 300));
      expect(taps.last.dx, inExclusiveRange(0, 15));
      await tester.tapAt(const Offset(303, 300));
      expect(taps, hasLength(2));
    });

    testWidgets('keeps the state of its child, and follows its animation '
        'without a rebuild', (tester) async {
      final amount = ValueNotifier(0.0);
      addTearDown(amount.dispose);
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            bend: BendConfig(animation: amount),
            child: const _Counter(),
          ),
        ),
      );
      final state = tester.state<_CounterState>(find.byType(_Counter));
      await tester.tapAt(const Offset(400, 300));
      await tester.pumpAndSettle();
      expect(state.count, 1);
      expect(_surface(tester).bent, isFalse);
      for (final value in [0.7, 0.0, -0.7]) {
        amount.value = value;
        await tester.pump();
        expect(_surface(tester).bent, value != 0);
        expect(_surface(tester).debugLayer is BendLayer, value != 0);
        expect(tester.state(find.byType(_Counter)), same(state));
      }
      await tester.pumpWidget(_app(const TiltShineCard(child: _Counter())));
      expect(tester.state(find.byType(_Counter)), same(state));
      // Unsubscribed.
      // ignore: invalid_use_of_protected_member
      expect(amount.hasListeners, isFalse);
    });

    testWidgets('flexes as it is tilted and spun', (tester) async {
      final controller = TiltShineController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            bend: const BendConfig(followTilt: 0.8),
            back: const ColoredBox(color: Colors.red),
            child: const _Counter(),
          ),
        ),
      );
      expect(_surface(tester).bent, isFalse);
      controller.setTilt(const Offset(1, 0), animate: false);
      await tester.pump();
      expect(_surface(tester).bent, isTrue);
      controller.reset(animate: false);
      for (final spin in [45.0, 90.0, 135.0]) {
        controller.spinTo(spin, animate: false);
        await tester.pump();
        expect(_surface(tester).bent, isTrue);
        expect(tester.takeException(), isNull);
      }
      controller.spinTo(180, animate: false);
      await tester.pump();
      expect(_surface(tester).bent, isFalse);
    });

    testWidgets('stays flat with content that cannot become an image', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            bend: BendConfig(amount: 1),
            shadow: ShadowConfig(),
            borderRadius: BorderRadius.zero,
            child: _FakePlatformView(),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect((_surface(tester).debugLayer! as BendLayer).paintedFlat, isTrue);
      final pixels = await _pixels(tester);
      expect(_at(pixels, 303, 300), Colors.red.toARGB32() & 0xFFFFFF);
      // Hits follow what is seen.
      final result = tester.hitTestOnBinding(const Offset(302, 300));
      expect(result.path.any((e) => e.target is _RenderFake), isTrue);
    });

    testWidgets('and an edge is rigid', (tester) async {
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            bend: BendConfig(amount: 1),
            edge: EdgeConfig(),
            child: _Counter(),
          ),
        ),
      );
      expect(find.byType(BendSurface), findsNothing);
    });

    testWidgets('is exported bent, and sharp at any resolution', (
      tester,
    ) async {
      final controller = TiltShineController();
      addTearDown(controller.dispose);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            bend: const BendConfig(amount: 1, shading: 0),
            borderRadius: BorderRadius.zero,
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: ColoredBox(color: Color(0xFF000000))),
                Expanded(child: ColoredBox(color: Color(0xFFFFFFFF))),
              ],
            ),
          ),
        ),
      );
      final image = (await tester.runAsync(
        () => controller.captureImage(pixelRatio: 4, padding: EdgeInsets.zero),
      ))!;
      final data = (await tester.runAsync(image.toByteData))!;
      int alpha(int x) => data.getUint8((600 * image.width + x) * 4 + 3);
      int red(int x) => data.getUint8((600 * image.width + x) * 4);
      expect(image.width, 800);
      expect(alpha(12), 0, reason: 'the sides have curled inward');
      expect(alpha(400), 255);
      // From black to white within three pixels, not over a stretched one.
      expect(red(397), lessThan(8));
      expect(red(403), greaterThan(247));
      image.dispose();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('survives sizes of nothing and resizing', (tester) async {
      for (final size in const [Size.zero, Size(100, 0), Size(40, 90)]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox.fromSize(
                size: size,
                child: const TiltShineCard(
                  bend: BendConfig(amount: 0.5, angle: 30),
                  child: _Counter(),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });
  });
}
