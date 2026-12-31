import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controllers/tilt_controller.dart';
import '../models/bend_config.dart';
import '../models/card_events.dart';
import '../models/card_snapshot.dart';
import '../models/edge_config.dart';
import '../models/keyboard_rotation.dart';
import '../models/light_config.dart';
import '../models/refraction_config.dart';
import '../models/shadow_config.dart';
import '../models/shine_config.dart';
import '../models/spin_config.dart';
import '../models/tilt_animation.dart';
import '../models/tilt_config.dart';
import '../models/tilt_quality.dart';
import '../utils/adaptive_quality.dart';
import '../utils/card_capture.dart';
import '../utils/tilt_math.dart';
import 'card_edge.dart';
import 'shine_layer.dart';
import 'sparkles.dart';
import 'tilt_bend.dart';
import 'tilt_refraction.dart';
import 'tilt_scope.dart';
import 'tilt_shine_group.dart';

/// Turns any widget into an interactive 3D card that tilts toward the
/// pointer or finger and reflects light.
///
/// The card sizes itself to [child]. Give it a size with a [SizedBox] or
/// [AspectRatio] if the child has none.
///
/// ```dart
/// TiltShineCard(
///   tilt: const TiltConfig(maxAngle: 20),
///   shine: const ShineConfig.holographic(intensity: 0.6),
///   child: MyCustomCard(),
/// )
/// ```
///
/// Descendants can read the tilt with [TiltScope.of], or use [TiltParallax]
/// and [TiltShine] for depth layers and shine on selected parts.
///
/// Give it a [spin] configuration to let users swipe sideways to spin the
/// card around, and a [back] to show on the other side:
///
/// ```dart
/// TiltShineCard(
///   spin: const SpinConfig(),
///   back: MyCardBack(),
///   child: MyCustomCard(),
/// )
/// ```
///
/// Give it an [edge] to make it thick, with a solid side that shows as it
/// tilts and spins:
///
/// ```dart
/// TiltShineCard(
///   edge: const EdgeConfig(thickness: 8),
///   child: MyCustomCard(),
/// )
/// ```
///
/// Give it an [animation] to let it move by itself while nobody touches it:
///
/// ```dart
/// TiltShineCard(
///   animation: const TiltAnimation.orbit(),
///   child: MyCustomCard(),
/// )
/// ```
///
/// With a [back], assistive technologies get a "Flip card" action (see
/// [flipActionLabel]). Set [focusable] to let keyboard users focus the card
/// and flip it with Enter or Space, and [keyboardRotation] to let them turn
/// it with the arrow keys.
class TiltShineCard extends StatefulWidget {
  /// Creates an interactive card.
  const TiltShineCard({
    super.key,
    required this.child,
    this.controller,
    this.tilt = const TiltConfig(),
    this.shine = const ShineConfig(),
    this.shadow,
    this.edge,
    this.bend,
    this.refraction,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.clipBehavior = Clip.antiAlias,
    this.spin,
    this.back,
    this.semanticLabel,
    this.flipActionLabel = 'Flip card',
    this.focusable = false,
    this.focusNode,
    this.autofocus = false,
    this.keyboardRotation,
    this.backShine,
    this.light,
    this.shape,
    this.animation,
    this.haptics,
    this.quality = TiltQuality.high,
    this.onTiltStart,
    this.onTiltUpdate,
    this.onTiltEnd,
    this.onSpinStart,
    this.onSpinEnd,
    this.onFlip,
    this.onSettle,
    this.onAnimationEnd,
  });

  /// The card's content. Any widget works.
  final Widget child;

  /// Optional controller for programmatic rotation, freezing and export.
  final TiltShineController? controller;

  /// How the card reacts to input and moves.
  final TiltConfig tilt;

  /// The light effect over the whole card. Use [ShineConfig.none] to disable
  /// it, for example when only parts of the card shine via [TiltShine].
  final ShineConfig shine;

  /// Optional drop shadow that moves with the tilt.
  final ShadowConfig? shadow;

  /// Optional thickness: a solid edge between the front and back faces,
  /// seen as the card tilts and spins. `null` keeps the card flat.
  ///
  /// The edge follows [borderRadius]. The faces sit half the thickness in
  /// front of and behind the card's plane.
  final EdgeConfig? edge;

  /// Lets the card curl like paper or a playing card, by a fixed amount, as
  /// it tilts, or from an animation of your own. `null` keeps it rigid, and
  /// so does an [edge].
  final BendConfig? bend;

  /// Makes the card a plate of glass that bends what is behind it, under a
  /// [child] with a transparent or translucent background. The [shine] and
  /// everything else is drawn on the glass as usual. `null` leaves the
  /// background alone.
  final RefractionConfig? refraction;

  /// Corner radius used to clip the child, the shine and the shadow, and the
  /// shape of the [edge].
  final BorderRadiusGeometry borderRadius;

  /// How to clip the child to [borderRadius]. [Clip.none] disables clipping;
  /// the shine is then painted over the child's full rectangle.
  final Clip clipBehavior;

  /// Enables swiping sideways to spin the card around its vertical axis.
  /// `null` disables swiping; [TiltShineController.spinTo] and
  /// [TiltShineController.flip] still work.
  final SpinConfig? spin;

  /// The card's back face, shown when it is spun around. If `null`, the
  /// front is shown on both sides.
  final Widget? back;

  /// A description of the card for screen readers, read before the text of
  /// the visible face.
  ///
  /// The card is always one node in the semantics tree: text on the visible
  /// face is read as part of it, while widgets with their own semantics,
  /// such as buttons, stay separate. The hidden face is left out.
  final String? semanticLabel;

  /// The label of the custom accessibility action that flips the card,
  /// offered when [back] is set. Translate it for your app's languages.
  final String flipActionLabel;

  /// Whether the card can take keyboard focus. When it has focus it lifts
  /// as if hovered and, if [back] is set, Enter or Space flips it.
  ///
  /// Off by default, so cards do not become tab stops in layouts that do
  /// not expect them.
  final bool focusable;

  /// Optional focus node, used when [focusable] is true.
  final FocusNode? focusNode;

  /// Whether the card requests focus when first built, if [focusable].
  final bool autofocus;

  /// Lets the arrow keys tilt the card, or spin it if it has a [spin], while
  /// it has the focus. Needs [focusable]. See [KeyboardRotation] for the
  /// keys.
  ///
  /// Off by default, as focused cards then keep the arrow keys from moving
  /// the focus or scrolling a list.
  final KeyboardRotation? keyboardRotation;

  /// The light effect while the back of the card shows. `null` uses [shine]
  /// on both sides.
  final ShineConfig? backShine;

  /// The light on the card: its position, colour and strength, for the
  /// shine, the [shadow] and the [edge]. `null` keeps the default light.
  final LightConfig? light;

  /// The outline of the card, instead of a rectangle with [borderRadius]:
  /// it clips the child and shapes the [shadow] and the [edge].
  ///
  /// Any [ShapeBorder] works, such as [CircleBorder] or [StadiumBorder];
  /// see also [PolygonCardBorder] and [PathCardBorder]. Only the outline is
  /// used; the border itself is not painted.
  final ShapeBorder? shape;

  /// A movement the card performs by itself. See [TiltAnimation].
  final TiltAnimation? animation;

  /// Optional haptic feedback when the card flips and settles.
  final CardHaptics? haptics;

  /// How much work the card may do to draw its shine.
  final TiltQuality quality;

  /// Called when touch or the mouse starts to tilt the card.
  final VoidCallback? onTiltStart;

  /// Called when the card has moved, at most once per frame, for whatever
  /// reason: input, the controller, momentum or an [animation].
  final ValueChanged<TiltFrame>? onTiltUpdate;

  /// Called when the pointer that tilted the card lifts or leaves.
  final VoidCallback? onTiltEnd;

  /// Called when a swipe starts to spin the card.
  final VoidCallback? onSpinStart;

  /// Called when a swipe that spins the card ends. The card may still turn
  /// with momentum until [onSettle].
  final VoidCallback? onSpinEnd;

  /// Called with the side that now shows, each time the card turns past its
  /// edge, for whatever reason.
  final ValueChanged<CardSide>? onFlip;

  /// Called with the side that shows when the card has come to rest after a
  /// tilt, spin or flip by the user or an animated change by the controller.
  /// Not called for the [animation].
  final ValueChanged<CardSide>? onSettle;

  /// Called when an [animation] that does not repeat has run to its end.
  /// Not called for a [TiltAnimation.sequence] that ends in a loop.
  final VoidCallback? onAnimationEnd;

  @override
  State<TiltShineCard> createState() => _TiltShineCardState();
}

