// Pixel tests for the look of the card. They contain no text, so fonts do
// not matter, and compare with a tolerance (see flutter_test_config.dart).
//
// The shaders' sparkles come from sin-based hashes, which can land on other
// pixels on other CPUs, so the goldens are recorded on, and only run on,
// macOS (arm64, like GitHub's macos-latest runners). CI runs them in their
// own job on Flutter stable. Update them with
// `flutter test --update-goldens test/goldens`.
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

final _skip = !Platform.isMacOS;

const _sceneKey = Key('scene');
const _tilt = Offset(0.55, -0.35);

/// A card face made of shapes and gradients only.
class _Face extends StatelessWidget {
  const _Face({this.back = false});

  final bool back;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: back
            ? const [Color(0xFF263238), Color(0xFF00695C)]
            : const [Color(0xFF1A237E), Color(0xFF6A1B9A)],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          left: 16,
          top: 16,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: back ? BoxShape.rectangle : BoxShape.circle,
              color: const Color(0xFFFFC107),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 20,
          child: Container(height: 14, color: const Color(0xCCFFFFFF)),
        ),
        Positioned(
          left: 16,
          bottom: 44,
          child: Container(width: 60, height: 8, color: Colors.white54),
        ),
      ],
    ),
  );
}

class _StripeEffect extends ShineEffect {
  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) => LinearGradient(
    begin: Alignment(-1, frame.light.dy - 0.3),
    end: Alignment(1, frame.light.dy + 0.3),
    colors: [
      const Color(0x00FFFFFF),
      Color.fromRGBO(255, 255, 255, opacity),
      const Color(0x00FFFFFF),
    ],
  ).createShader(bounds);
}

