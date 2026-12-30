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
