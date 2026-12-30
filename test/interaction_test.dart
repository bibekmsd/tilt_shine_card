import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Widget _app(Widget card, {bool reduceMotion = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduceMotion),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 200, height: 300, child: card),
    ),
  ),
);

const _front = ColoredBox(color: Colors.indigo);
const _back = ColoredBox(color: Colors.teal);

void main() {
  group('events', () {
    testWidgets('tilt, then settle, in order', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            onTiltStart: () => log.add('start'),
            onTiltUpdate: (frame) {
              if (log.last != 'update') log.add('update');
            },
            onTiltEnd: () => log.add('end'),
            onSettle: (side) => log.add('settle ${side.name}'),
            child: _front,
          ),
        ),
      );
      final touch = await tester.startGesture(const Offset(180, 20));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 200));
      // Not at rest while a finger holds it.
      expect(log, ['start', 'update']);
      await touch.up();
      await tester.pumpAndSettle();
      expect(log, ['start', 'update', 'end', 'update', 'settle front']);
    });

    testWidgets('spin, flip and settle, in order', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            spin: const SpinConfig(),
            back: _back,
            onSpinStart: () => log.add('spin start'),
            onSpinEnd: () => log.add('spin end'),
            onFlip: (side) => log.add('flip ${side.name}'),
            onSettle: (side) => log.add('settle ${side.name}'),
            child: _front,
          ),
        ),
      );
      await tester.timedDrag(
        find.byKey(_cardKey),
        const Offset(-170, 0),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(log.toSet(), {
        'spin start',
        'flip back',
        'spin end',
        'settle back',
      });
      expect(log.last, 'settle back');
      expect(log.where((e) => e.startsWith('settle')), hasLength(1));
    });

    testWidgets('a flip from code settles under a resting mouse', (
      tester,
    ) async {
      final controller = TiltShineController();
      final settled = <CardSide>[], flipped = <CardSide>[];
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            back: _back,
            onFlip: flipped.add,
            onSettle: settled.add,
            child: _front,
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(100, 150));
      await mouse.moveTo(const Offset(110, 150));
      await tester.pumpAndSettle();
      expect(settled, isEmpty);
      controller.flip();
      await tester.pumpAndSettle();
      expect(flipped, [CardSide.back]);
      expect(settled, [CardSide.back]);
    });

    testWidgets('mounting on its back is not a flip; setState is allowed', (
      tester,
    ) async {
      final controller = TiltShineController()..spinTo(180, animate: false);
      var flips = 0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _app(
            TiltShineCard(
              controller: controller,
              back: _back,
              onFlip: (_) => setState(() => flips++),
              onTiltUpdate: (_) => setState(() {}),
              child: _front,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(flips, 0);
      controller.flip();
      await tester.pumpAndSettle();
      expect(flips, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('haptics', () {
    late List<Object?> played;
    setUp(() {
      played = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              played.add(call.arguments);
            }
            return null;
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    testWidgets('on flip and settle, but not for a tilt', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            haptics: const CardHaptics(onSettle: HapticType.medium),
            back: _back,
            child: _front,
          ),
        ),
      );
      controller.setTilt(const Offset(0.5, 0));
      await tester.pumpAndSettle();
      expect(played, isEmpty);
      controller.flip();
      await tester.pumpAndSettle();
      expect(played, [
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.mediumImpact',
      ]);
    });

    testWidgets('not for an animation', (tester) async {
      final flips = <CardSide>[];
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            haptics: const CardHaptics(),
            animation: const TiltAnimation.showcase(),
            onFlip: flips.add,
            back: _back,
            child: _front,
          ),
        ),
      );
      for (var i = 0; i < 500; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(flips, containsAllInOrder([CardSide.back, CardSide.front]));
      expect(played, isEmpty);
    });
  });

  group('vertical spin', () {
    TiltShineCard card(
      TiltShineController controller,
      SpinDirection direction, {
      VoidCallback? onSpinEnd,
    }) => TiltShineCard(
      key: _cardKey,
      controller: controller,
      spin: SpinConfig(direction: direction),
      back: _back,
      onSpinEnd: onSpinEnd,
      child: _front,
    );

    testWidgets('a vertical swipe turns the card over its top', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(_app(card(controller, SpinDirection.vertical)));
      await tester.timedDrag(
        find.byKey(_cardKey),
        const Offset(0, -240),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(controller.spinX, -180);
      expect(controller.spin, 0);
      expect(controller.showsBack, isTrue);
      // Sideways swipes do nothing.
      await tester.drag(find.byKey(_cardKey), const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(controller.spin, 0);
      controller.showFront();
      await tester.pumpAndSettle();
      expect(controller.showsBack, isFalse);
      controller.flip();
      await tester.pumpAndSettle();
      expect(controller.spinX % 360, 180);
      expect(controller.spin, 0);
    });

    testWidgets('both: each swipe turns one axis, until the finger lifts', (
      tester,
    ) async {
      final controller = TiltShineController();
      var ends = 0;
      await tester.pumpWidget(
        _app(card(controller, SpinDirection.both, onSpinEnd: () => ends++)),
      );
      // The other axis' recognizer loses the arena during this swipe, which
      // must not end it.
      final touch = await tester.startGesture(const Offset(150, 150));
      for (var i = 0; i < 10; i++) {
        await touch.moveBy(const Offset(-14, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(ends, 0);
      expect(controller.spin, greaterThan(40));
      await touch.up();
      await tester.pumpAndSettle();
      expect(ends, 1);
      expect(controller.spin % 180, 0);
      expect(controller.spinX, 0);

      await tester.timedDrag(
        find.byKey(_cardKey),
        const Offset(0, 240),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(controller.spinX, 180);
    });

    testWidgets('upside down, a sideways swipe still follows the finger', (
      tester,
    ) async {
      final controller = TiltShineController()..spinXTo(180, animate: false);
      await tester.pumpWidget(_app(card(controller, SpinDirection.both)));
      final touch = await tester.startGesture(const Offset(150, 150));
      await touch.moveBy(const Offset(-30, 0));
      await touch.moveBy(const Offset(-30, 0));
      // Upright, the same swipe turns it to positive angles.
      expect(controller.spin, lessThan(0));
      await touch.up();
      await tester.pumpAndSettle();
    });

    testWidgets('Enter flips a vertical card vertically', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            spin: const SpinConfig(direction: SpinDirection.vertical),
            focusable: true,
            autofocus: true,
            back: _back,
            child: _front,
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.spinX, 180);
      expect(controller.spin, 0);
    });

    test('facing agrees with the transform', () {
      final random = math.Random(3);
      for (var i = 0; i < 500; i++) {
        final tilt = Offset(
          random.nextDouble() * 2 - 1,
          random.nextDouble() * 2 - 1,
        );
        final frame = TiltFrame(
          tilt: tilt,
          maxAngle: 40,
          spin: random.nextDouble() * 720 - 360,
          spinX: random.nextDouble() * 720 - 360,
        );
        final m = TiltMath.transform(
          tilt: tilt,
          maxAngleRadians: 40 * math.pi / 180,
          perspective: 0,
          spinRadians: frame.spin * math.pi / 180,
          spinXRadians: frame.spinX * math.pi / 180,
        );
        expect(frame.facing, closeTo(m.entry(2, 2), 1e-9));
        expect(frame.showsBack, m.entry(2, 2) < -1e-9);
      }
    });

    testWidgets('spin set before attaching is applied and kept', (
      tester,
    ) async {
      final controller = TiltShineController()..spinXTo(180, animate: false);
      expect(controller.showsBack, isTrue);
      await tester.pumpWidget(_app(card(controller, SpinDirection.vertical)));
      expect(controller.spinX, 180);
      await tester.pumpWidget(const SizedBox());
      expect(controller.spinX, 180);
    });
  });

  group('spring', () {
    testWidgets('swings past flat, then rests exactly on it', (tester) async {
      final controller = TiltShineController();
      final settled = <CardSide>[];
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: controller,
            tilt: const TiltConfig(releaseSpring: TiltConfig.bouncySpring),
            onSettle: settled.add,
            child: _front,
          ),
        ),
      );
      final touch = await tester.startGesture(const Offset(195, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await touch.up();
      var lowest = 1.0;
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        lowest = math.min(lowest, controller.tilt.dx);
      }
      expect(lowest, lessThan(-0.05));
      expect(controller.tilt, Offset.zero);
      expect(settled, [CardSide.front]);
    });

    testWidgets('can be caught again, and is off with reduced motion', (
      tester,
    ) async {
      final controller = TiltShineController();
      Widget card({bool reduce = false}) => _app(
        TiltShineCard(
          controller: controller,
          tilt: const TiltConfig(releaseSpring: TiltConfig.bouncySpring),
          child: _front,
        ),
        reduceMotion: reduce,
      );
      await tester.pumpWidget(card());
      var touch = await tester.startGesture(const Offset(195, 150));
      await tester.pump(const Duration(milliseconds: 200));
      await touch.up();
      await tester.pump(const Duration(milliseconds: 60));
      touch = await tester.startGesture(const Offset(5, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.tilt.dx, closeTo(-0.95, 0.01));
      await touch.up();
      await tester.pumpAndSettle();
      expect(controller.tilt, Offset.zero);

      await tester.pumpWidget(card(reduce: true));
      controller.setTilt(const Offset(1, 0), animate: false);
      controller
        ..freeze()
        ..unfreeze();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 460));
      expect(controller.tilt, Offset.zero);
    });
  });

  testWidgets('the pivot stays in place while the card tilts', (tester) async {
    for (final (pivot, point) in const [
      (Alignment.topLeft, Offset.zero),
      (Alignment.bottomRight, Offset(200, 300)),
      (Alignment.center, Offset(100, 150)),
    ]) {
      const childKey = Key('child');
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            controller: TiltShineController(
              initialTilt: const Offset(0.8, -0.6),
            ),
            tilt: TiltConfig(pivot: pivot),
            child: const SizedBox.expand(key: childKey),
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(find.byKey(childKey));
      expect(
        (box.localToGlobal(point) - point).distance,
        closeTo(0, 1e-6),
        reason: '$pivot',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
