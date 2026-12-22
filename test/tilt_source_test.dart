import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Widget _app(Widget card, {bool reduceMotion = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduceMotion),
  child: MaterialApp(
    home: Center(child: SizedBox(width: 200, height: 300, child: card)),
  ),
);

TiltShineCard _card(
  TiltShineController controller, {
  TiltConfig tilt = const TiltConfig(),
}) => TiltShineCard(
  key: _cardKey,
  controller: controller,
  tilt: tilt,
  child: const ColoredBox(color: Color(0xFF345747)),
);

void main() {
  group('axis lock', () {
    testWidgets('applies to setTilt from any source', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(controller, tilt: const TiltConfig(axis: TiltAxis.horizontal)),
        ),
      );

      controller.setTilt(const Offset(0.5, 0.5), animate: false);
      expect(controller.tilt, const Offset(0.5, 0));

      controller.setTilt(
        const Offset(-0.4, 0.8),
        animate: false,
        source: TiltSource.sensor,
      );
      expect(controller.tilt, const Offset(-0.4, 0));
    });

    testWidgets('applies to setAngles', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(controller, tilt: const TiltConfig(axis: TiltAxis.vertical)),
        ),
      );

      controller.setAngles(x: 10, y: 10, animate: false);
      expect(controller.angles.x, closeTo(10, 1e-9));
      expect(controller.angles.y, 0);
    });

    testWidgets('applies to a tilt stored before the card attached', (
      tester,
    ) async {
      final controller = TiltShineController()..setTilt(const Offset(0.5, 0.5));
      await tester.pumpWidget(
        _app(
          _card(controller, tilt: const TiltConfig(axis: TiltAxis.horizontal)),
        ),
      );
      expect(controller.tilt, const Offset(0.5, 0));
    });
  });

  testWidgets('invert reverses sensor input only', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(_card(controller, tilt: const TiltConfig(invert: true))),
    );

    // Explicit values are absolute, so setTilt(controller.tilt) round-trips.
    controller.setTilt(const Offset(0.5, -0.2), animate: false);
    expect(controller.tilt, const Offset(0.5, -0.2));
    controller.setTilt(controller.tilt, animate: false);
    expect(controller.tilt, const Offset(0.5, -0.2));

    controller.setTilt(
      const Offset(0.5, -0.2),
      animate: false,
      source: TiltSource.sensor,
    );
    expect(controller.tilt, const Offset(-0.5, 0.2));

    controller.setAngles(x: 5, animate: false, source: TiltSource.sensor);
    expect(controller.angles.x, closeTo(-5, 1e-9));
  });

  group('reduce motion', () {
    testWidgets('ignores sensor tilt but applies programmatic tilt', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(_app(_card(controller), reduceMotion: true));

      controller.setTilt(
        const Offset(0.6, 0.3),
        animate: false,
        source: TiltSource.sensor,
      );
      controller.setAngles(x: 10, animate: false, source: TiltSource.sensor);
      expect(controller.tilt, Offset.zero);

      controller.setTilt(const Offset(0.6, 0.3));
      await tester.pumpAndSettle();
      expect(controller.tilt, const Offset(0.6, 0.3));
    });

    testWidgets('respectReducedMotion: false lets sensor tilt through', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(
            controller,
            tilt: const TiltConfig(respectReducedMotion: false),
          ),
          reduceMotion: true,
        ),
      );

      controller.setTilt(
        const Offset(0.6, 0.3),
        animate: false,
        source: TiltSource.sensor,
      );
      expect(controller.tilt, const Offset(0.6, 0.3));
    });
  });

  testWidgets('frozen cards ignore sensor tilt but not programmatic tilt', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app(_card(controller)));
    controller.freeze();

    controller.setTilt(
      const Offset(0.6, 0.3),
      animate: false,
      source: TiltSource.sensor,
    );
    expect(controller.tilt, Offset.zero);

    controller.setTilt(const Offset(0.6, 0.3), animate: false);
    expect(controller.tilt, const Offset(0.6, 0.3));
  });

  group('before a card attaches', () {
    test('setAngles is stored like setTilt', () {
      final controller = TiltShineController();
      var notified = 0;
      controller.addListener(() => notified++);

      controller.setAngles(x: 10, y: -5);
      expect(controller.angles, (x: 10.0, y: -5.0));
      expect(notified, 1);

      // The later call wins, whichever method it uses.
      controller.setTilt(const Offset(0.25, 0));
      expect(controller.tilt, const Offset(0.25, 0));
      expect(controller.angles, (x: 0.0, y: 0.0));
      expect(notified, 2);
    });

    test('sensor values are dropped', () {
      final controller = TiltShineController();
      controller.setTilt(const Offset(0.5, 0.5), source: TiltSource.sensor);
      controller.setAngles(x: 10, source: TiltSource.sensor);
      expect(controller.tilt, Offset.zero);
      expect(controller.angles, (x: 0.0, y: 0.0));
    });

    testWidgets('stored angles are applied with the card maxAngle', (
      tester,
    ) async {
      final controller = TiltShineController()..setAngles(x: 10, y: -30);
      await tester.pumpWidget(
        _app(_card(controller, tilt: const TiltConfig(maxAngle: 20))),
      );
      // y is clamped to the card's maximum angle.
      expect(controller.angles.x, closeTo(10, 1e-9));
      expect(controller.angles.y, closeTo(-20, 1e-9));
      expect(controller.tilt.dx, closeTo(-1, 1e-9));
    });

    testWidgets('attaching does not notify listeners', (tester) async {
      final controller = TiltShineController()
        ..setTilt(const Offset(0.4, 0.2))
        ..spinTo(180);
      var notified = 0;
      controller.addListener(() => notified++);

      await tester.pumpWidget(_app(_card(controller)));
      expect(notified, 0);
      expect(controller.tilt, const Offset(0.4, 0.2));
      expect(controller.spin, 180);
    });
  });
}
