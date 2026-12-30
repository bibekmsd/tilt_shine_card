import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

const _loops = <String, TiltAnimation>{
  'orbit': TiltAnimation.orbit(),
  'float': TiltAnimation.float(),
  'sway': TiltAnimation.sway(),
  'breathe': TiltAnimation.breathe(),
  'showcase': TiltAnimation.showcase(),
  'shineSweep': TiltAnimation.shineSweep(),
};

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

Widget _card({
  TiltShineController? controller,
  TiltAnimation? animation,
  SpinConfig? spin,
  Widget? back,
  VoidCallback? onAnimationEnd,
  ValueChanged<CardSide>? onFlip,
  ShineConfig shine = ShineConfig.none,
}) => TiltShineCard(
  key: _cardKey,
  controller: controller,
  animation: animation,
  spin: spin,
  back: back,
  shine: shine,
  onAnimationEnd: onAnimationEnd,
  onFlip: onFlip,
  child: const ColoredBox(color: Colors.indigo),
);

Future<void> _pumpFor(WidgetTester tester, int milliseconds) async {
  for (var t = 0; t < milliseconds; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  group('presets', () {
    test('loops end where they start', () {
      _loops.forEach((name, animation) {
        final a = animation.poseAt(0), b = animation.poseAt(1);
        expect(animation.repeat, isTrue, reason: name);
        expect((a.tilt - b.tilt).distance, closeTo(0, 1e-6), reason: name);
        expect((a.offset - b.offset).distance, closeTo(0, 1e-6), reason: name);
        expect((a.light - b.light).distance, closeTo(0, 1e-6), reason: name);
        expect(a.scale, closeTo(b.scale, 1e-6), reason: name);
        expect(a.glow, closeTo(b.glow, 1e-6), reason: name);
        expect((b.spin - a.spin) % 360, closeTo(0, 1e-6), reason: name);
      });
    });

    test('single runs end at rest', () {
      for (final animation in const [
        TiltAnimation.reveal(),
        TiltAnimation.celebrate(),
      ]) {
        final end = animation.poseAt(1);
        expect(animation.repeat, isFalse);
        expect(end.spin % 360, closeTo(0, 1e-9));
        expect(end.scale, closeTo(1, 1e-9));
        expect(end.opacity, 1);
        expect(end.offset.distance, closeTo(0, 1e-9));
        expect(end.glow, closeTo(0, 1e-9));
      }
      expect(const TiltAnimation.reveal().poseAt(0).opacity, 0);
    });

    test('poses change smoothly', () {
      for (final animation in [
        ..._loops.values,
        const TiltAnimation.reveal(),
        const TiltAnimation.celebrate(),
      ]) {
        var last = animation.poseAt(0);
        for (var i = 1; i <= 500; i++) {
          final pose = animation.poseAt(i / 500);
          expect((pose.tilt - last.tilt).distance, lessThan(0.05));
          expect((pose.light - last.light).distance, lessThan(0.05));
          expect((pose.scale - last.scale).abs(), lessThan(0.05));
          expect((pose.spin - last.spin).abs(), lessThan(8));
          last = pose;
        }
      }
    });

    test('equality includes the preset and its values', () {
      expect(const TiltAnimation.orbit(), const TiltAnimation.orbit());
      expect(
        // ignore: prefer_const_constructors
        TiltAnimation.orbit(amount: 0.5).hashCode,
        const TiltAnimation.orbit(amount: 0.5).hashCode,
      );
      expect(
        const TiltAnimation.orbit(amount: 0.5),
        isNot(const TiltAnimation.orbit()),
      );
      expect(
        const TiltAnimation.sway(duration: Duration(seconds: 6)),
        isNot(const TiltAnimation.orbit()),
      );
    });
  });

  testWidgets('moves the card but leaves its own tilt alone', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(controller: controller, animation: const TiltAnimation.orbit()),
      ),
    );
    await _pumpFor(tester, 1500);
    expect(controller.frame.tilt.distance, closeTo(0.6, 0.02));
    expect(controller.tilt, Offset.zero);
    expect(controller.spin, 0);
  });

  testWidgets('listeners may call setState from the first frame on', (
    tester,
  ) async {
    // The card starts and stops its animation while it is being built.
    final controller = TiltShineController();
    var notified = 0;
    TiltAnimation? animation = const TiltAnimation.sway();
    late StateSetter rebuild;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return _app(_card(controller: controller, animation: animation));
        },
      ),
    );
    controller.addListener(() => rebuild(() => notified++));
    await _pumpFor(tester, 1200);
    for (final next in const [
      TiltAnimation.showcase(),
      null,
      TiltAnimation.orbit(),
    ]) {
      rebuild(() => animation = next);
      await _pumpFor(tester, 1500);
      expect(tester.takeException(), isNull);
    }
    expect(notified, greaterThan(0));
  });

  testWidgets('hovering takes over without a jump, then it resumes', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(controller: controller, animation: const TiltAnimation.orbit()),
      ),
    );
    await _pumpFor(tester, 2000);
    final before = controller.frame.tilt;

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(100, 150));
    await mouse.moveTo(const Offset(101, 150));
    await tester.pump();
    expect((controller.frame.tilt - before).distance, lessThan(0.05));

    // It follows the pointer, which rests in the middle.
    await _pumpFor(tester, 400);
    expect(controller.frame.tilt.distance, lessThan(0.05));
    await _pumpFor(tester, 2000);
    expect(controller.frame.tilt.distance, lessThan(0.05));

    await mouse.moveTo(const Offset(700, 500));
    await _pumpFor(tester, 2500);
    expect(controller.frame.tilt.distance, closeTo(0.6, 0.05));
  });

  testWidgets('pauseOnInteraction: false keeps going under the pointer', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(
          controller: controller,
          animation: const TiltAnimation.orbit(pauseOnInteraction: false),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(100, 150));
    await mouse.moveTo(const Offset(100, 151));
    await _pumpFor(tester, 1500);
    expect(controller.frame.tilt.distance, closeTo(0.6, 0.05));
  });

  testWidgets('a turning card that is touched goes to its nearest face', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(
          controller: controller,
          animation: const TiltAnimation.showcase(),
          back: const ColoredBox(color: Colors.teal),
        ),
      ),
    );
    while (controller.frame.spin < 100) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final before = controller.frame.spin;
    final touch = await tester.startGesture(const Offset(100, 150));
    await tester.pump();
    expect(controller.frame.spin, closeTo(before, 4));
    await _pumpFor(tester, 600);
    expect(controller.spin, 180);
    expect(controller.showsBack, isTrue);
    await touch.up();
    await _pumpFor(tester, 300);
    expect(controller.spin, 180);
  });

  testWidgets('swiping picks the card up where the animation has it', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(
          controller: controller,
          animation: const TiltAnimation.showcase(),
          spin: const SpinConfig(),
        ),
      ),
    );
    while (controller.frame.spin < 60) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.drag(
      find.byKey(_cardKey),
      const Offset(-150, 0),
      warnIfMissed: false,
    );
    // Not back into the animation within its rest after an interaction.
    await _pumpFor(tester, 450);
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.takeException(), isNull);
    await _pumpFor(tester, 1500);
    expect(controller.spin % 180, 0);
  });

  testWidgets('freezing holds the angle, unfreezing goes on', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(
          controller: controller,
          animation: const TiltAnimation.showcase(),
        ),
      ),
    );
    while (controller.frame.spin < 60) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final spin = controller.frame.spin;
    controller.freeze();
    await _pumpFor(tester, 1000);
    expect(controller.frame.spin, closeTo(spin, 1e-9));
    expect(controller.spin, closeTo(spin, 1e-9));

    controller.unfreeze();
    await _pumpFor(tester, 450);
    expect(controller.spin % 180, 0);
    await _pumpFor(tester, 3000);
    expect(controller.frame.spin, isNot(controller.spin));
  });

  testWidgets('a frozen card can be posed exactly, as the recorder does', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(controller: controller, animation: const TiltAnimation.float()),
      ),
    );
    await _pumpFor(tester, 1300);
    controller.freeze();
    controller
      ..setTilt(const Offset(0.25, -0.5), animate: false)
      ..spinTo(90, animate: false);
    await tester.pump();
    expect(controller.frame.tilt, const Offset(0.25, -0.5));
    expect(controller.frame.spin, 90);
    expect(controller.frame.lightOffset, Offset.zero);
  });

  testWidgets('removing the animation returns the card to flat', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(controller: controller, animation: const TiltAnimation.orbit()),
      ),
    );
    await _pumpFor(tester, 2000);
    await tester.pumpWidget(_app(_card(controller: controller)));
    expect(controller.frame.tilt.distance, greaterThan(0.3));
    await tester.pumpAndSettle();
    expect(controller.frame.tilt, Offset.zero);
  });

  testWidgets('it goes back to a tilt set by the controller', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(controller: controller, animation: const TiltAnimation.sway()),
      ),
    );
    controller.setTilt(const Offset(0, 0.3), animate: false);
    await _pumpFor(tester, 1500);
    await tester.pumpWidget(_app(_card(controller: controller)));
    await tester.pumpAndSettle();
    expect(controller.tilt, const Offset(0, 0.3));
  });

  testWidgets('reduced motion: nothing moves and a reveal is visible', (
    tester,
  ) async {
    for (final animation in const [
      TiltAnimation.orbit(),
      TiltAnimation.reveal(),
    ]) {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(controller: controller, animation: animation),
          reduceMotion: true,
        ),
      );
      // Settles, so nothing is animating.
      await tester.pumpAndSettle();
      expect(controller.frame.tilt, Offset.zero);
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
      await controller.play(const TiltAnimation.celebrate());
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('switching reduced motion on stops a running animation', (
    tester,
  ) async {
    final controller = TiltShineController();
    final card = _card(
      controller: controller,
      animation: const TiltAnimation.orbit(),
    );
    await tester.pumpWidget(_app(card));
    await _pumpFor(tester, 1500);
    await tester.pumpWidget(_app(card, reduceMotion: true));
    await tester.pumpAndSettle();
    expect(controller.frame.tilt, Offset.zero);
    await tester.pumpWidget(_app(card));
    await _pumpFor(tester, 2000);
    expect(controller.frame.tilt.distance, greaterThan(0.3));
  });

  testWidgets('reveal starts invisible, runs once and reports its end', (
    tester,
  ) async {
    var ended = 0;
    Widget card() => _app(
      _card(
        animation: const TiltAnimation.reveal(),
        onAnimationEnd: () => ended++,
      ),
    );
    double opacity() => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byKey(_cardKey),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;
    await tester.pumpWidget(card());
    expect(opacity(), 0);
    await _pumpFor(tester, 800);
    expect(opacity(), 1);
    expect(ended, 0);
    await tester.pumpAndSettle();
    expect(ended, 1);
    // An equal animation on a rebuild does not start it again.
    await tester.pumpWidget(card());
    await tester.pumpAndSettle();
    expect(ended, 1);
  });

  group('play', () {
    testWidgets('runs once and leaves the card as it was', (tester) async {
      final controller = TiltShineController();
      var ended = 0;
      await tester.pumpWidget(
        _app(_card(controller: controller, onAnimationEnd: () => ended++)),
      );
      var done = false;
      unawaited(
        controller
            .play(const TiltAnimation.celebrate())
            .whenComplete(() => done = true),
      );
      await _pumpFor(tester, 700);
      expect(controller.frame.spin, greaterThan(20));
      expect(done, isFalse);
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(controller.spin, 0);
      expect(controller.frame, const TiltFrame(maxAngle: 20));
      // Only the card's own animation reports to the widget.
      expect(ended, 0);
    });

    testWidgets('a looping animation runs once and levels out', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(_app(_card(controller: controller)));
      var done = false;
      unawaited(
        controller
            .play(const TiltAnimation.orbit(duration: Duration(seconds: 1)))
            .whenComplete(() => done = true),
      );
      await _pumpFor(tester, 500);
      expect(controller.frame.tilt.distance, closeTo(0.6, 0.01));
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(controller.tilt, Offset.zero);
    });

    testWidgets('interrupts and then resumes the own animation', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(controller: controller, animation: const TiltAnimation.orbit()),
        ),
      );
      await _pumpFor(tester, 1500);
      unawaited(controller.play(const TiltAnimation.celebrate()));
      await _pumpFor(tester, 1500 + 500 + 1200);
      expect(controller.frame.tilt.distance, closeTo(0.6, 0.05));
    });

    testWidgets('stop cuts it short and the card comes to rest', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(_app(_card(controller: controller)));
      // Nothing to stop.
      controller.stop();
      var done = false;
      unawaited(
        controller
            .play(const TiltAnimation.celebrate())
            .whenComplete(() => done = true),
      );
      await _pumpFor(tester, 600);
      expect(controller.frame.spin % 180, isNot(0));
      controller.stop();
      await tester.pump();
      expect(done, isTrue);
      await tester.pumpAndSettle();
      expect(controller.spin % 180, 0);
    });

    testWidgets('completes when cut short, frozen, detached or disposed', (
      tester,
    ) async {
      final controller = TiltShineController();
      // Not attached yet.
      await controller.play(const TiltAnimation.celebrate());
      await tester.pumpWidget(_app(_card(controller: controller)));

      final done = <String>[];
      void play(String name) => controller
          .play(const TiltAnimation.celebrate())
          .whenComplete(() => done.add(name));
      play('replaced');
      await _pumpFor(tester, 100);
      play('frozen');
      await _pumpFor(tester, 100);
      expect(done, ['replaced']);
      controller.freeze();
      await tester.pump();
      expect(done, ['replaced', 'frozen']);
      play('while frozen');
      await tester.pump();
      controller.unfreeze();
      await tester.pumpAndSettle();
      play('disposed');
      await _pumpFor(tester, 100);
      await tester.pumpWidget(const SizedBox());
      expect(done, ['replaced', 'frozen', 'while frozen', 'disposed']);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('shineSweep lights up a shine that hides at rest', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        _card(
          controller: controller,
          shine: const ShineConfig(),
          animation: const TiltAnimation.shineSweep(),
        ),
      ),
    );
    await _pumpFor(tester, 900);
    final frame = controller.frame;
    expect(frame.tilt, Offset.zero);
    expect(frame.light.distance, greaterThan(0.1));
    expect(ShineEffect.opacity(frame, const ShineConfig()), greaterThan(0.1));
  });

  testWidgets('a swapped controller keeps the animation out of its state', (
    tester,
  ) async {
    final a = TiltShineController(), b = TiltShineController();
    Widget card(TiltShineController c) =>
        _app(_card(controller: c, animation: const TiltAnimation.showcase()));
    await tester.pumpWidget(card(a));
    await _pumpFor(tester, 2500);
    await tester.pumpWidget(card(b));
    expect(a.spin, 0);
    expect(a.tilt, Offset.zero);
    await _pumpFor(tester, 100);
    expect(tester.takeException(), isNull);
  });
}
