import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shows [card] at 100 x 140, from (50, 50) on a black scene.
Widget scene(Widget card) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: RepaintBoundary(
      key: const Key('scene'),
      child: ColoredBox(
        color: const Color(0xFF000000),
        child: Padding(
          padding: const EdgeInsets.all(50),
          child: SizedBox(width: 100, height: 140, child: card),
        ),
      ),
    ),
  ),
);

/// Reads the [scene]: a function giving the colour of a pixel.
Future<Color Function(int x, int y)> readScene(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('scene')),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = (await image.toByteData())!;
    final width = image.width;
    image.dispose();
    return (int x, int y) {
      final i = (y * width + x) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    };
  }))!;
}

/// How bright [color] is, from 0 to 1.
double luma(Color color) => (color.r + color.g + color.b) / 3;

/// An image painted by [paint], as a provider.
Future<MemoryImage> paintedImage(
  WidgetTester tester,
  void Function(Canvas canvas) paint, {
  int width = 32,
  int height = 32,
}) async => (await tester.runAsync(() async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(width, height);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return MemoryImage(png!.buffer.asUint8List());
}))!;

/// Lets images decode and the card repaint.
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}
