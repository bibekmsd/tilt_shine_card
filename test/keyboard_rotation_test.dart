import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _left = LogicalKeyboardKey.arrowLeft;
const _right = LogicalKeyboardKey.arrowRight;
const _up = LogicalKeyboardKey.arrowUp;
const _down = LogicalKeyboardKey.arrowDown;
const _escape = LogicalKeyboardKey.escape;

void main() {
  late TiltShineController controller;
  late FocusNode node;
  // Keys that nothing below the test's own Focus has used.
  late List<LogicalKeyboardKey> unused;
  setUp(() {
    controller = TiltShineController();
    node = FocusNode(debugLabel: 'card');
    unused = [];
  });
  tearDown(() {
    controller.dispose();
    node.dispose();
  });

  Future<void> pump(
    WidgetTester tester, {
    KeyboardRotation? keys = const KeyboardRotation(),
    TiltConfig tilt = const TiltConfig(),
    SpinConfig? spin,
    TiltAnimation? animation,
    bool reduceMotion = false,
    bool focus = true,
    Widget child = const ColoredBox(color: Color(0xFF345747)),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
            child: Focus(
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent) unused.add(event.logicalKey);
                return KeyEventResult.handled;
              },
              child: Center(
                child: SizedBox(
                  width: 200,
                  height: 300,
                  child: TiltShineCard(
                    controller: controller,
                    focusable: true,
                    focusNode: node,
                    keyboardRotation: keys,
                    tilt: tilt,
                    spin: spin,
                    animation: animation,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (focus) node.requestFocus();
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('arrows tilt the card in steps', (tester) async {
    await pump(tester);
    await press(tester, _right);
    expect(controller.tilt, const Offset(0.25, 0));
    await press(tester, _down);
    expect(controller.tilt, const Offset(0.25, 0.25));
    await press(tester, _left);
    await press(tester, _left);
    await press(tester, _up);
    expect(controller.tilt, const Offset(-0.25, 0));
    for (var i = 0; i < 6; i++) {
      await press(tester, _left);
    }
    expect(controller.tilt, const Offset(-1, 0));
    expect(controller.spin, 0);
    expect(unused, isEmpty);

    await press(tester, _escape);
    expect(controller.tilt, Offset.zero);
    expect(unused, isEmpty);
    // At rest, Escape is for others, such as a dialog.
    await press(tester, _escape);
    await press(tester, LogicalKeyboardKey.home);
    expect(unused, [_escape, LogicalKeyboardKey.home]);
  });

  testWidgets('a key held down repeats, also faster than a step', (
    tester,
  ) async {
    await pump(tester);
    await tester.sendKeyDownEvent(_right);
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      await tester.sendKeyRepeatEvent(_right);
    }
    await tester.sendKeyUpEvent(_right);
    await tester.pumpAndSettle();
    expect(controller.tilt, const Offset(0.75, 0));

    await pump(tester, spin: const SpinConfig());
    await tester.sendKeyDownEvent(_left);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      await tester.sendKeyRepeatEvent(_left);
    }
    await tester.sendKeyUpEvent(_left);
    await tester.pumpAndSettle();
    expect(controller.spin, 180);
  });

  testWidgets('with a SpinConfig arrows spin the card like a swipe', (
    tester,
  ) async {
    await pump(tester, spin: const SpinConfig());
    final swipe = await tester.startGesture(
      tester.getCenter(find.byType(TiltShineCard)),
    );
    await swipe.moveBy(const Offset(60, 0));
    await swipe.moveBy(const Offset(20, 0));
    final swiped = controller.spin;
    await swipe.up();
    await tester.pumpAndSettle();
    controller.spinTo(0, animate: false);
    await press(tester, _right);
    expect(controller.spin, -30);
    expect(controller.spin.sign, swiped.sign);
    expect(controller.tilt, Offset.zero);
    // The other arrows still tilt.
    await press(tester, _up);
    expect(controller.tilt, const Offset(0, -0.25));

    // Three more quarter turns past the back: the nearest front is ahead.
    for (var i = 0; i < 7; i++) {
      await press(tester, _right);
    }
    expect(controller.spin, -240);
    await press(tester, LogicalKeyboardKey.home);
    expect(controller.spin, -360);
    expect(controller.tilt, Offset.zero);
  });

  testWidgets('up and down spin a card that spins vertically', (tester) async {
    await pump(
      tester,
      spin: const SpinConfig(direction: SpinDirection.vertical),
      keys: const KeyboardRotation(spinStep: 45, tiltStep: 0.5),
    );
    await press(tester, _down);
    expect(controller.spinX, 45);
    await press(tester, _right);
    expect(controller.tilt, const Offset(0.5, 0));
    expect(controller.spin, 0);
  });

  testWidgets('losing the focus lets the card come to rest', (tester) async {
    await pump(tester, spin: const SpinConfig());
    await press(tester, _left);
    await press(tester, _up);
    node.unfocus();
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);
    expect(controller.spin, 0);

    // Unless a touch would not either.
    await pump(
      tester,
      spin: const SpinConfig(snapToFace: false),
      tilt: const TiltConfig(resetOnRelease: false),
    );
    await press(tester, _left);
    await press(tester, _up);
    node.unfocus();
    await tester.pumpAndSettle();
    expect(controller.tilt, const Offset(0, -0.25));
    expect(controller.spin, 30);
  });

  testWidgets('keys without a use are left alone', (tester) async {
    await pump(tester, tilt: const TiltConfig(axis: TiltAxis.horizontal));
    await press(tester, _up);
    await press(tester, _down);
    expect(unused, [_up, _down]);
    await press(tester, LogicalKeyboardKey.keyA);
    unused.clear();

    // Shortcuts.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await press(tester, _left);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(controller.tilt, Offset.zero);
    unused.clear();

    controller.freeze();
    await press(tester, _left);
    await press(tester, _escape);
    expect(controller.tilt, Offset.zero);
    expect(unused, [_left, _escape]);
    controller.unfreeze();
    unused.clear();

    // Off by default.
    await pump(tester, keys: null);
    await press(tester, _left);
    expect(controller.tilt, Offset.zero);
    expect(unused, [_left]);
  });

  testWidgets('a text field in the card keeps its arrows', (tester) async {
    final text = TextEditingController(text: 'abc');
    addTearDown(text.dispose);
    await pump(
      tester,
      focus: false,
      child: Material(child: TextField(controller: text, autofocus: true)),
    );
    await tester.pump();
    text.selection = const TextSelection.collapsed(offset: 3);
    await tester.sendKeyEvent(_left);
    await tester.pump();
    expect(controller.tilt, Offset.zero);
  });

  testWidgets('steps are instant with reduced motion', (tester) async {
    await pump(tester, reduceMotion: true, spin: const SpinConfig());
    await tester.sendKeyEvent(_left);
    expect(controller.spin, 30);
    await tester.sendKeyEvent(_up);
    expect(controller.tilt, const Offset(0, -0.25));
    await tester.sendKeyEvent(_escape);
    expect(controller.spin, 0);
    expect(controller.tilt, Offset.zero);
  });

  testWidgets('invert applies', (tester) async {
    await pump(tester, tilt: const TiltConfig(invert: true));
    await press(tester, _right);
    expect(controller.tilt, const Offset(-0.25, 0));
  });

  testWidgets('an animation waits until the keys are done', (tester) async {
    await pump(tester, animation: const TiltAnimation.sway());
    await tester.pump(const Duration(seconds: 1));
    expect(controller.snapshot().animationProgress, isNotNull);
    await tester.sendKeyEvent(_down);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(controller.snapshot().animationProgress, isNull);
    expect(controller.tilt, const Offset(0, 0.25));
    await tester.sendKeyEvent(_escape);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(controller.snapshot().animationProgress, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('screen readers can turn the card', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      focus: false,
      tilt: const TiltConfig(axis: TiltAxis.horizontal),
      keys: const KeyboardRotation(leftLabel: 'Nach links drehen'),
    );
    final semantics = tester.getSemantics(find.byType(TiltShineCard));
    final labels = [
      for (final id
          in semantics.getSemanticsData().customSemanticsActionIds ?? <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    ];
    expect(labels, ['Nach links drehen', 'Turn right', 'Show front']);
    void perform(String label) => tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        nodeId: semantics.id,
        viewId: tester.view.viewId,
        arguments: CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: label),
        ),
      ),
    );
    perform('Nach links drehen');
    await tester.pumpAndSettle();
    expect(controller.tilt, const Offset(-0.25, 0));
    perform('Show front');
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);
    handle.dispose();
  });

  test('KeyboardRotation compares by value', () {
    const keys = KeyboardRotation();
    expect(keys.copyWith(), keys);
    expect(keys.copyWith().hashCode, keys.hashCode);
    expect(keys.copyWith(spinStep: 10), isNot(keys));
    expect(keys.copyWith(resetLabel: 'x'), isNot(keys));
  });
}
