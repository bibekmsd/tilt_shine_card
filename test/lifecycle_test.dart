import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Widget _app(Widget card) => MaterialApp(
  home: Center(child: SizedBox(width: 200, height: 300, child: card)),
);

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
      color: const Color(0xFF345747),
      child: Center(child: Text('$count')),
    ),
  );
}

Future<void> _drag(WidgetTester tester) async {
  final rect = tester.getRect(find.byKey(_cardKey));
  final gesture = await tester.startGesture(rect.center);
  await gesture.moveTo(rect.topRight + const Offset(-1, 1));
  await tester.pumpAndSettle();
  await gesture.up();
}

void main() {
  group('controller swap', () {
    testWidgets('applies the new controller state', (tester) async {
      final first = TiltShineController();
      final second = TiltShineController()
        ..setTilt(const Offset(-0.3, 0.2))
        ..spinTo(180)
        ..freeze();
      Widget build(TiltShineController c) => _app(
        TiltShineCard(
          key: _cardKey,
          controller: c,
          tilt: const TiltConfig(resetOnRelease: false),
          child: const _Counter(),
        ),
      );

      await tester.pumpWidget(build(first));
      first.setTilt(const Offset(0.5, 0), animate: false);
      await tester.pump();

      await tester.pumpWidget(build(second));
      expect(first.isAttached, isFalse);
      // The detached controller remembers where the card was.
      expect(first.tilt, const Offset(0.5, 0));
      expect(second.isAttached, isTrue);
      expect(second.tilt, const Offset(-0.3, 0.2));
      expect(second.spin, 180);
      expect(second.showsBack, isTrue);

      // The new controller is frozen, so touch is ignored.
      await _drag(tester);
      expect(second.tilt, const Offset(-0.3, 0.2));

      // An unfrozen controller lets touch back in.
      final third = TiltShineController();
      await tester.pumpWidget(build(third));
      expect(third.tilt, Offset.zero);
      expect(third.spin, 0);
      await _drag(tester);
      expect(third.tilt.dx, greaterThan(0.9));
    });

    testWidgets('pending angles of the new controller are applied', (
      tester,
    ) async {
      final first = TiltShineController();
      final second = TiltShineController()..setAngles(x: 8);
      Widget build(TiltShineController c) =>
          _app(TiltShineCard(controller: c, child: const _Counter()));
      await tester.pumpWidget(build(first));
      await tester.pumpWidget(build(second));
      expect(second.angles.x, closeTo(8, 1e-9));
    });
  });

  testWidgets('adding and removing back keeps the front state', (tester) async {
    final controller = TiltShineController();
    Widget build(Widget? back) => _app(
      TiltShineCard(
        key: _cardKey,
        controller: controller,
        back: back,
        child: const _Counter(),
      ),
    );

    await tester.pumpWidget(build(null));
    await tester.tap(find.byType(_Counter));
    await tester.pump();
    final state = tester.state(find.byType(_Counter));
    expect(find.text('1'), findsOneWidget);

    await tester.pumpWidget(build(const Text('BACK')));
    expect(tester.state(find.byType(_Counter)), same(state));
    expect(find.text('1'), findsOneWidget);

    // Turned around with a back, the back shows; without, the front does.
    controller.spinTo(180, animate: false);
    await tester.pump();
    Visibility visibilityOf(Finder f) => tester.widget<Visibility>(
      find.ancestor(of: f, matching: find.byType(Visibility)).first,
    );
    expect(visibilityOf(find.text('BACK')).visible, isTrue);
    expect(visibilityOf(find.byType(_Counter)).visible, isFalse);

    await tester.pumpWidget(build(null));
    expect(tester.state(find.byType(_Counter)), same(state));
    expect(visibilityOf(find.byType(_Counter)).visible, isTrue);
    expect(find.text('BACK'), findsNothing);
  });

  group('capture', () {
    // Captures a card that is already painted, with real async for the
    // engine's image work.
    Future<Uint8List> capture(
      WidgetTester tester,
      TiltShineController controller,
    ) async =>
        (await tester.runAsync(() => controller.capturePng(pixelRatio: 1)))!;

    testWidgets('waits for a pending paint instead of using a stale layer', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            shine: ShineConfig.none,
            child: const _Counter(),
          ),
        ),
      );
      await tester.pump();
      final flat = await capture(tester, controller);

      // Change the card and capture before any frame has painted it. The
      // capture waits for the frame that [pump] produces.
      controller.setAngles(x: 12, y: -15, animate: false);
      final pending = controller.capturePng(pixelRatio: 1);
      await tester.pump();
      final tilted = (await tester.runAsync(() => pending))!;

      await tester.pump();
      final settled = await capture(tester, controller);
      expect(tilted, isNot(flat));
      expect(tilted, settled);
    });

    testWidgets('throws when the card is never painted', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          Offstage(
            child: TiltShineCard(
              controller: controller,
              child: const _Counter(),
            ),
          ),
        ),
      );
      // Listen before the frame, which is when the capture fails.
      final failed = expectLater(
        controller.captureImage(pixelRatio: 1),
        throwsStateError,
      );
      await tester.pump();
      await failed;
    });
  });

  testWidgets('a rebuild that levels the card lets listeners call setState', (
    tester,
  ) async {
    final controller = TiltShineController(initialTilt: const Offset(0.5, 0));
    var axis = TiltAxis.both;
    late StateSetter rebuild;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return Directionality(
            textDirection: TextDirection.ltr,
            child: TiltShineCard(
              controller: controller,
              tilt: TiltConfig(axis: axis, resetDuration: Duration.zero),
              child: const SizedBox.expand(),
            ),
          );
        },
      ),
    );
    var notified = 0;
    controller.addListener(() => rebuild(() => notified++));
    rebuild(() => axis = TiltAxis.vertical);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(controller.tilt, Offset.zero);
    expect(notified, greaterThan(0));
  });
}
