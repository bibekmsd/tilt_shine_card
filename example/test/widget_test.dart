import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';
import 'package:tilt_shine_card_example/cards.dart';
import 'package:tilt_shine_card_example/main.dart';

/// The card inside the playground.
Finder _playgroundCard() => find.descendant(
  of: find.byType(Playground),
  matching: find.byType(TiltShineCard),
);

void main() {
  testWidgets('example app shows the playground and gallery', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    expect(find.text('Playground'), findsOneWidget);
    expect(find.byType(TiltShineCard), findsWidgets);

    await tester.tap(find.text('Reset card'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a chip picks the playground card', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    expect(
      find.descendant(
        of: _playgroundCard(),
        matching: find.byType(CollectibleCard),
      ),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'Aurum'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: _playgroundCard(),
        matching: find.byType(MembershipCard),
      ),
      findsOneWidget,
    );
    final card = tester.widget<TiltShineCard>(_playgroundCard());
    expect(card.shine.type, ShineType.metallic);
    expect(card.back, isA<MembershipCardBack>());
  });

  testWidgets('a gallery card opens in the playground', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    // By text: on older Flutter, TextButton.icon builds a private subclass.
    final open = find.text('Open in playground');
    // Four designs are not in the playground yet.
    expect(open, findsNWidgets(4));

    // The selected design (Nebula Drake) has no button, so the first is Premium.
    await tester.ensureVisible(open.first);
    await tester.tap(open.first);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: _playgroundCard(),
        matching: find.byType(PremiumCard),
      ),
      findsOneWidget,
    );
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Premium'),
    );
    expect(chip.selected, isTrue);
  });
}