Future<void> _pumpScene(
  WidgetTester tester,
  TiltShineCard Function(TiltShineController controller) card, {
  Offset tilt = _tilt,
  double spin = 0,
}) async {
  tester.view
    ..physicalSize = const Size(200, 260)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = TiltShineController(initialTilt: tilt);
  controller.spinTo(spin, animate: false);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _sceneKey,
        child: ColoredBox(
          color: const Color(0xFF303030),
          child: Center(
            child: SizedBox(width: 140, height: 200, child: card(controller)),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _expectScene(String name) =>
    expectLater(find.byKey(_sceneKey), matchesGoldenFile('goldens/$name.png'));

/// A golden test, skipped off macOS.
void _golden(String description, WidgetTesterCallback callback) =>
    testWidgets(description, callback, skip: _skip);

void main() {
  tearDown(ShaderPrograms.reset);

  const shaderTypes = {
    'holographic': ShineConfig.holographic(),
    'cosmos': ShineConfig.cosmos(),
    'galaxy': ShineConfig.galaxy(),
    'etched': ShineConfig.etched(),
  };

  group('shine', () {
    final plain = {
      'glare': const ShineConfig(intensity: 0.6),
      'metallic': const ShineConfig(type: ShineType.metallic),
      'custom': const ShineConfig.custom(_StripeEffect.new, intensity: 0.7),
    };
    for (final MapEntry(key: name, value: config) in plain.entries) {
      _golden(name, (tester) async {
        await _pumpScene(
          tester,
          (c) => TiltShineCard(
            controller: c,
            shine: config.copyWith(alwaysVisible: true),
            child: const _Face(),
          ),
        );
        await _expectScene('shine_$name');
      });
    }

    for (final MapEntry(key: name, value: config) in shaderTypes.entries) {
      _golden('$name (shader)', (tester) async {
        final program = await tester.runAsync(() => ShaderPrograms.load(name));
        expect(program, isNotNull);
        await _pumpScene(
          tester,
          (c) => TiltShineCard(
            controller: c,
            shine: config.copyWith(alwaysVisible: true),
            child: const _Face(),
          ),
        );
        await _expectScene('shine_${name}_shader');
      });

      _golden('$name (gradient fallback)', (tester) async {
        await _pumpScene(
          tester,
          (c) => TiltShineCard(
            controller: c,
            shine: config.copyWith(alwaysVisible: true, useShader: false),
            child: const _Face(),
          ),
        );
        await _expectScene('shine_${name}_fallback');
      });
    }
  });

  _golden('shadow follows the tilt', (tester) async {
    await _pumpScene(
      tester,
      (c) => TiltShineCard(
        controller: c,
        shine: ShineConfig.none,
        shadow: const ShadowConfig(
          color: Color(0xCC000000),
          blurRadius: 12,
          maxShift: 14,
        ),
        child: const _Face(),
      ),
      tilt: const Offset(0.8, 0.6),
    );
    await _expectScene('shadow');
  });

  _golden('back face', (tester) async {
    await _pumpScene(
      tester,
      (c) => TiltShineCard(
        controller: c,
        shine: ShineConfig.none,
        back: const _Face(back: true),
        child: const _Face(),
      ),
      tilt: Offset.zero,
      spin: 200,
    );
    await _expectScene('back_face');
  });

  group('edge', () {
    const edge = EdgeConfig(thickness: 10, color: Color(0xFFE0B040));
    final scenes = {
      'tilted': (tilt: const Offset(0.8, 0.6), spin: 0.0),
      'edge_on': (tilt: Offset.zero, spin: 90.0),
      'spun': (tilt: const Offset(0, -0.4), spin: 55.0),
      'back': (tilt: const Offset(-0.7, 0.5), spin: 180.0),
    };
    for (final MapEntry(key: name, value: scene) in scenes.entries) {
      _golden(name, (tester) async {
        await _pumpScene(
          tester,
          (c) => TiltShineCard(
            controller: c,
            shine: ShineConfig.none,
            edge: edge,
            shadow: const ShadowConfig(color: Color(0xCC000000)),
            back: const _Face(back: true),
            child: const _Face(),
          ),
          tilt: scene.tilt,
          spin: scene.spin,
        );
        await _expectScene('edge_$name');
      });
    }
  });

  group('material', () {
    const materials = {
      'pearlescent': ShineConfig.pearlescent(),
      'brushed_metal': ShineConfig.brushedMetal(),
      'cracked_ice': ShineConfig.crackedIce(),
      'carbon_fiber': ShineConfig.carbonFiber(),
      'glass': ShineConfig.glass(),
      'embossed_foil': ShineConfig.embossedFoil(),
      'diamond': ShineConfig.diamond(),
      'prismatic': ShineConfig.prismatic(),
      'aurora': ShineConfig.aurora(),
      'chrome': ShineConfig.chrome(),
      'matte_metallic': ShineConfig.matteMetallic(),
    };
    for (final MapEntry(key: name, value: config) in materials.entries) {
      _golden(name, (tester) async {
        final program = await tester.runAsync(() => ShaderPrograms.load(name));
        expect(program, isNotNull);
        await _pumpScene(
          tester,
          (c) =>
              TiltShineCard(controller: c, shine: config, child: const _Face()),
        );
        await _expectScene('material_$name');
      });
    }
  });

  group('shape and bevel', () {
    const gold = Color(0xFFE0B040);
    final cards = <String, (EdgeConfig, ShapeBorder?, LightConfig?)>{
      'bevel': (
        const EdgeConfig(thickness: 16, color: gold, bevel: 6, highlight: 1),
        null,
        null,
      ),
      'brushed': (
        const EdgeConfig(
          thickness: 16,
          color: gold,
          texture: EdgeTexture.brushed,
        ),
        null,
        null,
      ),
      'coin': (
        const EdgeConfig(
          thickness: 16,
          color: gold,
          bevel: 3,
          texture: EdgeTexture.ridged,
        ),
        const CircleBorder(),
        null,
      ),
      'hexagon': (
        const EdgeConfig(thickness: 16, bevel: 4, highlight: 1),
        const PolygonCardBorder.hexagon(cornerRadius: 12),
        const LightConfig(position: Offset(0.7, 0.7), color: Color(0xFFFFB74D)),
      ),
      'star': (
        const EdgeConfig(thickness: 16, color: gold),
        const StarBorder(points: 5, innerRadiusRatio: 0.5),
        null,
      ),
    };
    for (final MapEntry(key: name, value: (edge, shape, light))
        in cards.entries) {
      _golden(name, (tester) async {
        await _pumpScene(
          tester,
          (c) => TiltShineCard(
            controller: c,
            shine: ShineConfig.none,
            tilt: const TiltConfig(maxAngle: 32),
            edge: edge,
            shape: shape,
            light: light,
            shadow: const ShadowConfig(color: Color(0xCC000000)),
            child: const _Face(),
          ),
          tilt: const Offset(-0.8, 0.5),
        );
        await _expectScene('shape_$name');
      });
    }
  });

  group('spun over the top', () {
    for (final (name, degrees) in const [('60', 60.0), ('180', 180.0)]) {
      _golden(name, (tester) async {
        await _pumpScene(
          tester,
          (c) => TiltShineCard(
            controller: c..spinXTo(degrees, animate: false),
            shine: ShineConfig.none,
            edge: const EdgeConfig(thickness: 10),
            back: const _Face(back: true),
            child: const _Face(),
          ),
          tilt: Offset.zero,
        );
        await _expectScene('spin_x_$name');
      });
    }
  });

  _golden('TiltParallax layers', (tester) async {
    await _pumpScene(
      tester,
      (c) => TiltShineCard(
        controller: c,
        shine: ShineConfig.none,
        child: const Stack(
          fit: StackFit.expand,
          children: [
            _Face(),
            Center(
              child: TiltParallax(
                depth: 18,
                child: SizedBox.square(
                  dimension: 50,
                  child: ColoredBox(color: Color(0xFF00E5FF)),
                ),
              ),
            ),
            Align(
              alignment: Alignment(0.6, -0.6),
              child: TiltParallax(
                depth: -10,
                scale: 1.2,
                child: SizedBox.square(
                  dimension: 24,
                  child: ColoredBox(color: Color(0xFFFF4081)),
                ),
              ),
            ),
          ],
        ),
      ),
      tilt: const Offset(1, 0.5),
    );
    await _expectScene('parallax');
  });
}
