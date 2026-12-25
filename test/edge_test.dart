import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/widgets/card_edge.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

Finder _edgePaint() => find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is CardEdgePainter,
);

Future<void> _pump(WidgetTester tester, Widget card) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: SizedBox(width: 140, height: 200, child: card)),
  ),
);

/// Distinct opaque colours in the region of [image] at [rect].
Future<Set<int>> _colours(WidgetTester tester, Rect rect) async {
  final image = await tester.runAsync(
    () => captureImage(tester.element(find.byKey(const Key('scene')))),
  );
  final data = await tester.runAsync(() => image!.toByteData());
  final bytes = data!.buffer.asUint8List();
  final colours = <int>{};
  for (var y = rect.top.toInt(); y < rect.bottom; y++) {
    for (var x = rect.left.toInt(); x < rect.right; x++) {
      final i = (y * image!.width + x) * 4;
      if (bytes[i + 3] == 255) {
        colours.add(bytes[i] << 16 | bytes[i + 1] << 8 | bytes[i + 2]);
      }
    }
  }
  image!.dispose();
  return colours;
}

void main() {
  test('EdgeConfig equality', () {
    expect(const EdgeConfig(), const EdgeConfig());
    expect(
      const EdgeConfig(thickness: 8).hashCode,
      const EdgeConfig(thickness: 8).hashCode,
    );
    expect(const EdgeConfig(thickness: 8), isNot(const EdgeConfig()));
    expect(
      const EdgeConfig(color: Color(0xFF000000)),
      isNot(const EdgeConfig()),
    );
    expect(const EdgeConfig(shading: 0), isNot(const EdgeConfig()));
  });

  group('cardOutline', () {
    test('runs clockwise around the rounded rectangle', () {
      final points = cardOutline(
        const Size(100, 60),
        BorderRadius.circular(10),
      );
      // Twice the signed area; positive is clockwise with y down.
      var area = 0.0;
      for (var i = 0; i < points.length; i++) {
        final a = points[i], b = points[(i + 1) % points.length];
        area += a.dx * b.dy - b.dx * a.dy;
      }
      expect(area, greaterThan(0));
      expect(area / 2, closeTo(100 * 60 - (4 - math.pi) * 100, 6));
      for (final p in points) {
        expect(p.dx.abs(), lessThanOrEqualTo(50 + 1e-9));
        expect(p.dy.abs(), lessThanOrEqualTo(30 + 1e-9));
      }
    });

    test('sharp corners give the rectangle', () {
      final points = cardOutline(const Size(100, 60), BorderRadius.zero);
      expect(points, const [
        Offset(-50, -30),
        Offset(50, -30),
        Offset(50, 30),
        Offset(-50, 30),
      ]);
    });

    test('radii larger than the card are scaled down', () {
      final points = cardOutline(
        const Size(100, 60),
        BorderRadius.circular(500),
      );
      for (final p in points) {
        expect(p.dx.abs(), lessThanOrEqualTo(50 + 1e-9));
        expect(p.dy.abs(), lessThanOrEqualTo(30 + 1e-9));
      }
    });
  });

  testWidgets('no edge, or a zero thickness, keeps the flat card', (
    tester,
  ) async {
    await _pump(tester, const TiltShineCard(child: SizedBox.expand()));
    expect(_edgePaint(), findsNothing);
    await _pump(
      tester,
      const TiltShineCard(
        edge: EdgeConfig(thickness: 0),
        child: SizedBox.expand(),
      ),
    );
    expect(_edgePaint(), findsNothing);
    await _pump(tester, const TiltCard(child: SizedBox.expand()));
    expect(_edgePaint(), findsNothing);
  });

  testWidgets('TiltCard.thickness adds an edge', (tester) async {
    await _pump(
      tester,
      const TiltCard(
        thickness: 7,
        edgeColor: Color(0xFF123456),
        child: SizedBox.expand(),
      ),
    );
    final card = tester.widget<TiltShineCard>(find.byType(TiltShineCard));
    expect(card.edge, const EdgeConfig(thickness: 7, color: Color(0xFF123456)));
    expect(_edgePaint(), findsOneWidget);
  });

  testWidgets('turning the edge on and off keeps the face state', (
    tester,
  ) async {
    Widget build(EdgeConfig? edge) =>
        TiltShineCard(edge: edge, child: const _Counter());
    await _pump(tester, build(null));
    await tester.tap(find.byType(_Counter));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    await _pump(tester, build(const EdgeConfig()));
    expect(find.text('1'), findsOneWidget);
    await _pump(tester, build(null));
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('the face stays tappable with an edge', (tester) async {
    var taps = 0;
    final controller = TiltShineController(
      initialTilt: const Offset(0.6, -0.4),
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      TiltShineCard(
        controller: controller,
        edge: const EdgeConfig(thickness: 12),
        child: GestureDetector(
          onTap: () => taps++,
          child: const ColoredBox(color: Color(0xFF3355FF)),
        ),
      ),
    );
    await tester.tap(find.byType(ColoredBox));
    expect(taps, 1);
  });

  group('paints', () {
    Future<void> scene(
      WidgetTester tester, {
      required Offset tilt,
      double spin = 0,
      EdgeConfig edge = const EdgeConfig(
        thickness: 10,
        color: Color(0xFF00FF00),
        shading: 0,
      ),
    }) async {
      tester.view
        ..physicalSize = const Size(200, 260)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = TiltShineController(initialTilt: tilt);
      addTearDown(controller.dispose);
      controller.spinTo(spin, animate: false);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: const Key('scene'),
            child: ColoredBox(
              color: const Color(0xFF000000),
              child: Center(
                child: SizedBox(
                  width: 140,
                  height: 200,
                  child: TiltShineCard(
                    controller: controller,
                    shine: ShineConfig.none,
                    edge: edge,
                    child: const ColoredBox(color: Color(0xFFFF0000)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('edge-on, a strip as wide as the thickness', (tester) async {
      await scene(tester, tilt: Offset.zero, spin: 90);
      // Without thickness nothing would show edge-on.
      final row = await _colours(tester, const Rect.fromLTWH(0, 130, 200, 1));
      expect(row, contains(0x00FF00));
      expect(row, isNot(contains(0xFF0000)));
      // The strip is about 10 px wide: count its pixels on one row.
      final image = await tester.runAsync(
        () => captureImage(tester.element(find.byKey(const Key('scene')))),
      );
      final data = await tester.runAsync(() => image!.toByteData());
      final bytes = data!.buffer.asUint8List();
      var green = 0;
      for (var x = 0; x < 200; x++) {
        final i = (130 * 200 + x) * 4;
        if (bytes[i + 1] > 128) green++;
      }
      image!.dispose();
      expect(green, inInclusiveRange(9, 12));
    });

    testWidgets('tilted, the side turned toward the viewer', (tester) async {
      // The right edge comes toward the viewer, so its wall shows, to the
      // right of the face.
      await scene(tester, tilt: const Offset(1, 0), spin: 30);
      final right = await _colours(
        tester,
        const Rect.fromLTWH(150, 120, 50, 20),
      );
      final left = await _colours(tester, const Rect.fromLTWH(0, 120, 50, 20));
      expect(right, contains(0x00FF00));
      expect(left, isNot(contains(0x00FF00)));
    });

    testWidgets('flat, the edge is hidden behind the face', (tester) async {
      await scene(tester, tilt: Offset.zero);
      final all = await _colours(tester, const Rect.fromLTWH(0, 0, 200, 260));
      expect(all, isNot(contains(0x00FF00)));
      expect(all, contains(0xFF0000));
    });

    testWidgets('shading darkens walls turned from the light', (tester) async {
      await scene(
        tester,
        tilt: Offset.zero,
        spin: 90,
        edge: const EdgeConfig(
          thickness: 10,
          color: Color(0xFFFFFFFF),
          shading: 1,
        ),
      );
      final row = await _colours(tester, const Rect.fromLTWH(0, 130, 200, 1));
      // The wall faces right, away from a light at the top left.
      expect(row.where((c) => c != 0), isNotEmpty);
      expect(row, isNot(contains(0xFFFFFF)));
    });
  });

  testWidgets('capture leaves room for the edge', (tester) async {
    final controller = TiltShineController(initialTilt: const Offset(1, 1));
    addTearDown(controller.dispose);
    await _pump(
      tester,
      TiltShineCard(
        controller: controller,
        edge: const EdgeConfig(thickness: 20),
        child: const ColoredBox(color: Color(0xFFFF0000)),
      ),
    );
    final image = await tester.runAsync(() => controller.captureImage());
    final flat = TiltShineController();
    addTearDown(flat.dispose);
    await _pump(
      tester,
      TiltShineCard(
        controller: flat,
        child: const ColoredBox(color: Color(0xFFFF0000)),
      ),
    );
    final plain = await tester.runAsync(() => flat.captureImage());
    expect(image!.width, greaterThan(plain!.width));
    image.dispose();
    plain.dispose();
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => count++),
    child: ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Center(child: Text('$count')),
    ),
  );
}
