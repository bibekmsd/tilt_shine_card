import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../controllers/tilt_controller.dart';
import '../models/shadow_config.dart';
import '../models/shine_config.dart';
import '../models/spin_config.dart';
import '../models/tilt_config.dart';
import '../utils/card_capture.dart';
import '../utils/tilt_math.dart';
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
class TiltShineCard extends StatefulWidget {
  /// Creates an interactive card.
  const TiltShineCard({
    super.key,
    required this.child,
    this.controller,
    this.tilt = const TiltConfig(),
    this.shine = const ShineConfig(),
    this.shadow,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.clipBehavior = Clip.antiAlias,
    this.spin,
    this.back,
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

  /// Corner radius used to clip the child, the shine and the shadow.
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

  void _notifyController() {
    final controller = widget.controller;
    if (controller != null) notifyTiltHostChanged(controller);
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
    _presence.reverse();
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
      _spinning = false;
      _presence.reverse();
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
    final front = KeyedSubtree(key: _childKey, child: widget.child);
    final back = widget.back == null
        ? null
        : KeyedSubtree(key: _backKey, child: widget.back!);
    final spinEnabled = widget.spin != null;
    return MouseRegion(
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
  }

  static final Matrix4 _mirror = Matrix4.rotationY(math.pi);

  /// Shows [front] or [back] depending on the spin. Faces seen from behind
  /// are mirrored back so they read correctly. The tree has the same shape
  /// with or without a back, and whichever way the card faces, so both faces
  /// keep their state when the spin or [TiltShineCard.back] changes.
  Widget _buildFaces(Widget front, Widget? back, bool showsBack) {
    // Without a back, the front shows on both sides.
    final frontVisible = back == null || !showsBack;
    final mirrorFront = back == null && showsBack;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Visibility.maintain(
          visible: frontVisible,
          child: Transform(
            alignment: Alignment.center,
            transform: mirrorFront ? _mirror : Matrix4.identity(),
            child: front,
          ),
        ),
        Positioned.fill(
          child: Visibility.maintain(
            visible: back != null && showsBack,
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
      child: _buildFaces(front, back, frame.showsBack),
    );

    if (widget.shine.type != ShineType.none) {
      card = ShaderMask(
        blendMode: widget.shine.effectiveBlendMode,
        shaderCallback: (bounds) => shineShader(bounds, frame),
        child: card,
      );
    }

    if (widget.clipBehavior != Clip.none) {
      card = ClipRRect(
        borderRadius: widget.borderRadius,
        clipBehavior: widget.clipBehavior,
        child: card,
      );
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

    final scale = 1 + (config.hoverScale - 1) * frame.presence;
    return Transform(
      alignment: Alignment.center,
      transform: TiltMath.transform(
        tilt: frame.tilt,
        maxAngleRadians: config.maxAngleRadians,
        perspective: config.perspective,
        scale: scale,
        spinRadians: frame.spin * math.pi / 180,
      ),
      child: card,
    );
  }
}
