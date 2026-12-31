import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'scene.dart';

const _bounds = Rect.fromLTWH(0, 0, 200, 300);
const _frame = TiltFrame(tilt: Offset(0.4, -0.3), presence: 1, maxAngle: 20);

const _shines = <String, ShineConfig>{
  'studio': ShineConfig.environment(),
  'sunset': ShineConfig.environment(map: EnvironmentMap.sunset(roughness: 0.5)),
  'hologram': ShineConfig.securityHologram(),
};

Widget _card(
  ShineConfig shine, {
  TiltShineController? controller,
  Color color = const Color(0xFF404040),
}) => scene(
  TiltShineCard(
    shine: shine,
    controller: controller,
    shadow: null,
    borderRadius: BorderRadius.zero,
    tilt: const TiltConfig(maxAngle: 15, perspective: 0),
    child: ColoredBox(color: color),
  ),
);

Future<void> _preload(WidgetTester tester, ShineConfig shine) =>
    tester.runAsync(() => TiltShineShaders.preload([shine]));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(ShaderPrograms.reset);

  test('are custom shines with their own colours', () {
    for (final shine in _shines.values) {
      expect(shine.type, ShineType.custom);
      expect(shine.effectiveColors.length, inInclusiveRange(2, 4));
      expect(shine.effectiveBlendMode, BlendMode.srcATop);
    }
    expect(
      _shines['sunset']!.effectiveColors,
      EnvironmentMap.sunsetColors,
      reason: 'the colours depend on the environment',
    );
    expect(
      const ShineConfig.custom(EnvironmentEffect.new).effectiveColors,
      EnvironmentMap.studioColors,
    );
  });

  test('== and copyWith', () {
    const a = ShineConfig.environment(map: EnvironmentMap.sunset());
    expect(a, isNot(const ShineConfig.environment()));
    expect(a.copyWith(intensity: 0.1).environment, a.environment);
    expect(a.copyWith(type: ShineType.glare).environment, isNull);
    expect(
      a.copyWith(environment: const EnvironmentMap.studio()),
      const ShineConfig.environment(),
    );
    const h = ShineConfig.securityHologram(
      hologram: SecurityHologram(sealSize: 0.3),
    );
    expect(h, isNot(const ShineConfig.securityHologram()));
    expect(h.copyWith(intensity: 0.1).hologram, h.hologram);
    expect(h.copyWith(layers: const []).hologram, isNull);
    // Not const, to compare by value.
    // ignore: prefer_const_constructors
    final copy = EnvironmentMap.studio(roughness: 0.2);
    expect(copy, const EnvironmentMap.studio(roughness: 0.2));
    expect(copy.hashCode, const EnvironmentMap.studio(roughness: 0.2).hashCode);
  });

  testWidgets('every shader takes its uniforms, with any number of colours', (
    tester,
  ) async {
    for (final MapEntry(key: name, value: shine) in _shines.entries) {
      await _preload(tester, shine);
      final effect = ShineEffect.forConfig(shine);
      for (var n = 1; n <= 4; n++) {
        final config = shine.copyWith(
          colors: Colors.primaries.take(n).toList(),
        );
        expect(
          effect.createShader(_bounds, _frame, config, 0.5),
          isA<ui.FragmentShader>(),
          reason: name,
        );
        expect(
          effect.createShader(
            _bounds,
            _frame,
            config.copyWith(useShader: false),
            0.5,
          ),
          isA<ui.Gradient>(),
          reason: name,
        );
      }
      effect.dispose();
    }
  });

  for (final MapEntry(key: name, value: shine) in _shines.entries) {
    testWidgets('$name shows on dark and light cards and moves', (
      tester,
    ) async {
      await _preload(tester, shine);
      for (final color in const [Color(0xFF101010), Color(0xFFFFFFFF)]) {
        final controller = TiltShineController();
        await tester.pumpWidget(
          _card(shine, controller: controller, color: color),
        );
        final flat = await readScene(tester);
        controller.setTilt(const Offset(0.5, 0));
        await tester.pumpAndSettle();
        final tilted = await readScene(tester);
        var changed = 0, moved = 0;
        for (var x = 60; x < 140; x += 4) {
          for (var y = 55; y < 185; y += 5) {
            if (_differs(flat(x, y), color)) changed++;
            if (_differs(flat(x, y), tilted(x, y))) moved++;
          }
        }
        expect(changed, greaterThan(150), reason: 'on $color');
        expect(moved, greaterThan(100), reason: 'on $color');
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  group('environment image', () {
    // Left red, right green; the seam is in front of the card.
    Future<MemoryImage> halves(WidgetTester tester) => paintedImage(
      tester,
      (canvas) => canvas
        ..drawRect(
          const Rect.fromLTWH(0, 0, 64, 64),
          Paint()..color = const Color(0xFFFF0000),
        )
        ..drawRect(
          const Rect.fromLTWH(64, 0, 64, 64),
          Paint()..color = const Color(0xFF00FF00),
        ),
      width: 128,
      height: 64,
    );

    testWidgets('slides with the tilt and wraps with the spin', (tester) async {
      final image = await halves(tester);
      final shine = ShineConfig.environment(
        intensity: 1,
        map: EnvironmentMap.panorama(image, distortion: 0, fresnel: 0),
      );
      await _preload(tester, shine);
      final controller = TiltShineController();
      await tester.pumpWidget(_card(shine, controller: controller));
      await settleImages(tester);
      var pixel = await readScene(tester);
      expect(pixel(60, 120).r, greaterThan(pixel(60, 120).g + 0.3));
      expect(pixel(140, 120).g, greaterThan(pixel(140, 120).r + 0.3));

      controller.setTilt(const Offset(1, 0));
      await tester.pumpAndSettle();
      final right = (await readScene(tester))(100, 120);
      controller.setTilt(const Offset(-1, 0));
      await tester.pumpAndSettle();
      final left = (await readScene(tester))(100, 120);
      // One side of the panorama fills the card at each end.
      expect((right.r - right.g).sign, -(left.r - left.g).sign);
      expect((right.r - right.g).abs(), greaterThan(0.3));

      // Turned over, the card is the same mirror again.
      controller.setTilt(Offset.zero);
      controller.spinTo(180);
      await tester.pumpAndSettle();
      pixel = await readScene(tester);
      expect(pixel(60, 120).r, greaterThan(pixel(60, 120).g + 0.3));
      expect(pixel(140, 120).g, greaterThan(pixel(140, 120).r + 0.3));
    });

    testWidgets('roughness blurs it', (tester) async {
      final image = await halves(tester);
      Future<int> mixed(double roughness) async {
        final shine = ShineConfig.environment(
          intensity: 1,
          map: EnvironmentMap.panorama(
            image,
            roughness: roughness,
            distortion: 0,
          ),
        );
        await _preload(tester, shine);
        await tester.pumpWidget(_card(shine));
        await settleImages(tester);
        final pixel = await readScene(tester);
        await tester.pumpWidget(const SizedBox());
        // The pixels that are neither red nor green.
        return [
          for (var x = 52; x < 148; x++) pixel(x, 120),
        ].where((c) => (c.r - c.g).abs() < 0.35).length;
      }

      final sharp = await mixed(0);
      expect(await mixed(0.7), greaterThan(sharp + 8));
      expect(tester.takeException(), isNull);
    });

    testWidgets('one that cannot be loaded leaves the studio', (tester) async {
      final shine = ShineConfig.environment(
        map: EnvironmentMap.picture(MemoryImage(Uint8List.fromList([1, 2]))),
      );
      await _preload(tester, shine);
      await tester.pumpWidget(_card(shine));
      await settleImages(tester);
      // Reported like any other broken image.
      expect(tester.takeException(), isNotNull);
      await tester.pump();
      final pixel = await readScene(tester);
      expect(_differs(pixel(100, 120), const Color(0xFF404040)), isTrue);
    });

    testWidgets('does not take over the maps of another shine', (tester) async {
      final image = await halves(tester);
      final maps = ShineConfig.textured(MaterialMaps(foil: image));
      final studio = ShineConfig.environment(
        intensity: 1,
        map: EnvironmentMap.panorama(MemoryImage(Uint8List.fromList([3]))),
      );
      await _preload(tester, maps);
      await _preload(tester, studio);
      await tester.pumpWidget(_card(maps));
      await settleImages(tester);
      await tester.pumpWidget(_card(studio));
      final c = (await readScene(tester))(60, 150);
      expect((c.r - c.g).abs(), lessThan(0.2));
      await settleImages(tester);
      tester.takeException();
    });
  });

  group('SecurityHologram', () {
    test('reveals the artwork only around its angle', () {
      const hologram = SecurityHologram();
      expect(hologram.revealed(hologram.revealAt), 1);
      expect(hologram.revealed(Offset.zero), 0);
      expect(hologram.revealed(-hologram.revealAt), 0);
      expect(
        hologram.revealed(hologram.revealAt + const Offset(0.35, 0)),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('your artwork shows at that angle and nowhere else', (
      tester,
    ) async {
      // White on the left, transparent on the right.
      final mask = await paintedImage(
        tester,
        (canvas) => canvas.drawRect(
          const Rect.fromLTWH(0, 0, 16, 32),
          Paint()..color = const Color(0xFFFFFFFF),
        ),
      );
      final shine = ShineConfig.securityHologram(
        intensity: 1,
        hologram: SecurityHologram(
          artwork: mask,
          sealSize: 1,
          revealAt: const Offset(0.8, 0),
          revealRange: 0.4,
        ),
      );
      await _preload(tester, shine);
      final controller = TiltShineController();
      await tester.pumpWidget(_card(shine, controller: controller));
      await settleImages(tester);
      double average(Color Function(int, int) pixel, int from) {
        var sum = 0.0;
        for (var x = from; x < from + 16; x++) {
          for (var y = 112; y < 128; y++) {
            sum += luma(pixel(x, y));
          }
        }
        return sum / 256;
      }

      controller.setTilt(const Offset(0.8, 0));
      await tester.pumpAndSettle();
      var pixel = await readScene(tester);
      expect(average(pixel, 78), greaterThan(average(pixel, 106) + 0.4));
      controller.setTilt(const Offset(-0.8, 0));
      await tester.pumpAndSettle();
      pixel = await readScene(tester);
      expect(average(pixel, 78), closeTo(average(pixel, 106), 0.25));
    });
  });
}

bool _differs(Color a, Color b) =>
    (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs() > 0.03;
