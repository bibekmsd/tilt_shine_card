import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _tilts = [Offset(1, 0), Offset(-1, 0), Offset(.7, -.7), Offset.zero];
const _maxAngle = 20.0; // The default of TiltConfig.

/// Records the name of a face when it is painted.
class _RecordingPainter extends CustomPainter {
  const _RecordingPainter(this.name, this.painted);

  final String name;
  final Set<String> painted;

  @override
  void paint(Canvas canvas, Size size) => painted.add(name);

  @override
  bool shouldRepaint(_RecordingPainter oldDelegate) => true;
}

Widget _face(String name, Set<String> painted) => CustomPaint(
  key: ValueKey(name),
  painter: _RecordingPainter(name, painted),
  child: const SizedBox.expand(),
);

/// The area a face covers on screen, negative if it is mirrored.
double _signedArea(WidgetTester tester, String name) {
  final box = tester.renderObject<RenderBox>(find.byKey(ValueKey(name)));
  final size = box.size;
  final corners = [
    Offset.zero,
    Offset(size.width, 0),
    Offset(size.width, size.height),
    Offset(0, size.height),
  ].map(box.localToGlobal).toList();
  var area = 0.0;
  for (var i = 0; i < corners.length; i++) {
    final a = corners[i], b = corners[(i + 1) % corners.length];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  return area / 2;
}

/// Pumps a new card at [tilt] and [spin] and returns the faces it painted.
Future<Set<String>> _paintedFaces(
  WidgetTester tester, {
  required Offset tilt,
  required double spin,
  EdgeConfig? edge,
  bool hasBack = true,
}) async {
  final painted = <String>{};
  final controller = TiltShineController(initialTilt: tilt)..spinTo(spin);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 200,
          height: 300,
          child: TiltShineCard(
            key: UniqueKey(),
            controller: controller,
            edge: edge,
            back: hasBack ? _face('back', painted) : null,
            child: _face('front', painted),
          ),
        ),
      ),
    ),
  );
  return painted;
}

/// How far the card is from edge-on, in degrees.
double _fromEdgeOn(Offset tilt, double spin) {
  final angle = (spin + tilt.dx * _maxAngle) % 180;
  return (angle - 90).abs();
}

