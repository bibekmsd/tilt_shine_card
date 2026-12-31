import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// What a [TiltAnimation] adds to a card at one moment. It is applied on top
/// of the tilt and spin from input and the controller.
@immutable
class TiltPose {
  /// Creates a pose. Without arguments, the card is at rest.
  const TiltPose({
    this.tilt = Offset.zero,
    this.spin = 0,
    this.spinX = 0,
    this.scale = 1,
    this.offset = Offset.zero,
    this.light = Offset.zero,
    this.glow = 0,
    this.opacity = 1,
    this.sparkle = 0,
  });

  /// A card at rest.
  static const TiltPose rest = TiltPose();

  /// Tilt, each axis from -1 to 1.
  final Offset tilt;

  /// Spin around the vertical axis, in degrees.
  final double spin;

  /// Spin around the horizontal axis, in degrees.
  final double spinX;

  /// Scale of the card.
  final double scale;

  /// Movement of the card on the screen, in logical pixels.
  final Offset offset;

  /// Movement of the light without the card, each axis from -1 to 1.
  final Offset light;

  /// From 0 to 1, how visible a shine is that otherwise shows only while
  /// the card is touched ([ShineConfig.alwaysVisible] is false).
  final double glow;

  /// Opacity of the card, from 0 to 1.
  final double opacity;

  /// Progress of a burst of sparkles around the card, from 0 to 1. Nothing
  /// is drawn at either end.
  final double sparkle;

  /// This pose and [other] at once.
  ///
  /// Angles, offsets and movements of the light add up, scales and opacities
  /// multiply, and the stronger [glow] wins. Of two bursts of sparkles, the
  /// one further along shows, not counting one that has ended.
  TiltPose combine(TiltPose other) => TiltPose(
    tilt: tilt + other.tilt,
    spin: spin + other.spin,
    spinX: spinX + other.spinX,
    scale: scale * other.scale,
    offset: offset + other.offset,
    light: light + other.light,
    glow: math.max(glow, other.glow),
    opacity: opacity * other.opacity,
    sparkle: sparkle >= 1
        ? other.sparkle
        : other.sparkle >= 1
        ? sparkle
        : math.max(sparkle, other.sparkle),
  );

  /// This pose with everything but its spins, opacity and sparkles brought
  /// closer to rest.
  TiltPose _faded(double weight) => weight >= 1
      ? this
      : TiltPose(
          tilt: tilt * weight,
          spin: spin,
          spinX: spinX,
          scale: 1 + (scale - 1) * weight,
          offset: offset * weight,
          light: light * weight,
          glow: glow * weight,
          opacity: opacity,
          sparkle: sparkle,
        );

  @override
  bool operator ==(Object other) =>
      other is TiltPose &&
      other.tilt == tilt &&
      other.spin == spin &&
      other.spinX == spinX &&
      other.scale == scale &&
      other.offset == offset &&
      other.light == light &&
      other.glow == glow &&
      other.opacity == opacity &&
      other.sparkle == sparkle;

  @override
  int get hashCode => Object.hash(
    tilt,
    spin,
    spinX,
    scale,
    offset,
    light,
    glow,
    opacity,
    sparkle,
  );
}

/// A movement a card performs by itself.
///
/// ```dart
/// TiltShineCard(
///   animation: const TiltAnimation.orbit(duration: Duration(seconds: 5)),
///   child: MyCustomCard(),
/// )
/// ```
///
/// Looping animations ([orbit], [float], [sway], [breathe], [showcase],
/// [shineSweep]) pause while the user interacts with the card and fade back
/// in afterwards. [reveal] and [celebrate] run once; start them at any time
/// with `TiltShineController.play`.
///
/// Animations do not run while the platform's reduce-motion setting is on
/// (unless [TiltConfig.respectReducedMotion] is false) or the card is
/// frozen.
///
/// [sequence] and [parallel] put animations together, for example a [reveal]
/// followed by a loop:
///
/// ```dart
/// animation: const TiltAnimation.sequence([
///   TiltAnimation.reveal(),
///   TiltAnimation.parallel([
///     TiltAnimation.float(),
///     TiltAnimation.shineSweep(),
///   ]),
/// ])
/// ```
///
/// For your own, extend this class and implement [poseAt].
@immutable
abstract class TiltAnimation {
  /// Const constructor for subclasses.
  const TiltAnimation({
    required this.duration,
    this.repeat = true,
    this.pauseOnInteraction = true,
    this.delay = Duration.zero,
  });

