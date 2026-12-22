import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Widget _app(Widget card) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 200, height: 300, child: card)),
  ),
);

const _front = ColoredBox(
  color: Colors.teal,
  child: Center(child: Text('FRONT')),
);
const _back = ColoredBox(
  color: Colors.black,
  child: Center(child: Text('BACK')),
);

/// A vertical list with a 200x300 card among plain items.
Widget _list(TiltShineCard card, {ScrollController? scroll}) => MaterialApp(
  home: Scaffold(
    body: ListView(
      controller: scroll,
      children: [
        const SizedBox(height: 100),
        Center(child: SizedBox(width: 200, height: 300, child: card)),
        for (var i = 0; i < 10; i++) const SizedBox(height: 200),
      ],
    ),
  ),
);

void main() {
  testWidgets('a second finger does not move the card', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(TiltShineCard(key: _cardKey, controller: controller, child: _front)),
    );
    final rect = tester.getRect(find.byKey(_cardKey));

    final first = await tester.startGesture(
      rect.topRight + const Offset(-2, 2),
    );
    await tester.pumpAndSettle();
    final tilted = controller.tilt;
    expect(tilted.dx, greaterThan(0.9));

    final second = await tester.startGesture(
      rect.bottomLeft + const Offset(2, -2),
      pointer: 7,
    );
    await second.moveBy(const Offset(10, -10));
    await tester.pumpAndSettle();
    expect(controller.tilt, tilted);

    await second.up();
    await tester.pumpAndSettle();
    expect(controller.tilt, tilted);
    expect(controller.presence, 1);

    await first.up();
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);
  });

  testWidgets('taps reach the visible face only', (tester) async {
    var front = 0, back = 0;
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          back: GestureDetector(
            onTap: () => back++,
            child: const ColoredBox(color: Colors.black),
          ),
          child: GestureDetector(
            onTap: () => front++,
            child: const ColoredBox(color: Colors.teal),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_cardKey));
    expect((front, back), (1, 0));

    controller.flip();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_cardKey));
    expect((front, back), (1, 1));
  });

  testWidgets('Tab skips widgets on the hidden face', (tester) async {
    final frontNode = FocusNode(debugLabel: 'front');
    final backNode = FocusNode(debugLabel: 'back');
    addTearDown(frontNode.dispose);
    addTearDown(backNode.dispose);
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          back: Focus(focusNode: backNode, child: _back),
          child: Focus(focusNode: frontNode, child: _front),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(frontNode.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(backNode.hasFocus, isFalse);

    controller.flip();
    await tester.pumpAndSettle();
    // The front lost focus when it was hidden.
    expect(frontNode.hasFocus, isFalse);
    backNode.requestFocus();
    await tester.pump();
    expect(backNode.hasFocus, isTrue);
    frontNode.requestFocus();
    await tester.pump();
    expect(frontNode.hasFocus, isFalse);
  });

  group('trackpad', () {
    testWidgets('a horizontal two-finger swipe spins the card', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            spin: const SpinConfig(),
            back: _back,
            child: _front,
          ),
        ),
      );
      final center = tester.getCenter(find.byKey(_cardKey));
      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      await gesture.panZoomStart(center);
      for (var i = 1; i <= 10; i++) {
        await gesture.panZoomUpdate(center, pan: Offset(-20.0 * i, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(controller.spin, greaterThan(90));
      await gesture.panZoomEnd();
      await tester.pumpAndSettle();
      expect(controller.spin, 180);
      expect(controller.showsBack, isTrue);
    });

    testWidgets('a vertical two-finger swipe scrolls the list instead', (
      tester,
    ) async {
      final controller = TiltShineController();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _list(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            spin: const SpinConfig(),
            back: _back,
            child: _front,
          ),
          scroll: scroll,
        ),
      );
      final center = tester.getCenter(find.byKey(_cardKey));
      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      await gesture.panZoomStart(center);
      for (var i = 1; i <= 10; i++) {
        await gesture.panZoomUpdate(center, pan: Offset(2.0 * i, -15.0 * i));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.panZoomEnd();
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(100));
      expect(controller.spin, 0);
    });
  });

  group('when a list scrolls under the finger', () {
    testWidgets('the card stops tilting', (tester) async {
      final controller = TiltShineController();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _list(
          TiltShineCard(key: _cardKey, controller: controller, child: _front),
          scroll: scroll,
        ),
      );
      final rect = tester.getRect(find.byKey(_cardKey));
      final gesture = await tester.startGesture(
        rect.topRight + const Offset(-10, 40),
      );
      await tester.pumpAndSettle();
      expect(controller.tilt.dx, greaterThan(0.5));
      expect(controller.presence, 1);

      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -12));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(50));
      // The finger is still down, but it belongs to the list now.
      expect(controller.tilt, Offset.zero);
      expect(controller.presence, 0);

      await gesture.moveBy(const Offset(-40, -10));
      await tester.pumpAndSettle();
      expect(controller.tilt, Offset.zero);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.tilt, Offset.zero);
    });

    testWidgets('an outer list counts too', (tester) async {
      final controller = TiltShineController();
      final outer = ScrollController();
      addTearDown(outer.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              controller: outer,
              children: [
                SizedBox(
                  height: 300,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      SizedBox(
                        width: 200,
                        child: TiltShineCard(
                          key: _cardKey,
                          controller: controller,
                          child: _front,
                        ),
                      ),
                      for (var i = 0; i < 5; i++) const SizedBox(width: 200),
                    ],
                  ),
                ),
                for (var i = 0; i < 10; i++) const SizedBox(height: 200),
              ],
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byKey(_cardKey));
      final gesture = await tester.startGesture(
        rect.topRight + const Offset(-10, 40),
      );
      await tester.pumpAndSettle();
      expect(controller.presence, 1);

      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -12));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(outer.offset, greaterThan(50));
      expect(controller.tilt, Offset.zero);
      expect(controller.presence, 0);
      await gesture.up();
    });

    testWidgets('a tap without scrolling tilts as before', (tester) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _list(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            tilt: const TiltConfig(resetOnRelease: false),
            child: _front,
          ),
        ),
      );
      final rect = tester.getRect(find.byKey(_cardKey));
      await tester.tapAt(rect.topRight + const Offset(-10, 40));
      await tester.pumpAndSettle();
      expect(controller.tilt.dx, greaterThan(0.5));
    });
  });

  group('semantics', () {
    CustomSemanticsAction flip([String label = 'Flip card']) =>
        CustomSemanticsAction(label: label);

    List<int> actions(WidgetTester tester) =>
        tester
            .getSemantics(find.byKey(_cardKey))
            .getSemanticsData()
            .customSemanticsActionIds ??
        const [];

    void perform(WidgetTester tester, CustomSemanticsAction action) {
      final node = tester.getSemantics(find.byKey(_cardKey));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(action),
      );
    }

    testWidgets('a card with a back offers a flip action', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TiltShineController();
      await tester.pumpWidget(
        _app(
          TiltShineCard(
            key: _cardKey,
            controller: controller,
            back: _back,
            child: _front,
          ),
        ),
      );
      expect(actions(tester), [CustomSemanticsAction.getIdentifier(flip())]);
      // Only the visible face is in the semantics tree.
      expect(find.bySemanticsLabel('FRONT'), findsOneWidget);
      expect(find.bySemanticsLabel('BACK'), findsNothing);

      perform(tester, flip());
      await tester.pumpAndSettle();
      expect(controller.spin, 180);
      expect(find.bySemanticsLabel('FRONT'), findsNothing);
      expect(find.bySemanticsLabel('BACK'), findsOneWidget);

      perform(tester, flip());
      await tester.pumpAndSettle();
      expect(controller.spin, 360);
      handle.dispose();
    });

    testWidgets('no flip action without a back', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(const TiltShineCard(key: _cardKey, child: _front)),
      );
      expect(actions(tester), isEmpty);
      handle.dispose();
    });

    testWidgets('label and action label can be set', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            key: _cardKey,
            semanticLabel: 'Membership card',
            flipActionLabel: 'Karte umdrehen',
            back: _back,
            child: _front,
          ),
        ),
      );
      final data = tester.getSemantics(find.byKey(_cardKey)).getSemanticsData();
      // The label comes first, then the text of the visible face.
      expect(data.label, 'Membership card\nFRONT');
      expect(actions(tester), [
        CustomSemanticsAction.getIdentifier(flip('Karte umdrehen')),
      ]);
      handle.dispose();
    });
  });

  group('keyboard', () {
    Future<FocusNode> pumpCard(
      WidgetTester tester,
      TiltShineController controller, {
      bool focusable = true,
      Widget? back = _back,
      bool reduceMotion = false,
    }) async {
      final node = FocusNode(debugLabel: 'card');
      addTearDown(node.dispose);
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: _app(
            TiltShineCard(
              key: _cardKey,
              controller: controller,
              focusable: focusable,
              focusNode: node,
              back: back,
              child: _front,
            ),
          ),
        ),
      );
      return node;
    }

    testWidgets('cards are not focusable by default', (tester) async {
      final controller = TiltShineController();
      final node = await pumpCard(tester, controller, focusable: false);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(node.hasFocus, isFalse);
      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.spin, 0);
    });

    testWidgets('Tab focuses the card, Enter and Space flip it', (
      tester,
    ) async {
      final controller = TiltShineController();
      final node = await pumpCard(tester, controller);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(node.hasFocus, isTrue);
      // Focus lifts the card like a hover.
      expect(controller.presence, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.spin, 180);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(controller.spin, 360);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pumpAndSettle();
      expect(controller.spin, 540);

      node.unfocus();
      await tester.pumpAndSettle();
      expect(controller.presence, 0);
    });

    testWidgets('keys are ignored without a back', (tester) async {
      final controller = TiltShineController();
      final node = await pumpCard(tester, controller, back: null);
      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(controller.spin, 0);
    });

    testWidgets('with reduce motion the flip is instant', (tester) async {
      final controller = TiltShineController();
      final node = await pumpCard(tester, controller, reduceMotion: true);
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(controller.spin, 180);
    });

    testWidgets('autofocus', (tester) async {
      await tester.pumpWidget(
        _app(
          const TiltShineCard(
            key: _cardKey,
            focusable: true,
            autofocus: true,
            back: _back,
            child: _front,
          ),
        ),
      );
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus!;
      expect(
        find.ancestor(
          of: find.byWidgetPredicate(
            (w) => w is Focus && w.focusNode == null && w.autofocus,
          ),
          matching: find.byKey(_cardKey),
        ),
        findsOneWidget,
      );
      expect(focus.context, isNotNull);
      expect(
        find
            .ancestor(
              of: find.byElementPredicate((e) => e == focus.context),
              matching: find.byKey(_cardKey),
            )
            .evaluate()
            .isNotEmpty,
        isTrue,
      );
    });
  });
}
