# tilt_shine_card

[![pub package](https://img.shields.io/pub/v/tilt_shine_card.svg)](https://pub.dev/packages/tilt_shine_card)
[![pub points](https://img.shields.io/pub/points/tilt_shine_card)](https://pub.dev/packages/tilt_shine_card/score)
[![CI](https://github.com/bibekmsd/tilt_shine_card/actions/workflows/ci.yml/badge.svg)](https://github.com/bibekmsd/tilt_shine_card/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Turn **any Flutter widget** into an interactive 3D card. It tilts toward the
finger or mouse and reflects light with glare, metallic or holographic shine.
You can also add parallax depth layers, shine only selected parts, drive the
card from code, and export it as a PNG.

Use it for credit cards and wallet passes, membership and loyalty cards,
trading and collectible cards (holographic foil), tickets, badges, profile
cards and product cards. Works on Android, iOS, web, macOS, Windows and Linux.

<p align="center">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/doc/media/hero.gif" width="620" alt="Holographic, cosmos and gold cards tilting in an orbit.">
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/screenshots/holographic_tilt.gif" width="280" alt="A holographic foil trading card tilting.">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/screenshots/flip_and_parallax.gif" width="280" alt="Parallax layers moving with the tilt, then a spin to the back face.">
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/doc/media/shaders_grid.png" width="820" alt="The seven shine presets: glare, silver, gold, holographic, cosmos, galaxy foil and etched.">
</p>

<sub>Recorded from the real widgets and shaders by
[`tool/media`](https://github.com/bibekmsd/tilt_shine_card/tree/main/tool/media).
The GIFs have 256 colours; the PNG shows the shaders at full colour.</sub>

- Pure Dart, no native code and no dependencies.
- Works with any state management and any card design: pass your own widget
  as `child`.
- Runs on Android, iOS, web, macOS, Windows and Linux.

## Getting started

```sh
flutter pub add tilt_shine_card
```

```dart
import 'package:tilt_shine_card/tilt_shine_card.dart';

SizedBox(
  width: 280,
  height: 380,
  child: TiltShineCard(
    tilt: const TiltConfig(maxAngle: 20),
    shine: const ShineConfig.holographic(intensity: 0.6),
    shadow: const ShadowConfig(),
    child: MyCustomCard(),
  ),
)
```

The card takes the size of its child. Give it a size with a `SizedBox` or
`AspectRatio` if the child has none.

For the simplest case there is also `TiltCard`, configured with plain values:

```dart
TiltCard(
  maxTilt: 0.35,        // radians
  shineIntensity: 0.5,
  borderRadius: 24,
  child: MyCustomCard(),
)
```

## Tilt

```dart
TiltConfig(
  maxAngle: 20,              // degrees at the edge
  perspective: 0.0015,       // 0 = flat projection
  enableTouch: true,
  enableMouse: true,         // hover on desktop and web
  resetOnRelease: true,
  axis: TiltAxis.both,       // or horizontal / vertical
  invert: false,             // push the touched side away instead
  hoverScale: 1.02,
  followDuration: Duration(milliseconds: 90),
  resetDuration: Duration(milliseconds: 450),
  resetCurve: Curves.easeOutCubic,
)
```

Touch input uses raw pointer events, so a card inside a `ListView` still
scrolls normally, and buttons inside the card keep working.

**Accessibility:** when the system "reduce motion" setting is on
(`MediaQuery.disableAnimations`), the card no longer tilts on hover or touch
and swipes spin it without momentum. Set `respectReducedMotion: false` to opt
out.

## Shine

| Type | Look | Constructor |
| --- | --- | --- |
| `ShineType.glare` | Soft light spot that follows the pointer | `ShineConfig()` / `ShineConfig.glare()` |
| `ShineType.metallic` | Reflective band sweeping across | `ShineConfig.silver()` / `ShineConfig.gold()` |
| `ShineType.holographic` | Rainbow foil with glitter (GLSL shader) | `ShineConfig.holographic()` |
| `ShineType.cosmos` | Nebula glow with twinkling starbursts (GLSL shader) | `ShineConfig.cosmos()` |
| `ShineType.galaxy` | Holographic sweep under dense glitter (GLSL shader) | `ShineConfig.galaxy()` |
| `ShineType.etched` | Etched metal with diffraction and crisp highlight lines (GLSL shader) | `ShineConfig.etched()` |
| `ShineType.none` | Nothing | `ShineConfig.none` |
| `ShineType.custom` | Your own `ShineEffect` | `ShineConfig.custom(...)` |

```dart
ShineConfig(
  type: ShineType.holographic,
  intensity: 0.6,
  colors: [Colors.blue, Colors.purple, Colors.amber],
  blendMode: BlendMode.overlay, // optional, sensible default per type
  stripeWidth: 0.35,
  alwaysVisible: true,          // false = only while tilted or touched
)
```

The holographic, cosmos, galaxy and etched effects each use a bundled
fragment shader (`shaders/*.frag`) and up to four colours. The shaders are
procedural: no textures, a few hashes or sines per pixel and no long loops,
so grids of cards stay smooth on phones and on the web. Each shader is
loaded the first time a card uses it.

Each one also has a gradient fallback in the same colours, used with
`useShader: false`, until its shader has loaded, and wherever fragment
shaders are unavailable. Fragment shaders work with Impeller (iOS, Android),
Skia (desktop) and the CanvasKit and Skwasm web renderers. Everything is
bundled: the package works offline and makes no network requests.

### Your own effect

Extend `ShineEffect` and pass its constructor to `ShineConfig.custom`. Each
card creates its own instance and disposes it, so the effect may hold
resources such as a `FragmentShader`.

```dart
class ScanlineEffect extends ShineEffect {
  @override
  Shader createShader(Rect bounds, TiltFrame frame, ShineConfig config,
      double opacity) {
    return LinearGradient(
      begin: Alignment(0, frame.light.dy - 0.2),
      end: Alignment(0, frame.light.dy + 0.2),
      colors: [
        Colors.transparent,
        Colors.white.withValues(alpha: opacity),
        Colors.transparent,
      ],
    ).createShader(bounds);
  }
}

TiltShineCard(
  shine: const ShineConfig.custom(ScanlineEffect.new, intensity: 0.6),
  child: MyCustomCard(),
)
```

Pass a constructor or static function rather than a closure created in
`build`, so configs stay equal between builds.

To reset `colors` or `blendMode` to the defaults, use
`config.copyWith(clearColors: true, clearBlendMode: true)`.

## Swipe to spin

Swipe sideways to spin the card around like a real card in your hand. It
follows the finger, keeps spinning after a fast fling, and settles on its
front or back. Add a `back` to show on the other side.

```dart
TiltShineCard(
  spin: const SpinConfig(
    sensitivity: 0.5,   // degrees per pixel dragged
    momentum: 0.35,     // how far a fling carries it
    snapToFace: true,   // settle on front/back; false = stop at any angle
  ),
  back: const MyCardBack(),
  child: const MyCustomCard(),
)
```

Without a `back`, the front is shown on both sides. Spinning claims only
horizontal drags, so a card in a vertical `ListView` still scrolls. A
horizontal two-finger swipe on a trackpad spins the card too; a vertical one
scrolls the list. The shine sweeps across the surface as the card turns.

A finger that lands on a card tilts it. If it then scrolls a list around the
card (any enclosing `Scrollable`, including outer ones), the card lets go and
levels out.

From code:

```dart
controller.flip();        // front <-> back
controller.spinBy(360);   // one full turn
controller.showFront();   // shortest way back to the front
controller.spinTo(180);
controller.spin;          // current angle in degrees
controller.showsBack;     // which face is visible
```

## Thickness

Give the card a solid edge, like the side of a real card, coin or tile. It
shows as the card tilts, and edge-on, mid-spin, the card is a strip of that
thickness instead of disappearing.

<p align="center">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/screenshots/thickness.gif" width="620" alt="A flat card and two thick cards spinning together: edge-on, the flat card vanishes while the thick ones show a solid gold and purple edge.">
</p>

```dart
TiltShineCard(
  edge: const EdgeConfig(
    thickness: 8,              // logical pixels between front and back
    color: Color(0xFFC9A227),  // colour where the light hits it
    shading: 0.45,             // 0 = flat colour, 1 = darkest sides
  ),
  child: const MyCustomCard(),
)
```

The edge follows `borderRadius`, is lit from the top left so its sides
shade naturally, and works with `back`, `spin`, `shadow` and PNG export.
Without `edge` the card stays flat, as before. `TiltCard` takes
`thickness` and `edgeColor` directly:

```dart
TiltCard(thickness: 6, child: MyCustomCard())
```

## Accessibility and keyboard

A card with a `back` offers a **Flip card** action to screen readers. The
card is one node in the semantics tree, read with the text of the face that
is showing; the hidden face is skipped and does not receive taps.

```dart
TiltShineCard(
  semanticLabel: 'Membership card',   // read before the face's text
  flipActionLabel: 'Flip card',       // translate for your app
  focusable: true,                    // opt in to keyboard focus
  back: const MyCardBack(),
  child: const MyCustomCard(),
)
```

Cards do not take keyboard focus unless you set `focusable`, so they do not
become tab stops in layouts that do not expect them. A focused card lifts
as if hovered, and Enter or Space flips it when it has a `back`. Pass a
`focusNode` to manage focus yourself. With the platform's reduce-motion
setting on, flips are instant.

## Parallax layers

Layers inside the card can move by different amounts to create depth.
Positive `depth` floats above the surface; negative sits behind it.

```dart
TiltShineCard(
  child: Stack(fit: StackFit.expand, children: [
    TiltParallax(depth: -14, scale: 1.12, child: background),
    TiltParallax(depth: 8, child: mountains),
    TiltParallax(depth: 22, child: title),
  ]),
)
```

## Selective shine

Use `TiltShine` to make only a logo, a border, a title or a product image shine.
The child's own opaque pixels are the mask.

```dart
TiltShineCard(
  shine: ShineConfig.none,
  child: Column(children: [
    TiltShine(
      shine: const ShineConfig.gold(),
      child: Image.asset('assets/logo.png'),
    ),
    TiltShine(
      shine: const ShineConfig.holographic(),
      child: const Text('EMBLEM'),
    ),
  ]),
)
```

Your own widgets can read the tilt too:

```dart
final frame = TiltScope.of(context);
frame.tilt;     // Offset, each axis -1..1
frame.angleX;   // degrees
frame.presence; // 0..1, how active the card is
```

## Controller

```dart
final controller = TiltShineController();

TiltShineCard(controller: controller, child: ...);

controller.setAngles(x: 10, y: -15);       // degrees, animated
controller.setTilt(const Offset(0.5, 0));  // normalized
controller.reset();
controller.freeze();                       // ignore input, keep the angle
controller.unfreeze();

controller.angles;   // (x: .., y: ..)
controller.addListener(() { /* fires as the card moves */ });
```

The card's `TiltConfig.axis` applies to `setTilt` and `setAngles`. Values
set before the card is built are kept and applied when it attaches.

Pass `source: TiltSource.sensor` for continuous input such as motion
sensors. Like touch, sensor tilt is then reversed by `TiltConfig.invert`,
ignored while the card is frozen, and ignored while the system's reduce
motion setting is on. Calls from your code (the default,
`TiltSource.programmatic`) always apply.

### Export as PNG

`capturePng` captures the card **in its current perspective**, including its
shadow, with transparent padding so rotated corners are not cut off.

```dart
final Uint8List png = await controller.capturePng(pixelRatio: 3);
```

To share, or record animated GIFs, use
[`tilt_shine_card_export`](https://pub.dev/packages/tilt_shine_card_export).
Or pass the bytes to [`share_plus`](https://pub.dev/packages/share_plus)
yourself:

```dart
await SharePlus.instance.share(ShareParams(
  files: [XFile.fromData(png, mimeType: 'image/png', name: 'card.png')],
));
```

### Gyroscope / device motion

Use the companion package
[`tilt_shine_card_sensors`](https://pub.dev/packages/tilt_shine_card_sensors):

```dart
SensorTilt(
  controller: controller,
  child: TiltShineCard(controller: controller, child: MyCard()),
)
```

You can also feed your own readings to
`controller.setTilt(tilt, animate: false, source: TiltSource.sensor)`.

## Performance: many cards in a grid

A card costs little while it is idle, and only the parts that move are
repainted while it tilts:

- Each face paints into its own layer, so tilting or spinning repaints the
  transform and the shine, not your content.
- The shine adds a compositing layer only while it is visible. With
  `alwaysVisible: false` (the default for glare and metallic) idle cards
  have none.
- The controller notifies its listeners at most once per frame while the
  card moves.

For long lists or grids:

- Build them lazily (`ListView.builder`, `GridView.builder`) so cards off
  screen are disposed.
- The shader effects (holographic, cosmos, galaxy, etched) cost more GPU
  time per pixel than the gradients. On low-end devices or for many cards
  at once, prefer glare or metallic, or pass `useShader: false` to use the
  gradient fallback.
- `alwaysVisible: true` and large shadow blurs keep work going on every
  card. Use them on the few cards that need them.
- Only give a card a `TiltShineController` if you need one.

## Companion packages

The core has no dependencies. Add only what you need:

| Package | Adds |
| --- | --- |
| [`tilt_shine_card_sensors`](https://pub.dev/packages/tilt_shine_card_sensors) | Gyroscope and accelerometer tilt |
| [`tilt_shine_card_export`](https://pub.dev/packages/tilt_shine_card_export) | Animated GIF and APNG export, `shareImage()` and `shareGif()` |

## Example

The [example](example/) app has a playground with rotation and intensity
sliders, reset, freeze and PNG export, plus a gallery with glare, gold
metallic, holographic, parallax and selective-shine cards.

```sh
cd example
flutter run
```

## Roadmap

- ✅ Touch and mouse tilt, dynamic glare, smooth reset
- ✅ Metallic and holographic (shader) shine, selective shine masks
- ✅ Multi-layer parallax
- ✅ Programmatic rotation, freezing, PNG export with perspective
- ✅ Swipe to spin with momentum, two-sided cards
- ✅ Gyroscope companion package (`tilt_shine_card_sensors`)
- ✅ Animated GIF / APNG export (`tilt_shine_card_export`)
- ✅ More shader effects: cosmos, galaxy foil, etched
- ✅ Custom effects (`ShineConfig.custom`)
- ✅ Card thickness with a shaded edge (`EdgeConfig`)

## License

MIT. See [LICENSE](LICENSE). Issues and pull requests are welcome on
[GitHub](https://github.com/bibekmsd/tilt_shine_card/issues).
