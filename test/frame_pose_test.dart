import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

Widget _app(Widget child) => MaterialApp(
  home: Center(child: SizedBox(width: 200, height: 300, child: child)),
);

/// Only scales, moves and fades the card.
class _Pose extends TiltAnimation {
  const _Pose()
    : super(duration: const Duration(seconds: 1), repeat: false, delay: _wait);

  static const _wait = Duration(milliseconds: 100);

  @override
  TiltPose poseAt(double t) => t == 0
      ? TiltPose.rest
      : TiltPose(
          scale: 1 + t,
          offset: Offset(10 * t, 0),
          opacity: 1 - t / 2,
          sparkle: t / 2,
        );
}

class _Reader extends StatelessWidget {
  const _Reader({required this.pose, required this.log});

  final bool pose;
  final List<TiltFrame> log;

  @override
  Widget build(BuildContext context) {
    log.add(TiltScope.of(context, pose: pose));
    return const SizedBox.expand();
  }
}

class _CountingEffect extends ShineEffect {
  static int created = 0;

  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) {
    created++;
    return NoShineEffect.transparent(bounds);
  }
}

void main() {
  test('a frame has a neutral pose by default and compares it', () {
    const frame = TiltFrame();
    expect(frame.scale, 1);
    expect(frame.offset, Offset.zero);
    expect(frame.opacity, 1);
    expect(frame.sparkle, 0);
    expect(frame, TiltFrame.zero);
    for (final other in const [
      TiltFrame(scale: 1.1),
      TiltFrame(offset: Offset(1, 0)),
      TiltFrame(opacity: 0.5),
      TiltFrame(sparkle: 0.5),
    ]) {
      expect(other, isNot(frame));
      expect(other.hashCode, isNot(frame.hashCode));
    }
  });

  testWidgets('the controller and onTiltUpdate report the pose', (
    tester,
  ) async {
    final controller = TiltShineController();
    addTearDown(controller.dispose);
    final updates = <TiltFrame>[];
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          animation: const _Pose(),
          onTiltUpdate: updates.add,
          child: const SizedBox.expand(),
        ),
      ),
    );
    expect(controller.frame, const TiltFrame(maxAngle: 20));
    await tester.pump(const Duration(milliseconds: 600));
    final frame = controller.frame;
    expect(frame.scale, closeTo(1.5, 1e-6));
    expect(frame.offset.dx, closeTo(5, 1e-6));
    expect(frame.opacity, closeTo(0.75, 1e-6));
    expect(frame.sparkle, closeTo(0.25, 1e-6));
    expect(updates.last, frame);
  });

  testWidgets('descendants and effects are spared a change of the pose', (
    tester,
  ) async {
    final tilt = <TiltFrame>[], pose = <TiltFrame>[];
    _CountingEffect.created = 0;
    final controller = TiltShineController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        TiltShineCard(
          controller: controller,
          animation: const _Pose(),
          shine: const ShineConfig.custom(
            _CountingEffect.new,
            alwaysVisible: true,
          ),
          child: Stack(
            children: [
              _Reader(pose: false, log: tilt),
              _Reader(pose: true, log: pose),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tilt, hasLength(1));
    expect(_CountingEffect.created, 1);
    expect(pose.length, greaterThan(3));
    expect(pose.last.scale, greaterThan(1));

    // A tilt reaches both, and brings the pose along.
    controller.setTilt(const Offset(0.5, 0), animate: false);
    await tester.pump();
    expect(tilt, hasLength(2));
    expect(tilt.last.tilt, const Offset(0.5, 0));
    expect(_CountingEffect.created, 2);
  });

  test('copyWith can clear what is optional', () {
    const tilt = TiltConfig(releaseSpring: TiltConfig.bouncySpring);
    expect(tilt.copyWith(maxAngle: 5).releaseSpring, isNotNull);
    expect(
      tilt.copyWith(clearReleaseSpring: true, maxAngle: 5),
      const TiltConfig(maxAngle: 5),
    );
    expect(
      tilt
          .copyWith(
            releaseSpring: TiltConfig.bouncySpring,
            clearReleaseSpring: true,
          )
          .releaseSpring,
      isNull,
    );

    const maps = MaterialMaps(baseRoughness: 0.2);
    const shine = ShineConfig.textured(maps);
    expect(shine.copyWith(intensity: 0.5).maps, maps);
    final cleared = shine.copyWith(clearMaps: true);
    expect(cleared.maps, isNull);
    expect(cleared.effect, shine.effect);
  });
}
