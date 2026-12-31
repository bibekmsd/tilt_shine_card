## 1.3.0 - 2026-12-31

Everything here is optional, except where marked with "Changed".

### Shine and light

* `ShineConfig.environment` (`EnvironmentMap`): reflections of a built-in
  studio or sunset, a 360° panorama or any picture, with roughness and
  Fresnel.
* `ShineConfig.securityHologram` (`SecurityHologram`): guilloche lines and a
  seal with artwork that shows only at one angle.
* `LightConfig.extra` with `CardLight` and `CardLight.rim`: fill and rim
  lights with their own position, colour and strength, on the face, the edge
  and `TiltEmboss`. `LightConfig.studio()` is a set of three.
* `TiltEmboss`: raised or sunken text, logos and icons without a height map.
* `TiltShineShaders.preload([...])` and `preloadAll()`: load the shaders of
  any shines, and optionally their images, before the first frame. A shader
  that failed to load can be tried again.

### Flexible and glass cards

* `TiltShineCard.bend` (`BendConfig`): cards that curl with their outline,
  shine and shadow, by a fixed amount, with the tilt and spin, or from any
  `ValueListenable`.
* `TiltShineCard.refraction` (`RefractionConfig`): a glass card that bends
  what is behind it, with blur, tint, dispersion and a lit rim. It needs
  Impeller; elsewhere the card shows frosted glass.

### Movement

* `TiltAnimation.sequence`, `parallel` and `pause` compose animations, for
  example a reveal that is followed by a loop. `TiltPose.combine` adds two
  poses together.
* `TiltAnimation` has `poseAfter`, `introDuration` and `pausesAt` to override
  for movements that are not one repeated run.
* `TiltShineGroup` links cards, so that they tilt and spin together.
* `CardCarousel` and `CardCarouselController`: cards on a 3D ring or as cover
  flow, with swiping, trackpad, wheel, keyboard and screen reader support.
* `TiltShineCard.keyboardRotation` with `KeyboardRotation`: turn a focused card
  with the arrow keys, or with screen reader actions.
* `TiltShineController.snapshot` and `restore`: save and restore a card's
  tilt, spin, frozen state and animation progress. A `CardSnapshot` can be
  stored as JSON.
* `TiltFrame` has the `scale`, `offset`, `opacity` and `sparkle` of a running
  animation. `TiltScope.of` and `maybeOf` take `pose: true` to rebuild for
  them.
* Changed: `onTiltUpdate` is also called while an animation only scales, moves
  or fades the card.

### Inspector and sharing

* Fixed: a zoomed card in `CardInspector` could be moved off the screen. Its
  edge now stops at the middle.
* Changed: zooming in `CardInspector` with a pinch or the wheel keeps the
  point under the fingers or the cursor in place.
* Changed: `showCardInspector` can be used with the keyboard: arrows, `+`,
  `-` and `0`. Set `keyboard: false` for the old behaviour.
* `CardInspectorController`, and for `CardInspector` and `showCardInspector`:
  `initialZoom`, `doubleTapZoom`, `enableZoom`, `enablePan`,
  `enableRotation`, `direction`, `backgroundBuilder` and `overlayBuilder`.
  Screen readers can zoom.
* `PortableCard`, a card described by data that goes to JSON and into a link,
  and `PortableCardView`, which shows it.

### Fixes

* Removing a card while a finger is on it no longer throws when the finger
  lifts.
* `TiltShine` ignored the `quality` of its card.
* `captureImage` and `capturePng` cut off strongly turned cards, cards with
  another `pivot`, large shadows and running animations. The default padding
  is now worked out from what is painted, and never smaller than before.
* `captureImage` and `capturePng` throw an `ArgumentError` for a `pixelRatio`
  that is not positive or a negative `padding`.
* `captureImage` and `capturePng` work for a card in a widget tree with its own
  `BuildOwner`, such as one that is rendered off-screen.
* Two cards with the same controller are reported as an error in release
  builds too. Handing a controller from one card to another in the same build
  no longer fails in debug builds.
