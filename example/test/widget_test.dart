import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';
import 'package:tilt_shine_card_example/cards.dart';
import 'package:tilt_shine_card_example/benchmark.dart';
import 'package:tilt_shine_card_example/designs.dart';
import 'package:tilt_shine_card_example/features.dart';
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
    // Every design but one is not in the playground yet.
    expect(open, findsNWidgets(cardDesigns.length - 1));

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

  testWidgets('each design keeps its size in the gallery and playground', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    final gallery = find.descendant(
      of: find.byType(Gallery),
      matching: find.byType(TiltShineCard),
    );
    expect(gallery, findsNWidgets(cardDesigns.length));
    for (final (i, design) in cardDesigns.indexed) {
      expect(tester.getSize(gallery.at(i)), design.size, reason: design.name);

      await tester.tap(find.widgetWithText(ChoiceChip, design.name));
      await tester.pumpAndSettle();
      expect(tester.getSize(_playgroundCard()), design.size);
      expect(
        find.textContaining('width: ${design.size.width.round()},'),
        findsOneWidget,
      );
      // Both faces fit.
      await tester.tap(find.text('Flip'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: design.name);
    }
  });

  testWidgets('the gallery fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Gallery(selected: 0, onOpen: (_) {}),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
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
    expect(
      find.textContaining('ShineConfig.securityHologram('),
      findsOneWidget,
    );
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

  testWidgets('the features page opens and works', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    await tester.tap(find.text('Light, motion and sharing'));
    // Not pumpAndSettle: one card never stops moving.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(FeaturesPage), findsOneWidget);
    for (final button in ['Next', 'Previous', 'Again', 'Studio', 'Copy link']) {
      final target = find.descendant(
        of: find.byType(FeaturesPage),
        matching: find.text(button),
      );
      await tester.ensureVisible(target);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(target);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: button);
    }
    // Close the page, so that no timer or animation is left.
    await tester.pumpWidget(const SizedBox());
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
