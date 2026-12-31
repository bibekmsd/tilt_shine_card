// Pixel tests for bent cards and for the glass fallback; see
// goldens_test.dart. The refraction shader needs Impeller, which the test
// engine does not use here, so it has no golden.
@Tags(['golden'])
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _sceneKey = Key('scene');

class _Stripes extends CustomPainter {
  const _Stripes(this.colors, this.width);

  final List<Color> colors;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i * width < size.width; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * width, 0, width, size.height),
        Paint()..color = colors[i % colors.length],
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes oldDelegate) => false;
}

const _face = CustomPaint(
  painter: _Stripes([Color(0xFF283593), Color(0xFFAD1457)], 20),
);

Future<void> _expectGolden(
  WidgetTester tester,
  String name,
  List<Widget> cards, {
  Widget? background,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(200.0 * cards.length, 240);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: _sceneKey,
        child: ColoredBox(
          color: const Color(0xFFE8EAF0),
          child: Stack(
            children: [
              if (background != null) Positioned.fill(child: background),
              Row(
                children: [
                  for (final card in cards)
                    Expanded(
                      child: Center(
                        child: SizedBox(width: 130, height: 180, child: card),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  debugDisableShadows = false;
  try {
    // Paint again, now with soft shadows.
    unawaited(tester.binding.reassembleApplication());
    await tester.pump();
    await expectLater(
      find.byKey(_sceneKey),
      matchesGoldenFile('goldens/$name.png'),
    );
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  TiltShineController at(Offset tilt, [double spin = 0]) {
    final controller = TiltShineController()
      ..setTilt(tilt, animate: false)
      ..spinTo(spin, animate: false);
    addTearDown(controller.dispose);
    return controller;
  }

  testWidgets('bend', (tester) async {
    Widget card(BendConfig bend, [Offset tilt = Offset.zero, double s = 0]) =>
        TiltShineCard(
          controller: at(tilt, s),
          bend: bend,
          shine: ShineConfig.none,
          shadow: const ShadowConfig(),
          child: _face,
        );
    await _expectGolden(tester, 'bend', [
      card(const BendConfig(amount: 0.8)),
      card(const BendConfig(amount: -0.8, angle: 90)),
      card(const BendConfig(amount: 0.8, angle: 45), const Offset(0.6, -0.4)),
      card(const BendConfig(followTilt: 0.8), Offset.zero, 60),
    ]);
  }, skip: !Platform.isMacOS);

  testWidgets('refraction fallback', (tester) async {
    Widget card(RefractionConfig refraction, Offset tilt, [EdgeConfig? edge]) =>
        TiltShineCard(
          controller: at(tilt),
          refraction: refraction,
          edge: edge,
          shine: ShineConfig.none,
          shadow: const ShadowConfig(),
          child: const SizedBox.expand(),
        );
    await _expectGolden(
      tester,
      'refraction_fallback',
      [
        card(const RefractionConfig(useShader: false), Offset.zero),
        card(
          const RefractionConfig(useShader: false, tint: Color(0x553A86FF)),
          const Offset(0.8, 0.5),
        ),
        card(
          const RefractionConfig(useShader: false, rim: 1),
          const Offset(-0.8, 0.3),
          const EdgeConfig(thickness: 10, color: Color(0xFFBFE3FF)),
        ),
      ],
      background: const CustomPaint(
        painter: _Stripes([
          Color(0xFF14213D),
          Color(0xFFE63946),
          Color(0xFF2A9D8F),
          Color(0xFFF4A261),
        ], 14),
      ),
    );
  }, skip: !Platform.isMacOS);
}
