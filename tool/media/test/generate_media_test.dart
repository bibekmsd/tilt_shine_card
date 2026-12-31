// Renders the README and pub.dev media of tilt_shine_card from the real
// widgets and shaders, encoded with tilt_shine_card_export:
//
//   cd tool/media && flutter test
//
// Writes to doc/media/ and screenshots/ in the package root. Needs the
// tilt_shine_card_export repository checked out next to this one.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';
import 'package:tilt_shine_card_example/cards.dart';
import 'package:tilt_shine_card_export/tilt_shine_card_export.dart';
import 'package:tilt_shine_card_media/faces.dart';
import 'package:tilt_shine_card_media/studio.dart';

const _media = '../../doc/media';
const _screenshots = '../../screenshots';

/// The seven presets, with a face that suits each.
final _presets = <({String name, String code, ShineConfig shine, Widget face})>[
  (
    name: 'Glare',
    code: 'ShineConfig()',
    shine: const ShineConfig(intensity: 0.55, alwaysVisible: true),
    face: const ShowcaseFace(
      name: 'Glare',
      icon: Icons.wb_sunny_outlined,
      colors: [Color(0xFF0F4C5C), Color(0xFF1B2B3A)],
      accent: Color(0xFF9EE7F2),
    ),
  ),
  (
    name: 'Silver',
    code: 'ShineConfig.silver()',
    shine: const ShineConfig.silver(),
    face: const ShowcaseFace(
      name: 'Silver',
      icon: Icons.diamond_outlined,
      colors: [Color(0xFF3A3F4B), Color(0xFF15171C)],
      accent: Color(0xFFDDE3EC),
    ),
  ),
  (
    name: 'Gold',
    code: 'ShineConfig.gold()',
    shine: const ShineConfig.gold(),
    face: const ShowcaseFace(
      name: 'Aurum',
      icon: Icons.emoji_events_outlined,
      colors: [Color(0xFF2B2416), Color(0xFF0D0D0D)],
      accent: Color(0xFFE6C35C),
    ),
  ),
  (
    name: 'Holographic',
    code: 'ShineConfig.holographic()',
    shine: const ShineConfig.holographic(intensity: 0.6),
    face: const ShowcaseFace(
      name: 'Holo',
      icon: Icons.auto_awesome,
      colors: [Color(0xFF6C7BE0), Color(0xFFC9B8EC)],
      accent: Color(0xFFFFF3C4),
    ),
  ),
  (
    name: 'Cosmos',
    code: 'ShineConfig.cosmos()',
    shine: const ShineConfig.cosmos(),
    face: const ShowcaseFace(
      name: 'Cosmos',
      icon: Icons.public,
      colors: [Color(0xFF1A1446), Color(0xFF070816)],
      accent: Color(0xFFB9A6FF),
    ),
  ),
  (
    name: 'Galaxy foil',
    code: 'ShineConfig.galaxy()',
    shine: const ShineConfig.galaxy(),
    face: const ShowcaseFace(
      name: 'Galaxy',
      icon: Icons.stars,
      colors: [Color(0xFF2A1240), Color(0xFF0B1630)],
      accent: Color(0xFFFFD740),
    ),
  ),
  (
    name: 'Etched',
    code: 'ShineConfig.etched()',
    shine: const ShineConfig.etched(),
    face: const ShowcaseFace(
      name: 'Etched',
      icon: Icons.shield_outlined,
      colors: [Color(0xFF39424E), Color(0xFF161A20)],
      accent: Color(0xFFCFE8EF),
    ),
  ),
];

/// A card in a fixed-size slot.
Widget _slot(Size size, Widget card) =>
    SizedBox.fromSize(size: size, child: card);

