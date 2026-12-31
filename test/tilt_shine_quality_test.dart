import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/utils/adaptive_quality.dart';
import 'package:tilt_shine_card/src/widgets/shine_layer.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _layered = ShineConfig.layered([
  ShineConfig(alwaysVisible: true),
  ShineConfig.gold(alwaysVisible: true),
  ShineConfig.holographic(alwaysVisible: true),
]);

int _builds = 0;

class _Counted extends StatelessWidget {
  const _Counted();

  @override
  Widget build(BuildContext context) {
    _builds++;
    return const ColoredBox(color: Color(0xFFFFFFFF));
  }
}

const _part = TiltShine(shine: _layered, child: _Counted());

Widget _app(Widget child) => MaterialApp(
  home: Center(child: SizedBox(width: 100, height: 150, child: child)),
);

Widget _card(TiltQuality quality, {Widget child = _part}) =>
    TiltShineCard(shine: ShineConfig.none, quality: quality, child: child);

int _passes(WidgetTester tester) => tester
    .widget<ShineMask>(
      find.descendant(
        of: find.byType(TiltShine),
        matching: find.byType(ShineMask),
      ),
    )
    .passes
    .length;

void main() {
  testWidgets('TiltShine follows the quality of its card', (tester) async {
    await tester.pumpWidget(_app(_card(TiltQuality.high)));
    expect(_passes(tester), 3);
    await tester.pumpWidget(_app(_card(TiltQuality.medium)));
    expect(_passes(tester), 2);
    await tester.pumpWidget(_app(_card(TiltQuality.low)));
    expect(_passes(tester), 1);
    await tester.pumpWidget(_app(_card(TiltQuality.high)));
    expect(_passes(tester), 3);
  });

  testWidgets('also while an adaptive card steps down', (tester) async {
    await tester.pumpWidget(_app(_card(TiltQuality.adaptive)));
    expect(_passes(tester), 3);
    _builds = 0;
    const budget = Duration(milliseconds: 16);
    for (var i = 0; i < AdaptiveQuality.window; i++) {
      AdaptiveQuality.instance.addFrame(budget * 2, budget);
    }
    await tester.pump();
    expect(_passes(tester), 2);
    // The content was not built again for it.
    expect(_builds, 0);
    for (var i = 0; i < AdaptiveQuality.window; i++) {
      AdaptiveQuality.instance.addFrame(budget * 2, budget);
    }
    await tester.pump();
    expect(_passes(tester), 1);

    // Once no card listens, the next one starts afresh.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(_card(TiltQuality.adaptive)));
    expect(_passes(tester), 3);
  });

  testWidgets('and the quality of the nearest card', (tester) async {
    await tester.pumpWidget(
      _app(_card(TiltQuality.low, child: _card(TiltQuality.medium))),
    );
    expect(_passes(tester), 2);
  });

  testWidgets('a TiltShine outside a card has high quality', (tester) async {
    await tester.pumpWidget(_app(_part));
    expect(_passes(tester), 3);
  });
}
