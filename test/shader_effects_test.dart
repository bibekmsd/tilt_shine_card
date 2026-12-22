import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _bounds = Rect.fromLTWH(0, 0, 200, 300);
const _frame = TiltFrame(tilt: Offset(0.4, -0.3), presence: 1, maxAngle: 20);

/// The shader effects, with their constructors and expected defaults.
final _presets =
    <
      ({
        String name,
        ShineType type,
        ShineConfig config,
        List<Color> colors,
        BlendMode blendMode,
        Type effect,
      })
    >[
      (
        name: 'holographic',
        type: ShineType.holographic,
        config: const ShineConfig.holographic(),
        colors: ShineConfig.holographicColors,
        blendMode: BlendMode.overlay,
        effect: HolographicEffect,
      ),
      (
        name: 'cosmos',
        type: ShineType.cosmos,
        config: const ShineConfig.cosmos(),
        colors: ShineConfig.cosmosColors,
        blendMode: BlendMode.screen,
        effect: CosmosEffect,
      ),
      (
        name: 'galaxy',
        type: ShineType.galaxy,
        config: const ShineConfig.galaxy(),
        colors: ShineConfig.galaxyColors,
        blendMode: BlendMode.screen,
        effect: GalaxyEffect,
      ),
      (
        name: 'etched',
        type: ShineType.etched,
        config: const ShineConfig.etched(),
        colors: ShineConfig.etchedColors,
        blendMode: BlendMode.screen,
        effect: EtchedEffect,
      ),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(ShaderPrograms.reset);

  group('ShineConfig presets', () {
    test('constructors and defaults', () {
      for (final p in _presets) {
        final c = p.config;
        expect(c.type, p.type, reason: p.name);
        expect(c.useShader, isTrue, reason: p.name);
        expect(c.alwaysVisible, isTrue, reason: p.name);
        expect(c.colors, isNull, reason: p.name);
        expect(c.effectiveColors, p.colors, reason: p.name);
        expect(c.effectiveBlendMode, p.blendMode, reason: p.name);
        expect(p.colors, hasLength(4), reason: p.name);
        // The generic constructor gives the same defaults.
        expect(
          ShineConfig(type: p.type).effectiveColors,
          p.colors,
          reason: p.name,
        );
      }
      expect(const ShineConfig.cosmos().intensity, 0.55);
      expect(const ShineConfig.galaxy().intensity, 0.5);
      expect(const ShineConfig.etched().intensity, 0.6);
    });

    test('== and hashCode', () {
      expect(const ShineConfig.cosmos(), const ShineConfig.cosmos());
      expect(
        const ShineConfig.cosmos().hashCode,
        const ShineConfig.cosmos().hashCode,
      );
      expect(
        const ShineConfig.galaxy(intensity: 0.7, colors: [Colors.red]),
        // Not const on purpose: equal values, separate instances.
        // ignore: prefer_const_constructors
        ShineConfig.galaxy(intensity: 0.7, colors: [Colors.red]),
      );
      expect(const ShineConfig.cosmos(), isNot(const ShineConfig.galaxy()));
      expect(
        const ShineConfig.etched(),
        isNot(const ShineConfig.etched(useShader: false)),
      );
      expect(
        const ShineConfig.etched(),
        isNot(const ShineConfig.etched(alwaysVisible: false)),
      );
    });

    test('copyWith switches between presets and keeps other fields', () {
      const holo = ShineConfig.holographic(intensity: 0.7);
      final cosmos = holo.copyWith(type: ShineType.cosmos);
      expect(cosmos, const ShineConfig.cosmos(intensity: 0.7));
      expect(cosmos.effectiveColors, ShineConfig.cosmosColors);

      final custom = const ShineConfig.etched().copyWith(
        colors: const [Colors.amber],
        useShader: false,
      );
      expect(custom.type, ShineType.etched);
      expect(custom.effectiveColors, const [Colors.amber]);
      expect(custom.useShader, isFalse);
      expect(
        custom.copyWith(clearColors: true).effectiveColors,
        ShineConfig.etchedColors,
      );
    });

    test('ShineEffect.forConfig and forType create the matching effect', () {
      for (final p in _presets) {
        expect(
          ShineEffect.forConfig(p.config).runtimeType,
          p.effect,
          reason: p.name,
        );
        expect(
          ShineEffect.forType(p.type).runtimeType,
          p.effect,
          reason: p.name,
        );
      }
    });
  });

  group('shaders', () {
    test(
      'every bundled shader compiles, loads and takes the uniforms',
      () async {
        for (final p in _presets) {
          final program = await ShaderPrograms.load(p.name);
          expect(program, isNotNull, reason: '${p.name}.frag did not load');

          final effect = ShineEffect.forConfig(p.config) as ShaderShineEffect;
          expect(effect.programName, p.name);
          expect(effect.usesShader, isTrue);
          // Writing all 23 uniform floats throws if the layout differs.
          final shader = effect.createShader(_bounds, _frame, p.config, 0.8);
          expect(shader, isA<ui.FragmentShader>(), reason: p.name);
          effect.dispose();
        }
      },
    );

    test('HolographicShader uses the shared cache', () async {
      final program = await HolographicShader.load();
      expect(program, isNotNull);
      expect(
        HolographicShader.program,
        same(ShaderPrograms.get('holographic')),
      );
      HolographicShader.reset();
      expect(HolographicShader.program, isNull);
    });

    test('gradient fallback with useShader: false', () async {
      for (final p in _presets) {
        await ShaderPrograms.load(p.name);
        final config = p.config.copyWith(useShader: false);
        final effect = ShineEffect.forConfig(config) as ShaderShineEffect;
        final shader = effect.createShader(_bounds, _frame, config, 0.8);
        expect(shader, isA<ui.Gradient>(), reason: p.name);
        effect.dispose();
      }
    });

    test('gradient fallback while the shader is missing', () {
      ShaderPrograms.reset();
      for (final p in _presets) {
        final effect = ShineEffect.forConfig(p.config) as ShaderShineEffect;
        expect(effect.usesShader, isFalse, reason: p.name);
        final shader = effect.createShader(_bounds, _frame, p.config, 0.8);
        expect(shader, isA<ui.Gradient>(), reason: p.name);
        // A single colour still makes a valid gradient.
        final one = p.config.copyWith(colors: const [Colors.white]);
        expect(
          effect.createShader(_bounds, _frame, one, 0.8),
          isA<ui.Gradient>(),
          reason: '${p.name} with one colour',
        );
        effect.dispose();
      }
    });
  });

  for (final p in _presets) {
    for (final useShader in [true, false]) {
      testWidgets('${p.name} renders on a card and TiltShine '
          '(useShader: $useShader)', (tester) async {
        final config = p.config.copyWith(useShader: useShader);
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 200,
                height: 300,
                child: TiltShineCard(
                  shine: config,
                  child: TiltShine(
                    shine: config,
                    child: const ColoredBox(color: Colors.indigo),
                  ),
                ),
              ),
            ),
          ),
        );
        // Let the shader load, then paint with it.
        await tester.runAsync(() => ShaderPrograms.load(p.name));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
