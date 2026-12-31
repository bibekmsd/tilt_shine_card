import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

/// Cards of 100 x 100 in a row from the top left corner.
class _Row extends StatefulWidget {
  const _Row({required this.cards, this.syncTilt = true, this.syncSpin = true});

  final List<Widget> cards;
  final bool syncTilt;
  final bool syncSpin;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  late List<Widget> cards = widget.cards;
  bool reduceMotion = false;
  late bool syncTilt = widget.syncTilt;

  void update(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: TiltShineGroup(
          syncTilt: syncTilt,
          syncSpin: widget.syncSpin,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final card in cards)
                SizedBox(
                  key: card.key == null ? null : ValueKey('box ${card.key}'),
                  width: 100,
                  height: 100,
                  child: card,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

TiltShineCard _card(
  TiltShineController controller, {
  Key? key,
  TiltConfig tilt = const TiltConfig(),
  SpinConfig? spin,
  TiltAnimation? animation,
  ValueChanged<CardSide>? onSettle,
  ValueChanged<CardSide>? onFlip,
  VoidCallback? onTiltStart,
  CardHaptics? haptics,
}) => TiltShineCard(
  key: key,
  controller: controller,
  tilt: tilt,
  spin: spin,
  animation: animation,
  onSettle: onSettle,
  onFlip: onFlip,
  onTiltStart: onTiltStart,
  haptics: haptics,
  shine: ShineConfig.none,
  child: const ColoredBox(color: Colors.indigo),
);

/// The middle of the right edge of card [i], less a little.
Offset _at(int i, [double x = 90, double y = 50]) => Offset(i * 100 + x, y);

Future<void> _pumpFor(WidgetTester tester, int milliseconds) async {
  for (var t = 0; t < milliseconds; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void _expectTogether(List<TiltShineController> controllers) {
  final first = controllers.first;
  for (final c in controllers.skip(1)) {
    expect((c.tilt - first.tilt).distance, closeTo(0, 1e-9));
    expect(c.spin, closeTo(first.spin, 1e-9));
    expect(c.spinX, closeTo(first.spinX, 1e-9));
  }
}

void main() {
  late List<TiltShineController> c;
  setUp(() => c = List.generate(3, (_) => TiltShineController()));

  testWidgets('cards follow the one that is touched, frame by frame', (
    tester,
  ) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    final touch = await tester.startGesture(_at(1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      _expectTogether(c);
    }
    expect(c[0].tilt.dx, closeTo(0.8, 1e-6));
    expect(c[0].presence, 1);
    expect(c[2].presence, 1);
    await touch.up();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      _expectTogether(c);
      expect(c[0].presence, closeTo(c[1].presence, 1e-9));
    }
    expect(c[0].tilt, Offset.zero);
    expect(c[0].presence, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('hover moves from card to card', (tester) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(700, 500));
    await mouse.moveTo(_at(0));
    await _pumpFor(tester, 300);
    expect(c[2].tilt.dx, closeTo(0.8, 1e-6));
    await mouse.moveTo(_at(2, 20));
    var last = c[0].tilt.dx;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect((c[0].tilt.dx - last).abs(), lessThan(0.6), reason: 'no jump');
      expect(c[0].presence, greaterThan(0.7), reason: 'stays lit');
      last = c[0].tilt.dx;
    }
    expect(c[0].tilt.dx, closeTo(-0.6, 1e-6));
    await mouse.moveTo(const Offset(700, 500));
    await tester.pumpAndSettle();
    for (final x in c) {
      expect(x.tilt, Offset.zero);
      expect(x.presence, 0);
    }
  });

  testWidgets('cards follow a controller, and a fling with momentum', (
    tester,
  ) async {
    await tester.pumpWidget(
      _Row(cards: [for (final x in c) _card(x, spin: const SpinConfig())]),
    );
    c[0].setTilt(const Offset(0.5, -0.5));
    await _pumpFor(tester, 200);
    _expectTogether(c);
    await tester.pumpAndSettle();
    expect(c[2].tilt, const Offset(0.5, -0.5));
    c[2].setTilt(Offset.zero);
    await tester.pumpAndSettle();
    expect(c[0].tilt, Offset.zero);

    c[1].flip();
    await _pumpFor(tester, 300);
    expect(c[0].spin, inExclusiveRange(10, 170));
    _expectTogether(c);
    await tester.pumpAndSettle();
    expect(c[0].spin, 180);
    c[1].spinXTo(180, animate: false);
    await tester.pump();
    expect(c[0].spinX, 180);
    c[1].spinXTo(0, animate: false);

    await tester.flingFrom(_at(0, 80), const Offset(-60, 0), 1500);
    var last = c[2].spin;
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      _expectTogether(c);
      expect((c[2].spin - last).abs(), lessThan(40));
      last = c[2].spin;
    }
    await tester.pumpAndSettle();
    expect(c[0].spin, greaterThan(180));
    expect(c[2].spin % 180, 0);
    _expectTogether(c);
  });

  testWidgets('each card tells of its movement once per frame', (tester) async {
    final notified = [0, 0, 0];
    final log = <String>[];
    await tester.pumpWidget(
      _Row(
        cards: [
          for (final (i, x) in c.indexed)
            _card(
              x,
              onTiltStart: () => log.add('start $i'),
              onSettle: (_) => log.add('settle $i'),
              onFlip: (_) => log.add('flip $i'),
            ),
        ],
      ),
    );
    for (final (i, x) in c.indexed) {
      x.addListener(() => notified[i]++);
    }
    c[0].flip();
    await tester.pump();
    notified.fillRange(0, 3, 0);
    for (var frame = 1; frame <= 20; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(notified, [frame, frame, frame]);
    }
    await tester.pumpAndSettle();
    expect(log.where((e) => e.startsWith('flip')), hasLength(3));
    expect(log.where((e) => e.startsWith('settle')), ['settle 0']);

    log.clear();
    final touch = await tester.startGesture(_at(1));
    await _pumpFor(tester, 100);
    await touch.up();
    await tester.pumpAndSettle();
    expect(log, ['start 1', 'settle 1']);
  });

  testWidgets('only the leading card buzzes', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      _Row(
        cards: [
          for (final x in c)
            _card(
              x,
              haptics: const CardHaptics(
                onFlip: HapticType.light,
                onSettle: HapticType.none,
              ),
            ),
        ],
      ),
    );
    c[1].flip();
    await tester.pumpAndSettle();
    expect(calls, hasLength(1));
  });

  testWidgets('axis, maximum angle and freezing stay each card\'s own', (
    tester,
  ) async {
    await tester.pumpWidget(
      _Row(
        cards: [
          _card(c[0]),
          _card(
            c[1],
            tilt: const TiltConfig(axis: TiltAxis.horizontal, maxAngle: 10),
          ),
          _card(c[2]),
        ],
      ),
    );
    c[2].freeze();
    final touch = await tester.startGesture(_at(0, 90, 90));
    await _pumpFor(tester, 200);
    expect(c[0].tilt.dy, closeTo(0.8, 1e-6));
    expect(c[1].tilt.dx, closeTo(0.8, 1e-6));
    expect(c[1].tilt.dy, 0);
    expect(c[1].angles.y, closeTo(8, 1e-6));
    expect(c[2].tilt, Offset.zero);
    expect(c[2].presence, 0);

    // Thawed, it catches up smoothly.
    c[2].unfreeze();
    await tester.pump();
    expect(c[2].tilt.distance, lessThan(0.1));
    await _pumpFor(tester, 100);
    expect(c[2].tilt.dx, inExclusiveRange(0.1, 0.7));
    await _pumpFor(tester, 400);
    expect(c[2].tilt.dx, closeTo(0.8, 1e-6));
    expect(c[2].presence, 1);
    await touch.up();
    await tester.pumpAndSettle();
    expect(c[2].tilt, Offset.zero);
    expect(c[2].presence, 0);
  });

  testWidgets('freezing the touched card lets the others go', (tester) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    final touch = await tester.startGesture(_at(0));
    await _pumpFor(tester, 200);
    c[0].freeze();
    await tester.pumpAndSettle();
    expect(c[0].tilt.dx, closeTo(0.8, 1e-6));
    for (final x in c.skip(1)) {
      expect(x.tilt, Offset.zero);
      expect(x.presence, 0);
    }
    await touch.up();
    // Thawing brings it back to the others without moving them.
    c[0].unfreeze();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(c[1].tilt, Offset.zero);
    }
    expect(c[0].tilt, Offset.zero);
    await tester.pumpAndSettle();
  });

  testWidgets('a card added later takes the angle of the others', (
    tester,
  ) async {
    final flips = <CardSide>[];
    await tester.pumpWidget(_Row(cards: [_card(c[0]), _card(c[1])]));
    c[0]
      ..setTilt(const Offset(0.4, 0.2), animate: false)
      ..spinTo(180, animate: false);
    await tester.pump();
    final row = tester.state<_RowState>(find.byType(_Row));
    row.update(
      () => row.cards = [...row.cards, _card(c[2], onFlip: flips.add)],
    );
    await tester.pump();
    expect(c[2].tilt, const Offset(0.4, 0.2));
    expect(c[2].spin, 180);
    await tester.pumpAndSettle();
    expect(flips, isEmpty);
    _expectTogether(c);
  });

  testWidgets('a card that starts turned turns a group at rest', (
    tester,
  ) async {
    c[1].spinTo(180);
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    await tester.pumpAndSettle();
    _expectTogether(c);
    expect(c[0].spin, 180);
  });

  testWidgets('the leader can go while it is touched or spinning', (
    tester,
  ) async {
    await tester.pumpWidget(
      _Row(
        cards: [
          for (final (i, x) in c.indexed)
            _card(x, key: ValueKey(i), spin: const SpinConfig()),
        ],
      ),
    );
    final row = tester.state<_RowState>(find.byType(_Row));
    final all = row.cards;
    final touch = await tester.startGesture(_at(0));
    await _pumpFor(tester, 200);
    row.update(() => row.cards = all.sublist(1));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await touch.up();
    for (final x in c.skip(1)) {
      expect(x.tilt, Offset.zero);
      expect(x.presence, 0);
    }

    row.update(() => row.cards = all);
    await tester.pumpAndSettle();
    c[2].spinBy(720);
    await _pumpFor(tester, 250);
    expect(c[0].spin % 180, isNot(0));
    row.update(() => row.cards = all.sublist(0, 2));
    await tester.pumpAndSettle();
    expect(c[0].spin % 180, 0);
    expect(c[0].spin, c[1].spin);

    // All gone, and back again.
    row.update(() => row.cards = []);
    await tester.pumpAndSettle();
    c[0].spinTo(0);
    row.update(() => row.cards = [_card(c[0])]);
    await tester.pumpAndSettle();
    expect(c[0].spin, 0);
  });

  testWidgets('a card can opt out', (tester) async {
    await tester.pumpWidget(
      _Row(
        cards: [
          _card(c[0]),
          TiltShineGroup.exclude(child: _card(c[1])),
        ],
      ),
    );
    c[0].setTilt(const Offset(0.5, 0), animate: false);
    await tester.pump();
    expect(c[1].tilt, Offset.zero);
    c[1].spinTo(180, animate: false);
    await tester.pump();
    expect(c[0].spin, 0);
  });

  testWidgets('tilt and spin are linked separately', (tester) async {
    await tester.pumpWidget(
      _Row(cards: [for (final x in c) _card(x)], syncTilt: false),
    );
    final touch = await tester.startGesture(_at(0));
    await _pumpFor(tester, 200);
    expect(c[1].tilt, Offset.zero);
    expect(c[1].presence, 0);
    c[0].flip();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();
    expect(c[1].spin, 180);
    await touch.up();
    await tester.pumpAndSettle();

    // Turned on while running.
    final row = tester.state<_RowState>(find.byType(_Row));
    row.update(() => row.syncTilt = true);
    await tester.pumpAndSettle();
    c[2].setTilt(const Offset(0, 0.5));
    await tester.pumpAndSettle();
    expect(c[0].tilt, const Offset(0, 0.5));
    row.update(() => row.syncTilt = false);
    c[2].reset();
    await tester.pumpAndSettle();
    expect(c[0].tilt, const Offset(0, 0.5));
  });

  testWidgets('without the spin, each card turns alone', (tester) async {
    await tester.pumpWidget(
      _Row(
        cards: [for (final x in c) _card(x, spin: const SpinConfig())],
        syncSpin: false,
      ),
    );
    await tester.dragFrom(_at(0), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(c[0].spin % 180, 0);
    expect(c[1].spin, 0);
    c[1].flip();
    c[0].setTilt(const Offset(0.5, 0));
    await tester.pumpAndSettle();
    expect(c[1].spin, 180);
    expect(c[1].tilt, const Offset(0.5, 0));
  });

  testWidgets('hovering one card while another flips stops nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    c[1].flip();
    await _pumpFor(tester, 200);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: _at(0));
    await mouse.moveTo(_at(0, 89));
    await _pumpFor(tester, 1000);
    for (final x in c) {
      expect(x.spin, 180);
      expect(x.tilt.dx, closeTo(0.78, 1e-6));
    }
  });

  testWidgets('two fingers: the first leads, the second card is its own', (
    tester,
  ) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    final one = await tester.startGesture(_at(0, 90), pointer: 1);
    await _pumpFor(tester, 200);
    final two = await tester.startGesture(_at(1, 10), pointer: 2);
    await _pumpFor(tester, 200);
    expect(c[0].tilt.dx, closeTo(0.8, 1e-6));
    expect(c[1].tilt.dx, closeTo(-0.8, 1e-6));
    expect(c[2].tilt.dx, closeTo(0.8, 1e-6));
    await two.up();
    await _pumpFor(tester, 500);
    expect(c[1].tilt.dx, closeTo(0.8, 1e-6), reason: 'joins in again');
    expect(c[1].presence, 1);
    await one.up();
    await tester.pumpAndSettle();
    for (final x in c) {
      expect(x.tilt, Offset.zero);
      expect(x.presence, 0);
    }
  });

  testWidgets('sensors do not take a card from under a finger', (tester) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    final touch = await tester.startGesture(_at(0));
    await _pumpFor(tester, 200);
    c[1].setTilt(
      const Offset(-1, 0),
      animate: false,
      source: TiltSource.sensor,
    );
    await tester.pump();
    _expectTogether(c);
    expect(c[1].tilt.dx, closeTo(0.8, 1e-6));
    await touch.up();
    await tester.pumpAndSettle();
    c[1].setTilt(
      const Offset(-1, 0),
      animate: false,
      source: TiltSource.sensor,
    );
    await tester.pumpAndSettle();
    expect(c[0].tilt.dx, -1);
  });

  group('animations', () {
    testWidgets('pause on all cards while one is touched, without a jump', (
      tester,
    ) async {
      await tester.pumpWidget(
        _Row(
          cards: [
            _card(c[0], animation: const TiltAnimation.orbit()),
            _card(
              c[1],
              animation: const TiltAnimation.sway(
                duration: Duration(milliseconds: 1700),
              ),
            ),
            _card(c[2]),
          ],
        ),
      );
      await _pumpFor(tester, 2000);
      expect(c[2].frame.tilt, Offset.zero, reason: 'not mirrored');
      final touch = await tester.startGesture(_at(2, 50));
      final last = [for (final x in c) x.frame.tilt];
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        for (final (i, x) in c.indexed) {
          expect((x.frame.tilt - last[i]).distance, lessThan(0.12));
          last[i] = x.frame.tilt;
        }
      }
      for (final x in c) {
        expect(x.frame.tilt.distance, closeTo(0, 1e-6));
      }
      await touch.up();
      await _pumpFor(tester, 2500);
      expect(c[0].frame.tilt.distance, closeTo(0.6, 0.02));
      expect(c[2].frame.tilt, Offset.zero);
    });

    testWidgets('one that turned its card is brought back in line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _Row(
          cards: [
            _card(c[0], animation: const TiltAnimation.showcase()),
            _card(c[1]),
            _card(c[2]),
          ],
        ),
      );
      while (c[0].frame.spin < 120) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Touching another card takes it back to the side they show.
      final touch = await tester.startGesture(_at(1, 50));
      await _pumpFor(tester, 800);
      expect(c[0].frame.spin % 360, closeTo(0, 1e-6));
      expect(c[1].spin, 0);
      await touch.up();
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('play on one card does not disturb the others', (tester) async {
      await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
      c[0].reset();
      await tester.pumpAndSettle();
      var done = false;
      final played = c[0]
          .play(const TiltAnimation.orbit(duration: Duration(seconds: 1)))
          .then((_) => done = true);
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(c[1].frame.tilt.distance, lessThan(1e-9));
      }
      await played;
      expect(done, isTrue);
      await tester.pumpAndSettle();
      expect(c[0].tilt.distance, closeTo(0, 1e-6));
    });
  });

  testWidgets('reduced motion: programmatic changes are still shared', (
    tester,
  ) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    final row = tester.state<_RowState>(find.byType(_Row));
    row.update(() => row.reduceMotion = true);
    await tester.pump();
    final touch = await tester.startGesture(_at(0));
    await _pumpFor(tester, 200);
    for (final x in c) {
      expect(x.tilt, Offset.zero);
    }
    await touch.up();
    c[0].spinTo(180, animate: false);
    await tester.pump();
    expect(c[2].spin, 180);
  });

  testWidgets('swapping a controller keeps the card with the group', (
    tester,
  ) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    c[0].setTilt(const Offset(0.5, 0), animate: false);
    await tester.pump();
    final other = TiltShineController();
    final row = tester.state<_RowState>(find.byType(_Row));
    row.update(() => row.cards = [_card(other), _card(c[1]), _card(c[2])]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(other.tilt, const Offset(0.5, 0));
    expect(c[1].tilt, const Offset(0.5, 0));
  });

  testWidgets('listeners that rebuild everything are fine', (tester) async {
    await tester.pumpWidget(_Row(cards: [for (final x in c) _card(x)]));
    final row = tester.state<_RowState>(find.byType(_Row));
    for (final x in c) {
      x.addListener(() => row.update(() {}));
    }
    final random = math.Random(3);
    for (var i = 0; i < 60; i++) {
      final x = c[random.nextInt(3)];
      switch (random.nextInt(6)) {
        case 0:
          x.flip();
        case 1:
          x.setTilt(Offset(random.nextDouble(), 0));
        case 2:
          x.freeze();
        case 3:
          x.unfreeze();
        case 4:
          x.reset();
        case 5:
          final touch = await tester.startGesture(_at(random.nextInt(3)));
          await _pumpFor(tester, 50);
          await touch.up();
      }
      await _pumpFor(tester, random.nextInt(300));
      expect(tester.takeException(), isNull);
    }
    for (final x in c) {
      x.unfreeze();
    }
    c[0].reset();
    c[0].showFront();
    await tester.pumpAndSettle();
    _expectTogether(c);
    expect(c[0].tilt, Offset.zero);
  });
}
