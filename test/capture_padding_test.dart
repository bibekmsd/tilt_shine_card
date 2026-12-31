import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _red = ColoredBox(color: Color(0xFFFF0000));

Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  Size size = const Size(200, 300),
}) => tester.pumpWidget(
  MaterialApp(
    home: Center(
      child: SizedBox.fromSize(size: size, child: card),
    ),
  ),
);

/// The padding of a default capture, from the size of its image.
Future<Size> _defaultPadding(
  WidgetTester tester,
  TiltShineController controller,
  Size size,
) async {
  final image = (await tester.runAsync(
    () => controller.captureImage(pixelRatio: 1),
  ))!;
  final padding = Size(
    (image.width - size.width) / 2,
    (image.height - size.height) / 2,
  );
  image.dispose();
  return padding;
}

/// The padding that everything the card paints needs, on the sides that need
/// the most.
Future<Size> _neededPadding(
  WidgetTester tester,
  TiltShineController controller,
  Size size,
) async {
  const room = 500.0;
  final bounds = (await tester.runAsync(() async {
    final image = await controller.captureImage(
      pixelRatio: 1,
      padding: const EdgeInsets.all(room),
    );
    final data = (await image.toByteData())!;
    var left = image.width, right = -1, top = image.height, bottom = -1;
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (data.getUint8((y * image.width + x) * 4 + 3) == 0) continue;
        left = math.min(left, x);
        right = math.max(right, x + 1);
        top = math.min(top, y);
        bottom = math.max(bottom, y + 1);
      }
    }
    image.dispose();
    return Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right.toDouble(),
      bottom.toDouble(),
    );
  }))!;
  return Size(
    math.max(room - bounds.left, bounds.right - room - size.width),
    math.max(room - bounds.top, bounds.bottom - room - size.height),
  );
}

