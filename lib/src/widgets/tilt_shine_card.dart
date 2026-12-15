import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../controllers/tilt_controller.dart';
import '../models/shadow_config.dart';
import '../models/shine_config.dart';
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

  @override
  State<TiltShineCard> createState() => _TiltShineCardState();
}

class _TiltShineCardState extends State<TiltShineCard>
    with TickerProviderStateMixin, ShineEffectStateMixin<TiltShineCard>
    implements TiltControllerHost {
  late final AnimationController _motion;
  late final AnimationController _presence;
  late final ValueNotifier<Offset> _tilt;
  late final Listenable _repaint;

  final GlobalKey _captureKey = GlobalKey();
  final GlobalKey _childKey = GlobalKey();

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  Curve _curve = Curves.linear;
  int? _activePointer;
  bool _hovering = false;

  bool get _frozen => widget.controller?.isFrozen ?? false;

  @override
  ShineConfig get shineConfig => widget.shine;

  @override
  void initState() {
    super.initState();
    _tilt = ValueNotifier(widget.controller?.tilt ?? Offset.zero)
      ..addListener(_notifyController);
    _motion = AnimationController(vsync: this)..addListener(_onMotionTick);
    _presence = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: widget.tilt.resetDuration,
    )..addListener(_notifyController);
    _repaint = Listenable.merge([_tilt, _presence]);
    widget.controller?.attach(this);
    syncShineEffect();
  }

  @override
  void didUpdateWidget(TiltShineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(this);
      widget.controller?.attach(this);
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
    widget.controller?.detach(this);
    _motion.dispose();
    _presence.dispose();
    _tilt.dispose();
    super.dispose();
  }

  // ---- Motion ----

  void _onMotionTick() {
    final t = _curve.transform(_motion.value);
    _tilt.value = Offset.lerp(_from, _to, t)!;
  }

  void _notifyController() => widget.controller?.handleHostChanged();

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
    if (_frozen) return;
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

  // ---- TiltControllerHost ----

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
  }) => _animateTo(tilt, duration, curve);

  @override
  void handleFreezeChanged(bool frozen, {required bool reset}) {
    if (frozen) {
      _activePointer = null;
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
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    return MouseRegion(
      onHover: _onHover,
      onExit: _onExit,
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
            builder: _buildCard,
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, Widget? child) {
    final config = widget.tilt;
    final frame = TiltFrame(
      tilt: _tilt.value,
      presence: _presence.value,
      maxAngle: config.maxAngle,
    );

    Widget card = TiltScope(frame: frame, child: child!);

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
      ),
      child: card,
    );
  }
}