* Adaptive quality stayed low for ever after its second recovery.
* `TiltConfig.copyWith(clearReleaseSpring: true)` and
  `ShineConfig.copyWith(clearMaps: true)` reset those fields.

## 1.2.0 - 2026-12-30

Everything here is optional. Without the new parameters, cards look and
behave as in 1.1.2.

### Shine

* Eleven materials, each with its own fragment shader and a gradient
  fallback: `ShineConfig.pearlescent`, `brushedMetal`, `crackedIce`,
  `carbonFiber`, `glass`, `embossedFoil`, `diamond`, `prismatic`, `aurora`,
  `chrome` and `matteMetallic`. Their `type` is `ShineType.custom`, so
  exhaustive `switch`es over `ShineType` still compile.
* `ShineConfig.textured(MaterialMaps(...))`: your own foil, normal,
  roughness, metallic and height maps.
* `ShineConfig.layered([...])`: several shines on top of each other.
* `TiltShineCard.backShine`: a different shine for the back.
* `TiltShineCard.light` (`LightConfig`): position, elevation, colour and
  intensity of the light, for the shine, the shadow and the edge.
* `TiltShineCard.quality` (`TiltQuality`): fewer layers or gradients
  instead of shaders, fixed or adapted to the frame time.

### Movement

* `TiltShineCard.animation` (`TiltAnimation`): `orbit`, `float`, `sway`,
  `breathe`, `showcase`, `shineSweep`, `reveal` and `celebrate`, or your
  own. They pause while the card is touched, and do not run with reduced
  motion. `TiltShineController.play` runs one once, `stop` ends it.
* `SpinConfig.direction`: swipe up and down, or both ways. Also
  `TiltShineController.spinX`, `spinXTo`, `spinXBy` and
  `flip(vertical: ...)`. The back is the right way up either way.
* `TiltConfig.releaseSpring`: spring back to flat after release.
* `TiltConfig.pivot`: tilt around any point.
* `TiltShineController.frame`: the card as it shows, including a running
  animation. `tilt` and `spin` leave the animation out.

### Shape and edge

* `TiltShineCard.shape`: any `ShapeBorder`, also for the shadow and the
  edge. New `PolygonCardBorder` and `PathCardBorder`.
* `EdgeConfig.bevel`, `highlight` and `texture` (brushed or ridged).

### Events

* `onTiltStart`, `onTiltUpdate`, `onTiltEnd`, `onSpinStart`, `onSpinEnd`,
  `onFlip`, `onSettle` and `onAnimationEnd` on `TiltShineCard`.
* `TiltShineCard.haptics` (`CardHaptics`): feedback on flip and settle.

### New widgets

* `CardDeck`: a stack to swipe, shuffle and fan out.
* `CardReveal`: a face-down card that turns over with sparkles.
* `CardInspector` and `showCardInspector`: turn freely, and zoom.
* `TiltLenticular`: a different picture at each angle.

### Fixed

* Listeners of a `TiltShineController` may call `setState` when rebuilding
  the card changes its tilt. Before, this could throw.

## 1.1.2 - 2026-12-30

### Fixed

* A card that is both tilted and spun no longer shows the wrong face,
  mirrored, near edge-on. `TiltShineController.showsBack` and
  `TiltFrame.showsBack` now count the tilt as well as the spin.
* Edge-on, a card with an `EdgeConfig` shows only its edge, without a
  mirrored sliver of a face beside it.

## 1.1.1 - 2026-12-25

* Docs: an animation of card thickness in the README and on pub.dev.

## 1.1.0 - 2026-12-25

### New

* Card thickness: `TiltShineCard(edge: EdgeConfig(thickness: 8))` gives
  the card a solid edge between its faces. It shows as the card tilts, and
  edge-on, mid-spin, the card is a strip of that thickness instead of
  vanishing. The edge follows `borderRadius` and is shaded by a light from
  the top left (`EdgeConfig.color`, `EdgeConfig.shading`). It works with
  `back`, `spin`, `shadow` and export, whose default padding grows to fit.
