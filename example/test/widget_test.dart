import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';
import 'package:tilt_shine_card_example/main.dart';

void main() {
  testWidgets('example app shows the playground and gallery', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    expect(find.text('Playground'), findsOneWidget);
    expect(find.byType(TiltShineCard), findsWidgets);

    await tester.tap(find.text('Reset card'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
