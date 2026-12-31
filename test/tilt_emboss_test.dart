import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'scene.dart';

const _grey = Color(0xFF808080);

/// A grey square from (80, 100) to (120, 140) on a grey card.
Widget _square({
  Widget? child,
  bool sunken = false,
  double depth = 4,
  double shadow = 0.5,
}) => ColoredBox(
  color: _grey,
  child: Center(
    child: SizedBox.square(
      dimension: 40,
      child: TiltEmboss(
        depth: depth,
        softness: 1,
        sunken: sunken,
        shadow: shadow,
        child: child ?? const ColoredBox(color: _grey),
      ),
    ),
  ),
);

Widget _card(
  Widget child, {
  TiltShineController? controller,
  LightConfig? light,
}) => scene(
  TiltShineCard(
    controller: controller,
    light: light,
    shine: ShineConfig.none,
    shadow: null,
    borderRadius: BorderRadius.zero,
    tilt: const TiltConfig(maxAngle: 1, perspective: 0),
    child: child,
  ),
);

/// Counts how often it is painted.
class _Counting extends CustomPainter {
  _Counting(this.log);
  final List<Color> log;
  @override
  void paint(Canvas canvas, Size size) {
    log.add(_grey);
    canvas.drawRect(Offset.zero & size, Paint()..color = _grey);
  }

  @override
  bool shouldRepaint(_Counting oldDelegate) => false;
}

/// A square that changes its size on its own, behind a repaint boundary.
class _Growing extends StatefulWidget {
  const _Growing(this.inset);
  final ValueNotifier<double> inset;
  @override
  State<_Growing> createState() => _GrowingState();
}

class _GrowingState extends State<_Growing> {
  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _InsetPainter(widget.inset)));
}

class _InsetPainter extends CustomPainter {
  _InsetPainter(this.inset) : super(repaint: inset);
  final ValueNotifier<double> inset;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    (Offset.zero & size).deflate(inset.value),
    Paint()..color = _grey,
  );
  @override
  bool shouldRepaint(_InsetPainter oldDelegate) => false;
}

