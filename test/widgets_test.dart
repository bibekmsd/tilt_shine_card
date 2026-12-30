import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Center(child: child),
  ),
);

void main() {
  group('TiltLenticular', () {
    Future<void> pump(
      WidgetTester tester,
      TiltShineController controller,
      ValueChanged<String> onTap,
    ) => tester.pumpWidget(
      _app(
        SizedBox(
          width: 200,
          height: 200,
          child: TiltShineCard(
            controller: controller,
            // Taps must not tilt it.
            tilt: const TiltConfig(enableTouch: false),
            child: TiltLenticular(
              children: [
                for (final name in const ['a', 'b', 'c'])
                  GestureDetector(
                    onTap: () => onTap(name),
                    child: ColoredBox(color: Colors.indigo, child: Text(name)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    testWidgets('shows, and gives taps to, the picture for the angle', (
      tester,
    ) async {
      final controller = TiltShineController();
      final taps = <String>[];
      await pump(tester, controller, taps.add);
      for (final x in [-1.0, 0.0, 1.0]) {
        controller.setTilt(Offset(x, 0), animate: false);
        await tester.pump();
        await tester.tapAt(tester.getCenter(find.byType(TiltShineCard)));
      }
      expect(taps, ['a', 'b', 'c']);
    });

    testWidgets('mixes two pictures halfway', (tester) async {
      final controller = TiltShineController();
      await pump(tester, controller, (_) {});
      controller.setTilt(const Offset(-0.5, 0), animate: false);
      await tester.pump();
      final clips = tester
          .widgetList<ClipPath>(
            find.descendant(
              of: find.byType(TiltLenticular),
              matching: find.byType(ClipPath, skipOffstage: false),
            ),
          )
          .where((c) => c.clipper != null);
      expect(clips, hasLength(1));
      final path = clips.single.clipper!.getClip(const Size(200, 200));
      // Half of each 5 px lens.
      expect(path.contains(const Offset(1, 100)), isTrue);
      expect(path.contains(const Offset(4, 100)), isFalse);
      expect(path.contains(const Offset(101, 100)), isTrue);
    });
  });

  group('CardReveal', () {
    // Both faces stay in the tree, so ask the card which one shows.
    late TiltShineController shown;
    Widget reveal({
      CardRevealController? controller,
      VoidCallback? onRevealed,
      Duration? after,
      VoidCallback? onPrizeTap,
    }) => SizedBox(
      width: 200,
      height: 280,
      child: CardReveal(
        controller: controller,
        onRevealed: onRevealed,
        autoRevealAfter: after,
        builder: (context, card) {
          shown = card;
          return TiltShineCard(
            controller: card,
            back: const Text('back'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onPrizeTap,
              child: const Text('prize'),
            ),
          );
        },
      ),
    );

    testWidgets('a tap turns it over, once', (tester) async {
      var revealed = 0, tapped = 0;
      await tester.pumpWidget(
        _app(reveal(onRevealed: () => revealed++, onPrizeTap: () => tapped++)),
      );
      expect(shown.showsBack, isTrue);
      await tester.tap(find.byType(CardReveal));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(revealed, 0);
      await tester.pumpAndSettle();
      expect(revealed, 1);
      expect(shown.showsBack, isFalse);
      // Now the card gets the taps.
      await tester.tap(find.byType(CardReveal));
      await tester.pumpAndSettle();
      expect(revealed, 1);
      expect(tapped, 1);
    });

    testWidgets('controller reveals and hides', (tester) async {
      final controller = CardRevealController();
      var notified = 0;
      controller.addListener(() => notified++);
      await tester.pumpWidget(_app(reveal(controller: controller)));
      final done = controller.reveal();
      expect(controller.isRevealed, isTrue);
      await tester.pumpAndSettle();
      await done;
      expect(shown.showsBack, isFalse);
      controller.hide();
      await tester.pumpAndSettle();
      expect(controller.isRevealed, isFalse);
      expect(shown.showsBack, isTrue);
      expect(notified, 2);
    });

    testWidgets('hiding it during the reveal leaves it hidden', (tester) async {
      final controller = CardRevealController();
      var revealed = 0;
      await tester.pumpWidget(
        _app(reveal(controller: controller, onRevealed: () => revealed++)),
      );
      final done = controller.reveal();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      controller.hide();
      await tester.pumpAndSettle();
      await done;
      expect(shown.showsBack, isTrue);
      expect(revealed, 0);
    });

    testWidgets('by itself, and at once with reduced motion', (tester) async {
      var revealed = 0;
      await tester.pumpWidget(
        _app(
          reveal(
            onRevealed: () => revealed++,
            after: const Duration(seconds: 1),
          ),
          reduceMotion: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1001));
      await tester.pump();
      expect(revealed, 1);
      expect(shown.showsBack, isFalse);
    });

    testWidgets('screen readers get a button and no spoiler', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(reveal()));
      expect(
        tester.getSemantics(find.byType(CardReveal)),
        matchesSemantics(
          label: 'Reveal card',
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(find.semantics.byLabel(RegExp('back|prize')), findsNothing);
      tester
          .renderObject(find.byType(CardReveal))
          .owner!
          .semanticsOwner!
          .performAction(
            tester.getSemantics(find.byType(CardReveal)).id,
            SemanticsAction.tap,
          );
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel(RegExp('prize')), findsOne);
      handle.dispose();
    });

    testWidgets('may be removed while it turns', (tester) async {
      await tester.pumpWidget(_app(reveal()));
      await tester.tap(find.byType(CardReveal));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('CardInspector', () {
    late TiltShineController card;
    Widget inspector({VoidCallback? onTapOutside, bool snapToFace = true}) =>
        CardInspector(
          onTapOutside: onTapOutside,
          snapToFace: snapToFace,
          builder: (context, controller) {
            card = controller;
            return SizedBox(
              width: 200,
              height: 280,
              child: TiltShineCard(
                controller: controller,
                back: const Text('back'),
                child: const Text('front'),
              ),
            );
          },
        );
    double zoom(WidgetTester tester) =>
        tester
            .getRect(
              find
                  .descendant(
                    of: find.byType(CardInspector),
                    matching: find.byType(TiltShineCard),
                  )
                  .first,
            )
            .width /
        200;

    testWidgets('drags turn both axes and settle on a face', (tester) async {
      await tester.pumpWidget(_app(inspector()));
      final touch = await tester.startGesture(const Offset(400, 300));
      await touch.moveBy(const Offset(-40, 0));
      await touch.moveBy(const Offset(-60, 80));
      await tester.pump();
      expect(card.spin, closeTo(50, 1e-6));
      expect(card.spinX, closeTo(40, 1e-6));
      await tester.pump(const Duration(milliseconds: 300));
      await touch.up();
      await tester.pumpAndSettle();
      expect(card.spin, 0);
      expect(card.spinX, 0);
    });

    testWidgets('stays at any angle without snapToFace', (tester) async {
      await tester.pumpWidget(_app(inspector(snapToFace: false)));
      final touch = await tester.startGesture(const Offset(400, 300));
      await touch.moveBy(const Offset(-40, 0));
      await touch.moveBy(const Offset(-60, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await touch.up();
      await tester.pumpAndSettle();
      expect(card.spin, closeTo(50, 1e-6));
    });

    testWidgets('pinch, wheel and double tap zoom within limits', (
      tester,
    ) async {
      await tester.pumpWidget(_app(inspector()));
      final a = await tester.startGesture(const Offset(380, 300));
      final b = await tester.startGesture(const Offset(420, 300), pointer: 99);
      await a.moveBy(const Offset(-40, 0));
      await b.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(zoom(tester), greaterThan(1.3));
      expect(card.spin, 0);
      await a.up();
      await b.up();
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.byType(CardInspector));
      Future<void> wheel(double dy) => tester.sendEventToBinding(
        PointerScrollEvent(position: center, scrollDelta: Offset(0, dy)),
      );
      await wheel(-10000);
      await tester.pump();
      expect(zoom(tester), closeTo(4, 1e-6));
      await wheel(10000);
      await tester.pump();
      expect(zoom(tester), closeTo(0.6, 1e-6));

      Future<void> doubleTap() async {
        await tester.tapAt(center);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(center);
        await tester.pumpAndSettle();
      }

      await doubleTap();
      expect(zoom(tester), closeTo(2, 1e-6));
      await doubleTap();
      expect(zoom(tester), closeTo(1, 1e-6));
    });

    testWidgets('opens over the screen; closes outside and with Escape', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      Future<void> open() async {
        showCardInspector(
          context,
          builder: (context, controller) => SizedBox(
            width: 200,
            height: 280,
            child: TiltShineCard(
              controller: controller,
              child: const Text('front'),
            ),
          ),
        ).ignore();
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.text('front'), findsOneWidget);
      // On the card: stays open.
      await tester.tapAt(const Offset(400, 300));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('front'), findsOneWidget);
      await tester.tapAt(const Offset(30, 30));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('front'), findsNothing);

      await open();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('front'), findsNothing);
    });
  });

  group('CardDeck', () {
    late CardDeckController deck;
    late List<int?> tops;
    late List<String> swiped;
    setUp(() {
      deck = CardDeckController();
      tops = [];
      swiped = [];
    });
    Widget build({int count = 5, bool loop = true, bool reduce = false}) =>
        _app(
          SizedBox(
            width: 500,
            height: 420,
            child: CardDeck(
              controller: deck,
              cardSize: const Size(200, 280),
              itemCount: count,
              loop: loop,
              onTopChanged: tops.add,
              onSwiped: (index, {required toRight}) =>
                  swiped.add('$index ${toRight ? 'right' : 'left'}'),
              itemBuilder: (context, index) =>
                  TiltShineCard(child: _Card(index)),
            ),
          ),
          reduceMotion: reduce,
        );

    testWidgets('a swipe sends the top card to the bottom', (tester) async {
      await tester.pumpWidget(build());
      expect(deck.topIndex, 0);
      await tester.drag(find.byType(CardDeck), const Offset(140, 10));
      await tester.pumpAndSettle();
      expect(deck.order, [1, 2, 3, 4, 0]);
      expect(tops, [1]);
      expect(swiped, ['0 right']);

      // Too short: it comes back.
      await tester.drag(find.byType(CardDeck), const Offset(-50, 0));
      await tester.pumpAndSettle();
      expect(deck.topIndex, 1);
      // Short, but flung.
      await tester.fling(find.byType(CardDeck), const Offset(-60, 0), 1500);
      await tester.pumpAndSettle();
      expect(deck.topIndex, 2);
      expect(swiped.last, '1 left');
    });

    testWidgets('next and previous, also in quick succession', (tester) async {
      await tester.pumpWidget(build());
      deck
        ..next()
        ..next()
        ..next();
      await tester.pump(const Duration(milliseconds: 50));
      deck.previous();
      await tester.pumpAndSettle();
      expect(deck.topIndex, 2);
      expect(tops, [1, 2, 3, 2]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without loop it runs out and can be refilled', (tester) async {
      await tester.pumpWidget(build(count: 2, loop: false));
      deck.next(toRight: true);
      await tester.pumpAndSettle();
      deck.next();
      await tester.pumpAndSettle();
      expect(tops, [1, null]);
      expect(find.byType(TiltShineCard), findsNothing);
      deck.next();
      await tester.pumpAndSettle();
      deck.previous();
      await tester.pumpAndSettle();
      expect(deck.topIndex, 1);
      deck.previous();
      deck.previous();
      await tester.pumpAndSettle();
      expect(deck.order, [0, 1]);
    });

    testWidgets('shuffling changes the order and keeps every card', (
      tester,
    ) async {
      await tester.pumpWidget(build());
      deck.shuffle(math.Random(1));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      expect(deck.order, isNot([0, 1, 2, 3, 4]));
      expect(deck.order.toSet(), {0, 1, 2, 3, 4});
    });

    testWidgets('a tap on a fanned card brings it to the top', (tester) async {
      await tester.pumpWidget(build());
      deck.fan();
      await tester.pumpAndSettle();
      expect(deck.isFanned, isTrue);
      final rects = [
        for (final i in [0, 1, 2, 3])
          tester.getRect(find.byKey(ValueKey('card $i'))),
      ];
      expect(rects[0].center.dx - rects[3].center.dx, greaterThan(100));
      // A point on the card itself, near its own top left corner.
      final card = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('card 3')),
      );
      await tester.tapAt(card.localToGlobal(const Offset(20, 40)));
      await tester.pumpAndSettle();
      expect(deck.isFanned, isFalse);
      expect(deck.topIndex, 3);
      expect(deck.order, [3, 0, 1, 2, 4]);
    });

    testWidgets('cards keep their state on the way down the deck', (
      tester,
    ) async {
      await tester.pumpWidget(build(count: 3));
      final before = {
        for (final i in [0, 1, 2])
          i: tester.state(find.byKey(ValueKey('card $i'), skipOffstage: false)),
      };
      deck.next();
      await tester.pumpAndSettle();
      for (final i in [0, 1, 2]) {
        expect(
          tester.state(find.byKey(ValueKey('card $i'), skipOffstage: false)),
          same(before[i]),
        );
      }
    });

    testWidgets('follows a changing number of cards', (tester) async {
      await tester.pumpWidget(build(count: 5));
      deck.next();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(build(count: 2));
      await tester.pumpAndSettle();
      expect(deck.order, [1, 0]);
      await tester.pumpWidget(build(count: 4));
      expect(deck.order, [1, 0, 2, 3]);
      await tester.pumpWidget(build(count: 0));
      deck
        ..next()
        ..previous()
        ..shuffle()
        ..fan()
        ..collapse();
      await tester.pumpAndSettle();
      expect(deck.topIndex, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion changes places at once', (tester) async {
      await tester.pumpWidget(build(reduce: true));
      deck.next();
      expect(deck.topIndex, 1);
      deck.shuffle(math.Random(2));
      deck.fan();
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('screen readers get the top card and an action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(build());
      expect(find.semantics.byLabel(RegExp('card 0')), findsOne);
      expect(find.semantics.byLabel(RegExp('card 1')), findsNothing);
      handle.dispose();
    });
  });
}

class _Card extends StatefulWidget {
  _Card(this.index) : super(key: ValueKey('card $index'));

  final int index;

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.primaries[widget.index],
    child: Center(child: Text('card ${widget.index}')),
  );
}
