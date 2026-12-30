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
import '../models/edge_config.dart';
import '../models/shadow_config.dart';
import '../models/shine_config.dart';
import '../models/spin_config.dart';
import '../models/tilt_config.dart';
import '../utils/card_capture.dart';
import '../utils/tilt_math.dart';
import 'card_edge.dart';
import 'shine_layer.dart';
import 'tilt_scope.dart';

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
/// With a [back], assistive technologies get a "Flip card" action (see
/// [flipActionLabel]). Set [focusable] to let keyboard users focus the card
/// and flip it with Enter or Space.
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
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.clipBehavior = Clip.antiAlias,
    this.spin,
    this.back,
    this.semanticLabel,
    this.flipActionLabel = 'Flip card',
    this.focusable = false,
    this.focusNode,
    this.autofocus = false,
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

  @override
  State<TiltShineCard> createState() => _TiltShineCardState();
}

class _TiltShineCardState extends State<TiltShineCard>
    with TickerProviderStateMixin, ShineEffectStateMixin<TiltShineCard>
    implements TiltControllerHost {
  late final AnimationController _motion;
  late final AnimationController _presence;
  late final ValueNotifier<Offset> _tilt;
  late final AnimationController _spin;
  late final Listenable _repaint;

  final GlobalKey _captureKey = GlobalKey();
  final GlobalKey _childKey = GlobalKey();
  final GlobalKey _backKey = GlobalKey();

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  Curve _curve = Curves.linear;
  int? _activePointer;
  bool _hovering = false;
  bool _spinning = false;
  bool _focused = false;
  bool _notifyScheduled = false;

  // The scrollables around the card and their offsets when the finger that
  // tilts it went down.
  final List<(ScrollPosition, double)> _scrolling = [];

  bool get _frozen => widget.controller?.isFrozen ?? false;

  bool get _reduceMotion =>
      widget.tilt.respectReducedMotion &&
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  ShineConfig get shineConfig => widget.shine;

  @override
  void initState() {
    super.initState();
    _tilt = ValueNotifier(Offset.zero)..addListener(_notifyController);
    _motion = AnimationController(vsync: this)..addListener(_onMotionTick);
    _presence = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: widget.tilt.resetDuration,
    )..addListener(_notifyController);
    _spin = AnimationController.unbounded(vsync: this)
      ..addListener(_notifyController);
    _repaint = Listenable.merge([_tilt, _presence, _spin]);
    // Applies the controller's stored tilt, spin and frozen state.
    _attach(widget.controller);
    syncShineEffect();
  }

  @override
  void didUpdateWidget(TiltShineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      // The new controller's stored tilt, spin and frozen state win.
      _attach(widget.controller);
    }
    _presence.reverseDuration = widget.tilt.resetDuration;
    if (oldWidget.tilt.axis != widget.tilt.axis ||
        oldWidget.tilt.invert != widget.tilt.invert) {
      _animateTo(
        Offset.zero,
        widget.tilt.resetDuration,
        widget.tilt.resetCurve,
      );
    }
    syncShineEffect();
  }

  @override
  void dispose() {
    _unwatchScrolling();
    _detach(widget.controller);
    _motion.dispose();
    _presence.dispose();
    _spin.dispose();
    _tilt.dispose();
    super.dispose();
  }

  // ---- Motion ----

  void _onMotionTick() {
    final t = _curve.transform(_motion.value);
    _tilt.value = Offset.lerp(_from, _to, t)!;
  }

  void _attach(TiltShineController? controller) {
    if (controller != null) attachTiltHost(controller, this);
  }

  void _detach(TiltShineController? controller) {
    if (controller != null) detachTiltHost(controller, this);
  }

  /// Tells the controller's listeners that the card moved, once per frame.
  ///
  /// Tilt, presence and spin animations tick in the same frame, so while
  /// tickers run the notification is deferred to a microtask, which still
  /// runs before that frame builds. Changes outside a frame, such as
  /// `setTilt(animate: false)`, notify immediately.
  void _notifyController() {
    final controller = widget.controller;
    if (controller == null) return;
    if (SchedulerBinding.instance.schedulerPhase !=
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

  void _animateTo(Offset target, Duration duration, Curve curve) {
    _motion.stop();
    if (duration == Duration.zero) {
      _from = _to = target;
      _tilt.value = target;
      return;
    }
    _from = _tilt.value;
    _to = target;
    _curve = curve;
    _motion
      ..duration = duration
      ..forward(from: 0);
  }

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
    _presence.forward();
    _animateTo(
      TiltMath.applyConfig(raw, widget.tilt),
      widget.tilt.followDuration,
      Curves.easeOut,
    );
  }

  void _release() {
    if (!_focused) _presence.reverse();
    if (_frozen) return;
    if (widget.tilt.resetOnRelease) {
      _animateTo(
        Offset.zero,
        widget.tilt.resetDuration,
        widget.tilt.resetCurve,
      );
    }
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
    if (!_accepts(event.kind)) return;
    if (event.kind != PointerDeviceKind.mouse &&
        event.pointer != _activePointer) {
      return;
    }
    _track(event.localPosition);
  }

  void _onPointerEnd(PointerEvent event) {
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
    animateSpinTo(
      TiltMath.nearestFace(_spin.value) + 180,
      duration: _reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 700),
      curve: Curves.easeInOutCubic,
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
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
    } else if (!_hovering && _activePointer == null) {
      _presence.reverse();
    }
  }

  // ---- Spin ----

  void _onSpinStart(DragStartDetails details) {
    if (_frozen) return;
    _spinning = true;
    _spin.stop();
    _presence.forward();
    // Level the card so the spin reads clearly.
    _animateTo(Offset.zero, widget.tilt.followDuration * 2, Curves.easeOut);
  }

  void _onSpinUpdate(DragUpdateDetails details) {
    final config = widget.spin;
    if (!_spinning || config == null) return;
    _spin.value -= details.delta.dx * config.sensitivity;
  }

  void _onSpinEnd(DragEndDetails details) {
    final config = widget.spin;
    if (!_spinning || config == null) return;
    _spinning = false;
    final current = _spin.value;
    if (_reduceMotion) {
      // No momentum: settle on the nearest face quickly, or stay put.
      if (config.snapToFace) {
        _spin.animateTo(
          TiltMath.nearestFace(current),
          duration: const Duration(milliseconds: 150),
        );
      }
      return;
    }
    final velocity = -details.velocity.pixelsPerSecond.dx * config.sensitivity;
    if (config.snapToFace) {
      final target = TiltMath.nearestFace(current + velocity * config.momentum);
      _spin
          .animateWith(
            SpringSimulation(config.spring, current, target, velocity),
          )
          // The spring stops within a tolerance; land exactly on the face.
          .then((_) {
            if (mounted) _spin.value = target;
          });
    } else if (velocity != 0) {
      _spin.animateWith(FrictionSimulation(config.friction, current, velocity));
    }
  }

  void _onSpinCancel() {
    if (!_spinning) return;
    _onSpinEnd(DragEndDetails());
  }

  // ---- TiltControllerHost ----

  @override
  double get currentSpin => _spin.value;

  @override
  void animateSpinTo(
    double degrees, {
    required Duration duration,
    required Curve curve,
  }) {
    if (duration == Duration.zero) {
      _spin.value = degrees;
    } else {
      _spin.animateTo(degrees, duration: duration, curve: curve);
    }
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
    var t = switch (config.axis) {
      TiltAxis.both => tilt,
      TiltAxis.horizontal => Offset(tilt.dx, 0),
      TiltAxis.vertical => Offset(0, tilt.dy),
    };
    if (source == TiltSource.sensor) {
      // Sensors are input, like touch.
      if (_frozen || _spinning || _reduceMotion) return;
      if (config.invert) t = -t;
    }
    _animateTo(t, duration, curve);
  }

  @override
  void handleFreezeChanged(bool frozen, {required bool reset}) {
    if (frozen) {
      _activePointer = null;
      _unwatchScrolling();
      _spinning = false;
      if (!_focused) _presence.reverse();
    } else if (reset && widget.tilt.resetOnRelease) {
      _animateTo(
        Offset.zero,
        widget.tilt.resetDuration,
        widget.tilt.resetCurve,
      );
    }
  }

  @override
  Future<ui.Image> captureImage({
    required double pixelRatio,
    EdgeInsets? padding,
  }) {
    final boundary = _captureKey.currentContext?.findRenderObject();
    if (boundary is! RenderCaptureBoundary || !boundary.hasSize) {
      throw StateError('The card has not been laid out yet.');
    }
    return boundary.capture(
      pixelRatio: pixelRatio,
      padding: padding ?? _defaultCapturePadding(boundary.size),
    );
  }

  EdgeInsets _defaultCapturePadding(Size size) {
    // Room for corners lifted toward the viewer by the perspective.
    final scale = math.max(widget.tilt.hoverScale, 1.0);
    var pad = size.longestSide * (0.08 + widget.tilt.maxAngle / 300) * scale;
    final edge = widget.edge;
    if (edge != null) pad += edge.thickness * scale;
    final shadow = widget.shadow;
    if (shadow != null) {
      pad = math.max(
        pad,
        shadow.blurRadius +
            shadow.spreadRadius +
            shadow.offset.distance +
            shadow.maxShift,
      );
    }
    return EdgeInsets.all(pad.ceilToDouble());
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
    final spinEnabled = widget.spin != null;
    final card = MouseRegion(
      onHover: _onHover,
      onExit: _onExit,
      child: GestureDetector(
        onHorizontalDragStart: spinEnabled ? _onSpinStart : null,
        onHorizontalDragUpdate: spinEnabled ? _onSpinUpdate : null,
        onHorizontalDragEnd: spinEnabled ? _onSpinEnd : null,
        onHorizontalDragCancel: spinEnabled ? _onSpinCancel : null,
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
      customSemanticsActions: back == null
          ? null
          : {CustomSemanticsAction(label: widget.flipActionLabel): _flip},
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus && widget.focusable,
        canRequestFocus: widget.focusable,
        skipTraversal: !widget.focusable,
        includeSemantics: widget.focusable,
        onKeyEvent: _onKey,
        onFocusChange: _onFocusChange,
        child: card,
      ),
    );
  }

  static final Matrix4 _mirror = Matrix4.rotationY(math.pi);

  /// Whether the face turned toward the viewer can be seen. Each face of a
  /// thick card lies half the thickness from the card's center, so close to
  /// edge-on the viewer is in front of neither and sees only the edge.
  bool _faceVisible(TiltFrame frame) {
    final edge = widget.edge;
    if (edge == null || edge.thickness <= 0) return true;
    final facing =
        math.cos(frame.angleX * math.pi / 180) *
        math.cos((frame.spin + frame.angleY) * math.pi / 180);
    return facing.abs() > widget.tilt.perspective * edge.thickness / 2;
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
            transform: mirrorFront ? _mirror : Matrix4.identity(),
            child: front,
          ),
        ),
        Positioned.fill(
          child: _Face(
            visible: faceVisible && back != null && showsBack,
            child: Transform(
              alignment: Alignment.center,
              transform: _mirror,
              child: back ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(Widget front, Widget? back) {
    final config = widget.tilt;
    final frame = TiltFrame(
      tilt: _tilt.value,
      presence: _presence.value,
      maxAngle: config.maxAngle,
      spin: _spin.value,
    );

    Widget card = TiltScope(
      frame: frame,
      child: _buildFaces(
        front,
        back,
        showsBack: frame.showsBack,
        faceVisible: _faceVisible(frame),
      ),
    );

    // Always in the tree, so the faces keep their state when the shine
    // fades in or out; it adds no layer while nothing shows.
    card = ShineMask(
      active: shineVisible(frame),
      blendMode: widget.shine.effectiveBlendMode,
      shaderCallback: (bounds) => shineShader(bounds, frame),
      child: card,
    );

    if (widget.clipBehavior != Clip.none) {
      card = ClipRRect(
        borderRadius: widget.borderRadius,
        clipBehavior: widget.clipBehavior,
        child: card,
      );
    }

    final scale = 1 + (config.hoverScale - 1) * frame.presence;
    final transform = TiltMath.transform(
      tilt: frame.tilt,
      maxAngleRadians: config.maxAngleRadians,
      perspective: config.perspective,
      scale: scale,
      spinRadians: frame.spin * math.pi / 180,
    );

    final edge = widget.edge;
    if (edge != null && edge.thickness > 0) {
      return _buildThickCard(card, frame, transform, edge);
    }

    final shadow = widget.shadow;
    if (shadow != null) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          boxShadow: [shadow.toBoxShadow(frame.tilt)],
        ),
        child: card,
      );
    }

    return Transform(
      alignment: Alignment.center,
      transform: transform,
      child: card,
    );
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
    final borderRadius = widget.borderRadius.resolve(
      Directionality.maybeOf(context),
    );
    final shadow = widget.shadow;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (shadow != null)
          Positioned.fill(
            child: Transform(
              alignment: Alignment.center,
              transform: at(-faceZ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  boxShadow: [shadow.toBoxShadow(frame.tilt)],
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: CustomPaint(
            painter: CardEdgePainter(
              transform: transform,
              perspective: widget.tilt.perspective,
              thickness: edge.thickness,
              borderRadius: borderRadius,
              color: edge.color,
              shading: edge.shading,
            ),
          ),
        ),
        Transform(
          alignment: Alignment.center,
          transform: at(faceZ),
          child: face,
        ),
      ],
    );
  }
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
