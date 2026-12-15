import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Widget _app(TiltShineCard card) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 200, height: 300, child: card)),
  ),
);

TiltShineCard _card(
  TiltShineController controller, {
  SpinConfig? spin = const SpinConfig(),
  Widget? back = const ColoredBox(
    color: Colors.black,
    child: Center(child: Text('BACK')),
  ),
}) => TiltShineCard(
  key: _cardKey,
  controller: controller,
  spin: spin,
  back: back,
  child: const ColoredBox(
    color: Colors.teal,
    child: Center(child: Text('FRONT')),
  ),
);

bool _visible(WidgetTester tester, String text) => tester
    .widget<Visibility>(
      find.ancestor(of: find.text(text), matching: find.byType(Visibility)),
    )
    .visible;

void main() {
  testWidgets('a long swipe turns the card to its back', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app(_card(controller)));
    expect(_visible(tester, 'FRONT'), isTrue);
    expect(_visible(tester, 'BACK'), isFalse);

    // 0.5 deg/px * 300 px = 150 deg, then it settles on the back.
    await tester.timedDrag(
      find.byKey(_cardKey),
      const Offset(-300, 0),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();

    expect(controller.spin % 360, closeTo(180, 0.01));
    expect(controller.showsBack, isTrue);
    expect(_visible(tester, 'FRONT'), isFalse);
    expect(_visible(tester, 'BACK'), isTrue);
  });

  testWidgets('a short slow swipe springs back to the front', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app(_card(controller)));
    await tester.timedDrag(
      find.byKey(_cardKey),
      const Offset(60, 0),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();
    expect(controller.spin, closeTo(0, 0.01));
  });

  testWidgets('a fast fling spins further than the drag', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app(_card(controller)));
    await tester.fling(find.byKey(_cardKey), const Offset(150, 0), 3000);
    await tester.pumpAndSettle();
    // 150 px is only 75 deg, but momentum carries it several faces on.
    expect(controller.spin.abs(), greaterThanOrEqualTo(360));
    expect(controller.spin % 180, closeTo(0, 0.01));
  });

  testWidgets('without SpinConfig swipes do not spin', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app(_card(controller, spin: null)));
    await tester.drag(find.byKey(_cardKey), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(controller.spin, 0);
  });

  testWidgets('frozen cards ignore swipes', (tester) async {
    final controller = TiltShineController()..freeze();
    await tester.pumpWidget(_app(_card(controller)));
    await tester.drag(find.byKey(_cardKey), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(controller.spin, 0);
  });

  testWidgets('controller flips and returns to the front', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app(_card(controller, spin: null)));

    controller.flip();
    await tester.pumpAndSettle();
    expect(controller.spin, 180);
    expect(controller.showsBack, isTrue);

    controller.spinBy(360);
    await tester.pumpAndSettle();
    expect(controller.spin, 540);

    controller.showFront();
    await tester.pumpAndSettle();
    expect(controller.spin % 360, 0);
    expect(controller.showsBack, isFalse);
  });

  testWidgets('without a back the front shows on both sides', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_app(_card(controller, back: null)));
    controller.spinTo(180, animate: false);
    await tester.pump();
    expect(find.text('FRONT'), findsOneWidget);
    expect(find.text('BACK'), findsNothing);
  });

  testWidgets('spin is exposed through TiltScope', (tester) async {
    final controller = TiltShineController();
    TiltFrame? frame;
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          child: Builder(
            builder: (context) {
              frame = TiltScope.of(context);
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    controller.spinTo(90, animate: false);
    await tester.pump();
    expect(frame!.spin, 90);
    expect(frame!.light.dx, closeTo(1, 1e-9));
  });

  test('face helpers', () {
    expect(TiltMath.showsBack(0), isFalse);
    expect(TiltMath.showsBack(180), isTrue);
    expect(TiltMath.showsBack(-180), isTrue);
    expect(TiltMath.showsBack(360), isFalse);
    expect(TiltMath.nearestFace(100), 180);
    expect(TiltMath.nearestFace(-80), -0.0);
  });
}
