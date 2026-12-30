import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';
import 'package:tilt_shine_card_example/cards.dart';
import 'package:tilt_shine_card_example/benchmark.dart';
import 'package:tilt_shine_card_example/main.dart';
import 'package:tilt_shine_card_example/options.dart';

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
    await tester.pumpAndSettle();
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

  testWidgets('the playground shows every option and its code', (tester) async {
    tester.view.physicalSize = const Size(1400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    Finder chip(String label) => find.descendant(
      of: find.byType(Playground),
      matching: find.widgetWithText(ChoiceChip, label),
    );
    for (final option in shineOptions) {
      await tester.tap(chip(option.label));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TiltShineCard>(_playgroundCard()).shine.effect,
        option.value.effect,
      );
      expect(tester.widget<ChoiceChip>(chip(option.label)).selected, isTrue);
      expect(tester.takeException(), isNull, reason: option.label);
    }
    expect(find.textContaining('ShineConfig.matteMetallic('), findsOneWidget);
    for (final option in animationOptions) {
      await tester.tap(chip(option.label));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester.widget<TiltShineCard>(_playgroundCard()).animation,
        option.value,
      );
      expect(tester.takeException(), isNull, reason: option.label);
    }
    expect(find.textContaining('TiltAnimation.shineSweep()'), findsOneWidget);
  });

  testWidgets('the benchmark runs with every number of cards', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: BenchmarkPage()));
    for (final count in [1, 10, 50]) {
      await tester.tap(find.widgetWithText(ChoiceChip, '$count'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TiltShineCard), findsNWidgets(count));
      expect(tester.takeException(), isNull);
    }
  });
}