* `TiltCard.thickness` and `TiltCard.edgeColor`.

Without `edge`, cards render exactly as in 1.0.0.

## 1.0.0 - 2026-12-23

First stable release. Includes the unpublished 0.1.1.

### Breaking changes

* `TiltShineController.attach`, `detach` and `handleHostChanged` are no
  longer public. They were only meant for the card.
* New `ShineType` values `custom`, `cosmos`, `galaxy` and `etched`;
  exhaustive `switch`es over `ShineType` need cases for them.
* `setTilt` and `setAngles` now follow the card's `TiltConfig.axis`, as
  touch input does.

### New

* Three shader effects: `ShineConfig.cosmos()` (nebula with
  starbursts), `ShineConfig.galaxy()` (holographic sweep under dense
  glitter) and `ShineConfig.etched()` (etched metal with diffraction).
  They are procedural, with no textures, and each has a gradient
  fallback. The effects are `CosmosEffect`, `GalaxyEffect` and
  `EtchedEffect`.
* `ShineConfig.custom(factory)` paints your own `ShineEffect`. Each card
  creates and disposes its own instance. `ShineEffect.forConfig` added.
* `TiltSource`: pass `source: TiltSource.sensor` to `setTilt` or
  `setAngles` for sensor input, which then follows `TiltConfig.invert`,
  `respectReducedMotion` and freezing like touch does.
* `ShineConfig.copyWith(clearColors:, clearBlendMode:)` resets those
  fields to `null`.
* Accessibility: a card with a `back` offers a "Flip card" custom
  semantics action (`flipActionLabel`). New `semanticLabel`. The card is
  now its own node in the semantics tree, read with the text of its
  visible face.
* Keyboard: `focusable` (off by default), `focusNode` and `autofocus`. A
  focused card lifts as if hovered; Enter or Space flips it.

### Fixes and behaviour

* The hidden face no longer receives taps or keyboard focus, or shows up
  in the semantics tree. Before, a `back` lay invisibly over the front
  and took its taps.
* `setAngles` before a card attaches is now stored and applied on
  attach, like `setTilt`.
* Changing a card's `controller` now applies the new controller's tilt,
  spin and frozen state. Attaching no longer notifies listeners.
* Captures wait for a pending frame instead of returning a stale image
  in release builds, and throw a `StateError` if the card cannot be
  painted.
* The card's front keeps the same position in the tree when `back` is
  added or removed.
* A finger that starts on a card and then scrolls an enclosing list
  stops tilting the card.
* Trackpads: a horizontal two-finger swipe spins the card, a vertical
  one scrolls the list (now tested and documented).

### Performance

* Each face paints into its own layer, so moving the card no longer
  repaints its content. The shine adds no layer while invisible and
  reuses its shader when nothing changed.
* Controller listeners are notified at most once per frame while the
  card animates; immediate changes such as `setTilt(animate: false)`
  still notify at once.

### Docs

* Clearer package description, topics and README, with links to the
  companion packages on pub.dev.
* README visuals and pub.dev screenshots are rendered from the real
  widgets and shaders (`tool/media`): holographic tilt, all seven shine
  presets, and parallax with a spin to the back face.

## 0.1.0

* First release.
* `TiltShineCard`: turns any widget into a 3D card with touch and mouse tilt,
  perspective, hover scale, a moving shadow and a smooth reset.
* Shine effects: glare, metallic (silver and gold) and holographic, with a
  GLSL fragment shader and a gradient fallback.
* `TiltShine` for shine masked to part of a card.
* `TiltParallax` for depth layers, and `TiltScope` to read the tilt.
* `TiltShineController`: programmatic rotation, freeze, and PNG export of
  the card in perspective.
* `TiltCard`: a simple shortcut with plain values.
* Respects the platform reduce-motion setting
  (`TiltConfig.respectReducedMotion`).
* Swipe to spin (`SpinConfig`) with momentum and snapping to faces, an
  optional `back` face, and `spinTo` / `spinBy` / `flip` / `showFront` /
  `showBack` on the controller.
