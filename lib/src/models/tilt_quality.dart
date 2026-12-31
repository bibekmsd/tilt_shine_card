/// How much work a card may do to draw its shine.
enum TiltQuality {
  /// Every shine layer, with fragment shaders. The default.
  high,

  /// Fragment shaders, but at most the first two layers of
  /// `ShineConfig.layered`.
  medium,

  /// Gradients instead of fragment shaders, and only the first layer.
  low,

  /// Starts at [high] and steps down to [medium] and [low] while the app
  /// misses its frame budget on the raster thread, then back up once there
  /// is room to spare. All adaptive cards share one measurement and level,
  /// which starts over when the last of them is gone.
  adaptive,
}
