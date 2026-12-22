import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

/// Counts how many effects exist, are painted and are disposed.
class _CountingEffect extends ShineEffect {
  _CountingEffect() {
    created++;
  }

  static int created = 0;
  static int disposed = 0;
  static int painted = 0;

  static void reset() => created = disposed = painted = 0;

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    painted++;
    return LinearGradient(
      colors: [Color.fromRGBO(255, 255, 255, opacity), const Color(0x00FFFFFF)],
    ).createShader(bounds);
  }

  @override
  void dispose() => disposed++;
}

class _OtherEffect extends _CountingEffect {}

Widget _app(Widget child) => MaterialApp(
  home: Center(child: SizedBox(width: 200, height: 300, child: child)),
);

const _content = ColoredBox(color: Color(0xFF345747));

void main() {
  setUp(_CountingEffect.reset);

  group('ShineConfig.custom', () {
    test('is const, typed custom and compares by factory', () {
      const a = ShineConfig.custom(_CountingEffect.new, intensity: 0.6);
      const b = ShineConfig.custom(_CountingEffect.new, intensity: 0.6);
      const c = ShineConfig.custom(_OtherEffect.new, intensity: 0.6);
      expect(a.type, ShineType.custom);
      expect(a.effect, isNotNull);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      // A non-const tear-off of the same constructor is equal too.
      // ignore: prefer_const_constructors
      expect(ShineConfig.custom(_CountingEffect.new, intensity: 0.6), a);
    });

    test('defaults for colours and blend mode', () {
      const config = ShineConfig.custom(_CountingEffect.new);
      expect(config.effectiveColors, const [Color(0xFFFFFFFF)]);
      expect(config.effectiveBlendMode, BlendMode.srcATop);
    });

    test('requires an effect exactly for ShineType.custom', () {
      expect(
        () => ShineConfig(type: ShineType.custom),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => ShineConfig(effect: _CountingEffect.new),
        throwsA(isA<AssertionError>()),
      );
    });

    test('ShineEffect.forConfig calls the factory', () {
      final effect = ShineEffect.forConfig(
        const ShineConfig.custom(_CountingEffect.new),
      );
      expect(effect, isA<_CountingEffect>());
      expect(
        ShineEffect.forConfig(const ShineConfig.gold()),
        isA<MetallicEffect>(),
      );
      expect(ShineEffect.forType(ShineType.custom), isA<NoShineEffect>());
    });

    test('copyWith keeps, sets and drops the effect', () {
      const custom = ShineConfig.custom(_CountingEffect.new);
      expect(custom.copyWith(intensity: 0.9).effect, custom.effect);

      final fromGlare = const ShineConfig().copyWith(effect: _OtherEffect.new);
      expect(fromGlare.type, ShineType.custom);
      expect(fromGlare.effect, isNotNull);

      final backToGlare = custom.copyWith(type: ShineType.glare);
      expect(backToGlare.type, ShineType.glare);
      expect(backToGlare.effect, isNull);
    });
  });

  testWidgets('each card owns, paints and disposes its own effect', (
    tester,
  ) async {
    const config = ShineConfig.custom(_CountingEffect.new, alwaysVisible: true);
    Widget build(ShineConfig shine, {bool twoCards = true}) => _app(
      Row(
        children: [
          Expanded(
            child: TiltShineCard(shine: shine, child: _content),
          ),
          if (twoCards)
            const Expanded(
              child: TiltShineCard(shine: config, child: _content),
            ),
        ],
      ),
    );

    await tester.pumpWidget(build(config));
    expect(_CountingEffect.created, 2, reason: 'one effect per card');
    expect(_CountingEffect.painted, greaterThan(0));

    // An equal config keeps the effect.
    await tester.pumpWidget(
      build(const ShineConfig.custom(_CountingEffect.new, alwaysVisible: true)),
    );
    expect(_CountingEffect.created, 2);
    expect(_CountingEffect.disposed, 0);

    // Another factory replaces it; the old one is disposed.
    await tester.pumpWidget(
      build(const ShineConfig.custom(_OtherEffect.new, alwaysVisible: true)),
    );
    expect(_CountingEffect.created, 3);
    expect(_CountingEffect.disposed, 1);

    // A built-in type disposes it too.
    await tester.pumpWidget(build(const ShineConfig.gold()));
    expect(_CountingEffect.disposed, 2);

    // Removing the cards disposes the rest.
    await tester.pumpWidget(const SizedBox());
    expect(_CountingEffect.disposed, _CountingEffect.created);
  });

  testWidgets('TiltShine paints a custom effect', (tester) async {
    await tester.pumpWidget(
      _app(
        const TiltShineCard(
          shine: ShineConfig.none,
          child: TiltShine(
            shine: ShineConfig.custom(_CountingEffect.new, alwaysVisible: true),
            child: _content,
          ),
        ),
      ),
    );
    expect(_CountingEffect.created, 1);
    expect(_CountingEffect.painted, greaterThan(0));

    await tester.pumpWidget(const SizedBox());
    expect(_CountingEffect.disposed, 1);
  });
}
