import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'cards.dart';
import 'showroom.dart';

/// Lights, reflections, relief, linked cards, the carousel and cards as
/// links. On a page of its own, as some of it never stops moving.
class FeaturesPage extends StatefulWidget {
  const FeaturesPage({super.key});

  @override
  State<FeaturesPage> createState() => _FeaturesPageState();
}

class _FeaturesPageState extends State<FeaturesPage> {
  final _carousel = CardCarouselController();
  bool _sunset = true;
  int _runs = 0;

  @override
  void dispose() {
    _carousel.dispose();
    super.dispose();
  }

  Future<void> _copyLink() async {
    final messenger = ScaffoldMessenger.of(context);
    final link = portableCard.toLink(Uri.parse('https://example.com/card'));
    await Clipboard.setData(ClipboardData(text: '$link'));
    messenger.showSnackBar(
      SnackBar(content: Text('Copied a link of ${'$link'.length} characters')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Light, motion and sharing')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 48),
      child: Center(
        child: Wrap(
          spacing: 32,
          runSpacing: 40,
          alignment: WrapAlignment.center,
          children: _exhibits(),
        ),
      ),
    ),
  );

  List<Widget> _exhibits() => [
    Exhibit(
      name: 'Carousel',
      description: 'Swipe it, or use the arrow keys',
      // Room for the cards at the sides, as far as the screen has it.
      width: math.min(620, MediaQuery.sizeOf(context).width - 32),
      actions: [('Previous', _carousel.previous), ('Next', _carousel.next)],
      child: CardCarousel(
        controller: _carousel,
        cardSize: const Size(170, 240),
        loop: true,
        itemCount: showroomCards.length,
        itemBuilder: (context, index) => TiltShineCard(
          shine: showroomCards[index].$2,
          shadow: const ShadowConfig(blurRadius: 12),
          child: showroomCards[index].$1,
        ),
      ),
    ),
    Exhibit(
      name: 'Linked cards',
      description: 'Tilt or spin one, the others follow',
      width: 340,
      actions: const [],
      child: TiltShineGroup(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final (color, shine) in const [
              (Color(0xFF4A3B12), ShineConfig.gold()),
              (Color(0xFF3A3F4B), ShineConfig.silver()),
              (Color(0xFF6C7BE0), ShineConfig.holographic()),
            ])
              SizedBox(
                width: 100,
                height: 145,
                child: TiltShineCard(
                  shine: shine,
                  spin: const SpinConfig(),
                  borderRadius: BorderRadius.circular(12),
                  child: ColoredBox(
                    color: color,
                    child: const Icon(Icons.star, size: 40),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
    Exhibit(
      name: 'Sequence',
      description: 'A reveal, then floating with a light sweep',
      actions: [('Again', () => setState(() => _runs++))],
      child: SizedBox(
        width: 210,
        height: 290,
        child: TiltShineCard(
          key: ValueKey(_runs),
          shine: const ShineConfig(),
          animation: const TiltAnimation.sequence([
            TiltAnimation.reveal(),
            TiltAnimation.parallel([
              TiltAnimation.float(),
              TiltAnimation.shineSweep(),
            ]),
          ]),
          child: const CollectibleCard(),
        ),
      ),
    ),
    Exhibit(
      name: 'Reflections',
      description: 'The surroundings slide past as it turns',
      actions: [
        (
          _sunset ? 'Studio' : 'Sunset',
          () => setState(() => _sunset = !_sunset),
        ),
      ],
      child: SizedBox(
        width: 210,
        height: 290,
        child: TiltShineCard(
          spin: const SpinConfig(),
          shine: ShineConfig.environment(
            map: _sunset
                ? const EnvironmentMap.sunset()
                : const EnvironmentMap.studio(roughness: 0.15),
          ),
          child: const PremiumCard(),
        ),
      ),
    ),
    const Exhibit(
      name: 'Security hologram',
      description: 'Tilt it to the top right to find the shield',
      width: 300,
      actions: [],
      child: SizedBox(
        width: 300,
        height: 190,
        child: TiltShineCard(
          shine: ShineConfig.securityHologram(
            hologram: SecurityHologram(
              sealAlignment: Alignment(0.75, 0),
              sealSize: 0.6,
            ),
          ),
          child: MembershipCard(),
        ),
      ),
    ),
    const Exhibit(
      name: 'Three lights',
      description: 'A key light, a fill and two rims',
      actions: [],
      child: SizedBox(
        width: 210,
        height: 290,
        child: TiltShineCard(
          spin: SpinConfig(),
          shine: ShineConfig.brushedMetal(),
          edge: EdgeConfig(thickness: 12, bevel: 3, highlight: 0.5),
          light: LightConfig(
            position: Offset(-0.5, -0.5),
            extra: [
              CardLight(position: Offset(0.8, 0.7), color: Color(0xFFFF4081)),
              CardLight.rim(
                position: Offset(0.8, -0.2),
                color: Color(0xFFFF9100),
              ),
              CardLight.rim(
                position: Offset(-0.8, 0.4),
                color: Color(0xFF40C4FF),
              ),
            ],
          ),
          child: ColoredBox(color: Color(0xFF22262E)),
        ),
      ),
    ),
    const Exhibit(
      name: 'Embossing',
      description: 'Relief from any icon, text or logo',
      actions: [],
      child: SizedBox(
        width: 210,
        height: 290,
        child: TiltShineCard(
          shine: ShineConfig(alwaysVisible: true),
          child: ColoredBox(
            color: Color(0xFF2B3A67),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TiltEmboss(
                  depth: 3,
                  child: Icon(
                    Icons.verified,
                    size: 110,
                    color: Color(0xFF33457A),
                  ),
                ),
                SizedBox(height: 16),
                TiltEmboss(
                  sunken: true,
                  child: Text(
                    'PRESSED',
                    style: TextStyle(
                      color: Color(0xFF243158),
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    const Exhibit(
      name: 'Bending',
      description: 'It flexes as it tilts and spins',
      actions: [],
      child: SizedBox(
        width: 210,
        height: 290,
        child: TiltShineCard(
          bend: BendConfig(amount: -0.25, followTilt: 0.7, angle: 20),
          spin: SpinConfig(),
          shine: ShineConfig.holographic(),
          shadow: ShadowConfig(),
          back: CardBack(),
          child: CollectibleCard(),
        ),
      ),
    ),
    const Exhibit(
      name: 'Glass',
      description: 'Bends what is behind it (with Impeller)',
      width: 300,
      actions: [],
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(24)),
              child: CustomPaint(painter: _StripesPainter()),
            ),
          ),
          Center(
            child: SizedBox(
              width: 200,
              height: 240,
              child: TiltShineCard(
                refraction: RefractionConfig(thickness: 32, bevel: 30),
                borderRadius: BorderRadius.all(Radius.circular(40)),
                shadow: ShadowConfig(),
                child: Center(
                  child: Text(
                    'Glass',
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    Exhibit(
      name: 'A card in a link',
      description: 'Described by data, so it can be sent',
      width: 300,
      actions: [('Copy link', () => unawaited(_copyLink()))],
      child: PortableCardView(card: portableCard),
    ),
  ];
}

/// Something busy to look at through the glass.
class _StripesPainter extends CustomPainter {
  const _StripesPainter();

  static const _colors = [
    Color(0xFF26547C),
    Color(0xFFEF476F),
    Color(0xFFFFD166),
    Color(0xFF06D6A0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const step = 26.0;
    for (var i = 0; i * step < size.width + size.height; i++) {
      final x = i * step;
      canvas.drawLine(
        Offset(x, -step),
        Offset(x - size.height, size.height + step),
        Paint()
          ..color = _colors[i % _colors.length]
          ..strokeWidth = step * 0.72,
      );
    }
  }

  @override
  bool shouldRepaint(_StripesPainter oldDelegate) => false;
}

/// A card that can be sent as a link.
const portableCard = PortableCard(
  size: Size(300, 190),
  shine: ShineConfig.gold(),
  edge: EdgeConfig(thickness: 5, color: Color(0xFFB8860B)),
  front: PortableFace(
    fill: PortableFill([Color(0xFF1B2433), Color(0xFF3A4A6B)], angle: 45),
    elements: [
      PortableShape(
        PortableOutline.star,
        rect: Rect.fromLTWH(24, 24, 36, 36),
        fill: PortableFill([Color(0xFFFFD54F)]),
      ),
      PortableText(
        'Ada Lovelace',
        rect: Rect.fromLTWH(24, 130, 252, 36),
        size: 26,
        weight: FontWeight.w700,
        depth: 12,
      ),
    ],
  ),
  back: PortableFace(elements: [PortableText('Member since 1843')]),
);
