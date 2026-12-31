import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

Widget _app(
  Widget child, {
  bool reduceMotion = false,
  TextDirection textDirection = TextDirection.ltr,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduceMotion),
  child: Directionality(
    textDirection: textDirection,
    child: Center(child: child),
  ),
);

/// The carousel fills the 800 pixel wide screen; its middle is at (400, 300).
const _middle = Offset(400, 300);

Widget _carousel({
  CardCarouselController? controller,
  int itemCount = 7,
  int initialIndex = 0,
  bool loop = false,
  int sideCards = 2,
  CarouselLayout layout = CarouselLayout.ring,
  ValueChanged<int>? onChanged,
  IndexedWidgetBuilder? itemBuilder,
  FocusNode? focusNode,
  bool focusable = true,
}) => CardCarousel(
  controller: controller,
  itemCount: itemCount,
  initialIndex: initialIndex,
  loop: loop,
  sideCards: sideCards,
  layout: layout,
  cardSize: const Size(160, 220),
  onChanged: onChanged,
  focusNode: focusNode,
  focusable: focusable,
  itemBuilder: itemBuilder ?? (context, i) => TiltShineCard(child: _face(i)),
);

Widget _face(int i) => ColoredBox(
  color: Colors.primaries[i % Colors.primaries.length],
  child: Text('card $i'),
);

Set<int> _built(WidgetTester tester) => {
  for (final text in tester.widgetList<Text>(
    find.textContaining('card ', skipOffstage: false),
  ))
    int.parse(text.data!.substring(5)),
};

double _x(WidgetTester tester, int i) =>
    tester.getCenter(find.text('card $i')).dx;

