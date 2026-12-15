# tilt_shine_card

Turn **any Flutter widget** into an interactive 3D card. It tilts toward the
finger or mouse and reflects light with glare, metallic or holographic shine.
You can also add parallax depth layers, shine only selected parts, drive the
card from code, and export it as a PNG.

- Pure Dart, no native code and no dependencies.
- Works with any state management and any card design: pass your own widget
  as `child`.
- Runs on Android, iOS, web, macOS, Windows and Linux.

## Getting started

```yaml
dependencies:
  tilt_shine_card: ^0.1.0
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
scrolls normally.

## Shine

| Type | Look | Constructor |
| --- | --- | --- |
| `ShineType.glare` | Soft light spot that follows the pointer | `ShineConfig()` / `ShineConfig.glare()` |
| `ShineType.metallic` | Reflective band sweeping across | `ShineConfig.silver()` / `ShineConfig.gold()` |
| `ShineType.holographic` | Rainbow foil with glitter (GLSL shader) | `ShineConfig.holographic()` |
| `ShineType.none` | Nothing | `ShineConfig.none` |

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

The holographic effect uses a bundled fragment shader
(`shaders/holographic.frag`) and uses up to four colours. Where fragment
shaders are unavailable, or with `useShader: false`, it falls back to a
gradient that uses all of your colours.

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
horizontal drags, so a card in a vertical `ListView` still scrolls. The shine
sweeps across the surface as the card turns.

From code:

```dart
controller.flip();        // front <-> back
controller.spinBy(360);   // one full turn
controller.showFront();   // shortest way back to the front
controller.spinTo(180);
controller.spin;          // current angle in degrees
controller.showsBack;     // which face is visible
```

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

### Export as PNG

`capturePng` captures the card **in its current perspective**, including its
shadow, with transparent padding so rotated corners are not cut off.

```dart
final Uint8List png = await controller.capturePng(pixelRatio: 3);
```

The package doesn't share files itself, so it adds no dependencies. To share,
pass the bytes to a package such as
[`share_plus`](https://pub.dev/packages/share_plus):

```dart
await SharePlus.instance.share(ShareParams(
  files: [XFile.fromData(png, mimeType: 'image/png', name: 'card.png')],
));
```

### Gyroscope / device motion

Feed sensor readings to the controller. For example, with
[`sensors_plus`](https://pub.dev/packages/sensors_plus):

```dart
var tilt = Offset.zero;
accelerometerEventStream().listen((e) {
  // Low-pass filter for smooth movement.
  final target = Offset((-e.x / 6).clamp(-1.0, 1.0), ((e.y - 6) / 6).clamp(-1.0, 1.0));
  tilt = Offset.lerp(tilt, target, 0.15)!;
  controller.setTilt(tilt, animate: false);
});
```

Combine it with `TiltConfig(resetOnRelease: false)` so touches don't fight the
sensor.

## Example

The [example](example/) app has a playground with rotation and intensity
sliders, reset, freeze and PNG export, plus a gallery with glare, gold
metallic, holographic, parallax and selective-shine cards.

```sh
cd example
flutter run
```

## Roadmap

- [x] Touch and mouse tilt, dynamic glare, smooth reset
- [x] Metallic and holographic (shader) shine, selective shine masks
- [x] Multi-layer parallax
- [x] Programmatic rotation, freezing, PNG export with perspective
- [x] Swipe to spin with momentum, two-sided cards
- [ ] Built-in gyroscope support (as an optional companion package)
- [ ] Animated GIF / video export
- [ ] More shader effects (cosmos, galaxy foil, etched)
