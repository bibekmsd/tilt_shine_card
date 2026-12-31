import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

void main() {
  for (final frozen in [false, true]) {
    for (final amount in [-1.0, 1.0]) {
      testWidgets('the default capture has room for a bend of $amount'
          '${frozen ? ', frozen' : ''}', (tester) async {
        final controller = TiltShineController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 320,
                height: 120,
                child: TiltShineCard(
                  controller: controller,
                  shine: ShineConfig.none,
                  // Strong enough for the near side to grow a lot.
                  tilt: const TiltConfig(perspective: 0.004, maxAngle: 40),
                  bend: BendConfig(amount: amount, maxAngle: 90, shading: 0),
                  child: const ColoredBox(color: Color(0xFFFF0000)),
                ),
              ),
            ),
          ),
        );
        if (frozen) controller.freeze();
        controller.setTilt(const Offset(1, -1), animate: false);
        await tester.pump();
        final (border, inside) = (await tester.runAsync(() async {
          final image = await controller.captureImage(pixelRatio: 1);
          final data = (await image.toByteData())!;
          int alpha(int x, int y) =>
              data.getUint8((y * image.width + x) * 4 + 3);
          var border = 0, inside = 0;
          for (var y = 0; y < image.height; y++) {
            for (var x = 0; x < image.width; x++) {
              if (alpha(x, y) == 0) continue;
              final atBorder =
                  x == 0 ||
                  y == 0 ||
                  x == image.width - 1 ||
                  y == image.height - 1;
              atBorder ? border++ : inside++;
            }
          }
          image.dispose();
          return (border, inside);
        }))!;
        expect(inside, greaterThan(1000));
        expect(border, 0, reason: 'the card reaches the border of the image');
      });
    }
  }
}
