import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

void main() {
  group('TiltMath.normalize', () {
    const size = Size(200, 100);

    test('maps the centre to zero', () {
      expect(TiltMath.normalize(const Offset(100, 50), size), Offset.zero);
    });

    test('maps corners to -1 and 1', () {
      expect(TiltMath.normalize(Offset.zero, size), const Offset(-1, -1));
      expect(
        TiltMath.normalize(const Offset(200, 100), size),
        const Offset(1, 1),
      );
    });

    test('clamps positions outside the box', () {
      expect(
        TiltMath.normalize(const Offset(-50, 300), size),
        const Offset(-1, 1),
      );
    });

    test('returns zero for an empty size', () {
      expect(TiltMath.normalize(const Offset(10, 10), Size.zero), Offset.zero);
    });
  });

  group('TiltMath.applyConfig', () {
    const t = Offset(0.5, -0.25);

    test('locks axes', () {
      expect(
        TiltMath.applyConfig(t, const TiltConfig(axis: TiltAxis.horizontal)),
        const Offset(0.5, 0),
      );
      expect(
        TiltMath.applyConfig(t, const TiltConfig(axis: TiltAxis.vertical)),
        const Offset(0, -0.25),
      );
    });

    test('inverts', () {
      expect(TiltMath.applyConfig(t, const TiltConfig(invert: true)), -t);
    });
  });

  test('angles round-trip', () {
    final tilt = TiltMath.fromAngles(x: 10, y: -5, maxAngle: 20);
    expect(tilt, const Offset(-0.25, -0.5));
    final angles = TiltMath.toAngles(tilt, 20);
    expect(angles.x, 10);
    expect(angles.y, -5);
  });

  test('fromAngles clamps beyond maxAngle', () {
    expect(
      TiltMath.fromAngles(x: 90, y: 90, maxAngle: 20),
      const Offset(1, -1),
    );
  });

  test('strength is 0 when flat and 1 at a corner', () {
    expect(TiltMath.strength(Offset.zero), 0);
    expect(TiltMath.strength(const Offset(1, 1)), closeTo(1, 1e-9));
  });

  test('flat transform is the identity apart from perspective', () {
    final m = TiltMath.transform(
      tilt: Offset.zero,
      maxAngleRadians: 0.3,
      perspective: 0,
    );
    expect(m, Matrix4.identity());
  });
}
