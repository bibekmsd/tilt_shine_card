import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

// Keyboard rotation and snapshots together with linked cards and composed
// animations.

const _loop = TiltAnimation.sequence([
  TiltAnimation.reveal(duration: Duration(seconds: 1)),
  TiltAnimation.breathe(duration: Duration(seconds: 1), amount: 0.1),
]);

void main() {
  late List<TiltShineController> controllers;
  late FocusNode node;
  setUp(() {
    controllers = [TiltShineController(), TiltShineController()];
    node = FocusNode();
  });
  tearDown(() {
    for (final controller in controllers) {
      controller.dispose();
    }
    node.dispose();
  });

  Future<void> pumpGroup(
    WidgetTester tester, {
    List<TiltAnimation?> animations = const [null, null],
    bool reduceMotion = false,
    SpinConfig? spin = const SpinConfig(),
  }) async {
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TiltShineGroup(
            child: Row(
              children: [
                for (final (i, controller) in controllers.indexed)
                  SizedBox(
                    width: 200,
                    height: 300,
                    child: TiltShineCard(
                      controller: controller,
                      focusable: true,
                      focusNode: i == 0 ? node : null,
                      keyboardRotation: const KeyboardRotation(),
                      spin: spin,
                      animation: animations[i],
                      child: const ColoredBox(color: Color(0xFF345747)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
  }

  Future<void> run(WidgetTester tester, int milliseconds) async {
    for (var t = 0; t < milliseconds; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  void expectBoth(Offset tilt, double spin) {
    for (final controller in controllers) {
      expect(controller.tilt, offsetMoreOrLessEquals(tilt, epsilon: 1e-9));
      expect(controller.spin, closeTo(spin, 1e-9));
    }
  }

  for (final reduceMotion in const [false, true]) {
    testWidgets('keys lead a group, reduced motion: $reduceMotion', (
      tester,
    ) async {
      await pumpGroup(tester, reduceMotion: reduceMotion);
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.arrowUp);
      await press(LogicalKeyboardKey.arrowLeft);
      expectBoth(const Offset(0, -0.25), 30);
      // Also after another card has led.
      controllers[1]
        ..setTilt(const Offset(0.5, 0))
        ..spinTo(0);
      await tester.pumpAndSettle();
      expectBoth(const Offset(0.5, 0), 0);
      await press(LogicalKeyboardKey.arrowDown);
      expectBoth(const Offset(0.5, 0.25), 0);
      await press(LogicalKeyboardKey.arrowLeft);
      controllers[1].setTilt(const Offset(0.5, 0));
      await tester.pumpAndSettle();
      await press(LogicalKeyboardKey.escape);
      expectBoth(Offset.zero, 0);

      await press(LogicalKeyboardKey.arrowUp);
      await press(LogicalKeyboardKey.arrowLeft);
      node.unfocus();
      await tester.pumpAndSettle();
      expectBoth(Offset.zero, 0);
    });
  }

  testWidgets('another card can still be touched while the keys had a card', (
    tester,
  ) async {
    await pumpGroup(tester, spin: null);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(const Offset(390, 300));
    await run(tester, 500);
    expect(controllers[1].tilt.dx, greaterThan(0.5));
    expect(controllers[0].tilt, controllers[1].tilt);
    await finger.up();
    await tester.pumpAndSettle();
    expectBoth(Offset.zero, 0);
  });

  testWidgets('a restored card takes its group along', (tester) async {
    await pumpGroup(tester);
    const snapshot = CardSnapshot(tilt: Offset(0.5, -0.5), spin: 180);
    controllers[1].restore(snapshot).ignore();
    await tester.pumpAndSettle();
    expectBoth(snapshot.tilt, 180);
    await controllers[0].restore(const CardSnapshot(), animate: false);
    await tester.pumpAndSettle();
    expectBoth(Offset.zero, 0);
  });

  for (final animate in const [true, false]) {
    testWidgets('but not to where its animation is, animate: $animate', (
      tester,
    ) async {
      await pumpGroup(
        tester,
        animations: const [TiltAnimation.showcase(), null],
      );
      controllers[0]
          .restore(
            const CardSnapshot(tilt: Offset(0.5, 0), animationProgress: 0.3),
            animate: animate,
          )
          .ignore();
      await run(tester, 1500);
      expect(controllers[0].snapshot().animationProgress, greaterThan(0.3));
      expectBoth(const Offset(0.5, 0), 0);
      await tester.pumpWidget(const SizedBox());
    });
  }

  group('an introduction that ends in a loop', () {
    Future<TiltShineController> pump(WidgetTester tester) async {
      final controller = controllers[0];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 200,
              height: 300,
              child: TiltShineCard(
                controller: controller,
                animation: _loop,
                child: const ColoredBox(color: Color(0xFF345747)),
              ),
            ),
          ),
        ),
      );
      return controller;
    }

    testWidgets('has a progress that finds its place in the loop', (
      tester,
    ) async {
      final controller = await pump(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.snapshot().animationProgress, closeTo(0.25, 1e-6));
      // A quarter into the third run of the loop.
      await tester.pump(const Duration(milliseconds: 2750));
      final snapshot = controller.snapshot();
      final frame = controller.frame;
      expect(snapshot.animationProgress, closeTo(0.625, 1e-6));
      expect(frame.scale, closeTo(1.05, 1e-6));

      await tester.pump(const Duration(milliseconds: 400));
      await controller.restore(snapshot, animate: false);
      expect(controller.frame.scale, closeTo(frame.scale, 1e-6));
      expect(controller.frame.opacity, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('does not play the introduction again', (tester) async {
      final controller = await pump(tester);
      await run(tester, 3260);
      final snapshot = controller.snapshot();
      final seen = <TiltFrame>[];
      controller.addListener(() => seen.add(controller.frame));
      controller.restore(snapshot).ignore();
      await run(tester, 4000);
      expect(seen, isNotEmpty);
      expect(seen.every((f) => f.opacity == 1 && f.sparkle == 0), isTrue);
      expect(seen.every((f) => f.scale >= 1), isTrue);

      // Nor on a card that has not shown it yet.
      await tester.pumpWidget(const SizedBox());
      await controller.restore(snapshot);
      seen.clear();
      await pump(tester);
      expect(controller.frame.opacity, 1);
      await run(tester, 2000);
      expect(seen.every((f) => f.opacity == 1 && f.sparkle == 0), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