void main() {
  testWidgets('lights the side that faces the light, shades the other', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_square()));
    var pixel = await readScene(tester);
    // By default the light comes from the top left.
    expect(luma(pixel(81, 120)), greaterThan(0.6));
    expect(luma(pixel(100, 101)), greaterThan(0.6));
    expect(luma(pixel(118, 120)), lessThan(0.45));
    expect(luma(pixel(100, 138)), lessThan(0.45));
    expect(pixel(100, 120), _grey);
    // The shadow falls to the bottom right, outside the square.
    expect(luma(pixel(122, 125)), lessThan(0.45));
    expect(pixel(77, 120), _grey);

    await tester.pumpWidget(_card(_square(sunken: true)));
    pixel = await readScene(tester);
    expect(luma(pixel(81, 120)), lessThan(0.45));
    expect(luma(pixel(118, 120)), greaterThan(0.6));
  });

  testWidgets('follows the tilt and the light, without repainting the child', (
    tester,
  ) async {
    final log = <Color>[];
    final controller = TiltShineController();
    final child = _square(child: CustomPaint(painter: _Counting(log)));
    await tester.pumpWidget(_card(child, controller: controller));
    controller.setTilt(const Offset(1, 0));
    await tester.pumpAndSettle();
    var pixel = await readScene(tester);
    expect(luma(pixel(118, 120)), greaterThan(luma(pixel(82, 120)) + 0.1));
    expect(log, hasLength(1));

    controller.setTilt(Offset.zero);
    await tester.pumpWidget(
      _card(
        child,
        controller: controller,
        light: const LightConfig(
          position: Offset(0.8, 0),
          color: Color(0xFFFF0000),
        ),
      ),
    );
    await tester.pumpAndSettle();
    pixel = await readScene(tester);
    expect(pixel(118, 120).r, greaterThan(0.6));
    expect(pixel(118, 120).b, lessThan(0.45));
    expect(log, hasLength(1));
  });

  testWidgets('the light stays on its side when the card is turned over', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(_card(_square(), controller: controller));
    controller.spinTo(180);
    await tester.pumpAndSettle();
    var pixel = await readScene(tester);
    expect(luma(pixel(82, 120)), greaterThan(0.55));
    expect(luma(pixel(117, 120)), lessThan(0.45));
    controller.spinTo(0);
    controller.spinXTo(180);
    await tester.pumpAndSettle();
    pixel = await readScene(tester);
    expect(luma(pixel(100, 102)), greaterThan(0.55));
    expect(luma(pixel(100, 137)), lessThan(0.45));
  });

  testWidgets('extra lights light their own side', (tester) async {
    await tester.pumpWidget(
      _card(
        _square(shadow: 0),
        light: const LightConfig(
          position: Offset(-0.8, 0),
          extra: [
            CardLight.rim(position: Offset(0.8, 0), color: Color(0xFF00FF00)),
          ],
        ),
      ),
    );
    final pixel = await readScene(tester);
    final right = pixel(118, 120);
    expect(right.g, greaterThan(right.r + 0.2));
  });

  testWidgets('follows a child that changes, in the same frame', (
    tester,
  ) async {
    Widget child(double inset) => _card(
      _square(
        child: Padding(
          padding: EdgeInsets.all(inset),
          child: const ColoredBox(color: _grey),
        ),
      ),
    );
    await tester.pumpWidget(child(0));
    await tester.pumpWidget(child(10));
    final pixel = await readScene(tester);
    expect(pixel(81, 120), _grey);
    expect(luma(pixel(91, 120)), greaterThan(0.6));
  });

  testWidgets('follows a child behind its own repaint boundary, then rests', (
    tester,
  ) async {
    final inset = ValueNotifier(0.0);
    addTearDown(inset.dispose);
    await tester.pumpWidget(_card(_square(child: _Growing(inset))));
    expect(tester.binding.hasScheduledFrame, isFalse);
    inset.value = 10;
    await tester.pump();
    // One frame later at most.
    await tester.pump();
    final pixel = await readScene(tester);
    expect(pixel(81, 120), _grey);
    expect(luma(pixel(91, 120)), greaterThan(0.6));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a child with its own layers is painted once and works', (
    tester,
  ) async {
    var taps = 0;
    final log = <Color>[];
    await tester.pumpWidget(
      _card(
        _square(
          child: TiltShine(
            shine: const ShineConfig.gold(),
            child: Opacity(
              opacity: 0.9,
              child: GestureDetector(
                onTap: () => taps++,
                child: RepaintBoundary(
                  child: CustomPaint(painter: _Counting(log)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(log, hasLength(1));
    await tester.tapAt(const Offset(100, 120));
    expect(taps, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('no depth, no size and leaving the tree are fine', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_square(depth: 0)));
    var pixel = await readScene(tester);
    expect(pixel(81, 120), _grey);
    expect(pixel(118, 120), _grey);
    await tester.pumpWidget(_card(_square()));
    pixel = await readScene(tester);
    expect(luma(pixel(81, 120)), greaterThan(0.6));

    await tester.pumpWidget(
      _card(const Center(child: TiltEmboss(child: SizedBox.shrink()))),
    );
    // Without a card, under a new parent.
    final key = GlobalKey();
    await tester.pumpWidget(
      scene(
        TiltEmboss(
          key: key,
          child: const ColoredBox(color: _grey),
        ),
      ),
    );
    await tester.pumpWidget(
      scene(
        Padding(
          padding: const EdgeInsets.all(10),
          child: TiltEmboss(
            key: key,
            child: const ColoredBox(color: _grey),
          ),
        ),
      ),
    );
    pixel = await readScene(tester);
    expect(luma(pixel(61, 120)), greaterThan(0.52));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('copies the shape again after the app was in the background', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_square()));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    final pixel = await readScene(tester);
    expect(luma(pixel(81, 120)), greaterThan(0.6));
  });
}