void main() {
  late CardCarouselController controller;
  setUp(() => controller = CardCarouselController());

  testWidgets('builds only the cards that show, in their places', (
    tester,
  ) async {
    final asked = <int>{};
    await tester.pumpWidget(
      _app(
        _carousel(
          controller: controller,
          itemCount: 1000,
          initialIndex: 500,
          itemBuilder: (context, i) {
            asked.add(i);
            return _face(i);
          },
        ),
      ),
    );
    expect(asked, {498, 499, 500, 501, 502});
    expect(controller.index, 500);
    expect(controller.position, 500);
    expect(_x(tester, 499), lessThan(_x(tester, 500)));
    expect(_x(tester, 501), greaterThan(_x(tester, 500)));
    expect(tester.getSize(find.byType(CardCarousel)), const Size(800, 220));
  });

  testWidgets('takes the height of its cards if it is free', (tester) async {
    await tester.pumpWidget(
      _app(Column(mainAxisSize: MainAxisSize.min, children: [_carousel()])),
    );
    expect(tester.getSize(find.byType(CardCarousel)), const Size(800, 220));
    // And their width, if that is free too.
    await tester.pumpWidget(
      _app(Row(mainAxisSize: MainAxisSize.min, children: [_carousel()])),
    );
    expect(tester.getSize(find.byType(CardCarousel)).width, 160);
  });

  testWidgets('next, previous, animateTo and jumpTo', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      _app(_carousel(controller: controller, onChanged: changes.add)),
    );
    controller.previous();
    await tester.pumpAndSettle();
    expect(controller.index, 0, reason: 'it is at the start');
    controller.next();
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    // Two at once add up.
    controller
      ..next()
      ..next();
    await tester.pumpAndSettle();
    expect(controller.index, 3);
    var arrived = false;
    unawaited(controller.animateTo(6).then((_) => arrived = true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(arrived, isFalse);
    expect(controller.position, inExclusiveRange(3, 6));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(arrived, isTrue);
    controller.next();
    await tester.pumpAndSettle();
    expect(controller.index, 6, reason: 'it is at the end');
    controller.jumpTo(1);
    expect(controller.index, 1);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    controller.jumpTo(99);
    expect(controller.index, 6);
    expect(changes, [1, 2, 3, 4, 5, 6, 1, 6]);
  });

  testWidgets('animateTo completes when something else takes over', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_carousel(controller: controller)));
    var done = 0;
    unawaited(controller.animateTo(5).then((_) => done++));
    await tester.pump(const Duration(milliseconds: 50));
    unawaited(controller.animateTo(2).then((_) => done++));
    await tester.pump(const Duration(milliseconds: 50));
    expect(done, 1);
    final touch = await tester.startGesture(_middle);
    await touch.moveBy(const Offset(-30, 0));
    await tester.pump(const Duration(milliseconds: 50));
    expect(done, 2);
    await touch.up();
    await tester.pumpAndSettle();
    unawaited(controller.animateTo(6).then((_) => done++));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(done, 3);
    // Detached, it does nothing.
    expect(controller.index, isNull);
    controller.next();
    await controller.animateTo(2);
  });

  testWidgets('a slow drag settles on the nearest card, a flick turns one', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_carousel(controller: controller, initialIndex: 3)),
    );
    await tester.timedDragFrom(
      _middle,
      const Offset(-50, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(controller.position, 3);
    await tester.timedDragFrom(
      _middle,
      const Offset(-120, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(controller.position, 4);
    await tester.flingFrom(_middle, const Offset(60, 0), 500);
    await tester.pumpAndSettle();
    expect(controller.position, 3);
    await tester.flingFrom(_middle, const Offset(200, 0), 4000);
    await tester.pumpAndSettle();
    expect(controller.position, lessThan(2), reason: 'momentum');
  });

  testWidgets('the ends give way a little and spring back', (tester) async {
    await tester.pumpWidget(_app(_carousel(controller: controller)));
    final touch = await tester.startGesture(_middle);
    await touch.moveBy(const Offset(30, 0));
    await touch.moveBy(const Offset(2000, 0));
    await tester.pump();
    expect(controller.position, inExclusiveRange(-0.34, -0.1));
    expect(controller.index, 0);
    await touch.up();
    await tester.pumpAndSettle();
    expect(controller.position, 0);
  });

  testWidgets('loops in both directions, the shorter way', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      _app(
        _carousel(
          controller: controller,
          itemCount: 5,
          loop: true,
          onChanged: changes.add,
        ),
      ),
    );
    expect(_built(tester), {0, 1, 2, 3, 4});
    expect(_x(tester, 4), lessThan(_x(tester, 0)));
    controller.previous();
    await tester.pumpAndSettle();
    expect(controller.index, 4);
    expect(controller.position, 4);
    unawaited(controller.animateTo(1));
    await tester.pumpAndSettle();
    expect(changes, [4, 0, 1]);
    for (var i = 0; i < 12; i++) {
      controller.next();
      await tester.pumpAndSettle();
    }
    expect(controller.index, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small loops never show a card twice', (tester) async {
    for (final count in [1, 2, 3, 4]) {
      final controller = CardCarouselController();
      await tester.pumpWidget(
        _app(
          CardCarousel(
            key: ValueKey(count),
            controller: controller,
            itemCount: count,
            loop: true,
            cardSize: const Size(100, 140),
            itemBuilder: (context, i) => _face(i),
          ),
        ),
      );
      controller.next();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        // Two with the same key would throw.
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(controller.index, count == 1 ? 0 : 1);
      controller.next();
      await tester.pumpAndSettle();
      // Two cards do not loop.
      expect(controller.index, count == 1 ? 0 : (count == 2 ? 1 : 2));
    }
  });

  testWidgets('cards are painted from the outside in', (tester) async {
    for (final layout in CarouselLayout.values) {
      await tester.pumpWidget(
        _app(
          _carousel(
            controller: controller,
            initialIndex: 3,
            layout: layout,
            itemBuilder: (context, i) => _face(i),
          ),
        ),
      );
      List<int> order() => [
        for (final text in tester.widgetList<Text>(
          find.textContaining('card '),
        ))
          int.parse(text.data!.substring(5)),
      ];
      controller.jumpTo(3);
      await tester.pump();
      expect(order(), [1, 5, 2, 4, 3]);
      final touch = await tester.startGesture(_middle);
      await touch.moveBy(const Offset(-20, 0));
      await touch.moveBy(const Offset(-75, 0));
      await tester.pump();
      expect(controller.index, 4);
      expect(order().last, 4);
      expect(order()[order().length - 2], 3);
      await touch.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('turning it does not rebuild the cards; the parent does', (
    tester,
  ) async {
    var builds = 0;
    Widget build() => _app(
      _carousel(
        controller: controller,
        itemBuilder: (context, i) {
          builds++;
          return _face(i);
        },
      ),
    );
    await tester.pumpWidget(build());
    expect(builds, 3);
    controller.next();
    await tester.pumpAndSettle();
    expect(builds, 4, reason: 'only the one that came into view');
    await tester.pumpWidget(build());
    expect(builds, 8);
  });

  testWidgets('tapping a side card brings it to the front', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        _carousel(
          controller: controller,
          itemBuilder: (context, i) => TiltShineCard(
            child: GestureDetector(onTap: () => taps++, child: _face(i)),
          ),
        ),
      ),
    );
    await tester.tapAt(Offset(_x(tester, 1), 300));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(taps, 0);
    await tester.tapAt(_middle);
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(taps, 1);
  });

  testWidgets('the front card tilts under the finger that turns it', (
    tester,
  ) async {
    final cards = List.generate(7, (_) => TiltShineController());
    await tester.pumpWidget(
      _app(
        _carousel(
          controller: controller,
          initialIndex: 3,
          itemBuilder: (context, i) =>
              TiltShineCard(controller: cards[i], child: _face(i)),
        ),
      ),
    );
    final touch = await tester.startGesture(_middle + const Offset(40, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(cards[3].tilt.dx, closeTo(0.5, 0.05));
    await touch.moveBy(const Offset(-30, 0));
    await touch.moveBy(const Offset(-90, 0));
    await tester.pump();
    expect(controller.position, greaterThan(3.4));
    await touch.up();
    await tester.pumpAndSettle();
    expect(controller.position, 4);
    expect(cards[3].tilt, Offset.zero);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset(_x(tester, 5), 300));
    await mouse.moveTo(Offset(_x(tester, 5) + 5, 310));
    await tester.pumpAndSettle();
    expect(cards[5].presence, 0, reason: 'side cards do not react');
  });

  testWidgets('a drag that starts on a card with a spin turns the card', (
    tester,
  ) async {
    // Documented: such a card keeps sideways drags for itself.
    final card = TiltShineController();
    await tester.pumpWidget(
      _app(
        _carousel(
          controller: controller,
          itemBuilder: (context, i) => TiltShineCard(
            controller: i == 0 ? card : null,
            spin: const SpinConfig(),
            child: _face(i),
          ),
        ),
      ),
    );
    await tester.timedDragFrom(
      _middle,
      const Offset(-120, 0),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(controller.position, 0);
    expect(card.spin % 180, 0);
    // Beside it, the carousel turns.
    await tester.timedDragFrom(
      Offset(_x(tester, 1), 300),
      const Offset(-120, 0),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(controller.position, 1);
  });

  testWidgets('a card taken away while its finger is down', (tester) async {
    await tester.pumpWidget(
      _app(_carousel(controller: controller, sideCards: 1)),
    );
    final touch = await tester.startGesture(_middle);
    await touch.moveBy(const Offset(-30, 0));
    for (var i = 0; i < 12; i++) {
      await touch.moveBy(const Offset(-60, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_built(tester), isNot(contains(0)));
    await touch.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrow, Home and End keys', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(_carousel(controller: controller, focusNode: node)),
    );
    node.requestFocus();
    await tester.pump();
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.arrowRight);
    expect(controller.index, 1);
    await press(LogicalKeyboardKey.end);
    expect(controller.index, 6);
    await press(LogicalKeyboardKey.arrowLeft);
    expect(controller.index, 5);
    await press(LogicalKeyboardKey.home);
    expect(controller.index, 0);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown), isFalse);
  });

  testWidgets('arrow keys go on working from a focused card', (tester) async {
    await tester.pumpWidget(
      _app(
        _carousel(
          controller: controller,
          itemBuilder: (context, i) => TiltShineCard(
            focusable: true,
            autofocus: i == 0,
            child: _face(i),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 1; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(controller.index, i);
    }
  });

  testWidgets('from right to left', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        _carousel(controller: controller, focusNode: node),
        textDirection: TextDirection.rtl,
      ),
    );
    expect(_x(tester, 1), lessThan(_x(tester, 0)));
    await tester.timedDragFrom(
      _middle,
      const Offset(120, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(controller.index, 2);
  });

  testWidgets('a horizontal wheel turns it, a vertical one does not', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_carousel(controller: controller, initialIndex: 2)),
    );
    final pointer = TestPointer(1, PointerDeviceKind.mouse)..hover(_middle);
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
    await tester.pump();
    expect(controller.position, 2);
    for (var i = 0; i < 5; i++) {
      await tester.sendEventToBinding(pointer.scroll(const Offset(25, 3)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.position, inExclusiveRange(2.5, 3.2));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(controller.position, 3);
    // The timer must not outlive the carousel.
    await tester.sendEventToBinding(pointer.scroll(const Offset(25, 0)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a trackpad drags it', (tester) async {
    await tester.pumpWidget(_app(_carousel(controller: controller)));
    final trackpad = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await trackpad.panZoomStart(_middle);
    await trackpad.panZoomUpdate(_middle, pan: const Offset(-40, 0));
    await trackpad.panZoomUpdate(_middle, pan: const Offset(-160, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await trackpad.panZoomEnd();
    await tester.pumpAndSettle();
    expect(controller.index, 1);
  });

  testWidgets('reduced motion: follows the finger, but does not glide', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_carousel(controller: controller), reduceMotion: true),
    );
    controller.next();
    expect(controller.position, 1);
    final touch = await tester.startGesture(_middle);
    await touch.moveBy(const Offset(-20, 0));
    await touch.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(controller.position, greaterThan(1.2));
    await touch.moveBy(const Offset(-60, 0));
    await touch.up();
    expect(controller.position, 2);
  });

  testWidgets('screen readers get the front card and its number', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _carousel(
          controller: controller,
          itemCount: 5,
          itemBuilder: (context, i) => _face(i),
        ),
      ),
    );
    SemanticsNode node() =>
        tester.semantics.find(find.bySemanticsLabel('card 0')).parent!;
    expect(find.semantics.byLabel('card 0'), findsOne);
    expect(find.semantics.byLabel('card 1'), findsNothing);
    var data = node().getSemanticsData();
    expect(data.value, '1 of 5');
    expect(data.increasedValue, '2 of 5');
    expect(data.hasAction(SemanticsAction.increase), isTrue);
    expect(data.hasAction(SemanticsAction.decrease), isFalse);
    node().owner!.performAction(node().id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(find.semantics.byLabel('card 0'), findsNothing);
    data = tester.semantics
        .find(find.bySemanticsLabel('card 1'))
        .parent!
        .getSemanticsData();
    expect(data.value, '2 of 5');
    expect(data.hasAction(SemanticsAction.decrease), isTrue);
    handle.dispose();
  });

  testWidgets('cards may come and go', (tester) async {
    final changes = <int>[];
    var count = 0;
    late StateSetter rebuild;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return _app(
            _carousel(
              controller: controller,
              itemCount: count,
              // As an app would, that shows the index elsewhere.
              onChanged: (i) => setState(() => changes.add(i)),
            ),
          );
        },
      ),
    );
    expect(controller.index, isNull);
    controller.next();
    await tester.drag(find.byType(CardCarousel), const Offset(-200, 0));
    await tester.pumpAndSettle();
    rebuild(() => count = 6);
    await tester.pumpAndSettle();
    expect(controller.index, 0);
    controller.jumpTo(5);
    await tester.pump();
    unawaited(controller.animateTo(3));
    await tester.pump();
    rebuild(() => count = 2);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(controller.index, 1);
    expect(changes.last, 1);
    await tester.pumpAndSettle();
    rebuild(() => count = 0);
    await tester.pumpAndSettle();
    expect(controller.index, isNull);
  });

  testWidgets('swapping the controller', (tester) async {
    await tester.pumpWidget(_app(_carousel(controller: controller)));
    final other = CardCarouselController();
    await tester.pumpWidget(_app(_carousel(controller: other)));
    expect(controller.index, isNull);
    other.next();
    await tester.pumpAndSettle();
    expect(other.index, 1);
  });

  testWidgets('works with a group: cards that come in join it', (tester) async {
    final cards = List.generate(7, (_) => TiltShineController());
    await tester.pumpWidget(
      _app(
        TiltShineGroup(
          child: _carousel(
            controller: controller,
            itemBuilder: (context, i) =>
                TiltShineCard(controller: cards[i], child: _face(i)),
          ),
        ),
      ),
    );
    cards[0].flip();
    await tester.pumpAndSettle();
    unawaited(controller.animateTo(6));
    await tester.pumpAndSettle();
    expect(cards[6].spin, 180);
    expect(tester.takeException(), isNull);
  });
}
