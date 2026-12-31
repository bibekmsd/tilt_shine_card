import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/src/widgets/shine_layer.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'scene.dart';

/// Someone's own effect on top of a bundled one.
class _MyFoil extends HolographicEffect {}

class _Plain extends ShineEffect {
  const _Plain();
  @override
  Shader createShader(
    Rect bounds,
    TiltFrame frame,
    ShineConfig config,
    double opacity,
  ) => NoShineEffect.transparent(bounds);
}

List<String> get _loaded => [
  for (final name in ShaderPrograms.names)
    if (ShaderPrograms.get(name) != null) name,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(ShaderPrograms.reset);
  tearDown(ShaderPrograms.reset);

  test('knows every bundled shader', () {
    final files = [
      for (final file in Directory('shaders').listSync())
        file.uri.pathSegments.last.replaceAll('.frag', ''),
    ]..sort();
    expect(ShaderPrograms.names, files);
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final name in files) {
      expect(pubspec, contains('- shaders/$name.frag'));
    }
  });

  test('preloadAll loads all of them', () async {
    expect(await TiltShineShaders.preloadAll(), isTrue);
    expect(_loaded, ShaderPrograms.names);
  });

  test('preload loads what the shines need, and nothing else', () async {
    expect(
      await TiltShineShaders.preload(const [
        ShineConfig.gold(),
        ShineConfig.none,
        ShineConfig.custom(_Plain.new),
        ShineConfig.chrome(useShader: false),
      ]),
      isTrue,
    );
    expect(_loaded, isEmpty);

    expect(
      await TiltShineShaders.preload(const [
        ShineConfig.cosmos(),
        ShineConfig.layered([
          ShineConfig.silver(),
          ShineConfig.layered([ShineConfig.diamond()]),
          ShineConfig.environment(),
        ]),
        ShineConfig.custom(_MyFoil.new),
      ]),
      isTrue,
    );
    expect(_loaded, ['cosmos', 'diamond', 'environment', 'holographic']);
  });

  test('preload loads the shader of the extra lights only if needed', () async {
    const rim = LightConfig(extra: [CardLight.rim()]);
    await TiltShineShaders.preload(const [], light: rim);
    expect(_loaded, isEmpty);
    await TiltShineShaders.preload(const [], light: const LightConfig.studio());
    expect(_loaded, ['card_lights']);
  });

  test('loads each shader once', () async {
    const shines = [ShineConfig.aurora()];
    await TiltShineShaders.preload(shines);
    final program = ShaderPrograms.get('aurora');
    await TiltShineShaders.preload(shines);
    expect(ShaderPrograms.get('aurora'), same(program));
  });

  test('a failure is remembered until it is retried', () async {
    final first = ShaderPrograms.load('missing');
    expect(await first, isNull);
    expect(ShaderPrograms.load('missing'), same(first));
    final second = ShaderPrograms.load('missing', retry: true);
    expect(second, isNot(same(first)));
    expect(await second, isNull);
    // One that is still loading is not started twice.
    final loading = ShaderPrograms.load('glass');
    expect(ShaderPrograms.load('glass', retry: true), same(loading));
    await loading;
  });

  testWidgets('the first frame after preloading uses the shader', (
    tester,
  ) async {
    Widget card() => scene(
      const TiltShineCard(
        shine: ShineConfig.environment(),
        light: LightConfig.studio(),
        child: ColoredBox(color: Color(0xFF223344)),
      ),
    );
    List<Shader> shaders() => [
      for (final pass
          in tester
              .renderObject<RenderShineMask>(find.byType(ShineMask))
              .passes)
        pass.shaderCallback(const Rect.fromLTWH(0, 0, 100, 140)),
    ];
    expect(ShaderPrograms.get('environment'), isNull);
    final loaded = await tester.runAsync(
      () => TiltShineShaders.preload(const [
        ShineConfig.environment(),
      ], light: const LightConfig.studio()),
    );
    expect(loaded, isTrue);
    // Before the card is even built, so its first frame cannot miss them.
    expect(_loaded, ['card_lights', 'environment']);
    await tester.pumpWidget(card());
    expect(shaders(), hasLength(2));
    expect(shaders(), everyElement(isA<ui.FragmentShader>()));
  });

  testWidgets('preload caches images, and a missing one does not throw', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    late MemoryImage good;
    final bad = MemoryImage(Uint8List.fromList([1, 2, 3]));
    final loaded = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(const Color(0xFFFF0000), BlendMode.src);
      final image = await recorder.endRecording().toImage(4, 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      good = MemoryImage(png!.buffer.asUint8List());
      return TiltShineShaders.preload([
        ShineConfig.environment(map: EnvironmentMap.panorama(good)),
        ShineConfig.textured(MaterialMaps(normal: bad)),
      ], context: context);
    });
    expect(loaded, isTrue);
    expect(tester.takeException(), isNull);
    expect(imageCache.containsKey(good), isTrue);
  });
}