class _TiltShineCardState extends State<TiltShineCard>
    with TickerProviderStateMixin
    implements TiltControllerHost, TiltGroupMember {
  late final AnimationController _motion;
  late final AnimationController _springClock;
  late final AnimationController _presence;
  late final ValueNotifier<Offset> _tilt;
  late final AnimationController _spin;
  late final AnimationController _spinX;
  late final AnimationController _poseClock;
  late final AnimationController _poseFade;
  late final Listenable _repaint;

  late final ShineStack _shine = ShineStack(_onShineLoaded);
  late final ShineStack _backShine = ShineStack(_onShineLoaded);
  final ShapeOutlineCache _outlines = ShapeOutlineCache();
  bool _adaptive = false;

  final GlobalKey _captureKey = GlobalKey();
  final GlobalKey _childKey = GlobalKey();
  final GlobalKey _backKey = GlobalKey();

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  Curve _curve = Curves.linear;
  _TiltSpring? _spring;
  int? _activePointer;
  bool _hovering = false;
  // The spin that a swipe is turning.
  AnimationController? _dragged;
  // Set while the framework updates this state, when listeners must not be
  // told anything yet: they could not call `setState`.
  bool _updating = false;
  bool _focused = false;
  bool _notifyScheduled = false;

  // The animation that is running, or whose last pose is fading out.
  TiltAnimation? _animation;
  bool _animating = false;
  // Set while the animation was started with the controller's `play`.
  Completer<void>? _played;
  bool _fadesIn = false;
  // Whether everything but the animation's angles fades in, after a restored
  // snapshot has already brought the card to those.
  bool _easesIn = false;
  // Where a restored snapshot wants the widget's animation to start.
  double? _startProgress;
  // Set while a snapshot is being restored whose animation follows.
  Object? _restoring;
  // Where in the animation its clock is at 0: after the introduction, once
  // that has been shown, or where a restored snapshot was.
  Duration _poseStart = Duration.zero;
  bool _introShown = false;
  // Whether an interaction could stop the animation at the last tick.
  bool _pausable = true;
  // The tilt the card had, or was moving to, when its animation ended.
  Offset _restTilt = Offset.zero;
  // Whether the widget's animation, if it does not repeat, has had its run.
  bool _animationDone = false;
  bool _wasReduced = false;

  // For the event callbacks.
  bool _eventsScheduled = false;
  bool _tilting = false;
  bool _unsettled = false;
  bool _spun = false;
  bool _snapping = false;
  late CardSide _lastSide;
  late TiltFrame _lastFrame;

  // Whether the arrow keys have turned the card since it was last at rest.
  bool _keyed = false;
  // The spin that an arrow key is moving, and to where.
  (AnimationController, double)? _keyedSpin;

  // The room around captures of a frozen card, and what it was made for.
  (EdgeInsets, Object)? _frozenPadding;

  // The group of linked cards this one is in, and whether the user has hold
  // of the card it follows there.
  TiltGroup? _group;
  bool _groupHeld = false;
  bool _groupLit = false;

  // The scrollables around the card and their offsets when the finger that
  // tilts it went down.
  final List<(ScrollPosition, double)> _scrolling = [];

  bool get _spinning => _dragged != null;

  bool get _frozen => widget.controller?.isFrozen ?? false;

  bool get _reduceMotion =>
      widget.tilt.respectReducedMotion &&
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  void initState() {
    super.initState();
    _tilt = ValueNotifier(Offset.zero)..addListener(_onMoved);
    _motion = AnimationController(vsync: this)
      ..addListener(_onMotionTick)
      ..addStatusListener(_onMotionStatus);
    _springClock = AnimationController.unbounded(vsync: this)
      ..addListener(_onSpringTick);
    _presence = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: widget.tilt.resetDuration,
    )..addListener(_onMoved);
    _spin = AnimationController.unbounded(vsync: this)
      ..addListener(_onMoved)
      ..addStatusListener(_onMotionStatus);
    _spinX = AnimationController.unbounded(vsync: this)
      ..addListener(_onMoved)
      ..addStatusListener(_onMotionStatus);
    _poseClock = AnimationController.unbounded(vsync: this)
      ..addListener(_onPoseTick)
      ..addListener(_onMoved);
    _poseFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onMoved);
    _repaint = Listenable.merge([
      _tilt,
      _presence,
      _spin,
      _spinX,
      _poseClock,
      _poseFade,
    ]);
    // Applies the controller's stored tilt, spin and frozen state.
    _attach(widget.controller);
    _lastFrame = currentFrame;
    _lastSide = _sideOf(_lastFrame);
    _syncQuality();
    _syncShine();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updating = true;
    _syncGroup();
    _shine.resolveImages(context);
    _backShine.resolveImages(context);
    final reduced = _reduceMotion;
    if (reduced && !_wasReduced) _stopAnimation();
    _wasReduced = reduced;
    _resumeAnimation(fadeIn: false);
    _updating = false;
  }

  @override
  void didUpdateWidget(TiltShineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updating = true;
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      // The new controller's stored tilt, spin and frozen state win, but in
      // a group the card stays with the others.
      final group = _group;
      _group = null;
      _attach(widget.controller);
      _group = group?..join(this);
    }
    _presence.reverseDuration = widget.tilt.resetDuration;
    if (oldWidget.tilt.axis != widget.tilt.axis ||
        oldWidget.tilt.invert != widget.tilt.invert) {
      if (!_rejoins(GroupChannel.tilt)) {
        _animateTo(
          Offset.zero,
          widget.tilt.resetDuration,
          widget.tilt.resetCurve,
        );
      }
    }
    _syncQuality();
    _syncShine();
    _shine.resolveImages(context);
    _backShine.resolveImages(context);
    if (oldWidget.animation != widget.animation) {
      _animationDone = _introShown = false;
      // One started with `play` finishes first.
      if (_played == null) _stopAnimation();
    }
    if (widget.keyboardRotation == null) _keyed = false;
    _wasReduced = _reduceMotion;
    if (_wasReduced) _stopAnimation();
    _resumeAnimation(fadeIn: oldWidget.animation == widget.animation);
    _updating = false;
  }

  @override
  void dispose() {
    _group?.leave(this);
    if (_adaptive) AdaptiveQuality.instance.removeListener(_onQualityChanged);
    _completePlayed();
    _unwatchScrolling();
    _detach(widget.controller);
    _motion.dispose();
    _springClock.dispose();
    _presence.dispose();
    _spin.dispose();
    _spinX.dispose();
    _poseClock.dispose();
    _poseFade.dispose();
    _tilt.dispose();
    _shine.dispose();
    _backShine.dispose();
    super.dispose();
  }

  // ---- Shine and quality ----

  void _onShineLoaded() {
    if (mounted) setState(() {});
  }

  /// The quality in use, never [TiltQuality.adaptive].
  TiltQuality get _quality => widget.quality == TiltQuality.adaptive
      ? AdaptiveQuality.instance.value
      : widget.quality;

  void _syncShine() {
    final quality = _quality;
    _shine.update(widget.shine, quality: quality);
    _backShine.update(widget.backShine ?? ShineConfig.none, quality: quality);
  }

  void _syncQuality() {
    final adaptive = widget.quality == TiltQuality.adaptive;
    if (adaptive == _adaptive) return;
    _adaptive = adaptive;
    if (adaptive) {
      AdaptiveQuality.instance.addListener(_onQualityChanged);
    } else {
      AdaptiveQuality.instance.removeListener(_onQualityChanged);
    }
  }

  void _onQualityChanged() {
    if (!mounted) return;
    setState(() {
      _syncShine();
      _shine.resolveImages(context);
      _backShine.resolveImages(context);
    });
  }

  // ---- Motion ----

  void _onMotionTick() {
    final t = _curve.transform(_motion.value);
    _tilt.value = Offset.lerp(_from, _to, t)!;
  }

  void _onSpringTick() {
    final spring = _spring;
    if (spring != null) _tilt.value = spring.tiltAt(_springClock.value);
  }

  void _attach(TiltShineController? controller) {
    if (controller != null) attachTiltHost(controller, this);
  }

  void _detach(TiltShineController? controller) {
    if (controller != null) detachTiltHost(controller, this);
  }

  /// Something that shows has changed: the tilt, the spin or the animation.
  void _onMoved() {
    _group?.moved(this);
    _notifyController();
    _scheduleEvents();
  }

  /// Tells the controller's listeners that the card moved, once per frame.
  ///
  /// Tilt, presence and spin animations tick in the same frame, so while
  /// tickers run the notification is deferred to a microtask, which still
  /// runs before that frame builds. Changes outside a frame, such as
  /// `setTilt(animate: false)`, notify immediately, and changes that come
  /// from rebuilding the card notify after the build.
  void _notifyController() {
    final controller = widget.controller;
    if (controller == null) return;
    if (!_updating &&
        SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.transientCallbacks) {
      notifyTiltHostChanged(controller);
      return;
    }
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      final current = widget.controller;
      if (mounted && current != null) notifyTiltHostChanged(current);
    });
  }

  /// The future is cancelled when something else moves the tilt.
  TickerFuture _animateTo(Offset target, Duration duration, Curve curve) {
    _motion.stop();
    _springClock.stop();
    _spring = null;
    if (duration == Duration.zero) {
      _from = _to = target;
      _tilt.value = target;
      return TickerFuture.complete();
    }
    _unsettled = true;
    _from = _tilt.value;
    _to = target;
    _curve = curve;
    _motion.duration = duration;
    return _motion.forward(from: 0);
  }

  /// Moves the card back to flat after release.
  void _level() {
    if (_rejoins(GroupChannel.tilt)) return;
    _group?.claim(this, GroupChannel.tilt, force: true);
    final spring = widget.tilt.releaseSpring;
    if (spring == null || _reduceMotion) {
      _animateTo(
        Offset.zero,
        widget.tilt.resetDuration,
        widget.tilt.resetCurve,
      );
      return;
    }
    final velocity = _tiltVelocity;
    _motion.stop();
    _springClock.stop();
    if (_tilt.value == Offset.zero && velocity == Offset.zero) return;
    _unsettled = true;
    _to = Offset.zero;
    _spring = _TiltSpring(spring, _tilt.value, velocity);
    _springClock.animateWith(_spring!).then((_) {
      if (!mounted) return;
      _spring = null;
      // The spring stops within a tolerance; land exactly on flat.
      _from = _to = _tilt.value = Offset.zero;
      _checkSettled();
    });
  }

  /// The speed of the tilt, per second.
  Offset get _tiltVelocity {
    final duration = _motion.duration;
    if (!_motion.isAnimating || duration == null) return Offset.zero;
    final t = _motion.value, next = math.min(1.0, t + 0.01);
    if (next == t) return Offset.zero;
    final slope = (_curve.transform(next) - _curve.transform(t)) / (next - t);
    return (_to - _from) *
        (slope * Duration.microsecondsPerSecond / duration.inMicroseconds);
  }

  // ---- Events ----

  static CardSide _sideOf(TiltFrame frame) =>
      frame.showsBack ? CardSide.back : CardSide.front;

  /// Runs [_emitEvents] once for all changes in this frame. Like the
  /// controller's listeners, callbacks run before the frame builds, or after
  /// a build that caused the change, so they may call `setState`.
  void _scheduleEvents() {
    if (_eventsScheduled) return;
    _eventsScheduled = true;
    scheduleMicrotask(() {
      _eventsScheduled = false;
      if (mounted) _emitEvents();
    });
  }

  void _emitEvents() {
    final frame = currentFrame;
    if (frame == _lastFrame) return;
    _lastFrame = frame;
    widget.onTiltUpdate?.call(frame);
    final side = _sideOf(frame);
    if (side == _lastSide) return;
    _lastSide = side;
    final mirrors = _group?.isFollowing(this, GroupChannel.spin) ?? false;
    if ((_spun || !_animating) && !mirrors) {
      unawaited(widget.haptics?.onFlip.play());
    }
    widget.onFlip?.call(side);
  }

  void _onMotionStatus(AnimationStatus status) {
    // A snapping spring reports when it has landed exactly on the face.
    if (status == AnimationStatus.completed && !_snapping) {
      // After the other listeners and futures of the same tick.
      scheduleMicrotask(_checkSettled);
    }
  }

  void _checkSettled() {
    if (!mounted ||
        !_unsettled ||
        _motion.isAnimating ||
        _springClock.isAnimating ||
        _spin.isAnimating ||
        _spinX.isAnimating ||
        _spinning ||
        // The tilt follows a pointer. A flip still settles under a mouse.
        (!_spun && (_activePointer != null || _hovering))) {
      return;
    }
    _unsettled = false;
    if (_spun) unawaited(widget.haptics?.onSettle.play());
    _spun = false;
    widget.onSettle?.call(_sideOf(currentFrame));
  }

  // ---- Animation ----

  static const Duration _fadeInDuration = Duration(milliseconds: 700);

  /// How long the card rests after an interaction before its animation
  /// fades back in.
  static const Duration _resumeDelay = Duration(milliseconds: 500);

  /// Whether nothing speaks against the widget's animation running from the
  /// time [start] into it.
  bool _mayAnimateFrom(Duration start) {
    final animation = widget.animation;
    return animation != null &&
        !_frozen &&
        !_reduceMotion &&
        !(_held && animation.pausesAt(start));
  }

  /// Starts the widget's animation if nothing speaks against it.
  ///
  /// If a snapshot said where, it starts there at once. With [easeIn], the
  /// card already has the angles of that point, and the rest fades in.
  void _resumeAnimation({bool fadeIn = true, bool easeIn = false}) {
    final animation = widget.animation;
    if (animation == null ||
        _animating ||
        _animationDone ||
        _restoring != null) {
      return;
    }
    final at = _startProgress;
    final start = at != null
        ? _timeAt(animation, at)
        : (_introShown ? animation.introDuration : Duration.zero);
    if (!_mayAnimateFrom(start)) return;
    _startProgress = null;
    if (!animation.repeat) _animationDone = true;
    _startAnimation(
      animation,
      once: !animation.repeat,
      delay: at != null
          ? Duration.zero
          : (fadeIn ? _resumeDelay : animation.delay),
      fadeIn:
          at == null &&
          animation.repeat &&
          (_introShown || !fadesItselfIn(animation)),
      from: start,
      easeIn: easeIn,
    );
    _introShown = true;
  }

  /// Whether the user has hold of the card, or of the one it follows in
  /// its group.
  bool get _held =>
      _activePointer != null || _hovering || _spinning || _keyed || _groupHeld;

  void _startAnimation(
    TiltAnimation animation, {
    required bool once,
    required Duration delay,
    required bool fadeIn,
    Duration from = Duration.zero,
    bool easeIn = false,
  }) {
    _animation = animation;
    _animating = true;
    _fadesIn = fadeIn;
    _poseStart = from;
    _pausable = true;
    _poseFade.value = 1;
    double seconds(Duration d) => d.inMicroseconds / 1e6;
    final start = -seconds(delay);
    _easesIn = easeIn;
    _poseClock.value = start;
    _poseClock
        .animateWith(
          _Clock(
            start,
            once ? seconds(animation.duration - from) : double.infinity,
          ),
        )
        .then((_) {
          if (mounted) _onAnimationEnd();
        });
  }

  void _onAnimationEnd() {
    final played = _played != null;
    _endAnimation();
    _settleAnimation();
    _animation = null;
    _completePlayed();
    if (!played) widget.onAnimationEnd?.call();
    _resumeAnimation();
  }

  /// Hands the angle the card is shown at over to the tilt and spin, so
  /// that whatever moves the card next starts from there.
  void _endAnimation() {
    final pose = _pose();
    _restTilt = _spring != null || _motion.isAnimating ? _to : _tilt.value;
    _animating = false;
    _poseClock.stop();
    if (pose.tilt != Offset.zero) {
      _group?.drift(
        this,
        GroupChannel.tilt,
        moving: _motion.isAnimating || _spring != null,
      );
      final tilt = TiltMath.clampTilt(_tilt.value + pose.tilt);
      _motion.stop();
      _springClock.stop();
      _spring = null;
      _from = _to = _tilt.value = tilt;
    }
    // Whole turns look the same without them.
    final spin = pose.spin % 360, spinX = pose.spinX % 360;
    if (spin != 0 || spinX != 0) {
      _group?.drift(
        this,
        GroupChannel.spin,
        moving: _spin.isAnimating || _spinX.isAnimating,
      );
    }
    if (spin != 0) _spin.value += spin;
    if (spinX != 0) _spinX.value += spinX;
  }

  /// Moves a card whose animation has ended to where it would be without it:
  /// its own tilt, and the nearest face if it was turning.
  void _settleAnimation() {
    if (_tilt.value != _restTilt && !_rejoins(GroupChannel.tilt)) {
      _animateTo(_restTilt, widget.tilt.resetDuration, widget.tilt.resetCurve);
    }
    if (_rejoins(GroupChannel.spin)) return;
    for (final spin in [_spin, _spinX]) {
      final face = TiltMath.nearestFace(spin.value);
      if (!spin.isAnimating && face != spin.value) {
        spin.animateTo(
          face,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  /// Stops the animation where it is. What is not an angle, such as the
  /// scale, fades out, unless [fade] is false.
  ///
  /// Unless [settle] is false, the card then moves to rest.
  void _stopAnimation({bool fade = true, bool settle = true}) {
    if (!_animating) return;
    _endAnimation();
    if (fade) {
      _poseFade.reverse(from: 1);
    } else {
      _poseFade.value = 0;
    }
    if (settle) _settleAnimation();
    _completePlayed();
  }

  /// Called when the user takes hold of the card.
  void _interruptAnimation({bool settle = true}) {
    if (_animating && _pausesNow) _stopAnimation(settle: settle);
  }

  /// The time into the animation. The clock counts its delay below 0.
  Duration get _poseTime =>
      _poseStart +
      Duration(microseconds: (math.max(0.0, _poseClock.value) * 1e6).round());

  bool get _pausesNow => _animation!.pausesAt(_poseTime, once: _played != null);

  /// A part of the animation that an interaction does not stop may give way
  /// to one that it does while the user still has hold of the card.
  void _onPoseTick() {
    if (!_animating) return;
    final pausable = _pausesNow;
    final changed = pausable && !_pausable;
    _pausable = pausable;
    if (changed && _held && !_frozen) _stopAnimation();
  }

  void _completePlayed() {
    final played = _played;
    _played = null;
    played?.complete();
  }

  /// How far the widget's [animation] is through its current run, from 0 to
  /// 1. An introduction is only part of the first run: after that, the value
  /// stays above the introduction's share, so that nothing which starts from
  /// it plays the introduction again.
  double _progressOf(TiltAnimation animation) {
    final duration = animation.duration.inMicroseconds;
    if (duration <= 0) return 1;
    var time = _poseTime.inMicroseconds;
    if (time > duration) {
      final intro = animation.introDuration.inMicroseconds;
      final loop = duration - intro;
      time = animation.repeat && loop > 0
          ? intro + (time - intro) % loop
          : duration;
    }
    return time / duration;
  }

  /// The time into [animation] at which it has made [progress].
  static Duration _timeAt(TiltAnimation animation, double progress) {
    final time = animation.duration * progress;
    final intro = animation.introDuration;
    // Past the introduction, take the second round of the loop: during the
    // first, the loop may still be fading in.
    return animation.repeat && intro > Duration.zero && time > intro
        ? time + animation.duration - intro
        : time;
  }

  /// What the animation adds to the card now. Once it has been stopped, its
  /// angles are part of the tilt and spin, and the rest fades out.
  TiltPose _pose() {
    final animation = _animation;
    if (animation == null || _poseFade.value == 0) return TiltPose.rest;
    final pose = animation.poseAfter(_poseTime, once: _played != null);
    final fadeIn = Curves.easeInOut.transform(
      (_poseClock.value * 1000 / _fadeInDuration.inMilliseconds).clamp(
        0.0,
        1.0,
      ),
    );
    var weight = Curves.easeInOut.transform(_poseFade.value);
    if (_fadesIn) weight *= fadeIn;
    final tiltWeight = weight;
    if (_easesIn) weight *= fadeIn;
    return TiltPose(
      tilt: _animating ? pose.tilt * tiltWeight : Offset.zero,
      spin: _animating ? pose.spin : 0,
      spinX: _animating ? pose.spinX : 0,
      scale: 1 + (pose.scale - 1) * weight,
      offset: pose.offset * weight,
      light: pose.light * weight,
      glow: pose.glow * weight,
      opacity: (1 + (pose.opacity - 1) * weight).clamp(0.0, 1.0),
      sparkle: _animating ? pose.sparkle : 0,
    );
  }

  TiltFrame _frameWith(TiltPose pose) => TiltFrame(
    tilt: pose.tilt == Offset.zero
        ? _tilt.value
        : TiltMath.clampTilt(_tilt.value + pose.tilt),
    presence: math.max(_presence.value, pose.glow.clamp(0.0, 1.0)),
    maxAngle: widget.tilt.maxAngle,
    spin: _spin.value + pose.spin,
    spinX: _spinX.value + pose.spinX,
    lighting: widget.light,
    lightOffset: pose.light,
    scale: pose.scale,
    offset: pose.offset,
    opacity: pose.opacity,
    sparkle: pose.sparkle,
  );

  // ---- Input ----

  bool _accepts(PointerDeviceKind kind) {
    switch (kind) {
      case PointerDeviceKind.mouse:
        return widget.tilt.enableMouse;
      case PointerDeviceKind.touch:
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
      case PointerDeviceKind.unknown:
        return widget.tilt.enableTouch;
      case PointerDeviceKind.trackpad:
        return false;
    }
  }

  void _track(Offset localPosition) {
    if (_frozen || _spinning || _reduceMotion) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final raw = TiltMath.normalize(localPosition, box.size);
    _interruptAnimation();
    if (!_tilting) {
      _tilting = true;
      widget.onTiltStart?.call();
    }
    _presence.forward();
    _group?.claim(this, GroupChannel.tilt);
    _animateTo(
      TiltMath.applyConfig(raw, widget.tilt),
      widget.tilt.followDuration,
      Curves.easeOut,
    );
  }

  void _release() {
    if (!_focused && !_groupLit) _presence.reverse();
    if (_tilting) {
      _tilting = false;
      widget.onTiltEnd?.call();
    }
    if (_frozen) return;
    if (widget.tilt.resetOnRelease) {
      _level();
    } else {
      _rejoins(GroupChannel.tilt);
    }
    _checkSettled();
    _resumeAnimation();
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!_accepts(event.kind)) return;
    if (event.kind == PointerDeviceKind.mouse) {
      _track(event.localPosition);
      return;
    }
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _watchScrolling();
    _track(event.localPosition);
  }

  void _onPointerMove(PointerMoveEvent event) {
    // The card may have been removed from under the pointer.
    if (!mounted) return;
    if (!_accepts(event.kind)) return;
    if (event.kind != PointerDeviceKind.mouse &&
        event.pointer != _activePointer) {
      return;
    }
    _track(event.localPosition);
  }

  void _onPointerEnd(PointerEvent event) {
    // The card may have been removed from under the pointer.
    if (!mounted) return;
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _unwatchScrolling();
    _release();
  }

  // A finger that starts on the card and then scrolls a list around it
  // belongs to the list: stop tilting toward it. A list alone in the gesture
  // arena reports a drag as soon as the finger lands, so what counts is the
  // list actually moving, by more than a touch slop.

  void _watchScrolling() {
    _unwatchScrolling();
    var scrollable = context.findAncestorStateOfType<ScrollableState>();
    while (scrollable != null) {
      final position = scrollable.position;
      if (position.hasPixels) {
        position.addListener(_onAncestorScroll);
        _scrolling.add((position, position.pixels));
      }
      scrollable = scrollable.context
          .findAncestorStateOfType<ScrollableState>();
    }
  }

  void _unwatchScrolling() {
    for (final (position, _) in _scrolling) {
      position.removeListener(_onAncestorScroll);
    }
    _scrolling.clear();
  }

  void _onAncestorScroll() {
    if (_activePointer == null) return;
    final scrolled = _scrolling.any(
      (s) => s.$1.hasPixels && (s.$1.pixels - s.$2).abs() > kTouchSlop,
    );
    if (!scrolled) return;
    _activePointer = null;
    _unwatchScrolling();
    _release();
  }

  void _onHover(PointerHoverEvent event) {
    if (event.kind != PointerDeviceKind.mouse || !widget.tilt.enableMouse) {
      return;
    }
    _hovering = true;
    _track(event.localPosition);
  }

  void _onExit(PointerExitEvent event) {
    if (!_hovering) return;
    _hovering = false;
    if (_activePointer == null) _release();
  }

  // ---- Keyboard and accessibility ----

  /// Turns the card over, instantly when motion should be reduced.
  void _flip() {
    final duration = _reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 700);
    const curve = Curves.easeInOutCubic;
    if (flipsVertically) {
      animateSpinXTo(
        TiltMath.nearestFace(_spinX.value) + 180,
        duration: duration,
        curve: curve,
      );
    } else {
      animateSpinTo(
        TiltMath.nearestFace(_spin.value) + 180,
        duration: duration,
        curve: curve,
      );
    }
  }

  static final Map<LogicalKeyboardKey, Offset> _arrows = {
    LogicalKeyboardKey.arrowLeft: const Offset(-1, 0),
    LogicalKeyboardKey.arrowRight: const Offset(1, 0),
    LogicalKeyboardKey.arrowUp: const Offset(0, -1),
    LogicalKeyboardKey.arrowDown: const Offset(0, 1),
  };

  /// Whether an arrow key toward [direction] spins the card.
  bool _keySpins(Offset direction) => switch (widget.spin?.direction) {
    null => false,
    SpinDirection.horizontal => direction.dx != 0,
    SpinDirection.vertical => direction.dy != 0,
    SpinDirection.both => true,
  };

  /// Whether an arrow key toward [direction] has anything to do.
  bool _keyTurns(Offset direction) =>
      _keySpins(direction) ||
      TiltMath.applyConfig(direction, widget.tilt) != Offset.zero;

  /// Turns the card one step toward [direction], for an arrow key or an
  /// accessibility action.
  void _turn(Offset direction) {
    final config = widget.keyboardRotation;
    if (config == null || _frozen) return;
    final duration = _reduceMotion ? Duration.zero : config.duration;
    final wasAnimating = _animating;
    _interruptAnimation();
    final interrupted = wasAnimating && !_animating;
    _keyed = true;
    if (!_keySpins(direction)) {
      final moving = _motion.isAnimating || _springClock.isAnimating;
      final step = TiltMath.applyConfig(
        direction * config.tiltStep,
        widget.tilt,
      );
      final from = interrupted ? _restTilt : (moving ? _to : _tilt.value);
      _group?.claim(this, GroupChannel.tilt);
      _animateTo(TiltMath.clampTilt(from + step), duration, Curves.easeOut);
      return;
    }
    final spin = direction.dx != 0 ? _spin : _spinX;
    // While a key repeats, steps add up from where the last one is going.
    final from = switch (_keyedSpin) {
      (final keyed, final target)
          when identical(keyed, spin) && spin.isAnimating =>
        target,
      _ => interrupted ? TiltMath.nearestFace(spin.value) : spin.value,
    };
    final target =
        from +
        (direction.dx + direction.dy) *
            _spinRate(spin, widget.spin!).sign *
            config.spinStep;
    _animateSpin(spin, target, duration, Curves.easeOut);
    _keyedSpin = (spin, target);
  }

  /// Brings the card back to its front, flat, for Escape, Home or an
  /// accessibility action. Returns false if it is there.
  bool _turnToFront() {
    if (_frozen) return false;
    final moving = _motion.isAnimating || _springClock.isAnimating;
    final atRest =
        (moving ? _to : _tilt.value) == Offset.zero &&
        _spin.value % 360 == 0 &&
        _spinX.value % 360 == 0;
    if (atRest && !_keyed) return false;
    _keyed = false;
    _rest(level: true, face: 360, lead: true);
    return true;
  }

  /// Moves the card to rest once the keys are done with it: flat if [level]
  /// is set, and each spin to the nearest multiple of [face], if given. In a
  /// group, the others come along with [lead]; otherwise the card may go back
  /// to following them.
  void _rest({required bool level, double? face, bool lead = false}) {
    if (lead) _group?.claim(this, GroupChannel.tilt);
    if (level && !_reduceMotion) {
      _level();
    } else if (!_rejoins(GroupChannel.tilt) && level) {
      _group?.claim(this, GroupChannel.tilt, force: true);
      _animateTo(Offset.zero, Duration.zero, Curves.linear);
    }
    if (face != null && (lead || !_rejoins(GroupChannel.spin))) {
      for (final spin in [_spin, _spinX]) {
        final target = (spin.value / face).roundToDouble() * face;
        if (target == spin.value && !spin.isAnimating) continue;
        _animateSpin(
          spin,
          target,
          _reduceMotion ? Duration.zero : const Duration(milliseconds: 350),
          Curves.easeOutCubic,
        );
      }
    }
    _resumeAnimation();
  }

  bool _onTurnKey(FocusNode node, KeyEvent event) {
    // Not for keys on their way up from something inside the card, such as a
    // text field, that has not used them yet.
    if (widget.keyboardRotation == null ||
        event is KeyUpEvent ||
        _frozen ||
        !node.hasPrimaryFocus) {
      return false;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return false;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.home) {
      return _turnToFront();
    }
    final direction = _arrows[key];
    if (direction == null || !_keyTurns(direction)) return false;
    _turn(direction);
    return true;
  }

  Map<CustomSemanticsAction, VoidCallback>? get _semanticsActions {
    final keys = widget.keyboardRotation;
    if (widget.back == null && keys == null) return null;
    return {
      if (widget.back != null)
        CustomSemanticsAction(label: widget.flipActionLabel): _flip,
      if (keys != null) ...{
        for (final (label, direction) in [
          (keys.leftLabel, const Offset(-1, 0)),
          (keys.rightLabel, const Offset(1, 0)),
          (keys.upLabel, const Offset(0, -1)),
          (keys.downLabel, const Offset(0, 1)),
        ])
          if (_keyTurns(direction))
            CustomSemanticsAction(label: label): () => _turn(direction),
        CustomSemanticsAction(label: keys.resetLabel): _turnToFront,
      },
    };
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_onTurnKey(node, event)) return KeyEventResult.handled;
    if (widget.back == null || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      _flip();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onFocusChange(bool focused) {
    _focused = focused;
    if (focused) {
      _presence.forward();
    } else if (!_hovering && _activePointer == null && !_groupLit) {
      _presence.reverse();
    }
    if (focused || !_keyed) return;
    _keyed = false;
    if (_frozen || _activePointer != null || _spinning) return;
    _rest(
      level: widget.tilt.resetOnRelease && !_hovering,
      face: widget.spin?.snapToFace ?? false ? 180 : null,
    );
  }

  // ---- Spin ----

  void _onSpinStart(AnimationController spin) {
    if (_frozen) return;
    _interruptAnimation(settle: false);
    _dragged = spin;
    _keyedSpin = null;
    _spun = _unsettled = true;
    _snapping = false;
    _group
      ?..claim(this, GroupChannel.spin)
      ..claim(this, GroupChannel.tilt);
    // A drag along one axis must not leave the other between two faces.
    final other = identical(spin, _spin) ? _spinX : _spin;
    if (other.isAnimating || other.value % 180 != 0) {
      other.animateTo(
        TiltMath.nearestFace(other.value),
        duration: const Duration(milliseconds: 200),
      );
    }
    spin.stop();
    _presence.forward();
    // Level the card so the spin reads clearly.
    _animateTo(Offset.zero, widget.tilt.followDuration * 2, Curves.easeOut);
    widget.onSpinStart?.call();
  }

  /// Degrees of [spin] per pixel dragged, so that the side toward the viewer
  /// follows the finger. A card turned upside down has its vertical axis
  /// upside down too.
  double _spinRate(AnimationController spin, SpinConfig config) {
    if (identical(spin, _spinX)) return config.sensitivity;
    final upsideDown = math.cos(_spinX.value * math.pi / 180) < 0;
    return upsideDown ? config.sensitivity : -config.sensitivity;
  }

  void _onSpinUpdate(AnimationController spin, DragUpdateDetails details) {
    final config = widget.spin;
    if (!identical(spin, _dragged) || config == null) return;
    spin.value += details.primaryDelta! * _spinRate(spin, config);
  }

  void _onSpinEnd(AnimationController spin, DragEndDetails details) {
    // Also called for the axis that a swipe was not along.
    if (!identical(spin, _dragged)) return;
    _dragged = null;
    _releaseSpin(spin, details.primaryVelocity ?? 0);
    widget.onSpinEnd?.call();
    _checkSettled();
    _resumeAnimation();
  }

  void _releaseSpin(AnimationController spin, double pixelsPerSecond) {
    final config = widget.spin;
    if (config == null) return;
    if (_rejoins(GroupChannel.spin)) return;
    final current = spin.value;
    if (_reduceMotion) {
      // No momentum: settle on the nearest face quickly, or stay put.
      if (config.snapToFace) {
        spin.animateTo(
          TiltMath.nearestFace(current),
          duration: const Duration(milliseconds: 150),
        );
      }
      return;
    }
    final velocity = pixelsPerSecond * _spinRate(spin, config);
    if (config.snapToFace) {
      final target = TiltMath.nearestFace(current + velocity * config.momentum);
      _snapping = true;
      spin
          .animateWith(
            SpringSimulation(config.spring, current, target, velocity),
          )
          // The spring stops within a tolerance; land exactly on the face.
          .then((_) {
            if (!mounted) return;
            spin.value = target;
            _snapping = false;
            _checkSettled();
          });
    } else if (velocity != 0) {
      spin.animateWith(FrictionSimulation(config.friction, current, velocity));
    }
  }

  void _onSpinCancel(AnimationController spin) =>
      _onSpinEnd(spin, DragEndDetails(primaryVelocity: 0));

  // ---- TiltControllerHost ----

  @override
  double get currentSpin => _spin.value;

  @override
  double get currentSpinX => _spinX.value;

  @override
  bool get flipsVertically => widget.spin?.direction == SpinDirection.vertical;

  @override
  TiltFrame get currentFrame => _frameWith(_pose());

  @override
  void animateSpinTo(
    double degrees, {
    required Duration duration,
    required Curve curve,
  }) => _animateSpin(_spin, degrees, duration, curve);

  @override
  void animateSpinXTo(
    double degrees, {
    required Duration duration,
    required Curve curve,
  }) => _animateSpin(_spinX, degrees, duration, curve);

  /// The future is cancelled when something else moves [spin].
  TickerFuture _animateSpin(
    AnimationController spin,
    double degrees,
    Duration duration,
    Curve curve,
  ) {
    _snapping = false;
    _keyedSpin = null;
    _group?.claim(this, GroupChannel.spin, force: true);
    if (duration == Duration.zero) {
      spin.value = degrees;
      return TickerFuture.complete();
    }
    _spun = _unsettled = true;
    return spin.animateTo(degrees, duration: duration, curve: curve);
  }

  @override
  Future<void> playAnimation(TiltAnimation animation) {
    if (_frozen || _reduceMotion) return Future.value();
    _dropRestoredAnimation();
    _stopAnimation();
    final played = _played = Completer<void>();
    _startAnimation(
      animation,
      once: true,
      delay: animation.delay,
      fadeIn: false,
    );
    return played.future;
  }

  @override
  void stopPlaying() {
    if (_played == null) return;
    _stopAnimation();
    _resumeAnimation();
  }

  // ---- Snapshots ----

  @override
  bool usesController(TiltShineController controller) =>
      mounted && identical(widget.controller, controller);

  @override
  double? get animationProgress {
    final animation = _animation;
    if (animation == null || !_animating || _played != null) return null;
    return _progressOf(animation);
  }

  @override
  void startAnimationAt(double progress) {
    _dropRestoredAnimation();
    _keyed = false;
    _stopAnimation(fade: false, settle: false);
    _animationDone = false;
    // The card resumes its animation at the end of the update it is in.
    _startProgress = progress.clamp(0.0, 1.0);
  }

  /// Forgets the animation that a snapshot being restored would go on with.
  void _dropRestoredAnimation() {
    _restoring = null;
    _startProgress = null;
  }

  @override
  Future<void> restoreSnapshot(
    CardSnapshot snapshot, {
    required Duration duration,
    required Curve curve,
  }) {
    _dropRestoredAnimation();
    _keyed = false;
    final progress = snapshot.animationProgress?.clamp(0.0, 1.0);
    final animation = widget.animation;
    final start = progress == null || animation == null
        ? Duration.zero
        : _timeAt(animation, progress);
    final resumes = progress != null && _mayAnimateFrom(start);
    final tilt = _onAxis(TiltMath.clampTilt(snapshot.tilt));
    if (resumes) {
      _stopAnimation(fade: duration > Duration.zero, settle: false);
      _startProgress = progress;
      _animationDone = false;
      if (duration == Duration.zero) {
        _handOver(tilt, snapshot, easeIn: false);
        return Future.value();
      }
    }
    // Without a jump at the end, the card moves to where the animation will
    // have it.
    final pose = resumes ? widget.animation!.poseAfter(start) : TiltPose.rest;
    final target = pose.tilt == Offset.zero
        ? tilt
        : TiltMath.clampTilt(tilt + pose.tilt);
    _group?.claim(this, GroupChannel.tilt, force: true);
    final moves = [
      if (_tilt.value != target || _motion.isAnimating || _spring != null)
        _animateTo(target, duration, curve),
      for (final (spin, to) in [
        (_spin, snapshot.spin + pose.spin),
        (_spinX, snapshot.spinX + pose.spinX),
      ])
        if (spin.value != to || spin.isAnimating)
          _restoreSpin(spin, to, duration, curve),
    ];
    var interrupted = false;
    final moved = Future.wait<void>([
      for (final move in moves)
        move.orCancel.then<void>(
          (_) {},
          onError: (Object _) => interrupted = true,
        ),
    ]);
    if (!resumes) return moved;
    final restoring = _restoring = Object();
    return moved.then((_) {
      if (!mounted || !identical(_restoring, restoring)) return;
      _restoring = null;
      if (!interrupted && _mayAnimateFrom(start)) {
        _handOver(tilt, snapshot, easeIn: true);
        return;
      }
      _startProgress = null;
      // Whatever has arrived must not stay where only the animation would
      // have had it, such as between two faces.
      if (_tilt.value == target &&
          target != tilt &&
          !_rejoins(GroupChannel.tilt)) {
        _animateTo(tilt, widget.tilt.resetDuration, widget.tilt.resetCurve);
      }
      for (final (spin, shown, base) in [
        (_spin, snapshot.spin + pose.spin, snapshot.spin),
        (_spinX, snapshot.spinX + pose.spinX, snapshot.spinX),
      ]) {
        if (spin.value != shown || spin.isAnimating || shown == base) continue;
        if (_rejoins(GroupChannel.spin)) break;
        _restoreSpin(
          spin,
          base,
          const Duration(milliseconds: 350),
          Curves.easeOutCubic,
        );
      }
      _resumeAnimation();
    });
  }

  /// Turns [spin] to [degrees], dropping whole turns in between.
  TickerFuture _restoreSpin(
    AnimationController spin,
    double degrees,
    Duration duration,
    Curve curve,
  ) {
    final turns = ((degrees - spin.value) / 360).roundToDouble();
    if (turns != 0 && duration > Duration.zero) {
      _quietly(() => spin.value += turns * 360);
    }
    return _animateSpin(spin, degrees, duration, curve);
  }

  /// Puts the card at [snapshot] and starts its animation from there, in one
  /// step for listeners.
  void _handOver(Offset tilt, CardSnapshot snapshot, {required bool easeIn}) =>
      _quietly(() {
        _group?.claim(this, GroupChannel.tilt, force: true);
        // What the animation adds is not for the group.
        for (final channel in GroupChannel.values) {
          _group?.drift(this, channel, moving: true);
        }
        _animateTo(tilt, Duration.zero, Curves.linear);
        _animateSpin(_spin, snapshot.spin, Duration.zero, Curves.linear);
        _animateSpin(_spinX, snapshot.spinX, Duration.zero, Curves.linear);
        _resumeAnimation(easeIn: easeIn);
      });

  /// Runs [change] without telling listeners before it is complete.
  void _quietly(VoidCallback change) {
    final updating = _updating;
    _updating = true;
    change();
    _updating = updating;
  }

  @override
  Offset get currentTilt => _tilt.value;

  @override
  double get currentPresence => _presence.value;

  @override
  double get maxAngle => widget.tilt.maxAngle;

  @override
  void animateTiltTo(
    Offset tilt, {
    required Duration duration,
    required Curve curve,
    required TiltSource source,
  }) {
    final config = widget.tilt;
    var t = _onAxis(tilt);
    if (source == TiltSource.sensor) {
      // Sensors are input, like touch.
      if (_frozen || _spinning || _reduceMotion) return;
      if (_group?.isHeldByAnother(this, GroupChannel.tilt) ?? false) return;
      if (config.invert) t = -t;
    }
    _group?.claim(this, GroupChannel.tilt, force: true);
    _animateTo(t, duration, curve);
  }

  Offset _onAxis(Offset tilt) => switch (widget.tilt.axis) {
    TiltAxis.both => tilt,
    TiltAxis.horizontal => Offset(tilt.dx, 0),
    TiltAxis.vertical => Offset(0, tilt.dy),
  };

  @override
  void handleFreezeChanged(bool frozen, {required bool reset}) {
    _frozenPadding = null;
    if (frozen) {
      _dropRestoredAnimation();
      _keyed = false;
      _group?.frozen(this);
      _stopAnimation(fade: false, settle: false);
      _activePointer = null;
      _unwatchScrolling();
      _dragged = null;
      if (!_focused) _presence.reverse();
      return;
    }
    if (reset) {
      // Freezing may have caught the animation between two faces.
      if (widget.animation != null) {
        _restTilt = _tilt.value;
        _settleAnimation();
      }
      if (widget.tilt.resetOnRelease) _level();
      _rejoins(GroupChannel.spin);
    }
    _resumeAnimation();
  }

  @override
  Future<ui.Image> captureImage({
    required double pixelRatio,
    EdgeInsets? padding,
  }) {
    final boundary = _captureBoundary();
    if (boundary == null || !boundary.hasSize) {
      throw StateError('The card has not been laid out yet.');
    }
    return boundary.capture(
      pixelRatio: pixelRatio,
      padding: padding,
      measurePadding: _defaultCapturePadding,
    );
  }

  /// Searched for from the card, as a [GlobalKey] only finds widgets of the
  /// app's own [BuildOwner], and a card can be in an off-screen tree.
  RenderCaptureBoundary? _captureBoundary() {
    RenderCaptureBoundary? found;
    void visit(RenderObject object) {
      if (found != null) return;
      if (object is RenderCaptureBoundary) {
        found = object;
      } else {
        object.visitChildren(visit);
      }
    }

    final root = context.findRenderObject();
    if (root != null) visit(root);
    return found;
  }

  /// Room for everything the card paints in its current pose.
  ///
  /// At least [_reservedPadding], so that captures only grow where something
  /// would be cut off. Equal on opposite sides, as `tilt_shine_card_export`
  /// centers the card by its image.
  EdgeInsets _defaultCapturePadding(Size size) {
    if (!_frozen) return _paddingFor(size, allAngles: false);
    // Recorders freeze the card and capture it at one angle after another.
    // Their frames must have the same size.
    final key = (
      size,
      widget.tilt,
      widget.edge,
      widget.shadow,
      widget.shape,
      widget.bend,
    );
    final last = _frozenPadding;
    if (last != null && last.$2 == key) return last.$1;
    final padding = _paddingFor(size, allAngles: true);
    _frozenPadding = (padding, key);
    return padding;
  }

  /// How far the sides of a bent card can be from its plane: now, or with
  /// [allAngles] as it turns.
  double _bendDepth(Size size, TiltFrame frame, {required bool allAngles}) {
    final bend = widget.bend;
    final thickness = widget.edge?.thickness ?? 0;
    // Those cards are rigid.
    if (bend == null || thickness > 0 || widget.refraction != null) return 0;
    final amount = !allAngles
        ? bend.amountFor(frame).abs()
        : bend.animation != null
        ? 1.0
        : math.min(1.0, bend.amount.abs() + bend.followTilt.abs());
    if (amount == 0) return 0;
    final angle = amount * bend.maxAngle * math.pi / 180;
    final direction = bend.angle * math.pi / 180;
    final along =
        size.width / 2 * math.cos(direction).abs() +
        size.height / 2 * math.sin(direction).abs();
    return along * (1 - math.cos(angle)) / angle;
  }

  EdgeInsets _paddingFor(Size size, {required bool allAngles}) {
    final config = widget.tilt;
    final pose = _pose();
    final frame = _frameWith(pose);
    final transform = _transformFor(frame, pose);
    final thick = math.max(0.0, widget.edge?.thickness ?? 0) / 2;
    final bend = _bendDepth(size, frame, allAngles: allAngles);
    // How far the card reaches in front of and behind its plane.
    final half = thick + bend;
    final shape = widget.shape;
    var outline = Offset.zero & size;
    if (shape != null) {
      // A shape may reach out of its rectangle.
      outline = outline.expandToInclude(
        shape
            .getOuterPath(
              outline,
              textDirection: Directionality.maybeOf(context),
            )
            .getBounds(),
      );
    }

    Rect? shadow;
    if (widget.shadow != null) {
      final box = _boxShadow(frame);
      // A blur fades out over three standard deviations.
      final blur = box.blurRadius > 0 ? 3 * box.blurSigma : 0.0;
      shadow = outline.shift(box.offset).inflate(box.spreadRadius + blur);
    }

    final flatRoom = shadow == null
        ? 0.0
        : [
            -shadow.left,
            -shadow.top,
            shadow.right - size.width,
            shadow.bottom - size.height,
          ].reduce(math.max);
    final extent = CardExtent(
      size,
      pivot: config.pivot,
      limit:
          size.longestSide +
          math.max(0.0, flatRoom) * pose.scale +
          half * 2 +
          pose.offset.distance,
    );
    for (final z in half > 0 ? [-half, half] : const [0.0]) {
      extent.add(outline, transform, z: z, offset: pose.offset);
    }
    if (shadow != null) {
      final z = frame.showsBack ? -half : half;
      extent.add(shadow, transform, z: z, offset: pose.offset);
      // The shadow of a bent card curves with it.
      if (bend > 0) {
        extent.add(shadow, transform, z: -z, offset: pose.offset);
      }
    }
    if (pose.sparkle > 0 && pose.sparkle < 1) {
      final stars = SparklePainter.overflow(size);
      extent.addFlat(
        EdgeInsets.symmetric(
          horizontal: stars.width,
          vertical: stars.height,
        ).inflateRect(Offset.zero & size).shift(pose.offset),
      );
    }
    if (allAngles) _addAllAngles(extent, outline, half);
    final reserved = _reservedPadding(size);
    return EdgeInsets.symmetric(
      horizontal: math.max(reserved, extent.horizontal).ceilToDouble(),
      vertical: math.max(reserved, extent.vertical).ceilToDouble(),
    );
  }

  /// Makes room for [outline] at every angle that the controller can turn
  /// the card to, in small steps.
  void _addAllAngles(CardExtent extent, Rect outline, double half) {
    final config = widget.tilt;
    void add(Offset tilt, double spin, double spinX) {
      final transform = TiltMath.transform(
        tilt: tilt,
        maxAngleRadians: config.maxAngleRadians,
        perspective: config.perspective,
        scale: math.max(config.hoverScale, 1),
        spinRadians: spin * math.pi / 180,
        spinXRadians: spinX * math.pi / 180,
      );
      for (final z in half > 0 ? [-half, half] : const [0.0]) {
        extent.add(outline, transform, z: z);
      }
    }

    final direction = widget.spin?.direction;
    final overTheTop =
        _spinX.value % 360 != 0 ||
        direction == SpinDirection.vertical ||
        direction == SpinDirection.both;
    for (var y = -4; y <= 4; y++) {
      if (y != 0 && config.axis == TiltAxis.horizontal) continue;
      // A sideways tilt adds to the spin, which takes every value here.
      for (var spin = 0.0; spin < 360; spin += 5) {
        add(Offset(0, y / 4), spin, 0);
      }
      if (!overTheTop) continue;
      for (var x = -2; x <= 2; x++) {
        for (var spinX = 0.0; spinX < 360; spinX += 7.5) {
          add(Offset(x / 2, y / 4), _spin.value, spinX);
        }
      }
    }
  }

  /// The least room around a capture, which is enough for most cards.
  double _reservedPadding(Size size) {
    // Room for corners lifted toward the viewer by the perspective.
    final scale = math.max(widget.tilt.hoverScale, 1.0);
    var pad = size.longestSide * (0.08 + widget.tilt.maxAngle / 300) * scale;
    // Corners further from the pivot move further.
    final pivot = widget.tilt.pivot;
    pad *= 1 + math.max(pivot.x.abs(), pivot.y.abs());
    final edge = widget.edge;
    if (edge != null) pad += edge.thickness * scale;
    final shadow = widget.shadow;
    if (shadow != null) {
      pad = math.max(
        pad,
        shadow.blurRadius +
            shadow.spreadRadius +
            shadow.offset.distance +
            shadow.maxShift * (widget.light == null ? 1 : 2),
      );
    }
    return pad;
  }

  // ---- Group ----

  /// Enters and leaves the group of linked cards around this one.
  void _syncGroup() {
    final group = TiltGroupScope.maybeOf(context);
    if (identical(group, _group)) return;
    _group?.leave(this);
    followHold(held: false, lit: false);
    _group = group?..join(this);
    // Taking the angle of the group is not a flip.
    _lastFrame = currentFrame;
    _lastSide = _sideOf(_lastFrame);
  }

  /// Leaves it to the group to bring the card to rest, if others lead.
  bool _rejoins(GroupChannel channel) => _group?.rejoin(this, channel) ?? false;

  @override
  Offset groupValue(GroupChannel channel) => switch (channel) {
    GroupChannel.tilt => _tilt.value,
    GroupChannel.spin => Offset(_spin.value, _spinX.value),
  };

  @override
  bool holds(GroupChannel channel) => switch (channel) {
    _ when _frozen => false,
    GroupChannel.tilt =>
      (_activePointer != null || _hovering) && !_reduceMotion,
    GroupChannel.spin => _spinning,
  };

  @override
  bool isBusy(GroupChannel channel) => switch (channel) {
    GroupChannel.tilt =>
      _activePointer != null ||
          _hovering ||
          _motion.isAnimating ||
          _spring != null,
    GroupChannel.spin => _spinning || _spin.isAnimating || _spinX.isAnimating,
  };

  @override
  bool get followsGroup => !_frozen;

  @override
  bool get reducesMotion => _reduceMotion;

  @override
  bool get isUpdating => _updating;

  @override
  void follow(GroupChannel channel, Offset value) {
    // One notification for all that changes.
    final updating = _updating;
    _updating = true;
    switch (channel) {
      case GroupChannel.tilt:
        final tilt = TiltMath.clampTilt(_onAxis(value));
        if (isBusy(channel) || _tilt.value != tilt) {
          _motion.stop();
          _springClock.stop();
          _spring = null;
          // Rest is for the leading card to report.
          if (!_spun) _unsettled = false;
          _from = _to = _tilt.value = tilt;
        }
      case GroupChannel.spin:
        for (final (spin, degrees) in [(_spin, value.dx), (_spinX, value.dy)]) {
          if (!spin.isAnimating && spin.value == degrees) continue;
          spin.value = degrees;
          _spun = _snapping = _unsettled = false;
        }
    }
    _updating = updating;
  }

  @override
  void followHold({required bool held, required bool lit}) {
    if (lit != _groupLit) {
      _groupLit = lit;
      if (lit) {
        _presence.forward();
      } else if (!_focused && !_hovering && _activePointer == null) {
        _presence.reverse();
      }
    }
    if (held == _groupHeld) return;
    _groupHeld = held;
    held ? _interruptAnimation() : _resumeAnimation();
  }

  @override
  void takeOver(GroupChannel channel) {
    switch (channel) {
      case GroupChannel.tilt:
        if (widget.tilt.resetOnRelease) _level();
      case GroupChannel.spin:
        if (!(widget.spin?.snapToFace ?? true)) return;
        _keyedSpin = null;
        for (final spin in [_spin, _spinX]) {
          spin.animateTo(
            TiltMath.nearestFace(spin.value),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
          );
        }
    }
  }

  // ---- Build ----

  @override
  Widget build(BuildContext context) {
    // Each face paints into its own layer, so moving the card repaints only
    // the transform and the shine, not the content.
    final front = KeyedSubtree(
      key: _childKey,
      child: RepaintBoundary(child: widget.child),
    );
    final back = widget.back == null
        ? null
        : KeyedSubtree(
            key: _backKey,
            child: RepaintBoundary(child: widget.back),
          );
    final direction = widget.spin?.direction;
    final spinsX =
        direction == SpinDirection.vertical || direction == SpinDirection.both;
    final spinsY =
        direction == SpinDirection.horizontal ||
        direction == SpinDirection.both;
    final card = MouseRegion(
      onHover: _onHover,
      onExit: _onExit,
      child: GestureDetector(
        onHorizontalDragStart: spinsY ? (_) => _onSpinStart(_spin) : null,
        onHorizontalDragUpdate: spinsY ? (d) => _onSpinUpdate(_spin, d) : null,
        onHorizontalDragEnd: spinsY ? (d) => _onSpinEnd(_spin, d) : null,
        onHorizontalDragCancel: spinsY ? () => _onSpinCancel(_spin) : null,
        onVerticalDragStart: spinsX ? (_) => _onSpinStart(_spinX) : null,
        onVerticalDragUpdate: spinsX ? (d) => _onSpinUpdate(_spinX, d) : null,
        onVerticalDragEnd: spinsX ? (d) => _onSpinEnd(_spinX, d) : null,
        onVerticalDragCancel: spinsX ? () => _onSpinCancel(_spinX) : null,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerEnd,
          onPointerCancel: _onPointerEnd,
          child: CaptureBoundary(
            key: _captureKey,
            child: AnimatedBuilder(
              animation: _repaint,
              builder: (context, _) => _buildCard(front, back),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      customSemanticsActions: _semanticsActions,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus && widget.focusable,
        canRequestFocus: widget.focusable,
        skipTraversal: !widget.focusable,
        includeSemantics: widget.focusable,
        onKeyEvent: _onKey,
        onFocusChange: _onFocusChange,
        child: TiltQualityScope(quality: _quality, child: card),
      ),
    );
  }

  static final Matrix4 _mirror = Matrix4.rotationY(math.pi);
  static final Matrix4 _halfTurn = Matrix4.rotationZ(math.pi);
  static final Matrix4 _mirrorHalfTurn = _mirror.multiplied(_halfTurn);

  /// How to draw a face so that it reads correctly: [mirrored] when seen
  /// from behind, [upsideDown] when the card was turned over its top.
  static Matrix4 _faceTransform({
    required bool mirrored,
    required bool upsideDown,
  }) => switch ((mirrored, upsideDown)) {
    (false, false) => Matrix4.identity(),
    (true, false) => _mirror,
    (false, true) => _halfTurn,
    (true, true) => _mirrorHalfTurn,
  };

  /// Whether the spin around the horizontal axis has turned the card upside
  /// down. Changes just as the card is edge-on, so the content's own turn is
  /// never seen.
  static bool _upsideDown(TiltFrame frame) {
    final x = frame.spinX % 360;
    if (x == 0) return false;
    if (x == 180) return true;
    // Look at the horizontal axis alone, with the other one at its face.
    final behind = math.cos(frame.spin * math.pi / 180) < 0;
    final facing = TiltMath.facing(
      angleX: frame.angleX,
      angleY: frame.angleY,
      spin: behind ? 180 : 0,
      spinX: frame.spinX,
    );
    return (facing < 0) != behind;
  }

  /// Whether the face turned toward the viewer can be seen. Each face of a
  /// thick card lies half the thickness from the card's center, so close to
  /// edge-on the viewer is in front of neither and sees only the edge.
  bool _faceVisible(TiltFrame frame) {
    final edge = widget.edge;
    if (edge == null || edge.thickness <= 0) return true;
    return frame.facing.abs() > widget.tilt.perspective * edge.thickness / 2;
  }

  /// Shows [front] or [back] depending on the side facing the viewer, or
  /// neither unless [faceVisible]. Faces seen from behind are mirrored back
  /// so they read correctly. The tree has the same shape
  /// with or without a back, and whichever way the card faces, so both faces
  /// keep their state when the spin or [TiltShineCard.back] changes.
  Widget _buildFaces(
    Widget front,
    Widget? back, {
    required bool showsBack,
    required bool faceVisible,
    required bool upsideDown,
  }) {
    // Without a back, the front shows on both sides.
    final frontVisible = faceVisible && (back == null || !showsBack);
    final mirrorFront = back == null && showsBack;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        _Face(
          visible: frontVisible,
          child: Transform(
            alignment: Alignment.center,
            transform: _faceTransform(
              mirrored: mirrorFront,
              upsideDown: upsideDown,
            ),
            child: front,
          ),
        ),
        Positioned.fill(
          child: _Face(
            visible: faceVisible && back != null && showsBack,
            child: Transform(
              alignment: Alignment.center,
              transform: _faceTransform(mirrored: true, upsideDown: upsideDown),
              child: back ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(Widget front, Widget? back) {
    final pose = _pose();
    final frame = _frameWith(pose);
    final showsBack = frame.showsBack;

    Widget card = TiltScope(
      frame: frame,
      child: _buildFaces(
        front,
        back,
        showsBack: showsBack,
        faceVisible: _faceVisible(frame),
        upsideDown: _upsideDown(frame),
      ),
    );
    final refraction = widget.refraction;
    if (refraction != null) {
      card = CustomPaint(
        painter: GlassPainter(
          config: refraction,
          frame: frame,
          outline: _glassOutline,
        ),
        child: card,
      );
    }

    // Always in the tree, so the faces keep their state when the shine
    // fades in or out; it adds no layer while nothing shows.
    final shine = showsBack && widget.backShine != null ? _backShine : _shine;
    final passes = shine.passes(frame, lights: true);
    card = ShineMask(
      passes: refraction == null ? passes : GlassPainter.shineOnGlass(passes),
      child: card,
    );

    final edge = widget.edge;
    final thick = edge != null && edge.thickness > 0;
    final bevel = thick ? edge.effectiveBevel : 0.0;
    final shape = widget.shape;
    if (RimLightPainter.lightsOf(frame).isNotEmpty) {
      final direction = Directionality.maybeOf(context);
      card = CustomPaint(
        foregroundPainter: RimLightPainter(
          frame: frame,
          borderRadius: widget.borderRadius.resolve(direction),
          shape: shape,
          outlines: _outlines,
          textDirection: direction,
          inset: bevel,
        ),
        child: card,
      );
    }
    if (widget.clipBehavior != Clip.none) {
      if (shape != null || bevel > 0) {
        card = ClipPath(
          clipper: _FaceClipper(
            shape: shape,
            borderRadius: widget.borderRadius,
            textDirection: Directionality.maybeOf(context),
            inset: bevel,
          ),
          clipBehavior: widget.clipBehavior,
          child: card,
        );
      } else {
        card = ClipRRect(
          borderRadius: widget.borderRadius,
          clipBehavior: widget.clipBehavior,
          child: card,
        );
      }
    }

    final transform = _transformFor(frame, pose);
    final bend = widget.bend;
    if (thick) {
      card = _buildThickCard(card, frame, transform, edge);
    } else if (bend != null && refraction == null) {
      card = BendSurface(
        bend: bend,
        frame: frame,
        transform: transform,
        alignment: widget.tilt.pivot,
        shadow: widget.shadow == null ? null : _shadowDecoration(frame),
        child: card,
      );
    } else {
      if (widget.shadow != null) {
        card = _buildShadow(frame, card);
      }
      card = _onGlass(
        frame,
        transform,
        Transform(
          alignment: widget.tilt.pivot,
          transform: transform,
          child: card,
        ),
      );
    }
    if (widget.animation == null && _animation == null) return card;
    return Transform.translate(
      offset: pose.offset,
      child: CustomPaint(
        foregroundPainter: pose.sparkle > 0 && pose.sparkle < 1
            ? SparklePainter(pose.sparkle)
            : null,
        child: Opacity(opacity: pose.opacity, child: card),
      ),
    );
  }

  GlassOutline get _glassOutline => GlassOutline(
    shape: widget.shape,
    borderRadius: widget.borderRadius,
    textDirection: Directionality.maybeOf(context),
  );

  /// Puts [card], placed by [transform], on glass if the card has a
  /// [TiltShineCard.refraction].
  Widget _onGlass(TiltFrame frame, Matrix4 transform, Widget card) {
    final refraction = widget.refraction;
    if (refraction == null || !_faceVisible(frame)) return card;
    return RefractionSurface(
      config: _quality == TiltQuality.low
          ? refraction.copyWith(useShader: false)
          : refraction,
      frame: frame,
      outline: _glassOutline,
      clipper: _FaceClipper(
        shape: widget.shape,
        borderRadius: widget.borderRadius,
        textDirection: Directionality.maybeOf(context),
        inset: widget.edge?.effectiveBevel ?? 0,
      ),
      transform: transform,
      alignment: widget.tilt.pivot,
      child: card,
    );
  }

  Widget _buildShadow(TiltFrame frame, [Widget? child]) {
    final decoration = _shadowDecoration(frame);
    return widget.refraction == null
        ? DecoratedBox(decoration: decoration, child: child)
        : GlassShadow(
            decoration: decoration,
            outline: _glassOutline,
            child: child,
          );
  }

  Matrix4 _transformFor(TiltFrame frame, TiltPose pose) {
    final config = widget.tilt;
    return TiltMath.transform(
      tilt: frame.tilt,
      maxAngleRadians: config.maxAngleRadians,
      perspective: config.perspective,
      // The glow of an animation lights the card up without growing it.
      scale: (1 + (config.hoverScale - 1) * _presence.value) * pose.scale,
      spinRadians: frame.spin * math.pi / 180,
      spinXRadians: frame.spinX * math.pi / 180,
    );
  }

  /// The [TiltShineCard.shadow], which must be set.
  BoxShadow _boxShadow(TiltFrame frame) {
    final light = widget.light;
    return widget.shadow!.toBoxShadow(
      light == null
          ? frame.tilt
          : TiltMath.clampTilt(frame.tilt + light.position),
    );
  }

  Decoration _shadowDecoration(TiltFrame frame) {
    final shadows = [_boxShadow(frame)];
    final shape = widget.shape;
    return shape == null
        ? BoxDecoration(borderRadius: widget.borderRadius, boxShadow: shadows)
        : ShapeDecoration(shape: shape, shadows: shadows);
  }

  /// Builds a card with thickness, painted back to front: the shadow under
  /// the far face, the walls that face the viewer, then the visible face.
  Widget _buildThickCard(
    Widget face,
    TiltFrame frame,
    Matrix4 transform,
    EdgeConfig edge,
  ) {
    final half = edge.thickness / 2;
    // The viewer is toward -z: the front face sits at -half and the back at
    // +half, so the visible face is the one nearer the viewer.
    final faceZ = frame.showsBack ? half : -half;
    Matrix4 at(double z) =>
        transform.multiplied(Matrix4.translationValues(0, 0, z));
    final pivot = widget.tilt.pivot;
    final direction = Directionality.maybeOf(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (widget.shadow != null)
          Positioned.fill(
            child: Transform(
              alignment: pivot,
              transform: at(-faceZ),
              child: _buildShadow(frame),
            ),
          ),
        Positioned.fill(
          child: CustomPaint(
            painter: CardEdgePainter(
              transform: transform,
              perspective: widget.tilt.perspective,
              edge: edge,
              borderRadius: widget.borderRadius.resolve(direction),
              shape: widget.shape,
              outlines: _outlines,
              textDirection: direction,
              light: widget.light,
              pivot: pivot,
            ),
          ),
        ),
        _onGlass(
          frame,
          at(faceZ),
          Transform(alignment: pivot, transform: at(faceZ), child: face),
        ),
      ],
    );
  }
}

/// Clips a face to the card's outline, scaled down by [inset] on each side
/// to make room for a bevel, as [CardEdgePainter] does.
class _FaceClipper extends CustomClipper<Path> {
  const _FaceClipper({
    required this.shape,
    required this.borderRadius,
    required this.textDirection,
    required this.inset,
  });

  final ShapeBorder? shape;
  final BorderRadiusGeometry borderRadius;
  final TextDirection? textDirection;
  final double inset;

  @override
  Path getClip(Size size) {
    final rect = Offset.zero & size;
    final path =
        shape?.getOuterPath(rect, textDirection: textDirection) ??
        (Path()..addRRect(borderRadius.resolve(textDirection).toRRect(rect)));
    if (inset <= 0 || size.isEmpty) return path;
    final sx = math.max(0.0, 1 - 2 * inset / size.width);
    final sy = math.max(0.0, 1 - 2 * inset / size.height);
    return path.transform(
      (Matrix4.translationValues(
        size.width / 2 * (1 - sx),
        size.height / 2 * (1 - sy),
        0,
      )..multiply(Matrix4.diagonal3Values(sx, sy, 1))).storage,
    );
  }

  @override
  bool shouldReclip(_FaceClipper oldClipper) =>
      oldClipper.shape != shape ||
      oldClipper.borderRadius != borderRadius ||
      oldClipper.textDirection != textDirection ||
      oldClipper.inset != inset;
}

/// Counts seconds from [start] until [end].
class _Clock extends Simulation {
  _Clock(this.start, this.end);

  final double start;
  final double end;

  @override
  double x(double time) => math.min(start + time, end);

  @override
  double dx(double time) => 1;

  @override
  bool isDone(double time) => start + time >= end;
}

/// A clock that runs until a spring has brought the tilt back to flat.
class _TiltSpring extends Simulation {
  _TiltSpring(SpringDescription spring, Offset from, Offset velocity)
    : _x = SpringSimulation(spring, from.dx, 0, velocity.dx),
      _y = SpringSimulation(spring, from.dy, 0, velocity.dy);

  final SpringSimulation _x;
  final SpringSimulation _y;

  Offset tiltAt(double time) =>
      TiltMath.clampTilt(Offset(_x.x(time), _y.x(time)));

  @override
  double x(double time) => time;

  @override
  double dx(double time) => 1;

  @override
  bool isDone(double time) => _x.isDone(time) && _y.isDone(time);
}

/// One face of the card. A hidden face keeps its size and state, but is not
/// painted, hit-tested, focused or read by screen readers.
class _Face extends StatelessWidget {
  const _Face({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => Visibility(
    visible: visible,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    // Newer Flutter versions exclude focus here too, but not all that this
    // package supports.
    child: ExcludeFocus(excluding: !visible, child: child),
  );
}