void main() {
  for (final edge in [null, const EdgeConfig(thickness: 12)]) {
    final kind = edge == null ? 'flat' : 'thick';
    for (final tilt in _tilts) {
      for (final hasBack in [true, false]) {
        final sides = hasBack ? 'front and back' : 'front only';
        testWidgets('$kind card, $sides, tilt $tilt: no face is mirrored', (
          tester,
        ) async {
          final failures = <String>[];
          for (var spin = 0.0; spin <= 360; spin += 1.5) {
            final painted = await _paintedFaces(
              tester,
              tilt: tilt,
              spin: spin,
              edge: edge,
              hasBack: hasBack,
            );
            for (final name in painted) {
              // Exactly edge-on the area is zero, give or take rounding.
              final area = _signedArea(tester, name);
              if (area < -1e-6) {
                failures.add('$name mirrored at $spin° (area $area)');
              }
            }
            // One face shows, except that near edge-on a thick card may
            // show only its edge.
            final onlyEdge = edge != null && _fromEdgeOn(tilt, spin) < 1;
            if (painted.length != 1 && !(onlyEdge && painted.isEmpty)) {
              failures.add('painted $painted at $spin°');
            }
          }
          expect(failures, isEmpty);
        });
      }
    }
  }

  // With tilt (1, 0) the card is edge-on at 70° and 250° of spin, and with
  // (-1, 0) at 110° and 290°.
  const cases = [
    (tilt: Offset(1, 0), spin: 69.0, back: false),
    (tilt: Offset(1, 0), spin: 71.0, back: true),
    (tilt: Offset(1, 0), spin: 89.0, back: true),
    (tilt: Offset(1, 0), spin: 249.0, back: true),
    (tilt: Offset(1, 0), spin: 251.0, back: false),
    (tilt: Offset(1, 0), spin: 269.0, back: false),
    (tilt: Offset(-1, 0), spin: 91.0, back: false),
    (tilt: Offset(-1, 0), spin: 109.0, back: false),
    (tilt: Offset(-1, 0), spin: 111.0, back: true),
    (tilt: Offset(-1, 0), spin: 271.0, back: true),
    (tilt: Offset(-1, 0), spin: 289.0, back: true),
    (tilt: Offset(-1, 0), spin: 291.0, back: false),
    (tilt: Offset(1, 0), spin: 71.0 - 360, back: true),
    (tilt: Offset(0, 1), spin: 89.0, back: false),
    (tilt: Offset(0, 1), spin: 91.0, back: true),
  ];

  test('TiltFrame.showsBack includes the tilt', () {
    for (final (:tilt, :spin, :back) in cases) {
      final frame = TiltFrame(tilt: tilt, maxAngle: _maxAngle, spin: spin);
      expect(frame.showsBack, back, reason: 'tilt $tilt, spin $spin');
    }
  });

  testWidgets('controller.showsBack includes the tilt', (tester) async {
    for (final (:tilt, :spin, :back) in cases) {
      final controller = TiltShineController(initialTilt: tilt)..spinTo(spin);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: TiltShineCard(
              key: UniqueKey(),
              controller: controller,
              child: const SizedBox(width: 200, height: 300),
            ),
          ),
        ),
      );
      expect(controller.showsBack, back, reason: 'tilt $tilt, spin $spin');
    }
  });

  testWidgets('flip, showFront and showBack ignore the tilt', (tester) async {
    // Tilted, this card already shows its back at 80° of spin.
    final controller = TiltShineController(initialTilt: const Offset(1, 0))
      ..spinTo(80);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: TiltShineCard(
            controller: controller,
            child: const SizedBox(width: 200, height: 300),
          ),
        ),
      ),
    );
    controller.flip();
    await tester.pumpAndSettle();
    expect(controller.spin, 180);
    controller.spinTo(80, animate: false);
    controller.showFront();
    await tester.pumpAndSettle();
    expect(controller.spin, 0);
    controller.spinTo(80, animate: false);
    controller.showBack();
    await tester.pumpAndSettle();
    expect(controller.spin, 180);
  });

  testWidgets('both faces keep their state when only the edge shows', (
    tester,
  ) async {
    final controller = TiltShineController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            height: 300,
            child: TiltShineCard(
              controller: controller,
              edge: const EdgeConfig(thickness: 12),
              back: const _Stateful(key: ValueKey('back')),
              child: const _Stateful(key: ValueKey('front')),
            ),
          ),
        ),
      ),
    );
    State state(String name) =>
        tester.state(find.byKey(ValueKey(name), skipOffstage: false));
    final front = state('front'), back = state('back');
    for (final spin in [90.0, 180.0, 270.0, 360.0]) {
      controller.spinTo(spin, animate: false);
      await tester.pump();
      expect(state('front'), same(front), reason: 'spin $spin');
      expect(state('back'), same(back), reason: 'spin $spin');
    }
  });

  // The shine must go with the faces, whatever its blend mode.
  for (final shine in const [
    ShineConfig(intensity: 1, alwaysVisible: true),
    ShineConfig(type: ShineType.metallic, intensity: 1, alwaysVisible: true),
    ShineConfig.holographic(
      intensity: 1,
      alwaysVisible: true,
      useShader: false,
    ),
  ]) {
    testWidgets('only the edge shows edge-on, without ${shine.type.name}', (
      tester,
    ) async {
      const edgeColor = Color(0xFF00FF00);
      // Red or blue, on a black background with a green edge, is the shine.
      Future<int> shinePixels(double spin) async {
        final controller = TiltShineController()..spinTo(spin);
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: RepaintBoundary(
                key: const Key('scene'),
                child: ColoredBox(
                  color: const Color(0xFF000000),
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: SizedBox(
                      width: 200,
                      height: 300,
                      child: TiltShineCard(
                        key: UniqueKey(),
                        controller: controller,
                        shine: shine,
                        // Thick, so that a stray face is wide enough to see.
                        edge: const EdgeConfig(
                          thickness: 60,
                          color: edgeColor,
                          shading: 0,
                        ),
                        back: const ColoredBox(color: Color(0xFF808080)),
                        child: const ColoredBox(color: Color(0xFF808080)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final image = await tester.runAsync(
          () => captureImage(tester.element(find.byKey(const Key('scene')))),
        );
        final data = await tester.runAsync(() => image!.toByteData());
        image!.dispose();
        final bytes = data!.buffer.asUint8List();
        var count = 0;
        for (var i = 0; i < bytes.length; i += 4) {
          if (math.max(bytes[i], bytes[i + 2]) > 8) count++;
        }
        return count;
      }

      expect(await shinePixels(60), greaterThan(0));
      expect(await shinePixels(90), 0);
      expect(await shinePixels(270), 0);
    });
  }
}

class _Stateful extends StatefulWidget {
  const _Stateful({super.key});

  @override
  State<_Stateful> createState() => _StatefulState();
}

class _StatefulState extends State<_Stateful> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
