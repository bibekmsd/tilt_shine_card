## Unreleased

* **Breaking:** `TiltShineController.attach`, `detach` and
  `handleHostChanged` are no longer public. They were only meant for the
  card.
* **Breaking:** new `ShineType.custom` value; exhaustive `switch`es over
  `ShineType` need a case for it.
* **Breaking:** `setTilt` and `setAngles` now follow the card's
  `TiltConfig.axis`, as touch input does.
* Three new shader effects: `ShineConfig.cosmos()` (nebula with
  starbursts), `ShineConfig.galaxy()` (holographic sweep under dense
  glitter) and `ShineConfig.etched()` (etched metal with diffraction), as
  `ShineType.cosmos`, `galaxy` and `etched`. They are procedural, with no
  textures, and each has a gradient fallback. The effects are
  `CosmosEffect`, `GalaxyEffect` and `EtchedEffect`.
* **Breaking:** new `ShineType` values `cosmos`, `galaxy` and `etched`.
* `ShineConfig.custom(factory)` paints your own `ShineEffect`. Each card
  creates and disposes its own instance. `ShineEffect.forConfig` added.
* `TiltSource`: pass `source: TiltSource.sensor` to `setTilt` or
  `setAngles` for sensor input, which then follows `TiltConfig.invert`,
  `respectReducedMotion` and freezing like touch does.
* `setAngles` before a card attaches is now stored and applied on attach,
  like `setTilt`.
* `ShineConfig.copyWith(clearColors:, clearBlendMode:)` resets those fields
  to `null`.
* Changing a card's `controller` now applies the new controller's tilt,
  spin and frozen state. Attaching no longer notifies listeners.
* Captures wait for a pending frame instead of returning a stale image in
  release builds, and throw a `StateError` if the card cannot be painted.
* The card's front keeps the same position in the tree when `back` is added
  or removed.

## 0.1.1

* Clearer package description, topics and README, with links to the
  companion packages on pub.dev.
* New screenshots: gold metallic tilt, parallax tilt and a two-sided spin.
* No API changes.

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
