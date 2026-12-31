/// Helpers for rendering README and pub.dev media in `flutter test`: real
/// fonts, frame capture from a [RepaintBoundary], and encoding with
/// tilt_shine_card_export.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// Same repository: preloads the shaders so the first frame is not blank.
// ignore: implementation_imports
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card_export/tilt_shine_card_export.dart';

/// Background of every animated scene. GIF has no transparency, so scenes
/// are full-bleed panels in a colour that sits well on light and dark
/// pages.
const Color stageColor = Color(0xFF12151B);

/// Loads Roboto and the Material icons from the Flutter SDK, so text and
/// icons render as they do in apps rather than as test-font boxes.
Future<void> loadRealFonts() async {
  final fonts = Directory(
    '${_flutterRoot()}/bin/cache/artifacts/material_fonts',
  );
  if (!fonts.existsSync()) {
    throw StateError('Flutter SDK fonts not found in ${fonts.path}.');
  }
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('${fonts.path}/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Roboto', [
    'Roboto-Light.ttf',
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
  ]);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

String _flutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  // flutter_tester lives in <root>/bin/cache/artifacts/engine/<platform>/.
  var dir = File(Platform.resolvedExecutable).parent;
  while (dir.parent.path != dir.path) {
    if (File('${dir.path}/bin/flutter').existsSync()) return dir.path;
    dir = dir.parent;
  }
  throw StateError('Set FLUTTER_ROOT to the Flutter SDK.');
}

/// Loads every bundled fragment shader, so the first frame already uses it.
Future<void> loadShaders() async {
  for (final name in [
    'holographic',
    'cosmos',
    'galaxy',
    'etched',
    'pearlescent',
    'brushed_metal',
    'cracked_ice',
    'carbon_fiber',
    'glass',
    'embossed_foil',
    'diamond',
    'prismatic',
    'aurora',
    'chrome',
    'matte_metallic',
    'environment',
    'security_hologram',
    'card_lights',
    'refraction',
  ]) {
    if (await ShaderPrograms.load(name) == null) {
      throw StateError('Shader $name did not load.');
    }
  }
}

/// Prepares [tester] for rendering media: a [size] logical-pixel view at
/// 1x, real fonts, shaders and soft shadows. Call [endStudio] when done.
Future<void> startStudio(WidgetTester tester, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  await tester.runAsync(() async {
    await loadRealFonts();
    await loadShaders();
  });
  // Tests draw shadows without blur by default.
  debugDisableShadows = false;
}

/// Undoes [startStudio].
void endStudio(WidgetTester tester) {
  debugDisableShadows = true;
  tester.view.reset();
}

/// The app shell for a scene: dark theme, Roboto, no debug banner.
Widget stage(Widget child, {Color background = stageColor}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Roboto',
    useMaterial3: true,
  ),
  // A Material gives text the theme's style instead of the error style.
  home: Material(
    type: MaterialType.transparency,
    child: ColoredBox(color: background, child: child),
  ),
);

/// Captures what [boundary] paints as straight RGBA.
Future<CardFrame> captureFrame(
  WidgetTester tester,
  GlobalKey boundary, {
  double pixelRatio = 1,
}) async {
  final frame = await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final frame = CardFrame(
      data!.buffer.asUint8List(),
      image.width,
      image.height,
    );
    image.dispose();
    return frame;
  });
  return frame!;
}

/// Renders [count] frames: calls [pose] with the loop position `t` in
/// `[0, 1)`, pumps, and captures [boundary].
Future<List<CardFrame>> captureLoop(
  WidgetTester tester,
  GlobalKey boundary, {
  required int count,
  required void Function(double t) pose,
  Duration step = Duration.zero,
  double pixelRatio = 1,
}) async {
  final frames = <CardFrame>[];
  for (var i = 0; i < count; i++) {
    pose(i / count);
    await tester.pump(step);
    frames.add(await captureFrame(tester, boundary, pixelRatio: pixelRatio));
  }
  return frames;
}

/// Encodes [frames] as a GIF with tilt_shine_card_export and writes it to
/// [path]. Returns the file size in bytes.
Future<int> writeGif(
  WidgetTester tester,
  String path,
  List<CardFrame> frames, {
  required int fps,
  bool dither = true,
  Color background = stageColor,
}) async {
  final bytes = await tester.runAsync(
    () =>
        encodeFrames(frames, fps: fps, background: background, dither: dither),
  );
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!);
  return bytes.length;
}

/// Captures [boundary] as a PNG with alpha at [pixelRatio] and writes it to
/// [path]. Returns the file size in bytes.
Future<int> writePng(
  WidgetTester tester,
  String path,
  GlobalKey boundary, {
  double pixelRatio = 2,
}) async {
  final bytes = await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!);
  return bytes.length;
}

/// A caption under a card.
class Caption extends StatelessWidget {
  /// Creates a caption.
  const Caption(this.title, {super.key, this.subtitle});

  /// The main line.
  final String title;

  /// An optional smaller line below.
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        style: const TextStyle(
          color: Color(0xFFE8EAF0),
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 2),
        Text(
          subtitle!,
          style: const TextStyle(color: Color(0xFF8A93A6), fontSize: 11.5),
        ),
      ],
    ],
  );
}
