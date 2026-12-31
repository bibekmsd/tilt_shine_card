import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../models/light_config.dart';
import '../models/tilt_quality.dart';
import '../utils/tilt_math.dart';

/// A snapshot of a card's tilt, handed to effects and descendants.
///
/// [scale], [offset], [opacity] and [sparkle] say what a `TiltAnimation`
/// does to the card as a whole. They change neither how the card is turned
/// nor how light falls on it, so when only they change, effects are not
/// painted again and [TiltScope.of] does not rebuild its users unless asked.
@immutable
class TiltFrame {
  /// Creates a tilt snapshot.
  const TiltFrame({
    this.tilt = Offset.zero,
    this.presence = 0,
    this.maxAngle = 0,
    this.spin = 0,
    this.spinX = 0,
    this.lighting,
    this.lightOffset = Offset.zero,
    this.scale = 1,
    this.offset = Offset.zero,
    this.opacity = 1,
    this.sparkle = 0,
  });

  /// A flat card that is not being interacted with.
  static const TiltFrame zero = TiltFrame();

  /// Current tilt. Each component ranges from -1 to 1; `(1, 0)` means the
  /// pointer is at the right edge.
  final Offset tilt;

  /// How "active" the card is, from 0 (idle) to 1 (pointer on the card).
  /// Animates smoothly in and out.
  final double presence;

  /// The card's maximum angle in degrees.
  final double maxAngle;

  /// How far the card has been spun around its vertical axis, in degrees.
  /// Not wrapped: two full turns is 720.
  final double spin;

  /// How far the card has been spun around its horizontal axis, in degrees.
  /// Not wrapped.
  final double spinX;

  /// The card's light, or `null` for the default one.
  final LightConfig? lighting;

  /// How far an animation has moved the light, on the scale of [light].
  final Offset lightOffset;

  /// How much an animation enlarges the card. Does not count
  /// [TiltConfig.hoverScale], which follows the [presence].
  final double scale;

  /// How far an animation has moved the card on the screen, in logical
  /// pixels.
  final Offset offset;

  /// The opacity an animation gives the card, from 0 to 1.
  final double opacity;

  /// Progress of an animation's burst of sparkles, from 0 to 1. Nothing is
  /// drawn at either end.
  final double sparkle;

  /// Whether the back face is currently facing the viewer, counting both the
  /// spin and the [tilt].
  bool get showsBack =>
      spinX == 0 ? TiltMath.showsBack(spin + angleY) : facing < -1e-9;

  /// How directly the front faces the viewer: 1 straight on, 0 edge-on,
  /// negative when the back shows.
  double get facing =>
      TiltMath.facing(angleX: angleX, angleY: angleY, spin: spin, spinX: spinX);

  /// Where light hits the card, combining [tilt] with the spin, so
  /// reflections sweep across the surface as the card turns, and with the
  /// position of the card's [lighting]. Each component ranges from -1 to 1.
  Offset get light {
    final lighting = this.lighting;
    if (lighting == null && lightOffset == Offset.zero) return turn;
    return TiltMath.clampTilt(
      turn * (lighting?.followTilt ?? 1) +
          (lighting?.position ?? Offset.zero) +
          lightOffset,
    );
  }

  /// The part of [light] that comes from the card being turned. Zero for a
  /// flat card, wherever its light is.
  Offset get turn {
    if (spin == 0 && spinX == 0) return tilt;
    const rad = math.pi / 180;
    return Offset(
      (tilt.dx + math.sin(spin * rad)).clamp(-1.0, 1.0),
      spinX == 0 ? tilt.dy : (tilt.dy - math.sin(spinX * rad)).clamp(-1.0, 1.0),
    );
  }

  /// How far the card is from flat, from 0 to 1.
  double get strength => TiltMath.strength(tilt);

  /// Rotation around the horizontal axis, in degrees.
  double get angleX => -tilt.dy * maxAngle;

  /// Rotation around the vertical axis, in degrees.
  double get angleY => tilt.dx * maxAngle;

  @override
  bool operator ==(Object other) =>
      other is TiltFrame &&
      sameSurface(this, other) &&
      other.scale == scale &&
      other.offset == offset &&
      other.opacity == opacity &&
      other.sparkle == sparkle;

  @override
  int get hashCode => Object.hash(
    tilt,
    presence,
    maxAngle,
    spin,
    spinX,
    lighting,
    lightOffset,
    scale,
    offset,
    opacity,
    sparkle,
  );

  @override
  String toString() =>
      'TiltFrame(tilt: $tilt, presence: ${presence.toStringAsFixed(2)}, '
      'spin: ${spin.toStringAsFixed(1)}'
      '${spinX == 0 ? '' : ', spinX: ${spinX.toStringAsFixed(1)}'})';
}

/// Whether the surface of a card looks the same in [a] and [b]: turned and
/// lit alike, even if an animation has moved, scaled or faded the card.
///
/// Not exported.
bool sameSurface(TiltFrame a, TiltFrame b) =>
    a.tilt == b.tilt &&
    a.presence == b.presence &&
    a.maxAngle == b.maxAngle &&
    a.spin == b.spin &&
    a.spinX == b.spinX &&
    a.lighting == b.lighting &&
    a.lightOffset == b.lightOffset;

/// Exposes the enclosing card's [TiltFrame] to its descendants.
///
/// [TiltShineCard] inserts one of these above its child. Widgets such as
/// [TiltParallax] and [TiltShine] read it, and your own widgets can too:
///
/// ```dart
/// final frame = TiltScope.of(context);
/// ```
class TiltScope extends InheritedModel<bool> {
  /// Creates a scope. Usually created by [TiltShineCard] for you.
  const TiltScope({super.key, required this.frame, required super.child});

  /// The current tilt.
  final TiltFrame frame;

  /// The nearest card's tilt, or [TiltFrame.zero] if there is none.
  /// Registers [context] to rebuild when the tilt changes.
  ///
  /// Set [pose] if you use [TiltFrame.scale], [TiltFrame.offset],
  /// [TiltFrame.opacity] or [TiltFrame.sparkle], to also rebuild when an
  /// animation changes only those. Without it they may be out of date.
  static TiltFrame of(BuildContext context, {bool pose = false}) =>
      maybeOf(context, pose: pose) ?? TiltFrame.zero;

  /// The nearest card's tilt, or `null` if there is none. See [of].
  static TiltFrame? maybeOf(BuildContext context, {bool pose = false}) =>
      InheritedModel.inheritFrom<TiltScope>(context, aspect: pose)?.frame;

  @override
  bool updateShouldNotify(TiltScope oldWidget) => oldWidget.frame != frame;

  // The aspects are the values of `pose` that dependents asked for.
  @override
  bool updateShouldNotifyDependent(
    TiltScope oldWidget,
    Set<bool> dependencies,
  ) => dependencies.contains(true) || !sameSurface(oldWidget.frame, frame);
}

/// The quality that the enclosing card draws its shine with: never
/// [TiltQuality.adaptive], but what that comes down to at the moment.
///
/// Separate from [TiltScope], so that reading it does not depend on the
/// tilt. Not exported.
class TiltQualityScope extends InheritedWidget {
  /// Creates a scope.
  const TiltQualityScope({
    super.key,
    required this.quality,
    required super.child,
  });

  /// The quality in use.
  final TiltQuality quality;

  /// The quality of the nearest card, or [TiltQuality.high] without one.
  static TiltQuality of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TiltQualityScope>()?.quality ??
      TiltQuality.high;

  @override
  bool updateShouldNotify(TiltQualityScope oldWidget) =>
      oldWidget.quality != quality;
}
