import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

Widget _app(TiltShineCard card, {bool reduceMotion = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduceMotion),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: SizedBox(width: 200, height: 300, child: card)),
  ),
);

TiltShineCard _card(
  TiltShineController? controller, {
  TiltConfig tilt = const TiltConfig(),
  TiltAnimation? animation,
}) => TiltShineCard(
  controller: controller,
  tilt: tilt,
  animation: animation,
  child: const ColoredBox(color: Color(0xFF345747)),
);

const _place = CardSnapshot(tilt: Offset(0.5, -0.25), spin: 180, spinX: 360);

void main() {
  late TiltShineController controller;
  setUp(() => controller = TiltShineController());
  tearDown(() => controller.dispose());

  /// Runs [frames] of 16 ms.
  Future<void> run(WidgetTester tester, int frames) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('takes the card back to where it was', (tester) async {
    await tester.pumpWidget(_app(_card(controller)));
    controller
      ..setTilt(_place.tilt, animate: false)
      ..spinTo(180, animate: false)
      ..spinXTo(360, animate: false);
    final snapshot = controller.snapshot();
    expect(snapshot, _place);
    controller
      ..setTilt(Offset.zero, animate: false)
      ..spinTo(0, animate: false)
      ..spinXTo(0, animate: false)
      ..freeze();

    // As stored and loaded.
    final loaded = CardSnapshot.fromJson(
      jsonDecode(jsonEncode(snapshot)) as Map<String, Object?>,
    );
    var done = false;
    controller.restore(loaded).then((_) => done = true).ignore();
    await run(tester, 10);
    expect(done, isFalse);
    expect(controller.isFrozen, isFalse);
    expect(controller.tilt.dx, inExclusiveRange(0, 0.5));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(controller.snapshot(), snapshot);
  });

  testWidgets('turns the shortest way', (tester) async {
    await tester.pumpWidget(_app(_card(controller)));
    controller.spinTo(730, animate: false);
    controller.restore(const CardSnapshot()).ignore();
    var most = 0.0;
    controller.addListener(() {
      if (controller.spin > most) most = controller.spin;
    });
    await tester.pumpAndSettle();
    expect(controller.spin, 0);
    expect(most, lessThanOrEqualTo(10));
  });

  testWidgets('without animation it is there at once', (tester) async {
    await tester.pumpWidget(_app(_card(controller)));
    var done = false;
    controller
        .restore(
          const CardSnapshot(tilt: Offset(1, 1), spin: 90, frozen: true),
          animate: false,
        )
        .then((_) => done = true)
        .ignore();
    expect(controller.tilt, const Offset(1, 1));
    expect(controller.spin, 90);
    expect(controller.isFrozen, isTrue);
    await tester.idle();
    expect(done, isTrue);
  });

  testWidgets('before a card attaches it is stored', (tester) async {
    controller.setAngles(x: 5);
    final snapshot = CardSnapshot(
      tilt: _place.tilt,
      spin: 180,
      animationProgress: 0.5,
    );
    await controller.restore(snapshot);
    expect(controller.snapshot(), snapshot);
    await tester.pumpWidget(
      _app(_card(controller, animation: const TiltAnimation.showcase())),
    );
    expect(controller.tilt, _place.tilt);
    expect(controller.spin, 180);
    expect(controller.snapshot().animationProgress, closeTo(0.5, 1e-9));
    // The showcase has turned the card half way round by then.
    expect(controller.frame.spin, closeTo(360, 1e-6));

    // Also by a card that already runs its animation for another controller.
    final other = TiltShineController();
    addTearDown(other.dispose);
    await other.restore(const CardSnapshot(animationProgress: 0.25));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(
      _app(_card(other, animation: const TiltAnimation.showcase())),
    );
    expect(tester.takeException(), isNull);
    expect(other.spin, 0);
    expect(other.snapshot().animationProgress, closeTo(0.25, 1e-9));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the axis of the card applies', (tester) async {
    await tester.pumpWidget(
      _app(
        _card(controller, tilt: const TiltConfig(axis: TiltAxis.horizontal)),
      ),
    );
    controller.restore(_place).ignore();
    await tester.pumpAndSettle();
    expect(controller.tilt, const Offset(0.5, 0));
  });

  group('completes', () {
    late bool done;
    Future<void> start(WidgetTester tester, {TiltAnimation? animation}) async {
      done = false;
      await tester.pumpWidget(_app(_card(controller, animation: animation)));
      controller
          .restore(
            CardSnapshot(
              tilt: _place.tilt,
              spin: 180,
              animationProgress: animation == null ? null : 0.3,
            ),
          )
          .then((_) => done = true)
          .ignore();
      await run(tester, 5);
      expect(done, isFalse);
    }

    for (final animation in [null, const TiltAnimation.showcase()]) {
      final kind = animation == null ? 'plain' : 'animated';

      testWidgets('when the user touches a $kind card', (tester) async {
        await start(tester, animation: animation);
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(TiltShineCard)),
        );
        await run(tester, 60);
        expect(done, isTrue);
        await gesture.up();
        await run(tester, 60);
        // Not left between two faces.
        expect(controller.spin % 180, 0);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('when another call moves a $kind card', (tester) async {
        await start(tester, animation: animation);
        controller
          ..setTilt(Offset.zero, animate: false)
          ..spinTo(0, animate: false);
        await tester.idle();
        expect(done, isTrue);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('when a $kind card is removed', (tester) async {
        await start(tester, animation: animation);
        await tester.pumpWidget(const SizedBox());
        await tester.idle();
        expect(done, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('when it is superseded by another restore', (tester) async {
      await start(tester, animation: const TiltAnimation.showcase());
      controller.restore(const CardSnapshot(tilt: Offset(-1, 0))).ignore();
      await tester.idle();
      expect(done, isTrue);
      await run(tester, 50);
      expect(controller.tilt, const Offset(-1, 0));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('when its controller is disposed', (tester) async {
      final own = TiltShineController();
      await tester.pumpWidget(_app(_card(own)));
      var done = false;
      own.restore(_place).then((_) => done = true).ignore();
      await run(tester, 5);
      own.dispose();
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('the animation', () {
    testWidgets('goes on from its progress, without a jump', (tester) async {
      await tester.pumpWidget(
        _app(_card(controller, animation: const TiltAnimation.showcase())),
      );
      // 30 % into the 7 seconds: in the middle of the first turn.
      await tester.pump(const Duration(milliseconds: 2100));
      final snapshot = controller.snapshot();
      final spin = controller.frame.spin;
      expect(snapshot.animationProgress, closeTo(0.3, 1e-6));
      expect(snapshot.spin, 0);
      expect(spin, inExclusiveRange(20, 160));

      await tester.pump(const Duration(milliseconds: 1500));
      var last = controller.frame.spin;
      var biggest = 0.0;
      controller.restore(snapshot).ignore();
      var passed = false;
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = controller.frame.spin;
        final step = ((now - last + 180) % 360 - 180).abs();
        if (step > biggest) biggest = step;
        last = now;
        passed |= controller.snapshot().animationProgress != null;
      }
      expect(passed, isTrue);
      expect(biggest, lessThan(15));
      expect(controller.snapshot().animationProgress, greaterThan(0.3));
      expect(controller.spin, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('without animate has its pose at once', (tester) async {
      const animation = TiltAnimation.breathe();
      await tester.pumpWidget(_app(_card(controller, animation: animation)));
      await controller.restore(
        const CardSnapshot(animationProgress: 0.5),
        animate: false,
      );
      expect(controller.frame.scale, closeTo(1.04, 1e-9));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('that does not repeat runs again from there', (tester) async {
      await tester.pumpWidget(
        _app(_card(controller, animation: const TiltAnimation.celebrate())),
      );
      await tester.pumpAndSettle();
      expect(controller.snapshot().animationProgress, isNull);
      controller
          .restore(const CardSnapshot(animationProgress: 0.5), animate: false)
          .ignore();
      expect(controller.snapshot().animationProgress, closeTo(0.5, 1e-9));
      await tester.pumpAndSettle();
      expect(controller.snapshot().animationProgress, isNull);
      expect(controller.spin % 360, 0);
    });

    testWidgets('started with play is left out', (tester) async {
      await tester.pumpWidget(_app(_card(controller)));
      controller.play(const TiltAnimation.celebrate()).ignore();
      await run(tester, 20);
      expect(controller.snapshot().animationProgress, isNull);
      await tester.pumpAndSettle();
    });

    testWidgets('does not run on a frozen card or with reduced motion', (
      tester,
    ) async {
      const animation = TiltAnimation.orbit();
      await tester.pumpWidget(_app(_card(controller, animation: animation)));
      await controller.restore(
        const CardSnapshot(frozen: true, animationProgress: 0.5),
        animate: false,
      );
      expect(controller.snapshot().animationProgress, isNull);
      expect(controller.tilt, Offset.zero);

      controller.unfreeze();
      await tester.pumpWidget(
        _app(_card(controller, animation: animation), reduceMotion: true),
      );
      await controller.restore(
        const CardSnapshot(tilt: Offset(0.2, 0), animationProgress: 0.5),
        animate: false,
      );
      await tester.pumpAndSettle();
      expect(controller.tilt, const Offset(0.2, 0));
      expect(controller.snapshot().animationProgress, isNull);
    });
  });

  testWidgets('a mouse on the card does not hold up a restore', (tester) async {
    await tester.pumpWidget(
      _app(_card(controller, animation: const TiltAnimation.orbit())),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(TiltShineCard)));
    await run(tester, 30);
    var done = false;
    controller
        .restore(const CardSnapshot(spin: 180, animationProgress: 0.5))
        .then((_) => done = true)
        .ignore();
    await run(tester, 60);
    expect(done, isTrue);
    expect(controller.spin, 180);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox());
  });
}
