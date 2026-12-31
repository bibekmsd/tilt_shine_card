import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/effects/shader_programs.dart';
import 'package:tilt_shine_card/src/widgets/card_edge.dart';
import 'package:tilt_shine_card/src/widgets/shine_layer.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'scene.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

Widget _card({
  LightConfig? light,
  ShineConfig shine = ShineConfig.none,
  EdgeConfig? edge,
  TiltShineController? controller,
  TiltQuality quality = TiltQuality.high,
  ShapeBorder? shape,
}) => scene(
  TiltShineCard(
    light: light,
    shine: shine,
    edge: edge,
    controller: controller,
    quality: quality,
    shape: shape,
    shadow: null,
    borderRadius: BorderRadius.zero,
    tilt: const TiltConfig(maxAngle: 15, perspective: 0),
    child: const ColoredBox(color: Color(0xFF404040)),
  ),
);

int _maskLayers(WidgetTester tester) =>
    tester.layers.whereType<ShaderMaskLayer>().length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(ShaderPrograms.reset);

  test('LightConfig has no extra lights by default', () {
    expect(const LightConfig().extra, isEmpty);
    expect(const LightConfig.studio().extra, LightConfig.studioLights);
    const light = LightConfig(extra: [CardLight(color: _red)]);
    expect(light.copyWith(intensity: 2).extra, light.extra);
    expect(light.copyWith(extra: const []), const LightConfig());
    expect(light, isNot(const LightConfig()));
    // Not const, to compare by value.
    // ignore: prefer_const_constructors
    expect(LightConfig(extra: [CardLight(color: _red)]), light);
    expect(
      // ignore: prefer_const_constructors
      LightConfig(extra: [CardLight(color: _red)]).hashCode,
      light.hashCode,
    );
  });

  test('CardLight copyWith keeps the kind of light', () {
    const rim = CardLight.rim(color: _red);
    expect(rim.copyWith(intensity: 0.2).isRim, isTrue);
    expect(rim.copyWith(intensity: 0.2).color, _red);
    const fill = CardLight(followTilt: 0, size: 2);
    expect(fill.copyWith(color: _blue).isRim, isFalse);
    expect(fill.copyWith(color: _blue).followTilt, 0);
    expect(fill.copyWith(), fill);
    expect(rim, isNot(fill));
  });

  testWidgets('without extra lights there are no extra layers', (tester) async {
    await tester.pumpWidget(_card(light: const LightConfig()));
    expect(_maskLayers(tester), 0);
    expect(find.byType(CustomPaint), findsNothing);
    // A light that is switched off costs nothing either.
    await tester.pumpWidget(
      _card(
        light: const LightConfig(
          extra: [CardLight(intensity: 0), CardLight.rim(intensity: 0)],
        ),
      ),
    );
    expect(_maskLayers(tester), 0);
    expect(find.byType(CustomPaint), findsNothing);
  });

  testWidgets('all plain lights share one layer, a rim light needs none', (
    tester,
  ) async {
    await tester.runAsync(() => ShaderPrograms.load('card_lights'));
    await tester.pumpWidget(
      _card(light: const LightConfig(extra: [CardLight.rim()])),
    );
    expect(_maskLayers(tester), 0);
    await tester.pumpWidget(
      _card(
        light: const LightConfig(
          extra: [CardLight(), CardLight(), CardLight(), CardLight()],
        ),
      ),
    );
    expect(_maskLayers(tester), 1);
  });

  for (final useShader in [true, false]) {
    testWidgets('a fill light puts its colour where it stands '
        '(shader: $useShader)', (tester) async {
      if (useShader) {
        await tester.runAsync(() => ShaderPrograms.load('card_lights'));
      }
      await tester.pumpWidget(
        _card(
          quality: useShader ? TiltQuality.high : TiltQuality.low,
          // The strength of the key light does not matter.
          light: const LightConfig(
            intensity: 0,
            extra: [
              CardLight(
                position: Offset(0.8, 0.8),
                color: _red,
                intensity: 0.8,
              ),
            ],
          ),
        ),
      );
      final pixel = await readScene(tester);
      final near = pixel(138, 175), far = pixel(55, 55);
      expect(near.r, greaterThan(near.b + 0.2));
      expect(near.r, greaterThan(far.r + 0.2));
      expect(far.r, closeTo(0x40 / 255, 0.08));
    });
  }

  testWidgets('each fill light has its own place and colour, and moves', (
    tester,
  ) async {
    await tester.runAsync(() => ShaderPrograms.load('card_lights'));
    final controller = TiltShineController();
    await tester.pumpWidget(
      _card(
        controller: controller,
        light: const LightConfig(
          extra: [
            CardLight(position: Offset(-0.9, 0), color: _red, size: 0.6),
            CardLight(
              position: Offset(0.9, 0),
              color: _blue,
              size: 0.6,
              followTilt: 0,
            ),
          ],
        ),
      ),
    );
    var pixel = await readScene(tester);
    expect(pixel(58, 120).r, greaterThan(pixel(58, 120).b + 0.2));
    expect(pixel(142, 120).b, greaterThan(pixel(142, 120).r + 0.2));
    expect(luma(pixel(100, 120)), lessThan(luma(pixel(58, 120))));

    controller.setTilt(const Offset(0.9, 0));
    await tester.pumpAndSettle();
    pixel = await readScene(tester);
    // The red one has moved to the centre, the blue one is pinned.
    expect(pixel(100, 120).r, greaterThan(pixel(60, 120).r + 0.1));
    expect(pixel(140, 120).b, greaterThan(pixel(140, 120).r + 0.1));
  });

  testWidgets('a rim light lights the border on its side only', (tester) async {
    await tester.pumpWidget(
      _card(
        light: const LightConfig(
          extra: [CardLight.rim(position: Offset(0.8, 0), color: _red)],
        ),
      ),
    );
    final pixel = await readScene(tester);
    expect(pixel(148, 120).r, greaterThan(0.6));
    expect(pixel(148, 120).b, lessThan(0.25));
    expect(pixel(51, 120), const Color(0xFF404040));
    expect(pixel(100, 120), const Color(0xFF404040));
    // Nothing outside the card.
    expect(pixel(152, 120), const Color(0xFF000000));
  });

  testWidgets('a rim light stays on its side when the card is turned over', (
    tester,
  ) async {
    final controller = TiltShineController();
    await tester.pumpWidget(
      _card(
        controller: controller,
        light: const LightConfig(
          extra: [CardLight.rim(position: Offset(0.8, 0), color: _red)],
        ),
      ),
    );
    controller.spinTo(180);
    await tester.pumpAndSettle();
    final pixel = await readScene(tester);
    expect(pixel(147, 120).r, greaterThan(0.45));
    expect(pixel(52, 120).r, lessThan(0.3));
  });

  testWidgets('a rim light follows the shape', (tester) async {
    await tester.pumpWidget(
      _card(
        shape: const CircleBorder(),
        light: const LightConfig(
          extra: [CardLight.rim(position: Offset(0, -0.8), color: _red)],
        ),
      ),
    );
    final pixel = await readScene(tester);
    // A circle of 100 in a card of 100 x 140 starts 20 px down.
    expect(pixel(100, 72).r, greaterThan(0.45));
    expect(pixel(100, 52), const Color(0xFF000000));
    expect(pixel(100, 168), const Color(0xFF404040));
  });

  testWidgets('extra lights reach the edge', (tester) async {
    Future<Color> wall(List<CardLight> extra) async {
      final controller = TiltShineController();
      await tester.pumpWidget(
        _card(
          controller: controller,
          edge: const EdgeConfig(thickness: 20, color: Color(0xFF808080)),
          light: LightConfig(extra: extra),
        ),
      );
      controller.spinTo(90);
      await tester.pumpAndSettle();
      final pixel = await readScene(tester);
      await tester.pumpWidget(const SizedBox());
      return pixel(100, 120);
    }

    final plain = await wall(const []);
    // Edge-on, the viewer looks straight at the wall.
    final lit = await wall(const [CardLight(color: _red, intensity: 1)]);
    expect(lit.r, greaterThan(plain.r + 0.2));
    expect(lit.b, closeTo(plain.b, 0.01));
    // From behind, a rim light does not reach it.
    final rim = await wall(const [
      CardLight.rim(position: Offset.zero, color: _red),
    ]);
    expect(rim.r, closeTo(plain.r, 0.01));
  });

  test('the edge repaints when an extra light changes', () {
    CardEdgePainter painter(LightConfig light) => CardEdgePainter(
      transform: Matrix4.identity(),
      perspective: 0,
      edge: const EdgeConfig(),
      borderRadius: BorderRadius.zero,
      light: light,
    );
    expect(
      painter(
        const LightConfig.studio(),
      ).shouldRepaint(painter(const LightConfig())),
      isTrue,
    );
  });

  testWidgets('more than four lights, and TiltShine inside, are fine', (
    tester,
  ) async {
    await tester.runAsync(() => ShaderPrograms.load('card_lights'));
    await tester.pumpWidget(
      scene(
        TiltShineCard(
          light: LightConfig(extra: List.filled(6, const CardLight())),
          child: const TiltShine(child: ColoredBox(color: _blue)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // The pools belong to the card, not to every TiltShine in it.
    final masks = tester
        .renderObjectList<RenderShineMask>(find.byType(ShineMask))
        .toList();
    expect(masks.last.passes, hasLength(1));
  });
}
