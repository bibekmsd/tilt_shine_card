import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _view = Offset(400, 300); // The centre of the 800 x 600 test view.

void main() {
  late TiltShineController card;

  Widget face(
    BuildContext context,
    TiltShineController controller, [
    Size size = const Size(200, 280),
  ]) {
    card = controller;
    return SizedBox.fromSize(
      size: size,
      child: TiltShineCard(
        controller: controller,
        back: const Text('back'),
        child: const Text('front'),
      ),
    );
  }

  Widget app(Widget child, {bool reduceMotion = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: child,
    ),
  );

  /// Where the card is, without its own tilt and spin.
  Rect cardRect(WidgetTester tester) =>
      tester.getRect(find.byType(TiltShineCard));

  /// Drags with two fingers, in steps so small that they hardly change the
  /// zoom while only one of the two has moved.
  Future<void> pan(WidgetTester tester, Offset by, {Offset at = _view}) async {
    final a = await tester.startGesture(at - const Offset(90, 0), pointer: 71);
    final b = await tester.startGesture(at + const Offset(90, 0), pointer: 72);
    final steps = (by.distance / 10).ceil();
    for (var i = 0; i < steps; i++) {
      await a.moveBy(by / steps.toDouble());
      await b.moveBy(by / steps.toDouble());
    }
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  }

  Future<void> wheel(WidgetTester tester, double dy, {Offset at = _view}) =>
      tester.sendEventToBinding(
        PointerScrollEvent(position: at, scrollDelta: Offset(0, dy)),
      );

  group('panning', () {
    testWidgets('never takes a zoomed card off the view', (tester) async {
      await tester.pumpWidget(app(CardInspector(builder: face)));
      for (final zoom in [-200.0, -300.0, -2000.0]) {
        await wheel(tester, zoom);
        await tester.pump();
        for (final way in const [
          Offset(700, 0),
          Offset(-1500, 0),
          Offset(0, 1000),
          Offset(0, -1900),
          Offset(1500, 1500),
        ]) {
          await pan(tester, way);
          expect(
            cardRect(tester).inflate(0.01).contains(_view),
            isTrue,
            reason: '$zoom $way ${cardRect(tester)}',
          );
        }
      }
    });
  });

  group('zooming keeps the point in place', () {
    /// The point of the card that shows at [at], as a fraction of its size.
    Offset under(WidgetTester tester, Offset at) {
      final r = cardRect(tester);
      return Offset((at.dx - r.left) / r.width, (at.dy - r.top) / r.height);
    }

    testWidgets('with the wheel', (tester) async {
      await tester.pumpWidget(app(CardInspector(builder: face)));
      const at = Offset(470, 220);
      final before = under(tester, at);
      for (var i = 0; i < 4; i++) {
        await wheel(tester, -100, at: at);
        await tester.pump();
        expect(
          under(tester, at),
          offsetMoreOrLessEquals(before, epsilon: 1e-6),
        );
      }
      // And at the largest zoom.
      await wheel(tester, -5000, at: at);
      await tester.pump();
      expect(under(tester, at), offsetMoreOrLessEquals(before, epsilon: 1e-6));
    });

    testWidgets('with a pinch that moves', (tester) async {
      await tester.pumpWidget(app(CardInspector(builder: face)));
      const at = Offset(350, 380);
      final a = await tester.startGesture(
        at - const Offset(20, 0),
        pointer: 71,
      );
      final b = await tester.startGesture(
        at + const Offset(20, 0),
        pointer: 72,
      );
      // Past the slop, after which the gesture starts.
      await a.moveBy(const Offset(-30, 0));
      await b.moveBy(const Offset(30, 0));
      await tester.pump();
      final before = under(tester, at);
      await a.moveBy(const Offset(-25, 15));
      await b.moveBy(const Offset(45, 15));
      await tester.pump();
      expect(cardRect(tester).width, greaterThan(250));
      expect(
        under(tester, at + const Offset(10, 15)),
        offsetMoreOrLessEquals(before, epsilon: 1e-6),
      );
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
    });
  });

  group('panning limits', () {
    late CardInspectorController inspector;
    setUp(() => inspector = CardInspectorController());
    tearDown(() => inspector.dispose());

    testWidgets('let every corner of the card reach the middle', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(CardInspector(controller: inspector, builder: face)),
      );
      inspector.zoomTo(4, animate: false);
      inspector.panTo(const Offset(5000, 5000), animate: false);
      await tester.pump();
      expect(cardRect(tester).topLeft, offsetMoreOrLessEquals(_view));
      expect(inspector.pan, const Offset(400, 560));
    });

    testWidgets('close in without a jump while zooming out', (tester) async {
      await tester.pumpWidget(
        app(CardInspector(controller: inspector, builder: face)),
      );
      inspector.zoomTo(4, animate: false);
      inspector.panTo(const Offset(-5000, 5000), animate: false);
      await tester.pump();
      var last = cardRect(tester);
      while (inspector.zoom > 0.61) {
        await wheel(tester, 4);
        await tester.pump();
        final now = cardRect(tester);
        expect(now.inflate(0.01).contains(_view), isTrue, reason: '$now');
        expect((now.center - last.center).distance, lessThan(20));
        last = now;
      }
      expect(inspector.pan, Offset.zero);
    });

    testWidgets('hold when the screen turns and the card gets smaller', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 700);
      await tester.pumpWidget(
        app(
          CardInspector(
            controller: inspector,
            // As large as the screen allows, and larger than it when zoomed.
            builder: (context, controller) =>
                face(context, controller, const Size(800, 600)),
          ),
        ),
      );
      inspector.zoomTo(3, animate: false);
      inspector.panTo(const Offset(9000, 9000), animate: false);
      await tester.pump();
      expect(inspector.pan, const Offset(1200, 900));
      tester.view.physicalSize = const Size(300, 500);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(inspector.pan, const Offset(450, 750));
      expect(
        cardRect(tester).topLeft,
        offsetMoreOrLessEquals(const Offset(150, 250)),
      );
    });

    testWidgets('keep a card that is turned edge-on in sight', (tester) async {
      await tester.pumpWidget(
        app(CardInspector(controller: inspector, builder: face)),
      );
      inspector.zoomTo(4, animate: false);
      inspector.panTo(const Offset(400, 0), animate: false);
      await tester.pump();
      inspector.card!.spinTo(90, animate: false);
      await tester.pump();
      expect(cardRect(tester).center.dx, closeTo(_view.dx, 0.01));
      // And it is back where it was once it has turned round.
      inspector.card!.spinTo(180, animate: false);
      await tester.pump();
      expect(cardRect(tester).left, closeTo(_view.dx, 0.01));
    });
  });

  group('controller', () {
    testWidgets('zooms, pans, resets and notifies', (tester) async {
      final inspector = CardInspectorController();
      addTearDown(inspector.dispose);
      expect(inspector.zoom, 1);
      expect(inspector.card, isNull);
      inspector.zoomTo(3); // Not attached: nothing happens.
      var changes = 0;
      inspector.addListener(() => changes++);
      await tester.pumpWidget(
        app(
          CardInspector(controller: inspector, initialZoom: 1.5, builder: face),
        ),
      );
      expect(inspector.zoom, 1.5);
      expect(inspector.card, same(card));
      expect(changes, 0);

      inspector.zoomTo(3, focalPoint: const Offset(50, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(inspector.zoom, inExclusiveRange(1.5, 3));
      await tester.pumpAndSettle();
      expect(inspector.zoom, 3);
      expect(inspector.pan, const Offset(-50, 0));
      expect(changes, greaterThan(2));

      inspector.zoomTo(100, animate: false);
      expect(inspector.zoom, 4);
      card
        ..spinTo(180, animate: false)
        ..spinXTo(180, animate: false);
      inspector.reset();
      await tester.pumpAndSettle();
      expect(inspector.zoom, 1.5);
      expect(inspector.pan, Offset.zero);
      expect(card.spin % 360, 0);
      expect(card.spinX % 360, 0);

      await tester.pumpWidget(const SizedBox());
      expect(inspector.card, isNull);
      inspector.reset();
    });

    testWidgets('can be swapped', (tester) async {
      final one = CardInspectorController(), two = CardInspectorController();
      addTearDown(one.dispose);
      addTearDown(two.dispose);
      for (final c in [one, two, null, one]) {
        await tester.pumpWidget(
          app(CardInspector(controller: c, builder: face)),
        );
        expect(one.card, c == one ? isNotNull : isNull);
        expect(two.card, c == two ? isNotNull : isNull);
      }
    });

    testWidgets('jumps with reduced motion', (tester) async {
      final inspector = CardInspectorController();
      addTearDown(inspector.dispose);
      await tester.pumpWidget(
        app(
          CardInspector(controller: inspector, builder: face),
          reduceMotion: true,
        ),
      );
      inspector.zoomTo(2);
      expect(inspector.zoom, 2);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('switched off', () {
    testWidgets('zoom', (tester) async {
      final inspector = CardInspectorController();
      addTearDown(inspector.dispose);
      await tester.pumpWidget(
        app(
          CardInspector(
            controller: inspector,
            enableZoom: false,
            focusable: true,
            autofocus: true,
            builder: face,
          ),
        ),
      );
      await tester.pump();
      await wheel(tester, -500);
      await tester.tapAt(_view);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(_view);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd);
      await tester.pumpAndSettle();
      expect(inspector.zoom, 1);
    });

    testWidgets('pan', (tester) async {
      final inspector = CardInspectorController();
      addTearDown(inspector.dispose);
      await tester.pumpWidget(
        app(
          CardInspector(
            controller: inspector,
            enablePan: false,
            initialZoom: 3,
            builder: face,
          ),
        ),
      );
      await pan(tester, const Offset(200, 100));
      await wheel(tester, 40, at: const Offset(500, 200));
      expect(inspector.pan, Offset.zero);
    });

    testWidgets('rotation: one finger moves the card instead', (tester) async {
      final inspector = CardInspectorController();
      addTearDown(inspector.dispose);
      await tester.pumpWidget(
        app(
          CardInspector(
            controller: inspector,
            enableRotation: false,
            initialZoom: 3,
            builder: face,
          ),
        ),
      );
      final touch = await tester.startGesture(_view);
      await touch.moveBy(const Offset(40, 0));
      await touch.moveBy(const Offset(60, 20));
      await touch.up();
      await tester.pumpAndSettle();
      expect(card.spin, 0);
      expect(inspector.pan, offsetMoreOrLessEquals(const Offset(100, 20)));
      expect(inspector.zoom, 3);
    });

    testWidgets('one axis', (tester) async {
      await tester.pumpWidget(
        app(
          CardInspector(
            direction: SpinDirection.horizontal,
            snapToFace: false,
            builder: face,
          ),
        ),
      );
      final touch = await tester.startGesture(_view);
      await touch.moveBy(const Offset(-40, 40));
      await touch.moveBy(const Offset(-60, 60));
      await tester.pump(const Duration(milliseconds: 300));
      await touch.up();
      await tester.pumpAndSettle();
      expect(card.spin, closeTo(50, 1e-6));
      expect(card.spinX, 0);
    });
  });

  testWidgets('the keyboard turns, zooms and resets', (tester) async {
    final inspector = CardInspectorController();
    addTearDown(inspector.dispose);
    await tester.pumpWidget(
      app(
        CardInspector(
          controller: inspector,
          focusable: true,
          autofocus: true,
          builder: face,
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(card.spin, 15);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(card.spinX, 15);

    // Held down, no step gets lost in the movement.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(card.spin, 75);

    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd);
    await tester.pumpAndSettle();
    expect(inspector.zoom, closeTo(1.25 * 1.25, 1e-9));
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await tester.pumpAndSettle();
    expect(inspector.zoom, closeTo(1.25, 1e-9));

    // Left to the browser.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(inspector.zoom, closeTo(1.25, 1e-9));

    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.pumpAndSettle();
    expect(inspector.zoom, 1);
    expect(card.spin, 0);
    expect(card.spinX, 0);
  });

  testWidgets('takes no focus and has no overlay by default', (tester) async {
    await tester.pumpWidget(app(CardInspector(builder: face)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(card.spin, 0);
  });

  testWidgets('screen readers can zoom', (tester) async {
    final semantics = tester.ensureSemantics();
    final inspector = CardInspectorController();
    addTearDown(inspector.dispose);
    await tester.pumpWidget(
      app(CardInspector(controller: inspector, builder: face)),
    );
    final node = find.semantics.byValue('100%').evaluate().single;
    expect(node.getSemanticsData().hasAction(SemanticsAction.increase), isTrue);
    tester.semantics.increase(find.semantics.byValue('100%'));
    await tester.pumpAndSettle();
    expect(inspector.zoom, 1.25);
    expect(find.semantics.byValue('125%'), findsOne);
    tester.semantics.decrease(find.semantics.byValue('125%'));
    await tester.pumpAndSettle();
    expect(inspector.zoom, 1);
    semantics.dispose();
  });

  testWidgets('showCardInspector has a background, an overlay and keys', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      app(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    var backgroundTaps = 0;
    showCardInspector(
      context,
      builder: face,
      initialZoom: 1.5,
      backgroundBuilder: (context) => GestureDetector(
        onTap: () => backgroundTaps++,
        child: const Text('bg'),
      ),
      overlayBuilder: (context, controller) => Align(
        alignment: Alignment.topRight,
        child: Material(
          child: TextButton(
            onPressed: () => controller.zoomTo(3),
            child: Text('zoom ${controller.zoom}'),
          ),
        ),
      ),
    ).ignore();
    await tester.pumpAndSettle();
    expect(find.text('bg'), findsOneWidget);
    await tester.tap(find.text('zoom 1.5'));
    await tester.pumpAndSettle();
    expect(find.text('zoom 3.0'), findsOneWidget);

    // The rest of the overlay lets touches through to the card.
    final touch = await tester.startGesture(const Offset(100, 500));
    await touch.moveBy(const Offset(-40, 0));
    await touch.moveBy(const Offset(-200, 0));
    await touch.up();
    await tester.pumpAndSettle();
    expect(card.spin, isNot(0));

    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.pumpAndSettle();
    expect(find.text('zoom 1.5'), findsOneWidget);
    expect(card.spin % 360, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('front'), findsNothing);
    expect(backgroundTaps, 0);
  });
}