void main() {
  /// Checks that a default capture of [card] shows all that it paints.
  Future<void> expectNothingCut(
    WidgetTester tester,
    TiltShineController controller,
    Widget card, {
    Size size = const Size(200, 300),
    Duration after = Duration.zero,
  }) async {
    addTearDown(controller.dispose);
    // Tests draw shadows without their blur otherwise.
    debugDisableShadows = false;
    await _pump(tester, card, size: size);
    if (after > Duration.zero) await tester.pump(after);
    final needed = await _neededPadding(tester, controller, size);
    debugDisableShadows = true;
    final padding = await _defaultPadding(tester, controller, size);
    // One pixel for antialiasing.
    expect(padding.width, greaterThanOrEqualTo(needed.width - 1));
    expect(padding.height, greaterThanOrEqualTo(needed.height - 1));
    await tester.pumpWidget(const SizedBox());
  }

  group('default padding shows everything', () {
    testWidgets('of a flat card with a shadow', (tester) async {
      final controller = TiltShineController();
      await expectNothingCut(
        tester,
        controller,
        TiltShineCard(
          controller: controller,
          shadow: const ShadowConfig(color: Color(0xFF000000)),
          child: _red,
        ),
      );
    });

    testWidgets('of a tilted card with a shadow and a light', (tester) async {
      for (final tilt in const [Offset(1, 1), Offset(-1, 1), Offset(0, -1)]) {
        final controller = TiltShineController(initialTilt: tilt);
        await expectNothingCut(
          tester,
          controller,
          TiltShineCard(
            controller: controller,
            light: const LightConfig(position: Offset(-0.8, -1)),
            shadow: const ShadowConfig(
              color: Color(0xFF000000),
              spreadRadius: 8,
              maxShift: 30,
            ),
            child: _red,
          ),
        );
      }
    });

    testWidgets('of a wide card that is spun', (tester) async {
      for (final spin in const [50.0, 70.0, 88.0, 130.0, 240.0]) {
        final controller = TiltShineController(initialTilt: const Offset(0, 1))
          ..spinTo(spin);
        await expectNothingCut(
          tester,
          controller,
          TiltShineCard(
            controller: controller,
            tilt: const TiltConfig(perspective: 0.0025),
            child: _red,
          ),
          size: const Size(500, 300),
        );
      }
    });

    testWidgets('of a card that turns around its corner', (tester) async {
      for (final spin in const [60.0, 180.0, 300.0]) {
        final controller = TiltShineController()..spinTo(spin);
        await expectNothingCut(
          tester,
          controller,
          TiltShineCard(
            controller: controller,
            tilt: const TiltConfig(pivot: Alignment.centerRight),
            child: _red,
          ),
        );
      }
    });

    testWidgets('of a thick card', (tester) async {
      for (final spin in const [0.0, 45.0, 90.0, 160.0]) {
        final controller = TiltShineController(initialTilt: const Offset(1, 1))
          ..spinTo(spin);
        await expectNothingCut(
          tester,
          controller,
          TiltShineCard(
            controller: controller,
            edge: const EdgeConfig(thickness: 60),
            shadow: const ShadowConfig(color: Color(0xFF000000)),
            child: _red,
          ),
        );
      }
    });

    testWidgets('of a card that an animation moves and grows', (tester) async {
      final controller = TiltShineController();
      await expectNothingCut(
        tester,
        controller,
        TiltShineCard(
          controller: controller,
          animation: const _Away(),
          child: _red,
        ),
        after: const Duration(milliseconds: 500),
      );
    });

    testWidgets('of a burst of sparkles', (tester) async {
      for (final ms in const [600, 900, 1200]) {
        final controller = TiltShineController();
        await expectNothingCut(
          tester,
          controller,
          TiltShineCard(
            controller: controller,
            animation: const TiltAnimation.celebrate(turns: 0),
            child: _red,
          ),
          after: Duration(milliseconds: ms),
        );
      }
    });
  });

  testWidgets('a default capture of an ordinary card keeps its size', (
    tester,
  ) async {
    final controller = TiltShineController(initialTilt: const Offset(1, 1));
    addTearDown(controller.dispose);
    await _pump(tester, TiltShineCard(controller: controller, child: _red));
    // As in 1.2.0: 300 * (0.08 + 20 / 300) * 1.02, rounded up.
    expect(
      await _defaultPadding(tester, controller, const Size(200, 300)),
      const Size(45, 45),
    );
  });

  testWidgets('corners behind the viewer do not make a huge image', (
    tester,
  ) async {
    const size = Size(600, 300);
    for (final frozen in const [false, true]) {
      for (final spin in const [60.0, 90.0, 120.0]) {
        final controller = TiltShineController()..spinTo(spin);
        addTearDown(controller.dispose);
        if (frozen) controller.freeze();
        await _pump(
          tester,
          TiltShineCard(
            controller: controller,
            tilt: const TiltConfig(perspective: 0.005),
            child: _red,
          ),
          size: size,
        );
        final padding = await _defaultPadding(tester, controller, size);
        expect(padding.width, lessThanOrEqualTo(600));
        expect(padding.height, inInclusiveRange(1, 600));
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('captures of a frozen card all have the same size', (
    tester,
  ) async {
    // This is how tilt_shine_card_export records an animation.
    final controller = TiltShineController();
    addTearDown(controller.dispose);
    const size = Size(420, 260);
    await _pump(
      tester,
      TiltShineCard(
        controller: controller,
        edge: const EdgeConfig(),
        shadow: const ShadowConfig(),
        child: _red,
      ),
      size: size,
    );
    controller.freeze();
    final sizes = <Size>{};
    for (var i = 0; i < 12; i++) {
      final a = 2 * math.pi * i / 12;
      controller
        ..setTilt(Offset(math.sin(a), math.cos(a)), animate: false)
        ..spinTo(30.0 * i, animate: false);
      await tester.pump();
      sizes.add(await _defaultPadding(tester, controller, size));
    }
    expect(sizes, hasLength(1));
  });

  testWidgets('a frozen card is never cut, whatever its angle', (tester) async {
    final controller = TiltShineController();
    addTearDown(controller.dispose);
    const size = Size(420, 260);
    await _pump(
      tester,
      TiltShineCard(
        controller: controller,
        edge: const EdgeConfig(thickness: 20),
        child: _red,
      ),
      size: size,
    );
    controller.freeze();
    final padding = await _defaultPadding(tester, controller, size);
    for (final tilt in const [Offset(1, 1), Offset(-1, 0.4), Offset(0, -1)]) {
      for (var spin = 0.0; spin < 360; spin += 45) {
        controller
          ..setTilt(tilt, animate: false)
          ..spinTo(spin, animate: false);
        await tester.pump();
        final needed = await _neededPadding(tester, controller, size);
        expect(padding.width, greaterThanOrEqualTo(needed.width - 1));
        expect(padding.height, greaterThanOrEqualTo(needed.height - 1));
      }
    }
  });

  testWidgets('the size of a frozen card follows a new layout', (tester) async {
    final controller = TiltShineController()..freeze();
    addTearDown(controller.dispose);
    Future<Size> paddingAt(Size size) async {
      await _pump(
        tester,
        TiltShineCard(controller: controller, child: _red),
        size: size,
      );
      return _defaultPadding(tester, controller, size);
    }

    final small = await paddingAt(const Size(100, 150));
    final large = await paddingAt(const Size(300, 450));
    expect(large.height, greaterThan(small.height * 2));
  });

  group('input', () {
    testWidgets('explicit padding is used as it is', (tester) async {
      final controller = TiltShineController(initialTilt: const Offset(1, 1));
      addTearDown(controller.dispose);
      await _pump(
        tester,
        TiltShineCard(
          controller: controller,
          shadow: const ShadowConfig(),
          child: _red,
        ),
      );
      final ui.Image image = (await tester.runAsync(
        () => controller.captureImage(
          pixelRatio: 2,
          padding: const EdgeInsets.fromLTRB(1, 2, 3, 4),
        ),
      ))!;
      expect((image.width, image.height), (408, 612));
      image.dispose();
    });

    testWidgets('that makes no sense is an error', (tester) async {
      final controller = TiltShineController();
      addTearDown(controller.dispose);
      await _pump(tester, TiltShineCard(controller: controller, child: _red));
      for (final ratio in const [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          () => controller.captureImage(pixelRatio: ratio),
          throwsArgumentError,
        );
        await expectLater(
          controller.capturePng(pixelRatio: ratio),
          throwsArgumentError,
        );
      }
      for (final padding in const [
        EdgeInsets.only(left: -1),
        EdgeInsets.all(double.nan),
        EdgeInsets.only(top: double.infinity),
      ]) {
        expect(
          () => controller.captureImage(padding: padding),
          throwsArgumentError,
        );
      }
    });
  });
}

class _Away extends TiltAnimation {
  const _Away() : super(duration: const Duration(seconds: 1), repeat: false);

  @override
  TiltPose poseAt(double t) {
    final a = math.sin(math.pi * t);
    return TiltPose(offset: const Offset(90, -120) * a, scale: 1 + 0.6 * a);
  }
}