void main() {
  testWidgets('hero.gif', (tester) async {
    const card = Size(160, 224);
    const fps = 15;
    const seconds = 2.0;
    await startStudio(tester, const Size(620, 300));
    final boundary = GlobalKey();
    final controllers = List.generate(3, (_) => TiltShineController());
    const shines = [
      ShineConfig.holographic(intensity: 0.6),
      ShineConfig.cosmos(),
      ShineConfig.gold(),
    ];
    final faces = [_presets[3].face, _presets[4].face, _presets[2].face];
    await tester.pumpWidget(
      stage(
        RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: stageColor,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _slot(
                        card,
                        TiltShineCard(
                          controller: controllers[i],
                          tilt: const TiltConfig(maxAngle: 18),
                          shine: shines[i],
                          shadow: const ShadowConfig(),
                          borderRadius: BorderRadius.circular(16),
                          child: faces[i],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final orbit = CardMotion.orbit(radius: 0.8);
    final frames = await captureLoop(
      tester,
      boundary,
      count: (fps * seconds).round(),
      pose: (t) {
        for (var i = 0; i < 3; i++) {
          // Each card a third of a turn behind the previous one.
          final pose = orbit.poseAt((t + 0.125 + i / 3) % 1);
          controllers[i].setTilt(pose.tilt, animate: false);
        }
      },
    );
    final size = await writeGif(
      tester,
      '$_media/hero.gif',
      frames,
      fps: fps,
      dither: false,
    );

    debugPrint(
      'hero.gif ${frames.first.width}x${frames.first.height} '
      '${frames.length} frames @ $fps fps: ${size ~/ 1024} KB',
    );
    endStudio(tester);
  });

  testWidgets('shaders_grid.png', (tester) async {
    const card = Size(170, 238);
    await startStudio(tester, const Size(1100, 720));
    final boundary = GlobalKey();
    final controllers = List.generate(7, (_) => TiltShineController());
    Widget tile(int i) {
      final p = _presets[i];
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _slot(
              card,
              TiltShineCard(
                controller: controllers[i],
                tilt: const TiltConfig(maxAngle: 16),
                shine: p.shine,
                shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
                borderRadius: BorderRadius.circular(14),
                child: p.face,
              ),
            ),
            const SizedBox(height: 16),
            Caption(p.name, subtitle: p.code),
          ],
        ),
      );
    }

    await tester.pumpWidget(
      stage(
        background: Colors.transparent,
        Center(
          child: RepaintBoundary(
            key: boundary,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              decoration: BoxDecoration(
                color: stageColor,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (var i = 0; i < 4; i++) tile(i)],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (var i = 4; i < 7; i++) tile(i)],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // Light from the upper left, each card turned a little differently.
    for (var i = 0; i < 7; i++) {
      final a = -0.6 + i * 0.12;
      controllers[i].setTilt(
        Offset(0.55 * math.cos(a), -0.45 + 0.05 * (i % 2)),
        animate: false,
      );
    }
    await tester.pump();
    final size = await writePng(tester, '$_media/shaders_grid.png', boundary);
    debugPrint('shaders_grid.png: ${size ~/ 1024} KB');
    final small = await writePng(
      tester,
      '$_screenshots/shaders_grid.png',
      boundary,
      pixelRatio: 1,
    );
    debugPrint('screenshots/shaders_grid.png: ${small ~/ 1024} KB');
    endStudio(tester);
  });

  testWidgets('materials_grid.png', (tester) async {
    const materials = <(String, String, ShineConfig, List<Color>)>[
      (
        'Pearl',
        'pearlescent()',
        ShineConfig.pearlescent(intensity: 0.6),
        [Color(0xFF7E8AA8), Color(0xFFB79AB8)],
      ),
      (
        'Brushed',
        'brushedMetal()',
        ShineConfig.brushedMetal(),
        [Color(0xFF3E4650), Color(0xFF23282E)],
      ),
      (
        'Ice',
        'crackedIce()',
        ShineConfig.crackedIce(),
        [Color(0xFF1E3A6E), Color(0xFF3A2A78)],
      ),
      (
        'Carbon',
        'carbonFiber()',
        ShineConfig.carbonFiber(intensity: 0.7),
        [Color(0xFF20242A), Color(0xFF101215)],
      ),
      (
        'Glass',
        'glass()',
        ShineConfig.glass(),
        [Color(0xFF00695C), Color(0xFF12324A)],
      ),
      (
        'Foil',
        'embossedFoil()',
        ShineConfig.embossedFoil(),
        [Color(0xFF6B4A12), Color(0xFF3A2708)],
      ),
      (
        'Diamond',
        'diamond()',
        ShineConfig.diamond(),
        [Color(0xFF26304F), Color(0xFF141826)],
      ),
      (
        'Prism',
        'prismatic()',
        ShineConfig.prismatic(),
        [Color(0xFF2B2545), Color(0xFF151326)],
      ),
      (
        'Aurora',
        'aurora()',
        ShineConfig.aurora(),
        [Color(0xFF0C2233), Color(0xFF0A0F24)],
      ),
      (
        'Chrome',
        'chrome()',
        ShineConfig.chrome(),
        [Color(0xFF5B6673), Color(0xFF39414B)],
      ),
      (
        'Matte',
        'matteMetallic()',
        ShineConfig.matteMetallic(),
        [Color(0xFF5A4A42), Color(0xFF2E2622)],
      ),
      (
        'Layered',
        'layered([...])',
        ShineConfig.layered([
          ShineConfig.brushedMetal(intensity: 0.5),
          ShineConfig.diamond(intensity: 0.3),
        ]),
        [Color(0xFF4A3A6B), Color(0xFF221A38)],
      ),
    ];
    await startStudio(tester, const Size(1320, 720));
    final boundary = GlobalKey();
    final controllers = List.generate(
      materials.length,
      (_) => TiltShineController(),
    );
    Widget tile(int i) {
      final (name, code, shine, colors) = materials[i];
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _slot(
              const Size(170, 238),
              TiltShineCard(
                controller: controllers[i],
                tilt: const TiltConfig(maxAngle: 16),
                shine: shine,
                shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
                borderRadius: BorderRadius.circular(14),
                child: ShowcaseFace(
                  name: name,
                  icon: Icons.auto_awesome,
                  colors: colors,
                  accent: const Color(0xFFF2F2F2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Caption(name, subtitle: '.$code'),
          ],
        ),
      );
    }

    await tester.pumpWidget(
      stage(
        background: Colors.transparent,
        Center(
          child: RepaintBoundary(
            key: boundary,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              decoration: BoxDecoration(
                color: stageColor,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var row = 0; row < 2; row++)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = row * 6; i < row * 6 + 6; i++) tile(i),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < materials.length; i++) {
      final a = -0.6 + i * 0.1;
      controllers[i].setTilt(
        Offset(0.5 * math.cos(a), -0.4 + 0.05 * (i % 2)),
        animate: false,
      );
    }
    await tester.pump();
    final size = await writePng(tester, '$_media/materials_grid.png', boundary);
    debugPrint('materials_grid.png: ${size ~/ 1024} KB');
    endStudio(tester);
  });

  testWidgets('sizes_grid.png', (tester) async {
    // One card per common format, all drawn at the same scale.
    final cards =
        <
          ({
            String name,
            Size size,
            ShineConfig shine,
            double radius,
            ShapeBorder? shape,
            Widget face,
          })
        >[
          (
            name: 'Bank card',
            size: const Size(300, 190),
            shine: const ShineConfig.gold(),
            radius: 16,
            shape: null,
            face: const AdaptiveFace(
              name: 'Aurum',
              icon: Icons.contactless_outlined,
              colors: [Color(0xFF2B2416), Color(0xFF0D0D0D)],
              accent: Color(0xFFE6C35C),
            ),
          ),
          (
            name: 'Ticket',
            size: const Size(300, 100),
            shine: const ShineConfig.aurora(),
            radius: 12,
            shape: null,
            face: const AdaptiveFace(
              name: 'Admit one',
              icon: Icons.confirmation_number_outlined,
              colors: [Color(0xFF0C2233), Color(0xFF0A0F24)],
              accent: Color(0xFF9EF2D0),
            ),
          ),
          (
            name: 'Trading card',
            size: const Size(248, 368),
            shine: const ShineConfig.holographic(intensity: 0.6),
            radius: 18,
            shape: null,
            face: const AdaptiveFace(
              name: 'Holo',
              icon: Icons.auto_awesome,
              colors: [Color(0xFF6C7BE0), Color(0xFFC9B8EC)],
              accent: Color(0xFFFFF3C4),
            ),
          ),
          (
            name: 'Square',
            size: const Size(170, 170),
            shine: const ShineConfig.cosmos(),
            radius: 16,
            shape: null,
            face: const AdaptiveFace(
              name: 'Cosmos',
              icon: Icons.public,
              colors: [Color(0xFF1A1446), Color(0xFF070816)],
              accent: Color(0xFFB9A6FF),
            ),
          ),
          (
            name: 'Badge',
            size: const Size(120, 120),
            shine: const ShineConfig.brushedMetal(),
            radius: 0,
            shape: const CircleBorder(),
            face: const AdaptiveFace(
              icon: Icons.shield_outlined,
              colors: [Color(0xFF3E4650), Color(0xFF23282E)],
              accent: Color(0xFFCFE8EF),
            ),
          ),
          (
            name: 'Mini',
            size: const Size(86, 120),
            shine: const ShineConfig.crackedIce(),
            radius: 10,
            shape: null,
            face: const AdaptiveFace(
              icon: Icons.ac_unit,
              colors: [Color(0xFF1E3A6E), Color(0xFF3A2A78)],
            ),
          ),
          (
            name: 'Bookmark',
            size: const Size(120, 368),
            shine: const ShineConfig.galaxy(),
            radius: 14,
            shape: null,
            face: const AdaptiveFace(
              name: 'Galaxy',
              icon: Icons.stars,
              colors: [Color(0xFF2A1240), Color(0xFF0B1630)],
              accent: Color(0xFFFFD740),
            ),
          ),
        ];
    await startStudio(tester, const Size(1160, 560));
    final boundary = GlobalKey();
    final controllers = List.generate(
      cards.length,
      (_) => TiltShineController(),
    );
    Widget tile(int i) {
      final c = cards[i];
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _slot(
            c.size,
            TiltShineCard(
              controller: controllers[i],
              tilt: const TiltConfig(maxAngle: 16),
              shine: c.shine,
              shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
              borderRadius: BorderRadius.circular(c.radius),
              shape: c.shape,
              child: c.face,
            ),
          ),
          const SizedBox(height: 14),
          // A fixed height, so the columns of cards line up.
          SizedBox(
            height: 40,
            child: Caption(
              c.name,
              subtitle: '${c.size.width.toInt()} × ${c.size.height.toInt()}',
            ),
          ),
        ],
      );
    }

    const gap = SizedBox(width: 34, height: 24);
    await tester.pumpWidget(
      stage(
        background: Colors.transparent,
        Center(
          child: RepaintBoundary(
            key: boundary,
            child: Container(
              padding: const EdgeInsets.fromLTRB(36, 36, 36, 20),
              decoration: BoxDecoration(
                color: stageColor,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [tile(0), gap, tile(1)],
                  ),
                  gap,
                  tile(2),
                  gap,
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      tile(3),
                      gap,
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [tile(4), gap, tile(5)],
                      ),
                    ],
                  ),
                  gap,
                  tile(6),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < cards.length; i++) {
      final a = -0.6 + i * 0.12;
      controllers[i].setTilt(
        Offset(0.55 * math.cos(a), -0.45 + 0.05 * (i % 2)),
        animate: false,
      );
    }
    await tester.pump();
    final size = await writePng(tester, '$_media/sizes_grid.png', boundary);
    debugPrint('sizes_grid.png: ${size ~/ 1024} KB');
    endStudio(tester);
  });

  testWidgets('features_grid.png', (tester) async {
    // Run this one with --enable-impeller, or the glass is only frosted.
    const card = Size(200, 270);
    const dark = [Color(0xFF26304F), Color(0xFF141826)];
    Widget face(String name, IconData icon, List<Color> colors, Color accent) =>
        AdaptiveFace(name: name, icon: icon, colors: colors, accent: accent);
    final tiles =
        <(String, String, TiltShineCard Function(TiltShineController))>[
          (
            'Reflections',
            'ShineConfig.environment()',
            (controller) => TiltShineCard(
              controller: controller,
              shine: const ShineConfig.environment(
                map: EnvironmentMap.sunset(),
              ),
              shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
              child: face('Sunset', Icons.landscape, dark, Colors.white),
            ),
          ),
          (
            'Security hologram',
            'ShineConfig.securityHologram()',
            (controller) => TiltShineCard(
              controller: controller,
              shine: const ShineConfig.securityHologram(),
              shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
              child: const ColoredBox(color: Color(0xFF1B1F2A)),
            ),
          ),
          (
            'Several lights',
            'LightConfig(extra: [...])',
            (controller) => TiltShineCard(
              controller: controller,
              shine: const ShineConfig.brushedMetal(),
              shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
              edge: const EdgeConfig(thickness: 10, bevel: 3, highlight: 0.5),
              light: const LightConfig(
                position: Offset(-0.5, -0.5),
                extra: [
                  CardLight(
                    position: Offset(0.8, 0.7),
                    color: Color(0xFFFF4081),
                  ),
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
              child: const ColoredBox(color: Color(0xFF22262E)),
            ),
          ),
          (
            'Embossing',
            'TiltEmboss()',
            (controller) => TiltShineCard(
              controller: controller,
              shine: const ShineConfig(alwaysVisible: true),
              shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
              child: const ColoredBox(
                color: Color(0xFF2B3A67),
                child: Center(
                  child: TiltEmboss(
                    depth: 3.5,
                    child: Icon(
                      Icons.verified,
                      size: 130,
                      color: Color(0xFF33457A),
                    ),
                  ),
                ),
              ),
            ),
          ),
          (
            'Bending',
            'BendConfig()',
            (controller) => TiltShineCard(
              controller: controller,
              shine: const ShineConfig.holographic(intensity: 0.6),
              shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
              bend: const BendConfig(amount: 0.75, angle: 15),
              child: const CollectibleCard(),
            ),
          ),
          (
            'Glass',
            'RefractionConfig()',
            (controller) => TiltShineCard(
              controller: controller,
              shadow: const ShadowConfig(blurRadius: 18, maxShift: 8),
              borderRadius: BorderRadius.circular(36),
              refraction: const RefractionConfig(thickness: 32, bevel: 28),
              child: const SizedBox.expand(),
            ),
          ),
        ];
    await startStudio(tester, const Size(1500, 460));
    final boundary = GlobalKey();
    final controllers = [for (final _ in tiles) TiltShineController()];
    await tester.pumpWidget(
      stage(
        background: Colors.transparent,
        Center(
          child: RepaintBoundary(
            key: boundary,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 36, 20, 24),
              decoration: BoxDecoration(
                color: stageColor,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, (name, code, build)) in tiles.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _slot(
                            card,
                            name == 'Glass'
                                ? Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: const CustomPaint(
                                          painter: StripesPainter(),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(26),
                                        child: build(controllers[i]),
                                      ),
                                    ],
                                  )
                                : build(controllers[i]),
                          ),
                          const SizedBox(height: 22),
                          Caption(name, subtitle: code),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final (i, controller) in controllers.indexed) {
      controller.setTilt(Offset(0.5, -0.4 + 0.05 * (i % 2)), animate: false);
    }
    // The second frame has the images behind the relief and the bend.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final size = await writePng(tester, '$_media/features_grid.png', boundary);
    debugPrint('features_grid.png: ${size ~/ 1024} KB');
    endStudio(tester);
  });

  testWidgets('holographic_tilt.gif', (tester) async {
    // The first screenshot: pub.dev uses its first frame as the thumbnail,
    // so the loop starts tilted with the shine across the card.
    const fps = 15;
    await startStudio(tester, const Size(280, 360));
    final boundary = GlobalKey();
    final controller = TiltShineController();
    await tester.pumpWidget(
      stage(
        RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: stageColor,
            child: Center(
              child: _slot(
                const Size(210, 294),
                TiltShineCard(
                  controller: controller,
                  shine: const ShineConfig.holographic(intensity: 0.6),
                  shadow: const ShadowConfig(),
                  borderRadius: BorderRadius.circular(16),
                  child: const CollectibleCard(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final orbit = CardMotion.orbit(radius: 0.8);
    final frames = await captureLoop(
      tester,
      boundary,
      count: fps * 2,
      pose: (t) => controller.setTilt(
        orbit.poseAt((t + 0.125) % 1).tilt,
        animate: false,
      ),
    );
    final size = await writeGif(
      tester,
      '$_screenshots/holographic_tilt.gif',
      frames,
      fps: fps,
      dither: false,
    );
    debugPrint(
      'holographic_tilt.gif ${frames.first.width}x'
      '${frames.first.height} ${frames.length} frames @ $fps fps: '
      '${size ~/ 1024} KB',
    );
    endStudio(tester);
  });

  testWidgets('thickness.gif', (tester) async {
    // A flat card next to two thick ones, spinning together: edge-on the
    // flat card vanishes while the thick ones show their edge.
    const card = Size(150, 210);
    const fps = 12;
    const seconds = 3.2;
    await startStudio(tester, const Size(620, 330));
    final boundary = GlobalKey();
    final controllers = List.generate(3, (_) => TiltShineController());
    final cards = [
      (
        caption: 'Flat',
        code: 'edge: null',
        edge: null,
        shine: _presets[1].shine,
        face: _presets[1].face,
      ),
      (
        caption: 'Thickness 6',
        code: 'EdgeConfig(thickness: 6)',
        edge: const EdgeConfig(thickness: 6, color: Color(0xFFE6C35C)),
        shine: _presets[2].shine,
        face: _presets[2].face,
      ),
      (
        caption: 'Thickness 14',
        code: 'EdgeConfig(thickness: 14)',
        edge: const EdgeConfig(thickness: 14, color: Color(0xFFB9A6FF)),
        shine: _presets[4].shine,
        face: _presets[4].face,
      ),
    ];
    await tester.pumpWidget(
      stage(
        RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: stageColor,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _slot(
                            card,
                            TiltShineCard(
                              controller: controllers[i],
                              tilt: const TiltConfig(maxAngle: 18),
                              shine: cards[i].shine,
                              shadow: const ShadowConfig(
                                blurRadius: 18,
                                maxShift: 8,
                              ),
                              edge: cards[i].edge,
                              borderRadius: BorderRadius.circular(14),
                              child: cards[i].face,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Caption(cards[i].caption, subtitle: cards[i].code),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // Rest tilted so the edge shows, then a slow full turn that lingers
    // near edge-on.
    const rest = 0.22;
    final frames = await captureLoop(
      tester,
      boundary,
      count: (fps * seconds).round(),
      pose: (t) {
        double spin;
        Offset tilt;
        if (t < rest) {
          final u = math.sin(math.pi * t / rest);
          tilt = Offset(0.75 * u, -0.45 * u);
          spin = 0;
        } else {
          final u = (t - rest) / (1 - rest);
          // Slower around 90° and 270°, where the edge faces the viewer.
          spin = 360 * u - 18 * math.sin(4 * math.pi * u);
          tilt = Offset(0, -0.35 * math.sin(math.pi * u));
        }
        for (final c in controllers) {
          c
            ..setTilt(tilt, animate: false)
            ..spinTo(spin, animate: false);
        }
      },
    );
    final size = await writeGif(
      tester,
      '$_screenshots/thickness.gif',
      frames,
      fps: fps,
      dither: false,
    );
    debugPrint(
      'thickness.gif ${frames.first.width}x${frames.first.height} '
      '${frames.length} frames @ $fps fps: ${size ~/ 1024} KB',
    );
    endStudio(tester);
  });

  testWidgets('flip_and_parallax.gif', (tester) async {
    const fps = 15;
    const seconds = 2.8;
    await startStudio(tester, const Size(280, 360));
    final boundary = GlobalKey();
    final controller = TiltShineController();
    await tester.pumpWidget(
      stage(
        RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: stageColor,
            child: Center(
              child: _slot(
                const Size(200, 280),
                TiltShineCard(
                  controller: controller,
                  tilt: const TiltConfig(maxAngle: 16),
                  shine: const ShineConfig(
                    intensity: 0.35,
                    alwaysVisible: true,
                  ),
                  shadow: const ShadowConfig(),
                  borderRadius: BorderRadius.circular(18),
                  back: const CardBack(),
                  child: const ParallaxCard(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // First rock the card so the parallax layers slide, then turn it over
    // and back around to the front.
    const rock = 0.45;
    final frames = await captureLoop(
      tester,
      boundary,
      count: (fps * seconds).round(),
      pose: (t) {
        if (t < rock) {
          final x = math.sin(2 * math.pi * t / rock);
          controller
            ..setTilt(Offset(0.9 * x, -0.3), animate: false)
            ..spinTo(0, animate: false);
        } else {
          final u = (t - rock) / (1 - rock);
          final eased = Curves.easeInOutCubic.transform(u);
          controller
            ..setTilt(const Offset(0, -0.3), animate: false)
            ..spinTo(360 * eased, animate: false);
        }
      },
    );
    final size = await writeGif(
      tester,
      '$_screenshots/flip_and_parallax.gif',
      frames,
      fps: fps,
      dither: false,
    );
    debugPrint(
      'flip_and_parallax.gif ${frames.first.width}x'
      '${frames.first.height} ${frames.length} frames @ $fps fps: '
      '${size ~/ 1024} KB',
    );
    endStudio(tester);
  });
}
