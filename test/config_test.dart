import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

void main() {
  test('TiltConfig equality and copyWith', () {
    const a = TiltConfig();
    expect(a, const TiltConfig());
    final b = a.copyWith(maxAngle: 10);
    expect(b.maxAngle, 10);
    expect(b, isNot(a));
    expect(b.copyWith(maxAngle: 20), a);
    expect(a.maxAngleRadians, closeTo(0.349, 0.001));
  });

  test('ShineConfig defaults per type', () {
    expect(const ShineConfig().effectiveColors, [const Color(0xFFFFFFFF)]);
    expect(
      const ShineConfig(type: ShineType.metallic).effectiveColors,
      ShineConfig.silverColors,
    );
    expect(
      const ShineConfig.holographic().effectiveColors,
      ShineConfig.holographicColors,
    );
    expect(const ShineConfig().effectiveBlendMode, BlendMode.srcATop);
    expect(
      const ShineConfig(
        type: ShineType.metallic,
        blendMode: BlendMode.plus,
      ).effectiveBlendMode,
      BlendMode.plus,
    );
  });

  test('ShineConfig.glare keeps its colour', () {
    final c = ShineConfig.glare(color: const Color(0xFFFF0000));
    expect(c.effectiveColors, [const Color(0xFFFF0000)]);
    expect(c, ShineConfig.glare(color: const Color(0xFFFF0000)));
  });

  group('ShineEffect.opacity', () {
    const config = ShineConfig(intensity: 0.5);

    test('is zero when idle and flat', () {
      expect(ShineEffect.opacity(TiltFrame.zero, config), 0);
    });

    test('follows presence', () {
      expect(ShineEffect.opacity(const TiltFrame(presence: 1), config), 0.5);
    });

    test('is full when alwaysVisible', () {
      expect(
        ShineEffect.opacity(
          TiltFrame.zero,
          config.copyWith(alwaysVisible: true),
        ),
        0.5,
      );
    });
  });

  test('ShadowConfig shifts opposite to the tilt', () {
    const s = ShadowConfig(offset: Offset(0, 10), maxShift: 10);
    expect(s.toBoxShadow(const Offset(1, 0)).offset, const Offset(-10, 10));
  });
}
