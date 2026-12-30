import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../controllers/tilt_controller.dart';
import '../utils/tilt_math.dart';
import 'card_reveal.dart';

/// Lets the user look at a card from all sides: drag to turn it freely,
/// pinch or scroll to zoom, double-tap to zoom in and out.
///
/// ```dart
/// CardInspector(
///   builder: (context, controller) => TiltShineCard(
///     controller: controller,
///     back: const MyCardBack(),
///     child: const MyCustomCard(),
///   ),
/// )
/// ```
///
/// It fills the space it is given and centres the card in it. The card's own
/// touch input, and that of widgets on it, is off. [showCardInspector] opens
/// one over the whole screen.
class CardInspector extends StatefulWidget {
  /// Creates an inspector.
  const CardInspector({
    super.key,
    required this.builder,
    this.minZoom = 0.6,
    this.maxZoom = 4,
    this.sensitivity = 0.5,
    this.snapToFace = true,
    this.onTapOutside,
  }) : assert(minZoom > 0 && minZoom <= 1),
       assert(maxZoom >= 1),
       assert(sensitivity > 0);

  /// Builds the card. It must pass on the controller it is given.
  final ControlledCardBuilder builder;

  /// The smallest zoom.
  final double minZoom;

  /// The largest zoom.
  final double maxZoom;

  /// Degrees of rotation per logical pixel dragged.
  final double sensitivity;

  /// Whether the card turns on to its nearest face when it is let go. When
  /// false it stays at the angle where it was left.
  final bool snapToFace;

  /// Called when the space around the card is tapped.
  final VoidCallback? onTapOutside;

  @override
  State<CardInspector> createState() => _CardInspectorState();
}

class _CardInspectorState extends State<CardInspector>
    with SingleTickerProviderStateMixin {
  final TiltShineController _card = TiltShineController();
  final GlobalKey _cardKey = GlobalKey();
  late final AnimationController _zooming;

  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _startZoom = 1;
  int _pointers = 0;
  (double, Offset) _zoomFrom = (1, Offset.zero);
  (double, Offset) _zoomTo = (1, Offset.zero);

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void initState() {
    super.initState();
    _zooming = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(_onZoomTick);
  }

  @override
  void dispose() {
    _zooming.dispose();
    _card.dispose();
    super.dispose();
  }

  void _onZoomTick() {
    final t = Curves.easeOutCubic.transform(_zooming.value);
    setState(() {
      _zoom = _zoomFrom.$1 + (_zoomTo.$1 - _zoomFrom.$1) * t;
      _pan = Offset.lerp(_zoomFrom.$2, _zoomTo.$2, t)!;
    });
  }

  void _animateZoom(double zoom, Offset pan) {
    _zoomFrom = (_zoom, _pan);
    _zoomTo = (zoom, pan);
    if (_reduceMotion) {
      _zooming.value = 1;
    } else {
      _zooming.forward(from: 0);
    }
  }

  void _setZoom(double zoom, [Offset move = Offset.zero]) {
    _zooming.stop();
    setState(() {
      _zoom = zoom.clamp(widget.minZoom, widget.maxZoom);
      // The card cannot be moved away while it fits.
      _pan = _zoom <= 1 ? Offset.zero : _pan + move;
    });
  }

  void _onScaleStart(ScaleStartDetails details) {
    _startZoom = _zoom;
    _pointers = details.pointerCount;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    _pointers = details.pointerCount;
    if (details.pointerCount > 1) {
      _setZoom(_startZoom * details.scale, details.focalPointDelta);
      return;
    }
    // The side toward the viewer follows the finger. Upside down, the
    // card's vertical axis is upside down too.
    final delta = details.focalPointDelta * widget.sensitivity;
    final flipped = math.cos(_card.spinX * math.pi / 180) < 0;
    _card
      ..spinTo(_card.spin + (flipped ? delta.dx : -delta.dx), animate: false)
      ..spinXTo(_card.spinX + delta.dy, animate: false);
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (_pointers > 1) {
      if (_zoom < 1) _animateZoom(1, Offset.zero);
      return;
    }
    // Carry on with the speed of the finger for a moment.
    final speed = _reduceMotion
        ? Offset.zero
        : details.velocity.pixelsPerSecond * widget.sensitivity * 0.25;
    final flipped = math.cos(_card.spinX * math.pi / 180) < 0;
    var y = _card.spin + (flipped ? speed.dx : -speed.dx);
    var x = _card.spinX + speed.dy;
    if (widget.snapToFace) {
      y = TiltMath.nearestFace(y);
      x = TiltMath.nearestFace(x);
    }
    const duration = Duration(milliseconds: 650);
    _card
      ..spinTo(
        y,
        animate: !_reduceMotion,
        duration: duration,
        curve: Curves.easeOutCubic,
      )
      ..spinXTo(
        x,
        animate: !_reduceMotion,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _setZoom(_zoom * math.exp(-event.scrollDelta.dy / 400)),
    );
  }

  void _onDoubleTap() =>
      _animateZoom(_zoom > 1.01 ? 1 : math.min(2, widget.maxZoom), Offset.zero);

  void _onTapUp(TapUpDetails details) {
    final box = _cardKey.currentContext?.findRenderObject();
    if (box is! RenderBox) return;
    final local = box.globalToLocal(details.globalPosition);
    if (!(Offset.zero & box.size).contains(local)) widget.onTapOutside?.call();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerSignal: _onPointerSignal,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: _onScaleStart,
      onScaleUpdate: _onScaleUpdate,
      onScaleEnd: _onScaleEnd,
      onDoubleTap: _onDoubleTap,
      onTapUp: widget.onTapOutside == null ? null : _onTapUp,
      child: Center(
        child: Transform.translate(
          offset: _pan,
          child: Transform.scale(
            scale: _zoom,
            child: KeyedSubtree(
              key: _cardKey,
              child: IgnorePointer(child: widget.builder(context, _card)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opens a [CardInspector] over the whole screen. Tapping beside the card,
/// the Escape key and the system's back gesture close it.
///
/// ```dart
/// showCardInspector(
///   context,
///   builder: (context, controller) => SizedBox(
///     width: 300,
///     height: 420,
///     child: TiltShineCard(controller: controller, child: MyCustomCard()),
///   ),
/// );
/// ```
///
/// Completes when it is closed.
Future<void> showCardInspector(
  BuildContext context, {
  required ControlledCardBuilder builder,
  Color barrierColor = const Color(0xE6000000),
  String barrierLabel = 'Close',
  double maxZoom = 4,
  bool snapToFace = true,
  bool useRootNavigator = true,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierColor: barrierColor,
  barrierLabel: barrierLabel,
  useRootNavigator: useRootNavigator,
  transitionDuration: const Duration(milliseconds: 280),
  pageBuilder: (context, _, _) => CardInspector(
    builder: builder,
    maxZoom: maxZoom,
    snapToFace: snapToFace,
    onTapOutside: () => Navigator.of(context).maybePop(),
  ),
  transitionBuilder: (context, animation, _, child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.85, end: 1).animate(curved),
        child: child,
      ),
    );
  },
);
