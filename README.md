# tilt_shine_card

[![pub package](https://img.shields.io/pub/v/tilt_shine_card.svg)](https://pub.dev/packages/tilt_shine_card)
[![pub points](https://img.shields.io/pub/points/tilt_shine_card)](https://pub.dev/packages/tilt_shine_card/score)
[![CI](https://github.com/bibekmsd/tilt_shine_card/actions/workflows/ci.yml/badge.svg)](https://github.com/bibekmsd/tilt_shine_card/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Turn **any Flutter widget** into an interactive 3D card. It tilts toward the
finger or mouse and reflects light with glare, metallic or holographic shine.
You can also stack materials such as brushed metal and cracked ice, let the
card move by itself, add parallax depth layers, give it any shape and
thickness, drive it from code, and export it as a PNG.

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

<p align="center">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/doc/media/features_grid.png" width="820" alt="Six cards: reflections of a sunset, a security hologram with its hidden shield, a card lit by three lights, an embossed emblem, a bent card and a glass card over stripes.">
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

Any size and proportion works, from a small badge to a wide ticket:

<p align="center">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/doc/media/sizes_grid.png" width="820" alt="Seven cards of different sizes: a bank card, a ticket, a trading card, a square, a round badge, a mini card and a tall bookmark.">
</p>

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
  releaseSpring: TiltConfig.bouncySpring, // instead of resetDuration/Curve
  pivot: Alignment.center,   // the point it tilts and spins around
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

### Preloading

Cards load their shaders on first use and show gradients for the frame or two
that this takes. To have them from the first frame, load them before
`runApp`:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TiltShineShaders.preload(
    const [ShineConfig.holographic(), ShineConfig.chrome()],
    light: const LightConfig.studio(), // only if your cards have extra lights
  );
  runApp(const MyApp());
}
```

`preload` looks inside `ShineConfig.layered` and accepts shines that need no
shader. `TiltShineShaders.preloadAll()` loads all of them. Both complete with
`false`, and never throw, where shaders are not available. Pass a `context`
to load the images of `ShineConfig.textured`, `environment` and
`securityHologram` as well.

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

### Materials

<p align="center">
  <img src="https://raw.githubusercontent.com/bibekmsd/tilt_shine_card/main/doc/media/materials_grid.png" width="820" alt="Twelve cards: pearl, brushed metal, cracked ice, carbon fibre, glass, embossed foil, diamond, prismatic, aurora, chrome, matte metal and a layered shine.">
</p>

| Constructor | Look | `colors` |
| --- | --- | --- |
| `ShineConfig.pearlescent()` | Milky colours that shift slowly | up to 4 tints |
| `ShineConfig.brushedMetal()` | Hairlines with a stretched highlight | highlight, metal, shade |
| `ShineConfig.crackedIce()` | Irregular shards that flash one by one | up to 4 tints |
| `ShineConfig.carbonFiber()` | Woven threads under lacquer; covers the content | lit, shaded |
| `ShineConfig.glass()` | Bright edges and window reflections | reflection, tint |
| `ShineConfig.embossedFoil()` | A raised ornament, lit like relief | glint, foil, shade |
| `ShineConfig.diamond()` | Cut stones with a little fire | up to 4 tints |
| `ShineConfig.prismatic()` | Hard-edged bars, each a full spectrum | up to 4 tints |
| `ShineConfig.aurora()` | Waving curtains of light | up to 4 tints |
| `ShineConfig.chrome()` | A mirror of sky, horizon and ground | from sky to ground |
| `ShineConfig.matteMetallic()` | A wide, soft highlight with fine grain | highlight, metal, shade |
| `ShineConfig.environment()` | [Reflections](#reflections) of a studio, a sunset or your image | the surroundings |
| `ShineConfig.securityHologram()` | [Guilloche lines and a seal](#security-hologram) with hidden artwork | up to 4 tints |

Like the other shader effects they take `intensity`, `colors`, `useShader`
and `alwaysVisible`, and fall back to a gradient.

### Layers, and a shine for each face

```dart
TiltShineCard(
  shine: ShineConfig.layered([           // from the bottom up
    const ShineConfig.brushedMetal(),
    const ShineConfig.diamond(intensity: 0.3),
    ShineConfig.glare(alwaysVisible: true),
  ]),
  backShine: const ShineConfig.carbonFiber(),
  back: const MyCardBack(),
  child: const MyCustomCard(),
)
```

### Your own textures

`ShineConfig.textured` lights your own maps, for engraved logos and embossed
lettering. Every map is optional, and any `ImageProvider` works.

```dart
ShineConfig.textured(
  const MaterialMaps(
    foil: AssetImage('assets/gold.png'),        // colour; covers the content
    metallic: AssetImage('assets/mask.png'),    // white: foil, black: content
    height: AssetImage('assets/relief.png'),    // white: raised
    normal: AssetImage('assets/normal.png'),    // OpenGL style, green is up
    roughness: AssetImage('assets/rough.png'),  // black: mirror, white: matte
  ),
)
```

Without a `foil`, only light and shade are added to the card's content.

### Reflections

```dart
TiltShineCard(
  shine: const ShineConfig.environment(
    map: EnvironmentMap.sunset(roughness: 0.2),
  ),
  child: MyCustomCard(),
)
```

The card becomes a mirror that is really turned: the surroundings slide past
at twice the angle of the card and bend toward its border.
`EnvironmentMap.studio()` and `EnvironmentMap.sunset()` need no image. For your
own, use `EnvironmentMap.panorama(AssetImage('assets/city_360.jpg'))` for a
360° picture (2:1), or `EnvironmentMap.picture(...)` for any other.
`roughness` blurs the reflection, `fresnel` makes it stronger at the border and
at flat angles, `distortion` makes the surface less even, `zoom` magnifies.

### Security hologram

```dart
TiltShineCard(
  shine: const ShineConfig.securityHologram(
    hologram: SecurityHologram(
      sealAlignment: Alignment(0.8, 0.8),
      sealSize: 0.45,
      artwork: AssetImage('assets/crest_mask.png'),
      revealAt: Offset(0.7, 0), // tilted to the right
    ),
  ),
  child: MyCustomCard(),
)
```

Fine guilloche lines cover the card. The seal hides artwork that shows only
around `revealAt`: white pixels show, black and transparent ones do not.
Without `artwork` it hides a shield with a check mark. This is decoration, not
a security feature.

### Light

```dart
TiltShineCard(
  light: const LightConfig(
    position: Offset(-0.5, -0.6),  // from the top left; each axis -1..1
    elevation: 0.6,                // lower light brings out relief
    color: Color(0xFFFFE0B2),
    intensity: 1.2,
    followTilt: 1,                 // 0 = reflections stay put
  ),
  child: const MyCustomCard(),
)
```

The shine, the shadow and the edge all use it. A custom `ShineEffect` gets it
as `frame.lighting`, already included in `frame.light` and its colours.

### Several lights

`LightConfig` is the key light. Add fill and rim lights with `extra`:

```dart
TiltShineCard(
  light: const LightConfig(
    position: Offset(-0.5, -0.6),
    extra: [
      CardLight(position: Offset(0.8, 0.6), color: Color(0xFF80B4FF)),
      CardLight.rim(position: Offset(0.7, -0.7), color: Color(0xFFFF80AB)),
    ],
  ),
  child: MyCustomCard(),
)
```

`LightConfig.studio()` is a ready-made set of three.

| Light | Lights |
| --- | --- |
| Key (`LightConfig`) | the shine, the shadow, the edge, `TiltEmboss` |
| `CardLight` | a pool of its colour on the face, the edge, `TiltEmboss` |
| `CardLight.rim` | the border of the face on its side, the edge, `TiltEmboss` |

All plain `CardLight`s together cost one compositing layer, rim lights none.

## Animations

Let the card move by itself:

```dart
TiltShineCard(
  animation: const TiltAnimation.orbit(
    duration: Duration(seconds: 5),
    pauseOnInteraction: true,
  ),
  child: const MyCustomCard(),
)
```

| Animation | What it does | Runs |
| --- | --- | --- |
| `TiltAnimation.orbit()` | Tilts in a circle | in a loop |
| `TiltAnimation.float()` | Floats up and down | in a loop |
| `TiltAnimation.sway()` | Rocks from side to side | in a loop |
| `TiltAnimation.breathe()` | Grows and shrinks slightly | in a loop |
| `TiltAnimation.showcase()` | Turns round, resting on each face | in a loop |
| `TiltAnimation.shineSweep()` | Moves only the light | in a loop |
| `TiltAnimation.reveal()` | Brings the card in with a spin and sparkles | once |
| `TiltAnimation.celebrate()` | A quick spin with sparkles | once |
| `TiltAnimation.sequence([...])` | One after the other | in a loop if the last one does |
| `TiltAnimation.parallel([...])` | All at the same time | in a loop if one does |
| `TiltAnimation.pause(duration)` | Rests, as a gap in a sequence | once |

Looping animations pause while the card is touched, hovered or swiped, carry
on from where the user leaves it, and stop while the card is frozen. None run
while the system's reduce motion setting is on. Run one at any time with:

```dart
await controller.play(const TiltAnimation.celebrate());
```

Put animations together with `TiltAnimation.sequence` and `TiltAnimation.parallel`:

```dart
TiltShineCard(
  animation: const TiltAnimation.sequence([
    TiltAnimation.reveal(),
    TiltAnimation.parallel([
      TiltAnimation.float(),
      TiltAnimation.shineSweep(),
    ]),
  ]),
  child: MyCustomCard(),
)
```

The reveal runs once, and the last step then loops for ever. After the user has touched the card, the loop resumes and the reveal does not come back.

- In a sequence, only the last child goes on looping; looping children before it run once each. `repeat: true` starts the whole sequence over instead.
- In parallel, each child keeps its own duration. Angles, offsets and light movements add up, scales and opacities multiply, and the strongest glow wins (`TiltPose.combine`).
- `TiltAnimation.pause(duration)` is a gap, and each child's `delay` counts from its turn.
- `controller.play` ends an endless composition when each looping child has run once.

For your own, extend `TiltAnimation` and return a `TiltPose` from `poseAt`.

`pumpAndSettle` in widget tests waits until nothing moves, which a looping
animation never does: use `pump` with a duration instead.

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
    direction: SpinDirection.horizontal, // or vertical / both
  ),
  back: const MyCardBack(),
  child: const MyCustomCard(),
)
```

Without a `back`, the front is shown on both sides. By default spinning
claims only horizontal drags, so a card in a vertical `ListView` still
scrolls; `SpinDirection.vertical` and `both` claim vertical ones too. A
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
controller.flip(vertical: true);  // over its top instead
controller.spinXTo(180);          // around the horizontal axis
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
Round the rims off with a `bevel`, let them glint, or give the edge a
texture:

```dart
const EdgeConfig(
  thickness: 16,
  bevel: 5,                     // cut from the border of the faces
  highlight: 0.8,
  texture: EdgeTexture.ridged,  // like a coin; or brushed
)
```

Without `edge` the card stays flat, as before. `TiltCard` takes
`thickness` and `edgeColor` directly:

```dart
TiltCard(thickness: 6, child: MyCustomCard())
```

## Bending

Give the card a `bend` to make it flexible. It curls like paper or a playing
card, with its outline, shine and shadow, instead of staying a rigid plate:

```dart
TiltShineCard(
  bend: const BendConfig(followTilt: 0.6),   // flexes as it tilts and spins
  shadow: const ShadowConfig(),
  child: MyCustomCard(),
)
```

| `BendConfig` | |
| --- | --- |
| `amount` | A fixed bend from -1 to 1. Positive curls the sides toward the viewer, negative makes the middle bulge. |
| `angle` | The direction in degrees: `0` curls the left and right sides, `90` the top and bottom, `45` and `-45` two corners. |
| `followTilt` | How much the card flexes at full tilt, or a quarter turn into a spin. |
| `animation` | Any `ValueListenable<double>`, such as an `AnimationController`, added to `amount`. |
| `maxAngle`, `shading` | How far the sides turn at a bend of 1, and how strongly the light shows the curve. |

Drive it yourself, without rebuilding the card:

```dart
final flex = AnimationController(vsync: this, lowerBound: -1, value: 0);

TiltShineCard(
  bend: BendConfig(angle: 90, animation: flex),
  child: MyCustomCard(),
)
```

A card that is flat at the moment is drawn exactly as one without a `bend`.
While it is bent, an image of the card is drawn on the curved surface. The
image follows changes of the content, taps land on what is seen, and PNG
exports show the bend. A card with an `edge` stays rigid.

## Glass

Give the card a `refraction` to make it a plate of glass. What is behind the
card shows through it, bent by the rounded border, and moves as the card tilts:

```dart
TiltShineCard(
  refraction: const RefractionConfig(blur: 1.5, tint: Color(0x22FFFFFF)),
  shadow: const ShadowConfig(),
  child: const Center(child: Text('Glass')),   // no opaque background
)
```

`thickness` sets how far the background is displaced, `bevel` the width of the
rounded border, `dispersion` how far it splits colours and `rim` how much light
it catches. The shine, `edge`, `shape` and `back` work as usual.

Bending the background needs Impeller, the default renderer on iOS and Android.
Elsewhere, such as on the web, the card shows frosted glass instead: a blurred
background with the same tint and rim. Preview it with `useShader: false`.

## Shapes

A card can have any outline. It clips the content, and the shadow and the
edge follow it.

```dart
TiltShineCard(shape: const CircleBorder(), child: ...)
TiltShineCard(shape: const PolygonCardBorder.hexagon(cornerRadius: 12), ...)
TiltShineCard(shape: const PathCardBorder(myOutline), ...)  // Path Function(Size)
```

Any Flutter `ShapeBorder` works, such as `StadiumBorder` or `StarBorder`.

## Events and haptics

```dart
TiltShineCard(
  onTiltStart: () {},
  onTiltUpdate: (frame) {},  // at most once per frame
  onTiltEnd: () {},
  onSpinStart: () {},
  onSpinEnd: () {},          // the finger lifts; momentum may follow
  onFlip: (side) {},         // CardSide.front or back, as it passes the edge
  onSettle: (side) {},       // it has come to rest
  haptics: const CardHaptics(
    onFlip: HapticType.selection,
    onSettle: HapticType.light,
  ),
  child: const MyCustomCard(),
)
```

## Linked cards

`TiltShineGroup` makes the cards below it move together, in any layout:

```dart
TiltShineGroup(
  child: Row(
    children: [
      Expanded(child: TiltShineCard(child: GoldCard())),
      Expanded(child: TiltShineCard(child: SilverCard())),
    ],
  ),
)
```

Tilt or spin one card by touch, the mouse, a swipe or its controller, and the others follow, with its momentum and settling. The last card moved leads. Each card keeps its own `maxAngle` and `axis`, and a frozen card stays where it is. A card added later takes the angle the others have.

Set `syncTilt` or `syncSpin` to false to link only the other one, and wrap a card in `TiltShineGroup.exclude` to leave it out. A card's `animation` is its own and is not mirrored; it pauses while another card of the group is touched.

## Decks, reveals and inspection

**`CardDeck`** is a stack of cards to swipe, shuffle and fan out:

```dart
final deck = CardDeckController();

SizedBox(
  width: 360,   // wider than a card, so fanned cards can be tapped
  height: 420,
  child: CardDeck(
    controller: deck,
    cardSize: const Size(220, 310),
    itemCount: cards.length,
    itemBuilder: (context, i) => TiltShineCard(child: cards[i]),
    onTopChanged: (index) {},
  ),
)

deck.next();  deck.previous();  deck.shuffle();  deck.fan();  deck.collapse();
```

**`CardCarousel`** turns cards on a ring in 3D:

```dart
final carousel = CardCarouselController();

SizedBox(
  height: 360,
  child: CardCarousel(
    controller: carousel,
    cardSize: const Size(200, 280),
    loop: true,
    itemCount: cards.length,
    itemBuilder: (context, index) => TiltShineCard(child: cards[index]),
    onChanged: (index) => print('Card $index is in front'),
  ),
)

carousel.next();
await carousel.animateTo(3);
```

Swipe it, use a trackpad or the arrow keys, or tap a card at the side. `layout: CarouselLayout.coverflow` stands the side cards in rows behind the front one. Only the cards that show are built, so long lists are fine. The controller notifies its listeners as the carousel turns; `position` is `1.5` halfway between the second and the third card.

The front card tilts under the finger as usual. Sideways drags turn the carousel, so do not give its cards a `spin` that is swiped sideways: such a card would keep the drags that start on it. Use `SpinConfig(direction: SpinDirection.vertical)`, or flip it from a button.

**`CardReveal`** shows a card face down and turns it over with sparkles when
it is tapped:

```dart
CardReveal(
  onRevealed: () {},
  builder: (context, controller) => TiltShineCard(
    controller: controller,
    back: const MyCardBack(),
    child: const MyPrize(),
  ),
)
```

**`showCardInspector`** opens a card over the whole screen, to turn freely
and zoom. `CardInspector` is the same as a widget. Drag to turn, pinch or
scroll to zoom, drag with two fingers to move a zoomed card, double-tap to
zoom in and out. A zoomed card can be moved until its edge reaches the middle
of the screen, so it never gets lost. The arrow keys turn it, `+` and `-`
zoom, `0` resets and Escape closes.

```dart
showCardInspector(
  context,
  maxZoom: 6,
  doubleTapZoom: 3,
  overlayBuilder: (context, controller) => SafeArea(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        child: TextButton(
          onPressed: controller.reset,
          child: Text('${(controller.zoom * 100).round()} %'),
        ),
      ),
    ),
  ),
  builder: (context, controller) =>
      TiltShineCard(controller: controller, child: const MyCard()),
);
```

A `CardInspectorController` zooms (`zoomTo`), moves (`panTo`) and resets the
view from code, and tells its listeners when it changes. `enableZoom`,
`enablePan`, `enableRotation` and `direction` limit what the user can do, and
`backgroundBuilder` draws what lies behind the card. The `CardInspector`
widget takes no keyboard focus unless you set `focusable`.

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

### Turn the card with the arrow keys

```dart
TiltShineCard(
  focusable: true,
  keyboardRotation: const KeyboardRotation(),
  child: MyCustomCard(),
)
```

| Key | Without `spin` | With `spin` |
| --- | --- | --- |
| Arrows | Tilt a quarter of `maxAngle` | Along the swipe direction, spin 30°; the others tilt |
| Escape, Home | Back to the front, flat | The same |

It is off by default, because a focused card then keeps the arrow keys from scrolling or moving the focus. Screen readers get the same movements as custom actions; translate their labels with `leftLabel`, `rightLabel`, `upLabel`, `downLabel` and `resetLabel`. With reduced motion each step is instant.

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

`TiltLenticular` shows a different picture at each angle, like a ribbed
lenticular print:

```dart
TiltShineCard(
  child: TiltLenticular(children: [dayArtwork, nightArtwork]),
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

`TiltFrame` also has the `scale`, `offset`, `opacity` and `sparkle` of a running `TiltAnimation`. They are in `controller.frame` and `onTiltUpdate`. In a widget inside the card, ask for them with `pose: true`; without it, the widget is not rebuilt when only these change:

```dart
final frame = TiltScope.of(context, pose: true);
```

## Embossing

```dart
TiltShineCard(
  child: Center(
    child: TiltEmboss(
      depth: 2.5,
      child: Text('GOLD MEMBER', style: titleStyle),
    ),
  ),
)
```

`TiltEmboss` raises text, icons, logos and transparent images out of the card
without a height map. `sunken: true` presses them in. The borders facing the
light are bright, the others dark, and they change as the card tilts. The
child stays live. Relief looks best on a child in the colour of the card, or
a little darker for `sunken`.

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

### Save and restore where a card is

```dart
final snapshot = controller.snapshot();

await controller.restore(snapshot);
```

A `CardSnapshot` holds the tilt, the spin, whether the card is frozen and how far its own animation is. It can be stored or sent as JSON:

```dart
final json = jsonEncode(controller.snapshot());

await controller.restore(CardSnapshot.fromJson(jsonDecode(json)));
```

`restore` turns the card the shortest way. Its future completes when the card is there, or when the user or another call moves it first. Pass `animate: false` to jump. Called before the card is built, it is applied when the card appears.

### Export as PNG

`capturePng` captures the card **in its current perspective**, including its
shadow, with transparent padding so rotated corners are not cut off.

```dart
final Uint8List png = await controller.capturePng(pixelRatio: 3);
```

By default the image has enough room for the rotated corners, the edge, the shadow and a running animation. Its size can therefore differ from angle to angle. For the frames of an animation, `freeze()` the card first, or pass the same `padding` each time.

To share, or record animated GIFs and MP4 videos, use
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

## Share a card as a link

An image or a GIF shows a card; a link can open one that the recipient turns
themselves. Widgets cannot be sent, so describe the card with data:

```dart
const card = PortableCard(
  size: Size(320, 200),
  shine: ShineConfig.gold(),
  edge: EdgeConfig(thickness: 5, color: Color(0xFFB8860B)),
  front: PortableFace(
    fill: PortableFill([Color(0xFF1B2433), Color(0xFF3A4A6B)], angle: 45),
    elements: [
      PortableShape(
        PortableOutline.star,
        rect: Rect.fromLTWH(24, 24, 36, 36),
        fill: PortableFill([Color(0xFFFFD54F)]),
      ),
      PortableText(
        'Ada Lovelace',
        rect: Rect.fromLTWH(24, 140, 272, 36),
        size: 26,
        weight: FontWeight.w700,
        depth: 12,
      ),
    ],
  ),
  back: PortableFace(elements: [PortableText('Member since 1843')]),
);

final link = card.toLink(Uri.parse('https://example.com/card'));
```

and show it on the other side:

```dart
try {
  return PortableCardView(card: PortableCard.fromLink(uri));
} on FormatException {
  return const Text('This link has no card.');
}
```

The package hosts nothing and opens no links. You need a web page, or a deep
link into your app, that shows the view. The card itself is in the link, after
the `#`, which browsers do not send to the server; everyone who has the link
can read it. A simple card makes a link of 500 to 1500 characters.
`toJson` and `fromJson` give the same data as JSON.

To open the card the way it stands now, add its pose:

```dart
card.copyWith(pose: controller.snapshot()).toLink(base);
```

**Pictures** load only through your `imageBuilder`. A link can come from
anyone and name any address, so check it:

```dart
PortableCardView(
  card: card,
  imageBuilder: (context, image) => image.uri.host == 'cdn.example.com'
      ? PortableCardView.networkImage(context, image)
      : null,
)
```

**Your own elements**: put a `PortableCustom('qr', data: {...})` on the card
and build it in `elementBuilder`. Without a builder it shows nothing.

`fromJson` and `fromLink` are safe for data you do not trust: they limit its
size, move numbers into range, accept `https` pictures only and throw nothing
but a `FormatException`. `toJson` and `toLink` throw an `UnsupportedError` for
what cannot be sent, such as `ShineConfig.custom` and `ShineConfig.textured`.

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
- Each layer of `ShineConfig.layered` costs one more compositing layer.
- Set `quality: TiltQuality.adaptive` to let cards drop layers, and then
  shaders, while the app misses its frame budget. `TiltShine` follows the
  `quality` of its card.

To measure on your own devices, run the example with `flutter run --profile`
and open **Showroom > Benchmark**. It moves 1, 10 or 50 cards at once and
shows build and raster times.

## Companion packages

The core has no dependencies. Add only what you need:

| Package | Adds |
| --- | --- |
| [`tilt_shine_card_sensors`](https://pub.dev/packages/tilt_shine_card_sensors) | Gyroscope and accelerometer tilt |
| [`tilt_shine_card_export`](https://pub.dev/packages/tilt_shine_card_export) | Animated GIF, APNG and MP4 export (MP4 needs an [encoder package](https://pub.dev/packages/tilt_shine_card_export#mp4-video)), `shareImage()` and `shareGif()` |

## Example

The [example](example/) app has a playground with every shine, material and
animation, which writes the code for the card you set up; a showroom with a
deck, a reveal, a lenticular card, the inspector and a coin; a page with
lights, reflections, bending, glass, linked cards and the carousel; a
benchmark; and a gallery of card designs in different sizes.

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
- ✅ Materials, texture maps, layered shines and a configurable light
- ✅ Animations, vertical spinning, springs, events and haptics
- ✅ Shapes and bevelled, textured edges
- ✅ Card deck, reveal, inspector and lenticular pictures
- ✅ Reflections, security holograms, several lights and automatic embossing
- ✅ Flexible cards and glass
- ✅ Composed animations, linked cards and a 3D carousel
- ✅ Cards as JSON and links

## License

MIT. See [LICENSE](LICENSE). Issues and pull requests are welcome on
[GitHub](https://github.com/bibekmsd/tilt_shine_card/issues).
