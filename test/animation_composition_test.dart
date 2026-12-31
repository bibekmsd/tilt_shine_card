import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

Widget _app(Widget card) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 200, height: 300, child: card),
  ),
);

Widget _card({
  TiltShineController? controller,
  TiltAnimation? animation,
  VoidCallback? onAnimationEnd,
  SpinConfig? spin,
}) => TiltShineCard(
  key: _cardKey,
  controller: controller,
  animation: animation,
  shine: ShineConfig.none,
  onAnimationEnd: onAnimationEnd,
  spin: spin,
  child: const ColoredBox(color: Colors.indigo),
);

Future<void> _pumpFor(WidgetTester tester, int milliseconds) async {
  for (var t = 0; t < milliseconds; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find
          .descendant(of: find.byKey(_cardKey), matching: find.byType(Opacity))
          .first,
    )
    .opacity;

/// A step that shows where it is through its x tilt.
class _Ramp extends TiltAnimation {
  const _Ramp(
    Duration duration, {
    super.repeat = false,
    super.pauseOnInteraction,
    super.delay,
  }) : super(duration: duration);

  @override
  TiltPose poseAt(double t) => TiltPose(offset: Offset(t, 0));
}

const _introAndLoop = TiltAnimation.sequence([
  TiltAnimation.reveal(),
  TiltAnimation.parallel([TiltAnimation.float(), TiltAnimation.shineSweep()]),
]);

void main() {
  group('TiltPose.combine', () {
    test('adds, multiplies and takes the stronger', () {
      const a = TiltPose(
        tilt: Offset(0.1, 0.2),
        spin: 90,
        spinX: 10,
        scale: 1.5,
        offset: Offset(3, 4),
        light: Offset(0.5, 0),
        glow: 0.3,
        opacity: 0.5,
        sparkle: 0.2,
      );
      const b = TiltPose(
        tilt: Offset(0.3, 0.1),
        spin: -30,
        spinX: 5,
        scale: 2,
        offset: Offset(1, 1),
        light: Offset(0.25, 0.5),
        glow: 0.6,
        opacity: 0.5,
        sparkle: 0.4,
      );
      final both = a.combine(b);
      expect(both.tilt.dx, closeTo(0.4, 1e-9));
      expect(both.tilt.dy, closeTo(0.3, 1e-9));
      expect(both.spin, 60);
      expect(both.spinX, 15);
      expect(both.scale, 3);
      expect(both.offset, const Offset(4, 5));
      expect(both.light, const Offset(0.75, 0.5));
      expect(both.glow, 0.6);
      expect(both.opacity, 0.25);
      expect(both.sparkle, 0.4);
      expect(a.combine(TiltPose.rest), a);
      expect(TiltPose.rest.combine(a), a);
    });

    test('a burst that is over does not hide another', () {
      const over = TiltPose(sparkle: 1), going = TiltPose(sparkle: 0.4);
      expect(over.combine(going).sparkle, 0.4);
      expect(going.combine(over).sparkle, 0.4);
    });
  });

  group('poseAfter', () {
    test('goes through poseAt, over and over if it repeats', () {
      const loop = TiltAnimation.orbit(duration: Duration(seconds: 2));
      expect(loop.poseAfter(_ms(500)), loop.poseAt(0.25));
      expect(loop.poseAfter(_ms(2500)), loop.poseAt(0.25));
      expect(loop.poseAfter(_ms(2500), once: true), loop.poseAt(1));
      expect(loop.poseAfter(_ms(-100)), loop.poseAt(0));
      const single = TiltAnimation.celebrate(duration: Duration(seconds: 2));
      expect(single.poseAfter(_ms(9000)), single.poseAt(1));
      const zero = TiltAnimation.float(duration: Duration.zero);
      expect(zero.poseAfter(_ms(100)), zero.poseAt(1));
    });
  });

  group('sequence', () {
    test('runs each child after the one before and its delay', () {
      const s = TiltAnimation.sequence([
        _Ramp(Duration(seconds: 1)),
        TiltAnimation.pause(Duration(milliseconds: 500)),
        _Ramp(Duration(seconds: 2), delay: Duration(seconds: 1)),
      ]);
      expect(s.duration, _ms(4500));
      expect(s.repeat, isFalse);
      double at(int ms) => s.poseAfter(_ms(ms)).offset.dx;
      expect(at(0), 0);
      expect(at(500), 0.5);
      expect(at(1200), 0);
      expect(at(2400), 0, reason: 'the delay of the last child');
      expect(at(3500), 0.5);
      expect(at(4500), 1);
      expect(at(9000), 1, reason: 'stays at the end');
      expect(s.poseAt(1), s.poseAfter(s.duration));
    });

    test('stays with a last child that loops', () {
      expect(_introAndLoop.repeat, isTrue);
      expect(_introAndLoop.duration, _ms(1600 + 4000));
      expect(_introAndLoop.introDuration, _ms(1600));
      expect(_introAndLoop.poseAfter(_ms(0)).opacity, 0);
      const float = TiltAnimation.float();
      const sweep = TiltAnimation.shineSweep();
      for (final ms in [900, 3500, 4100, 30000, 123456]) {
        final pose = _introAndLoop.poseAfter(_ms(1600 + ms));
        expect(pose.opacity, 1);
        expect(
          (pose.offset - float.poseAfter(_ms(ms)).offset).distance,
          closeTo(0, 1e-9),
        );
        expect(pose.glow, sweep.poseAfter(_ms(ms)).glow);
      }
    });

    test('repeat starts all of it over', () {
      const s = TiltAnimation.sequence([
        _Ramp(Duration(seconds: 1)),
        TiltAnimation.float(duration: Duration(seconds: 1)),
      ], repeat: true);
      expect(s.repeat, isTrue);
      expect(s.introDuration, Duration.zero);
      expect(s.poseAfter(_ms(500)), s.poseAfter(_ms(2500)));
      expect(s.poseAfter(_ms(1300)), s.poseAfter(_ms(5300)));
    });

    test('empty and instant ones are at rest and do not run for ever', () {
      for (final s in const [
        TiltAnimation.sequence([]),
        TiltAnimation.sequence([], repeat: true),
        TiltAnimation.parallel([]),
        TiltAnimation.sequence([
          TiltAnimation.pause(Duration.zero),
        ], repeat: true),
        TiltAnimation.sequence([
          TiltAnimation.sequence([]),
          TiltAnimation.parallel([]),
        ]),
      ]) {
        expect(s.duration, Duration.zero);
        expect(s.repeat, isFalse);
        expect(s.poseAt(0), TiltPose.rest);
        expect(s.poseAfter(_ms(100)), TiltPose.rest);
      }
    });

    test('a child without a duration is passed over', () {
      const s = TiltAnimation.sequence([
        _Ramp(Duration.zero),
        _Ramp(Duration(seconds: 1)),
      ]);
      expect(s.poseAfter(Duration.zero).offset.dx, 0);
      expect(s.poseAfter(_ms(250)).offset.dx, 0.25);
    });

    test('loops that do not start at rest do not jump', () {
      const s = TiltAnimation.sequence([
        TiltAnimation.orbit(),
        TiltAnimation.reveal(),
        TiltAnimation.parallel([
          TiltAnimation.orbit(),
          TiltAnimation.orbit(
            amount: 0.2,
            duration: Duration(milliseconds: 1700),
            delay: Duration(seconds: 1),
          ),
        ]),
      ]);
      for (final once in [false, true]) {
        var last = s.poseAfter(Duration.zero, once: once);
        expect(last.tilt, Offset.zero);
        for (var ms = 4; ms < 25000; ms += 4) {
          final pose = s.poseAfter(_ms(ms), once: once);
          expect(
            (pose.tilt - last.tilt).distance,
            lessThan(0.02),
            reason: '$ms ms',
          );
          last = pose;
        }
        if (once) expect(last.tilt.distance, closeTo(0, 1e-9));
      }
    });

    test('nests', () {
      const s = TiltAnimation.sequence([
        TiltAnimation.sequence([
          _Ramp(Duration(seconds: 1)),
          TiltAnimation.sway(),
        ]),
        TiltAnimation.sequence([
          _Ramp(Duration(seconds: 1)),
          TiltAnimation.sway(),
        ], delay: Duration(seconds: 1)),
      ]);
      // An endless one that is not last runs each child once.
      expect(s.duration, _ms(5000 + 1000 + 5000));
      expect(s.introDuration, _ms(5000 + 1000 + 1000));
      expect(s.poseAfter(_ms(500)).offset.dx, 0.5);
      expect(s.poseAfter(_ms(6500)).offset.dx, 0.5);
      expect(s.poseAfter(_ms(8000)).tilt.dx, closeTo(0.6, 1e-9));
      expect(s.poseAfter(_ms(12000)).tilt.dx, closeTo(0.6, 1e-9));
    });
  });

  group('parallel', () {
    test('children keep their own period, without a jump', () {
      const a = TiltAnimation.float(duration: Duration(milliseconds: 3000));
      const b = TiltAnimation.sway(duration: Duration(milliseconds: 1100));
      const p = TiltAnimation.parallel([a, b]);
      expect(p.repeat, isTrue);
      expect(p.duration, _ms(3000));
      var last = p.poseAfter(_ms(1000));
      for (var ms = 1004; ms < 20000; ms += 4) {
        final pose = p.poseAfter(_ms(ms));
        final expected = a.poseAfter(_ms(ms)).combine(b.poseAfter(_ms(ms)));
        expect((pose.tilt - expected.tilt).distance, closeTo(0, 1e-9));
        expect((pose.tilt - last.tilt).distance, lessThan(0.03));
        expect((pose.offset - last.offset).distance, lessThan(0.3));
        last = pose;
      }
    });

    test('ends with the longest if none loops', () {
      const p = TiltAnimation.parallel([
        _Ramp(Duration(seconds: 1)),
        _Ramp(Duration(seconds: 1), delay: Duration(seconds: 1)),
      ]);
      expect(p.repeat, isFalse);
      expect(p.duration, _ms(2000));
      expect(p.poseAfter(_ms(500)).offset.dx, 0.5);
      expect(p.poseAfter(_ms(1500)).offset.dx, 1.5);
    });

    test('what does not loop is an introduction', () {
      const p = TiltAnimation.parallel([
        TiltAnimation.reveal(),
        TiltAnimation.float(),
      ]);
      expect(p.introDuration, _ms(1600));
      expect(
        const TiltAnimation.parallel([TiltAnimation.float()]).introDuration,
        Duration.zero,
      );
    });
  });

  test('pausesAt asks the children that are running', () {
    expect(_introAndLoop.pausesAt(_ms(800)), isFalse);
    expect(_introAndLoop.pausesAt(_ms(1700)), isTrue);
    const never = TiltAnimation.sequence([
      TiltAnimation.celebrate(),
      TiltAnimation.float(),
    ], pauseOnInteraction: false);
    expect(never.pausesAt(_ms(100)), isFalse);
    expect(never.pausesAt(_ms(5000)), isFalse);
    const p = TiltAnimation.parallel([
      TiltAnimation.reveal(),
      TiltAnimation.float(),
    ]);
    expect(p.pausesAt(_ms(100)), isFalse);
    expect(p.pausesAt(_ms(1700)), isTrue);
  });

  test('equality compares the children, not the lists', () {
    TiltAnimation make({double distance = 10, bool repeat = false}) =>
        TiltAnimation.sequence([
          const TiltAnimation.reveal(),
          TiltAnimation.parallel([
            TiltAnimation.float(distance: distance),
            const TiltAnimation.shineSweep(),
          ]),
        ], repeat: repeat);
    expect(make(), make());
    expect(make().hashCode, make().hashCode);
    expect(make(), _introAndLoop);
    expect(make(distance: 5), isNot(make()));
    expect(make(repeat: true), isNot(make()));
    expect(
      const TiltAnimation.parallel([TiltAnimation.float()]),
      isNot(const TiltAnimation.sequence([TiltAnimation.float()])),
    );
  });

  group('on a card', () {
    testWidgets('the intro runs once, then the loop for ever', (tester) async {
      var ended = 0;
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(
            controller: controller,
            animation: _introAndLoop,
            onAnimationEnd: () => ended++,
          ),
        ),
      );
      expect(_opacity(tester), 0);
      await _pumpFor(tester, 400);
      expect(_opacity(tester), 1);
      expect(controller.frame.spin, isNot(0));
      var moved = false;
      for (var t = 0; t < 20000; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(_opacity(tester), 1);
        moved |= controller.frame.lightOffset.distance > 0.5;
      }
      expect(controller.frame.spin, 0);
      expect(moved, isTrue);
      expect(ended, 0);
    });

    testWidgets('after an interaction the loop resumes without the intro', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(_card(controller: controller, animation: _introAndLoop)),
      );
      await _pumpFor(tester, 3000);
      final touch = await tester.startGesture(const Offset(180, 150));
      await _pumpFor(tester, 400);
      expect(controller.frame.tilt.dx, closeTo(0.8, 0.01));
      expect(controller.frame.lightOffset, Offset.zero);
      await touch.up();
      var swept = false;
      for (var t = 0; t < 6000; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(_opacity(tester), 1);
        expect(controller.frame.spin, 0);
        swept |= controller.frame.lightOffset.distance > 0.5;
      }
      expect(swept, isTrue);
    });

    testWidgets('touching does not stop the reveal, only what follows', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(
            controller: controller,
            animation: const TiltAnimation.sequence([
              TiltAnimation.reveal(),
              TiltAnimation.orbit(),
            ]),
          ),
        ),
      );
      await _pumpFor(tester, 100);
      final touch = await tester.startGesture(const Offset(100, 150));
      await _pumpFor(tester, 200);
      expect(controller.frame.spin, isNot(0), reason: 'still coming in');
      await _pumpFor(tester, 3000);
      expect(controller.frame.spin, 0);
      expect(
        controller.frame.tilt.distance,
        lessThan(0.01),
        reason: 'the finger holds it in the middle',
      );
      await touch.up();
      await _pumpFor(tester, 2500);
      expect(controller.frame.tilt.distance, closeTo(0.6, 0.02));
    });

    testWidgets('a rebuild with an equal composition changes nothing', (
      tester,
    ) async {
      final controller = TiltShineController();
      // Built at run time each time, so the lists differ.
      Widget build(double turns) => _app(
        _card(
          controller: controller,
          animation: TiltAnimation.sequence([
            TiltAnimation.reveal(turns: turns),
            const TiltAnimation.float(),
          ]),
        ),
      );
      await tester.pumpWidget(build(1));
      await _pumpFor(tester, 800);
      final before = _opacity(tester);
      await tester.pumpWidget(build(1));
      expect(before, 1);
      expect(_opacity(tester), 1);
      await tester.pumpWidget(build(2));
      expect(_opacity(tester), 0, reason: 'another animation starts over');
      await _pumpFor(tester, 3000);
      expect(_opacity(tester), 1);
    });

    testWidgets('a finite one ends and says so', (tester) async {
      var ended = 0;
      await tester.pumpWidget(
        _app(
          _card(
            animation: const TiltAnimation.sequence([
              TiltAnimation.reveal(),
              TiltAnimation.float(repeat: false),
            ]),
            onAnimationEnd: () => ended++,
          ),
        ),
      );
      await _pumpFor(tester, 5400);
      expect(ended, 0);
      await _pumpFor(tester, 400);
      expect(ended, 1);
      await _pumpFor(tester, 600);
      expect(ended, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('an empty one lets the card rest', (tester) async {
      await tester.pumpWidget(
        _app(_card(animation: const TiltAnimation.sequence([], repeat: true))),
      );
      await tester.pumpAndSettle();
      expect(_opacity(tester), 1);
    });

    testWidgets('play ends an endless one after each child has run once', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(_app(_card(controller: controller)));
      var done = false;
      controller
          .play(
            const TiltAnimation.sequence([
              TiltAnimation.celebrate(duration: Duration(seconds: 1)),
              TiltAnimation.orbit(duration: Duration(seconds: 1)),
            ]),
          )
          .then((_) => done = true);
      await _pumpFor(tester, 1900);
      expect(done, isFalse);
      await _pumpFor(tester, 200);
      expect(done, isTrue);
      expect(controller.frame.tilt.distance, closeTo(0, 1e-6));
      await tester.pumpAndSettle();
    });

    testWidgets('freezing and unfreezing goes on with the loop', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(_card(controller: controller, animation: _introAndLoop)),
      );
      await _pumpFor(tester, 800);
      controller.freeze();
      await _pumpFor(tester, 200);
      expect(_opacity(tester), 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
      controller.unfreeze();
      for (var t = 0; t < 3000; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(_opacity(tester), 1);
      }
      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testWidgets('hovering during a pausable intro skips what is left of it', (
      tester,
    ) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          _card(
            controller: controller,
            animation: const TiltAnimation.sequence([
              TiltAnimation.celebrate(duration: Duration(seconds: 4)),
              TiltAnimation.sway(),
            ]),
          ),
        ),
      );
      await _pumpFor(tester, 1200);
      expect(controller.frame.spin, greaterThan(20));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(100, 150));
      await mouse.moveTo(const Offset(100, 151));
      await _pumpFor(tester, 600);
      expect(controller.frame.spin % 180, 0);
      await mouse.moveTo(const Offset(700, 500));
      final spin = controller.frame.spin;
      for (var t = 0; t < 3000; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(controller.frame.spin, spin);
      }
      expect(controller.frame.tilt.dx.abs(), greaterThan(0));
    });
  });
}
