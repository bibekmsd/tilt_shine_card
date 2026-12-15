import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// Which axes a card is allowed to rotate around.
enum TiltAxis {
  /// Rotate around both the horizontal and vertical axis.
  both,

  /// Only react to horizontal pointer movement (rotation around the Y axis).
  horizontal,

  /// Only react to vertical pointer movement (rotation around the X axis).
  vertical,
}

/// Describes how a [TiltShineCard] reacts to input and how it moves.
@immutable
class TiltConfig {
  /// Creates a tilt configuration.
  const TiltConfig({
    this.maxAngle = 20,
    this.perspective = 0.0015,
    this.enableTouch = true,
    this.enableMouse = true,
    this.resetOnRelease = true,
    this.axis = TiltAxis.both,
    this.invert = false,
    this.hoverScale = 1.02,
    this.followDuration = const Duration(milliseconds: 90),
    this.resetDuration = const Duration(milliseconds: 450),
    this.resetCurve = Curves.easeOutCubic,
    this.respectReducedMotion = true,
  }) : assert(maxAngle >= 0 && maxAngle <= 90),
       assert(perspective >= 0),
       assert(hoverScale > 0);

  /// Maximum rotation in degrees, reached when the pointer is at the edge.
  final double maxAngle;

  /// Strength of the perspective projection. `0` gives an orthographic look;
  /// larger values exaggerate depth. Values between `0.001` and `0.003` work
  /// well for card-sized widgets.
  final double perspective;

  /// Whether touch and stylus drags tilt the card.
  final bool enableTouch;

  /// Whether mouse hover and drags tilt the card.
  final bool enableMouse;

  /// Whether the card animates back to flat when the pointer leaves or lifts.
  final bool resetOnRelease;

  /// Restricts rotation to one axis.
  final TiltAxis axis;

  /// By default the side under the pointer lifts toward the viewer. Set to
  /// `true` to push it away instead.
  final bool invert;

  /// Scale applied while the card is being interacted with. `1.0` disables it.
  final double hoverScale;

  /// How quickly the card follows the pointer. Small values feel snappy,
  /// larger values feel heavy. [Duration.zero] follows the pointer exactly.
  final Duration followDuration;

  /// Duration of the animation back to flat after release.
  final Duration resetDuration;

  /// Curve of the animation back to flat after release.
  final Curve resetCurve;

  /// Whether to honour the platform's reduce-motion accessibility setting
  /// (`MediaQuery.disableAnimations`). When it is on, the card no longer
  /// tilts on hover or touch, and swipes spin it without momentum.
  /// Programmatic changes through the controller still animate.
  final bool respectReducedMotion;

  /// [maxAngle] in radians.
  double get maxAngleRadians => maxAngle * 0.017453292519943295;

  /// Returns a copy with the given fields replaced.
  TiltConfig copyWith({
    double? maxAngle,
    double? perspective,
    bool? enableTouch,
    bool? enableMouse,
    bool? resetOnRelease,
    TiltAxis? axis,
    bool? invert,
    double? hoverScale,
    Duration? followDuration,
    Duration? resetDuration,
    Curve? resetCurve,
    bool? respectReducedMotion,
  }) {
    return TiltConfig(
      maxAngle: maxAngle ?? this.maxAngle,
      perspective: perspective ?? this.perspective,
      enableTouch: enableTouch ?? this.enableTouch,
      enableMouse: enableMouse ?? this.enableMouse,
      resetOnRelease: resetOnRelease ?? this.resetOnRelease,
      axis: axis ?? this.axis,
      invert: invert ?? this.invert,
      hoverScale: hoverScale ?? this.hoverScale,
      followDuration: followDuration ?? this.followDuration,
      resetDuration: resetDuration ?? this.resetDuration,
      resetCurve: resetCurve ?? this.resetCurve,
      respectReducedMotion: respectReducedMotion ?? this.respectReducedMotion,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TiltConfig &&
      other.maxAngle == maxAngle &&
      other.perspective == perspective &&
      other.enableTouch == enableTouch &&
      other.enableMouse == enableMouse &&
      other.resetOnRelease == resetOnRelease &&
      other.axis == axis &&
      other.invert == invert &&
      other.hoverScale == hoverScale &&
      other.followDuration == followDuration &&
      other.resetDuration == resetDuration &&
      other.resetCurve == resetCurve &&
      other.respectReducedMotion == respectReducedMotion;

  @override
  int get hashCode => Object.hash(
    maxAngle,
    perspective,
    enableTouch,
    enableMouse,
    resetOnRelease,
    axis,
    invert,
    hoverScale,
    followDuration,
    resetDuration,
    resetCurve,
    respectReducedMotion,
  );
}
