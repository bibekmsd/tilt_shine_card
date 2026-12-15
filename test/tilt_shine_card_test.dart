import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _cardKey = Key('card');

Widget _app(Widget card) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 200, height: 300, child: card)),
  ),
);

Widget _content() => const ColoredBox(
  color: Color(0xFF345747),
  child: Center(child: Text('Premium Card')),
);

void main() {
  testWidgets('renders its child', (tester) async {
    await tester.pumpWidget(_app(TiltShineCard(child: _content())));
    expect(find.text('Premium Card'), findsOneWidget);
  });

  testWidgets('touch drag tilts toward the finger and resets on release', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(key: _cardKey, controller: controller, child: _content()),
      ),
    );

    final rect = tester.getRect(find.byKey(_cardKey));
    final gesture = await tester.startGesture(rect.center);
    await gesture.moveTo(rect.topRight + const Offset(-1, 1));
    await tester.pumpAndSettle();

    expect(controller.tilt.dx, greaterThan(0.9));
    expect(controller.tilt.dy, lessThan(-0.9));
    expect(controller.presence, 1);
    expect(controller.angles.y, greaterThan(18));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);
    expect(controller.presence, 0);
  });

  testWidgets('mouse hover tilts and exit resets', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(key: _cardKey, controller: controller, child: _content()),
      ),
    );
    final rect = tester.getRect(find.byKey(_cardKey));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(rect.centerLeft + const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(controller.tilt.dx, lessThan(-0.9));

    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);
  });

  testWidgets('enableTouch: false ignores touch', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          tilt: const TiltConfig(enableTouch: false),
          child: _content(),
        ),
      ),
    );
    final rect = tester.getRect(find.byKey(_cardKey));
    final gesture = await tester.startGesture(rect.topLeft);
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);
    await gesture.up();
  });

  testWidgets('resetOnRelease: false keeps the angle', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          tilt: const TiltConfig(resetOnRelease: false),
          child: _content(),
        ),
      ),
    );
    final rect = tester.getRect(find.byKey(_cardKey));
    final gesture = await tester.startGesture(rect.center);
    await gesture.moveTo(rect.bottomCenter - const Offset(0, 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.tilt.dy, greaterThan(0.9));
  });

  testWidgets('controller rotates, freezes and resets', (tester) async {
    final controller = TiltShineController();
    var notifications = 0;
    controller.addListener(() => notifications++);
    await tester.pumpWidget(
      _app(
        TiltShineCard(key: _cardKey, controller: controller, child: _content()),
      ),
    );

    controller.setAngles(x: 10, y: -10);
    await tester.pumpAndSettle();
    expect(controller.angles.x, closeTo(10, 1e-9));
    expect(controller.angles.y, closeTo(-10, 1e-9));
    expect(notifications, greaterThan(0));

    controller.freeze();
    final before = controller.tilt;
    final rect = tester.getRect(find.byKey(_cardKey));
    final gesture = await tester.startGesture(rect.topLeft);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.tilt, before, reason: 'frozen cards ignore input');

    controller.unfreeze();
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);

    controller.setTilt(const Offset(0.5, 0.5), animate: false);
    await tester.pump();
    expect(controller.tilt, const Offset(0.5, 0.5));
  });

  testWidgets('TiltScope, TiltParallax and TiltShine follow the tilt', (
    tester,
  ) async {
    final controller = TiltShineController();
    TiltFrame? seen;
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          shine: ShineConfig.none,
          child: Stack(
            children: [
              _content(),
              const TiltParallax(depth: 20, child: SizedBox(key: Key('layer'))),
              TiltShine(
                shine: const ShineConfig.holographic(useShader: false),
                child: Builder(
                  builder: (context) {
                    seen = TiltScope.of(context);
                    return const Text('logo');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    controller.setTilt(const Offset(1, -0.5), animate: false);
    await tester.pump();

    expect(seen!.tilt, const Offset(1, -0.5));
    final transform = tester.widget<Transform>(
      find
          .ancestor(
            of: find.byKey(const Key('layer')),
            matching: find.byType(Transform),
          )
          .first,
    );
    final translation = transform.transform.getTranslation();
    expect(translation.x, closeTo(20, 1e-6));
    expect(translation.y, closeTo(-10, 1e-6));
  });

  testWidgets('child state survives shine and shadow changes', (tester) async {
    Widget build(ShineConfig shine, ShadowConfig? shadow) => _app(
      TiltShineCard(shine: shine, shadow: shadow, child: const _Counter()),
    );
    await tester.pumpWidget(build(const ShineConfig(), null));
    await tester.tap(find.byType(_Counter));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);

    await tester.pumpWidget(build(ShineConfig.none, const ShadowConfig()));
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('capturePng returns a PNG larger than the card', (tester) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          shine: const ShineConfig.holographic(useShader: false),
          shadow: const ShadowConfig(),
          child: _content(),
        ),
      ),
    );
    controller.setAngles(x: 10, y: 15, animate: false);
    await tester.pump();

    final bytes = await tester.runAsync(
      () => controller.capturePng(pixelRatio: 1),
    );
    expect(bytes, isNotNull);
    // PNG signature.
    expect(bytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    // Width is stored big-endian at byte 16.
    final width =
        (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
    expect(width, greaterThan(200));
  });

  testWidgets('TiltCard shortcut works', (tester) async {
    await tester.pumpWidget(_app(TiltCard(child: _content())));
    expect(find.byType(TiltShineCard), findsOneWidget);
  });

  testWidgets('reduce motion disables pointer tilt', (tester) async {
    final controller = TiltShineController();
    Widget build({required bool respect}) => MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: _app(
        TiltShineCard(
          key: _cardKey,
          controller: controller,
          tilt: TiltConfig(respectReducedMotion: respect),
          child: _content(),
        ),
      ),
    );

    await tester.pumpWidget(build(respect: true));
    final rect = tester.getRect(find.byKey(_cardKey));
    var gesture = await tester.startGesture(rect.center);
    await gesture.moveTo(rect.topRight + const Offset(-1, 1));
    await tester.pumpAndSettle();
    expect(controller.tilt, Offset.zero);
    await gesture.up();

    // Developers can opt out.
    await tester.pumpWidget(build(respect: false));
    gesture = await tester.startGesture(rect.center);
    await gesture.moveTo(rect.topRight + const Offset(-1, 1));
    await tester.pumpAndSettle();
    expect(controller.tilt.dx, greaterThan(0.9));
    await gesture.up();
  });

  test('controller stores tilt until attached', () {
    final controller = TiltShineController();
    controller.setTilt(const Offset(2, -2));
    expect(controller.tilt, const Offset(1, -1));
    expect(() => controller.captureImage(), throwsStateError);
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => count++),
    child: ColoredBox(
      color: const Color(0xFF000000),
      child: Center(child: Text('$count')),
    ),
  );
}
