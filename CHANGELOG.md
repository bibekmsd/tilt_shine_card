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
