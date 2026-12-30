import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/src/widgets/shine_layer.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Widget _app(Widget card) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 200, height: 300, child: card)),
  ),
);

/// Counts how often it is painted.
class _CountingPainter extends CustomPainter {
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.red);
  }

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

/// Counts the shaders it creates.
class _CountingEffect extends ShineEffect {
  static int created = 0;

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    created++;
    return const LinearGradient(
      colors: [Colors.white, Colors.transparent],
    ).createShader(bounds);
  }
}

RenderShineMask _mask(WidgetTester tester) =>
    tester.renderObject<RenderShineMask>(
      find.descendant(
        of: find.byKey(_cardKey),
        matching: find.byType(ShineMask),
      ),
    );

int _shaderMaskLayers(WidgetTester tester) =>
    tester.layers.whereType<ShaderMaskLayer>().length;

void main() {
  group('shine mask', () {
    testWidgets('adds no layer while the shine is invisible', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      );
      // Idle and flat: the default glare shows nothing.
      expect(_mask(tester).active, isFalse);
      expect(_shaderMaskLayers(tester), 0);

      controller.setTilt(const Offset(0.8, -0.5), animate: false);
      await tester.pump();
      expect(_mask(tester).active, isTrue);
      expect(_shaderMaskLayers(tester), 1);

      controller.reset(animate: false);
      await tester.pump();
      expect(_mask(tester).active, isFalse);
      expect(_shaderMaskLayers(tester), 0);
    });

    testWidgets('ShineType.none never adds a layer', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            shine: ShineConfig.none,
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      );
      controller.setTilt(const Offset(1, 1), animate: false);
      await tester.pump();
      expect(_mask(tester).active, isFalse);
      expect(_shaderMaskLayers(tester), 0);
    });

    testWidgets('fading the shine in and out keeps the child state', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            child: const _Counter(),
          ),
        ),
      );
      await tester.tap(find.byType(_Counter));
      await tester.pump();
      expect(find.text('1'), findsOneWidget);

      controller.setTilt(const Offset(1, 0), animate: false);
      await tester.pump();
      controller.reset(animate: false);
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('reuses the shader while nothing changes', (tester) async {
      _CountingEffect.created = 0;
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            shine: const ShineConfig.custom(
              _CountingEffect.new,
              alwaysVisible: true,
            ),
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      );
      expect(_CountingEffect.created, 1);

      // A repaint with the same tilt reuses the shader.
      _mask(tester).markNeedsPaint();
      await tester.pump();
      expect(_CountingEffect.created, 1);

      controller.setTilt(const Offset(0.3, 0.2), animate: false);
      await tester.pump();
      expect(_CountingEffect.created, 2);
    });

    testWidgets('follows the shader program being loaded and reset', (
      tester,
    ) async {
      addTearDown(ShaderPrograms.reset);
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            key: _cardKey,
            shine: ShineConfig.holographic(alwaysVisible: true),
            child: ColoredBox(color: Colors.teal),
          ),
        ),
      );
      await tester.runAsync(HolographicShader.load);
      await tester.pump();
      final mask = _mask(tester);
      Shader shader() =>
          mask.passes.single.shaderCallback(Offset.zero & mask.size);
      expect(shader(), isA<ui.FragmentShader>());

      // Without the program the card falls back to the gradient, even
      // though the frame did not change.
      HolographicShader.reset();
      expect(shader(), isA<ui.Gradient>());

      await tester.runAsync(HolographicShader.load);
      expect(shader(), isA<ui.FragmentShader>());
    });
  });

  testWidgets('moving the card does not repaint its content', (tester) async {
    final painter = _CountingPainter();
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          shadow: const ShadowConfig(),
          child: CustomPaint(painter: painter, size: Size.infinite),
        ),
      ),
    );
    final initial = painter.paints;
    expect(initial, greaterThan(0));

    for (var i = 1; i <= 5; i++) {
      controller.setTilt(Offset(i / 5, -i / 10), animate: false);
      await tester.pump();
    }
    controller.spinTo(30, animate: false);
    await tester.pump();
    expect(painter.paints, initial);
  });

  testWidgets('TiltParallax inside a face still follows the tilt', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          child: const TiltParallax(
            depth: 10,
            child: ColoredBox(color: Colors.teal),
          ),
        ),
      ),
    );
    Matrix4 transform() => tester
        .widget<Transform>(
          find.descendant(
            of: find.byType(TiltParallax),
            matching: find.byType(Transform),
          ),
        )
        .transform;
    expect(transform().getTranslation().x, 0);

    controller.setTilt(const Offset(1, 0), animate: false);
    await tester.pump();
    expect(transform().getTranslation().x, 10);
  });

  testWidgets('capture includes the content behind the repaint boundary', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          shine: ShineConfig.none,
          child: const ColoredBox(color: Color(0xFFFF0000)),
        ),
      ),
    );
    controller.setTilt(const Offset(0.5, 0.5), animate: false);
    await tester.pump();

    final pixel = await tester.runAsync(() async {
      final image = await controller.captureImage(
        pixelRatio: 1,
        padding: EdgeInsets.zero,
      );
      final data = await image.toByteData();
      final center = (image.height ~/ 2 * image.width + image.width ~/ 2) * 4;
      final rgba = data!.buffer.asUint8List(center, 4);
      image.dispose();
      return rgba.toList();
    });
    expect(pixel, [255, 0, 0, 255]);
  });

  group('controller notifications', () {
    testWidgets('arrive at most once per frame while animating', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      );
      var count = 0;
      controller.addListener(() => count++);

      // Tilt, presence and spin all animate at once.
      final rect = tester.getRect(find.byKey(_cardKey));
      final gesture = await tester.startGesture(rect.center);
      await gesture.moveTo(rect.topRight + const Offset(-2, 2));
      controller.spinTo(90);
      count = 0;

      var frames = 0;
      while (tester.binding.hasScheduledFrame && frames < 100) {
        final before = count;
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
        expect(count - before, lessThanOrEqualTo(1), reason: 'frame $frames');
      }
      expect(count, greaterThan(5));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('values are current when listeners run', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      );
      final seen = <Offset>[];
      controller.addListener(() => seen.add(controller.tilt));
      controller.setTilt(const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(seen.last, const Offset(1, 0));
    });

    testWidgets('immediate changes still notify synchronously', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      );
      var count = 0;
      controller.addListener(() => count++);
      controller.setTilt(const Offset(0.5, 0), animate: false);
      expect(count, 1);
      controller.spinTo(180, animate: false);
      expect(count, 2);
    });

    testWidgets('a deferred notification after dispose is dropped', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      );
      controller.setTilt(const Offset(1, 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.isAttached, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('runtime config changes', () {
    testWidgets('changing TiltAxis levels the card and locks input', (
      tester,
    ) async {
      final controller = TiltShineController();
      Widget card(TiltAxis axis) => _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          tilt: TiltConfig(axis: axis, resetOnRelease: false),
          child: const ColoredBox(color: Colors.teal),
        ),
      );
      await tester.pumpWidget(card(TiltAxis.both));
      final rect = tester.getRect(find.byKey(_cardKey));
      final corner = rect.topRight + const Offset(-2, 2);
      final gesture = await tester.startGesture(corner);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.tilt.dx, greaterThan(0.9));
      expect(controller.tilt.dy, lessThan(-0.9));

      await tester.pumpWidget(card(TiltAxis.horizontal));
      await tester.pumpAndSettle();
      expect(controller.tilt, Offset.zero);

      await (await tester.startGesture(corner)).up();
      await tester.pumpAndSettle();
      expect(controller.tilt.dx, greaterThan(0.9));
      expect(controller.tilt.dy, 0);

      await tester.pumpWidget(card(TiltAxis.vertical));
      await tester.pumpAndSettle();
      await (await tester.startGesture(corner)).up();
      await tester.pumpAndSettle();
      expect(controller.tilt.dx, 0);
      expect(controller.tilt.dy, lessThan(-0.9));
    });

    testWidgets('Clip.none removes the clip and still tilts and shines', (
      tester,
    ) async {
      final controller = TiltShineController();
      Widget card(Clip clip) => _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          clipBehavior: clip,
          shine: const ShineConfig(alwaysVisible: true),
          child: const ColoredBox(color: Colors.teal),
        ),
      );
      await tester.pumpWidget(card(Clip.antiAlias));
      final clip = find.descendant(
        of: find.byKey(_cardKey),
        matching: find.byType(ClipRRect),
      );
      expect(clip, findsOneWidget);

      await tester.pumpWidget(card(Clip.none));
      expect(clip, findsNothing);
      controller.setTilt(const Offset(0.5, 0.5), animate: false);
      await tester.pump();
      expect(controller.tilt, const Offset(0.5, 0.5));
      expect(_mask(tester).active, isTrue);
      // The shine covers the child's full rectangle.
      expect(_mask(tester).size, const Size(200, 300));
    });
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _count++),
    child: ColoredBox(
      color: Colors.teal,
      child: Center(child: Text('$_count')),
    ),
  );
}