  /// Tilts the card in a circle, so its light travels around it.
  const factory TiltAnimation.orbit({
    Duration duration,
    double amount,
    bool repeat,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Orbit;

  /// Floats the card gently up and down by [distance] logical pixels.
  const factory TiltAnimation.float({
    Duration duration,
    double distance,
    bool repeat,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Float;

  /// Rocks the card from side to side.
  const factory TiltAnimation.sway({
    Duration duration,
    double amount,
    bool repeat,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Sway;

  /// Grows and shrinks the card slightly; [amount] `0.04` is 4 %.
  const factory TiltAnimation.breathe({
    Duration duration,
    double amount,
    bool repeat,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Breathe;

  /// Turns the card all the way round, resting on each face.
  const factory TiltAnimation.showcase({
    Duration duration,
    bool repeat,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Showcase;

  /// Moves the light across the card without moving the card, then waits
  /// before the next sweep.
  const factory TiltAnimation.shineSweep({
    Duration duration,
    bool repeat,
    bool pauseOnInteraction,
    Duration delay,
  }) = _ShineSweep;

  /// Brings the card in: it fades and grows in while spinning to its front,
  /// then sparkles. Runs once. The card is invisible until it starts.
  const factory TiltAnimation.reveal({
    Duration duration,
    double turns,
    bool sparkles,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Reveal;

  /// A quick spin with a burst of sparkles. Runs once.
  const factory TiltAnimation.celebrate({
    Duration duration,
    double turns,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Celebrate;

  /// Runs [children] one after the other.
  ///
  /// If the last one loops, the sequence stays with it: the ones before are
  /// an introduction that plays once and does not come back after the user
  /// has touched the card. Looping children elsewhere run once each, and
  /// fade in and out so that nothing jumps.
  ///
  /// With [repeat], the whole sequence starts over at its end, and the last
  /// child runs once like the others.
  ///
  /// Each child waits for its own [TiltAnimation.delay] when its turn comes.
  /// While [pauseOnInteraction] is true, the child that is running decides
  /// whether touching the card stops the sequence, so a [reveal] in it runs
  /// to its end; false keeps the whole sequence going.
  const factory TiltAnimation.sequence(
    List<TiltAnimation> children, {
    bool repeat,
    bool pauseOnInteraction,
    Duration delay,
  }) = _Sequence;

  /// Runs [children] at the same time, and combines their poses as
  /// [TiltPose.combine] does.
  ///
  /// Looping children keep their own [duration] each, so they drift apart
  /// and none jumps when another starts over. If no child loops, it ends
  /// with the longest one.
  ///
  /// Each child starts after its own [TiltAnimation.delay]. While
  /// [pauseOnInteraction] is true, touching the card stops the animation
  /// unless a child is running that does not allow it; false keeps it going.
  const factory TiltAnimation.parallel(
    List<TiltAnimation> children, {
    bool pauseOnInteraction,
    Duration delay,
  }) = _Parallel;

  /// The card at rest for [duration], as a gap in a [sequence].
  const factory TiltAnimation.pause(Duration duration) = _Pause;

  /// How long one run takes. For a [sequence] or [parallel] with looping
  /// children, how long it takes until each has run once.
  final Duration duration;

  /// Whether to start over at the end. The pose at 1 should then equal the
  /// pose at 0; whole turns of spin count as equal.
  ///
  /// An animation that does not repeat should end at [TiltPose.rest].
  ///
  /// True for a [sequence] or [parallel] that goes on for ever.
  final bool repeat;

  /// Whether touching, hovering or swiping the card stops the animation. A
  /// repeating one fades back in when the card is let go.
  final bool pauseOnInteraction;

  /// How long to wait before the first run.
  final Duration delay;

  /// The pose at [t], from 0 to 1.
  TiltPose poseAt(double t);

  /// The pose at a time [elapsed] after the [delay]. This is what cards use.
  ///
  /// By default it goes through [poseAt] once every [duration] if the
  /// animation repeats, and otherwise stays at its end. With [once], it does
  /// not start over even if it repeats: `TiltShineController.play` passes
  /// that. Override it for a movement that is not one repeated run.
  TiltPose poseAfter(Duration elapsed, {bool once = false}) {
    if (duration <= Duration.zero) return poseAt(1);
    var t = math.max(0.0, elapsed.inMicroseconds / duration.inMicroseconds);
    if (t > 1) t = repeat && !once ? t % 1 : 1;
    return poseAt(t);
  }

  /// How much of the start is not repeated. When the card resumes an
  /// animation, after an interaction for example, it starts from here.
  ///
  /// Only a [sequence] or [parallel] has such an introduction by default.
  Duration get introDuration => Duration.zero;

  /// Whether an interaction stops the animation at the time [elapsed]. By
  /// default, [pauseOnInteraction].
  bool pausesAt(Duration elapsed, {bool once = false}) => pauseOnInteraction;

  /// Values besides the fields above that make two animations of the same
  /// class different. Override it if your subclass has fields: a card
  /// restarts its animation when it is given a different one.
  @protected
  List<Object?> get props => const [];

  @override
  bool operator ==(Object other) =>
      other is TiltAnimation &&
      other.runtimeType == runtimeType &&
      other.duration == duration &&
      other.repeat == repeat &&
      other.pauseOnInteraction == pauseOnInteraction &&
      other.delay == delay &&
      listEquals(other.props, props);

  @override
  int get hashCode => Object.hash(
    runtimeType,
    duration,
    repeat,
    pauseOnInteraction,
    delay,
    Object.hashAll(props),
  );
}

double _wave(double t) => math.sin(2 * math.pi * t);

/// Eased progress of [t] through [from]..[to].
double _span(double t, double from, double to, [Curve curve = Curves.linear]) =>
    curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

class _Orbit extends TiltAnimation {
  const _Orbit({
    super.duration = const Duration(seconds: 6),
    this.amount = 0.6,
    super.repeat,
    super.pauseOnInteraction,
    super.delay,
  });

  final double amount;

  @override
  TiltPose poseAt(double t) {
    // A single run starts and ends flat; a loop stays on the circle.
    final r = repeat ? amount : amount * math.sin(math.pi * t);
    final a = 2 * math.pi * t;
    return TiltPose(tilt: Offset(math.cos(a), math.sin(a)) * r, glow: r);
  }

  @override
  List<Object?> get props => [amount];
}

class _Float extends TiltAnimation {
  const _Float({
    super.duration = const Duration(seconds: 4),
    this.distance = 10,
    super.repeat,
    super.pauseOnInteraction,
    super.delay,
  });

  final double distance;

  @override
  TiltPose poseAt(double t) => TiltPose(
    offset: Offset(0, -_wave(t) * distance),
    tilt: Offset(0, _wave(t) * 0.12),
  );

  @override
  List<Object?> get props => [distance];
}

class _Sway extends TiltAnimation {
  const _Sway({
    super.duration = const Duration(seconds: 4),
    this.amount = 0.6,
    super.repeat,
    super.pauseOnInteraction,
    super.delay,
  });

  final double amount;

  @override
  TiltPose poseAt(double t) => TiltPose(tilt: Offset(_wave(t) * amount, 0));

  @override
  List<Object?> get props => [amount];
}

class _Breathe extends TiltAnimation {
  const _Breathe({
    super.duration = const Duration(milliseconds: 3500),
    this.amount = 0.04,
    super.repeat,
    super.pauseOnInteraction,
    super.delay,
  });

  final double amount;

  @override
  TiltPose poseAt(double t) =>
      TiltPose(scale: 1 + amount * (1 - math.cos(2 * math.pi * t)) / 2);

  @override
  List<Object?> get props => [amount];
}

class _Showcase extends TiltAnimation {
  const _Showcase({
    super.duration = const Duration(seconds: 7),
    super.repeat,
    super.pauseOnInteraction,
    super.delay,
  });

  @override
  TiltPose poseAt(double t) => TiltPose(
    spin:
        180 *
        (_span(t, 0.12, 0.45, Curves.easeInOutCubic) +
            _span(t, 0.62, 0.95, Curves.easeInOutCubic)),
  );
}

class _ShineSweep extends TiltAnimation {
  const _ShineSweep({
    super.duration = const Duration(milliseconds: 3200),
    super.repeat,
    super.pauseOnInteraction,
    super.delay,
  });

  @override
  TiltPose poseAt(double t) {
    // One sweep in the first two thirds, starting and ending where the
    // light rests, so nothing jumps.
    final u = _span(t, 0, 0.68, Curves.easeInOut);
    return TiltPose(
      light: Offset(-_wave(u), -_wave(u) * 0.4),
      glow: math.sin(math.pi * u),
    );
  }
}

class _Reveal extends TiltAnimation {
  const _Reveal({
    super.duration = const Duration(milliseconds: 1600),
    this.turns = 1,
    this.sparkles = true,
    super.pauseOnInteraction = false,
    super.delay,
  }) : super(repeat: false);

  final double turns;
  final bool sparkles;

  @override
  TiltPose poseAt(double t) {
    final spin = _span(t, 0, 0.7, Curves.easeOutCubic);
    return TiltPose(
      opacity: _span(t, 0, 0.18),
      scale: 0.55 + 0.45 * _span(t, 0, 0.65, Curves.easeOutBack),
      offset: Offset(0, 40 * (1 - _span(t, 0, 0.6, Curves.easeOutCubic))),
      spin: -360 * turns * (1 - spin),
      glow: 1 - _span(t, 0.75, 1),
      sparkle: sparkles ? _span(t, 0.45, 1) : 0,
    );
  }

  @override
  List<Object?> get props => [turns, sparkles];
}

class _Celebrate extends TiltAnimation {
  const _Celebrate({
    super.duration = const Duration(milliseconds: 1500),
    this.turns = 1,
    super.pauseOnInteraction,
    super.delay,
  }) : super(repeat: false);

  final double turns;

  @override
  TiltPose poseAt(double t) => TiltPose(
    spin: 360 * turns * _span(t, 0, 0.75, Curves.easeInOutCubic),
    scale: 1 + 0.08 * math.sin(math.pi * _span(t, 0, 0.8)),
    glow: math.sin(math.pi * t),
    sparkle: _span(t, 0.15, 1),
  );

  @override
  List<Object?> get props => [turns];
}

class _Pause extends TiltAnimation {
  const _Pause(Duration duration) : super(duration: duration, repeat: false);

  @override
  TiltPose poseAt(double t) => TiltPose.rest;
}

/// Whether [animation] fades its looping parts in by itself, so the card
/// need not. Not exported.
bool fadesItselfIn(TiltAnimation animation) => animation is _Composition;

/// An animation made of others. Its fields other than the delay follow from
/// [children].
abstract class _Composition extends TiltAnimation {
  const _Composition(
    this.children, {
    required super.pauseOnInteraction,
    required super.delay,
  }) : super(duration: Duration.zero);

  final List<TiltAnimation> children;

  @override
  Duration get duration;

  @override
  bool get repeat;

  @override
  TiltPose poseAt(double t) => poseAfter(duration * t, once: true);

  static const Duration _fade = Duration(milliseconds: 700);

  /// The length of one run of [child], with its delay.
  static Duration lengthOf(TiltAnimation child) => child.delay + child.duration;

  /// The pose of [child] at the time [elapsed] since its turn came, before
  /// its delay.
  ///
  /// A looping child may be anywhere at its start, so it fades in, and out
  /// again if it runs only once. Compositions do that for their children.
  static TiltPose poseOf(
    TiltAnimation child,
    Duration elapsed, {
    required bool once,
  }) {
    final time = elapsed - child.delay;
    final pose = child.poseAfter(time, once: once);
    if (!child.repeat || child is _Composition) return pose;
    final length = child.duration.inMicroseconds;
    if (length <= 0) return pose;
    final fade = math.min(_fade.inMicroseconds, length / 3);
    final now = time.inMicroseconds;
    final left = once ? math.min(now, length - now) : now;
    return pose._faded(
      Curves.easeInOut.transform((left / fade).clamp(0.0, 1.0)),
    );
  }

  @override
  List<Object?> get props => children;
}

class _Sequence extends _Composition {
  const _Sequence(
    super.children, {
    bool repeat = false,
    super.pauseOnInteraction = true,
    super.delay = Duration.zero,
  }) : _loops = repeat;

  /// Whether the whole sequence starts over, not only its last child.
  final bool _loops;

  @override
  Duration get duration => children.fold(
    Duration.zero,
    (sum, child) => sum + _Composition.lengthOf(child),
  );

  @override
  bool get repeat => _loops
      ? duration > Duration.zero
      : children.isNotEmpty && children.last.repeat;

  @override
  Duration get introDuration {
    if (_loops || !repeat) return Duration.zero;
    final last = children.last;
    return duration - last.duration + last.introDuration;
  }

  /// The child whose turn it is at [elapsed], the time since its turn came,
  /// and whether it runs only once.
  (TiltAnimation, Duration, bool) _childAt(
    Duration elapsed, {
    required bool once,
  }) {
    var time = elapsed;
    if (_loops && !once && time > Duration.zero) {
      final length = duration.inMicroseconds;
      if (length > 0) {
        time = Duration(microseconds: time.inMicroseconds % length);
      }
    }
    for (var i = 0; i < children.length - 1; i++) {
      final length = _Composition.lengthOf(children[i]);
      if (time < length) return (children[i], time, true);
      time -= length;
    }
    return (children.last, time, once || _loops);
  }

  @override
  TiltPose poseAfter(Duration elapsed, {bool once = false}) {
    if (children.isEmpty) return TiltPose.rest;
    final (child, time, childOnce) = _childAt(elapsed, once: once);
    return _Composition.poseOf(child, time, once: childOnce);
  }

  @override
  bool pausesAt(Duration elapsed, {bool once = false}) {
    if (!pauseOnInteraction || children.isEmpty) return pauseOnInteraction;
    final (child, time, childOnce) = _childAt(elapsed, once: once);
    return child.pausesAt(time - child.delay, once: childOnce);
  }

  @override
  List<Object?> get props => [_loops, ...children];
}

class _Parallel extends _Composition {
  const _Parallel(
    super.children, {
    super.pauseOnInteraction = true,
    super.delay = Duration.zero,
  });

  @override
  Duration get duration => children.fold(Duration.zero, (longest, child) {
    final length = _Composition.lengthOf(child);
    return length > longest ? length : longest;
  });

  @override
  bool get repeat => children.any((child) => child.repeat);

  @override
  Duration get introDuration {
    var intro = Duration.zero;
    if (!repeat) return intro;
    for (final child in children) {
      final end = !child.repeat
          ? _Composition.lengthOf(child)
          : child.introDuration > Duration.zero
          ? child.delay + child.introDuration
          : Duration.zero;
      if (end > intro) intro = end;
    }
    return intro;
  }

  @override
  TiltPose poseAfter(Duration elapsed, {bool once = false}) => children.fold(
    TiltPose.rest,
    (pose, child) =>
        pose.combine(_Composition.poseOf(child, elapsed, once: once)),
  );

  @override
  bool pausesAt(Duration elapsed, {bool once = false}) =>
      pauseOnInteraction &&
      children.every((child) {
        final running =
            (child.repeat && !once) || elapsed < _Composition.lengthOf(child);
        return !running || child.pausesAt(elapsed - child.delay, once: once);
      });
}
