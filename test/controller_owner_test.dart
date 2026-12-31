import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

Widget _app(List<Widget> cards) => MaterialApp(
  home: Row(
    children: [
      for (final card in cards) SizedBox(width: 100, height: 150, child: card),
    ],
  ),
);

TiltShineCard _card(TiltShineController? controller, {Key? key}) =>
    TiltShineCard(
      key: key,
      controller: controller,
      child: const ColoredBox(color: Color(0xFF345747)),
    );

void main() {
  late TiltShineController first;
  late TiltShineController second;
  setUp(() {
    first = TiltShineController();
    second = TiltShineController();
  });
  tearDown(() {
    first.dispose();
    second.dispose();
  });

  group('two cards with one controller', () {
    testWidgets('built together are reported', (tester) async {
      await tester.pumpWidget(_app([_card(first), _card(first)]));
      final error = tester.takeException();
      expect(error, isStateError);
      expect('$error', contains('one card at a time'));
      // Both cards still show; the newest one follows the controller.
      expect(find.byType(TiltShineCard), findsNWidgets(2));
      expect(first.isAttached, isTrue);
    });

    testWidgets('built one after the other are reported once', (tester) async {
      await tester.pumpWidget(_app([_card(first)]));
      first.setTilt(const Offset(0.5, 0), animate: false);
      await tester.pumpWidget(_app([_card(first), _card(first)]));
      expect(tester.takeException(), isStateError);
      expect(first.tilt, const Offset(0.5, 0));
      await tester.pumpWidget(_app([_card(first), _card(first)]));
      expect(tester.takeException(), isNull);
    });

    testWidgets('after a controller swap are reported', (tester) async {
      await tester.pumpWidget(_app([_card(first), _card(second)]));
      await tester.pumpWidget(_app([_card(first), _card(first)]));
      expect(tester.takeException(), isStateError);
      expect(second.isAttached, isFalse);
    });
  });

  group('a controller can be handed over', () {
    testWidgets('to the card that replaces its card', (tester) async {
      await tester.pumpWidget(_app([_card(first, key: const Key('a'))]));
      first
        ..setTilt(const Offset(0.5, -0.5), animate: false)
        ..spinTo(180, animate: false);
      // The new card is created before the old one is disposed.
      await tester.pumpWidget(_app([_card(first, key: const Key('b'))]));
      expect(tester.takeException(), isNull);
      expect(first.isAttached, isTrue);
      expect(first.tilt, const Offset(0.5, -0.5));
      expect(first.spin, 180);
      first.setTilt(const Offset(0.1, 0), animate: false);
      await tester.pump();
      expect(first.tilt, const Offset(0.1, 0));
    });

    testWidgets('to a card elsewhere in the tree', (tester) async {
      await tester.pumpWidget(_app([_card(first), const SizedBox()]));
      first.setTilt(const Offset(0.5, 0), animate: false);
      await tester.pumpWidget(_app([const SizedBox(), _card(first)]));
      expect(tester.takeException(), isNull);
      expect(first.tilt, const Offset(0.5, 0));
      // And to one built before the old one goes.
      await tester.pumpWidget(_app([_card(first), const SizedBox()]));
      expect(tester.takeException(), isNull);
      expect(first.isAttached, isTrue);
      expect(first.tilt, const Offset(0.5, 0));
    });

    testWidgets('with its card, by a GlobalKey', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(_app([_card(first, key: key)]));
      first.setTilt(const Offset(0.5, 0), animate: false);
      await tester.pumpWidget(
        _app([
          const SizedBox(),
          Padding(
            padding: const EdgeInsets.all(8),
            child: _card(first, key: key),
          ),
        ]),
      );
      expect(tester.takeException(), isNull);
      expect(first.isAttached, isTrue);
      expect(first.tilt, const Offset(0.5, 0));
    });

    testWidgets('in a swap between two cards', (tester) async {
      await tester.pumpWidget(_app([_card(first), _card(second)]));
      first.setTilt(const Offset(0.5, 0), animate: false);
      second.setTilt(const Offset(0, 0.5), animate: false);
      await tester.pumpWidget(_app([_card(second), _card(first)]));
      expect(tester.takeException(), isNull);
      expect(first.isAttached, isTrue);
      expect(second.isAttached, isTrue);
      expect(first.tilt, const Offset(0.5, 0));
      expect(second.tilt, const Offset(0, 0.5));
      // Each drives its new card.
      Offset tiltOf(int index) => TiltScope.of(
        tester.element(
          find.descendant(
            of: find.byType(TiltShineCard).at(index),
            matching: find.byType(ColoredBox),
          ),
        ),
      ).tilt;
      expect(tiltOf(0), const Offset(0, 0.5));
      expect(tiltOf(1), const Offset(0.5, 0));
    });

    testWidgets('and back to no card', (tester) async {
      await tester.pumpWidget(_app([_card(first)]));
      first.setTilt(const Offset(0.5, 0), animate: false);
      await tester.pumpWidget(_app([_card(null)]));
      expect(first.isAttached, isFalse);
      expect(first.tilt, const Offset(0.5, 0));
    });
  });

  testWidgets('a controller disposed before its card lets go of it', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app([_card(controller, key: const Key('card'))]));
    controller.setTilt(const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 50));
    controller.dispose();
    expect(controller.isAttached, isFalse);
    // The card moves on without it.
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
