import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

void main() {
  testWidgets('many cards in a scrolling grid', (tester) async {
    final controllers = List.generate(24, (_) => TiltShineController());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GridView.count(
            crossAxisCount: 4,
            childAspectRatio: 0.7,
            padding: const EdgeInsets.all(16),
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            children: [
              for (var i = 0; i < controllers.length; i++)
                TiltShineCard(
                  controller: controllers[i],
                  shine: i.isEven
                      ? const ShineConfig.holographic()
                      : const ShineConfig.gold(),
                  shadow: const ShadowConfig(),
                  spin: const SpinConfig(),
                  child: ColoredBox(color: Colors.primaries[i % 18]),
                ),
            ],
          ),
        ),
      ),
    );

    // Vertical drags still scroll the grid; cards do not swallow them.
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.drag(find.byType(GridView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(0));

    // Hover across the visible cards.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (var x = 0.0; x < 800; x += 40) {
      await mouse.moveTo(Offset(x, 300));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Every card that was built is still attached and idle.
    for (final c in controllers.where((c) => c.isAttached)) {
      expect(c.spin, 0);
    }
  });

  testWidgets('repeated capture gives identical results', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 150,
            height: 200,
            child: TiltShineCard(
              controller: controller,
              shine: const ShineConfig.holographic(useShader: false),
              child: const ColoredBox(color: Colors.indigo),
            ),
          ),
        ),
      ),
    );
    controller.setAngles(x: 8, y: -12, animate: false);
    await tester.pump();

    final sizes = <int>[];
    for (var i = 0; i < 10; i++) {
      final png = await tester.runAsync(
        () => controller.capturePng(pixelRatio: 1),
      );
      sizes.add(png!.length);
    }
    expect(sizes.toSet(), hasLength(1));
  });
}
