import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'benchmark.dart';
import 'cards.dart';
import 'features.dart';

/// The widgets built on top of the card: deck, reveal, inspector and
/// lenticular picture.
class Showroom extends StatefulWidget {
  const Showroom({super.key});

  @override
  State<Showroom> createState() => _ShowroomState();
}

class _ShowroomState extends State<Showroom> {
  final _deck = CardDeckController();
  final _reveal = CardRevealController();

  @override
  void dispose() {
    _deck.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _inspect() => unawaited(
    showCardInspector(
      context,
      builder: (context, controller) => SizedBox(
        width: 260,
        height: 360,
        child: TiltShineCard(
          controller: controller,
          shine: const ShineConfig.crackedIce(),
          edge: const EdgeConfig(
            thickness: 10,
            bevel: 3,
            highlight: 0.8,
            color: Color(0xFFC9A227),
          ),
          back: const CardBack(),
          child: const CollectibleCard(),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FilledButton.icon(
        onPressed: () => unawaited(
          Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const FeaturesPage())),
        ),
        icon: const Icon(Icons.auto_awesome),
        label: const Text('Light, motion and sharing'),
      ),
      const SizedBox(height: 24),
      _exhibits(context),
    ],
  );

  Widget _exhibits(BuildContext context) => Wrap(
    spacing: 32,
    runSpacing: 40,
    alignment: WrapAlignment.center,
    children: [
      Exhibit(
        name: 'Deck',
        description: 'Swipe, shuffle, fan out and pick',
        width: 340,
        actions: [
          ('Shuffle', _deck.shuffle),
          ('Fan', () => _deck.isFanned ? _deck.collapse() : _deck.fan()),
        ],
        child: CardDeck(
          controller: _deck,
          cardSize: const Size(180, 252),
          fanAngle: 36,
          fanScale: 0.62,
          itemCount: showroomCards.length,
          itemBuilder: (context, index) => TiltShineCard(
            shine: showroomCards[index].$2,
            shadow: const ShadowConfig(blurRadius: 12),
            child: showroomCards[index].$1,
          ),
        ),
      ),
      Exhibit(
        name: 'Reveal',
        description: 'Tap the card',
        actions: [('Hide again', _reveal.hide)],
        child: SizedBox(
          width: 220,
          height: 310,
          child: CardReveal(
            controller: _reveal,
            builder: (context, controller) => TiltShineCard(
              controller: controller,
              shine: const ShineConfig.diamond(),
              edge: const EdgeConfig(thickness: 6, bevel: 2),
              back: const CardBack(),
              child: const CollectibleCard(),
            ),
          ),
        ),
      ),
      Exhibit(
        name: 'Lenticular',
        description: 'Tilt it to change the picture',
        actions: [('Inspect another card', _inspect)],
        child: const SizedBox(
          width: 220,
          height: 310,
          child: TiltShineCard(
            shine: ShineConfig.prismatic(intensity: 0.3),
            child: TiltLenticular(
              children: [ParallaxCard(), CollectibleCard()],
            ),
          ),
        ),
      ),
      Exhibit(
        name: 'Coin',
        description: 'Any shape, with a ridged edge',
        actions: [
          (
            'Benchmark',
            () => unawaited(
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BenchmarkPage()),
              ),
            ),
          ),
        ],
        child: const SizedBox.square(
          dimension: 220,
          child: TiltShineCard(
            shape: CircleBorder(),
            spin: SpinConfig(direction: SpinDirection.both),
            shine: ShineConfig.embossedFoil(),
            edge: EdgeConfig(
              thickness: 16,
              bevel: 2,
              texture: EdgeTexture.ridged,
              color: Color(0xFFC9A227),
            ),
            shadow: ShadowConfig(),
            child: ColoredBox(
              color: Color(0xFF8D6B1F),
              child: Icon(Icons.star, size: 110, color: Color(0xFFFFE082)),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Cards with a shine that suits each.
const showroomCards = <(Widget, ShineConfig)>[
  (CollectibleCard(), ShineConfig.holographic()),
  (MembershipCard(), ShineConfig.gold()),
  (ParallaxCard(), ShineConfig.glass()),
  (PremiumCard(), ShineConfig.aurora()),
  (MembershipCard(), ShineConfig.carbonFiber(intensity: 0.5)),
];

/// A widget on show, with its name and buttons.
class Exhibit extends StatelessWidget {
  const Exhibit({
    super.key,
    required this.name,
    required this.description,
    required this.actions,
    required this.child,
    this.width = 240,
  });

  final String name;
  final String description;
  final List<(String, VoidCallback)> actions;
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: width,
          height: 340,
          child: Center(child: child),
        ),
        const SizedBox(height: 12),
        Text(name, style: theme.titleSmall),
        Text(description, style: theme.bodySmall),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, onPressed) in actions)
              TextButton(onPressed: onPressed, child: Text(label)),
          ],
        ),
      ],
    );
  }
}
