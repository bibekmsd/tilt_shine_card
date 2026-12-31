import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controllers/tilt_controller.dart';
import '../models/spin_config.dart';
import '../utils/tilt_math.dart';
import 'card_reveal.dart';

/// Builds what lies over the card in a [CardInspector]. It is built again
/// when the zoom or the pan changes.
typedef InspectorOverlayBuilder =
    Widget Function(BuildContext context, CardInspectorController controller);

/// Controls a [CardInspector], and tells its listeners when the zoom or the
/// pan changes.
class CardInspectorController extends ChangeNotifier {
  _CardInspectorState? _state;

  /// The zoom. `1` is the card's own size.
  double get zoom => _state?._zoom ?? 1;

  /// How far the card is moved from the middle, in logical pixels.
  Offset get pan => _state?._shownPan ?? Offset.zero;

  /// The controller of the card, to turn it from code, or `null` if this
  /// controller is not attached.
  TiltShineController? get card => _state?._card;

  /// Zooms to [zoom], within the limits of the inspector. What is at
  /// [focalPoint], counted from the middle of the inspector, stays in place.
  void zoomTo(
    double zoom, {
    Offset focalPoint = Offset.zero,
    bool animate = true,
  }) => _state?._zoomTo(zoom, focalPoint, animate: animate);

  /// Moves the card to [pan] from the middle, as far as its zoom lets it. A
  /// card that is not zoomed in stays in the middle.
  void panTo(Offset pan, {bool animate = true}) =>
      _state?._show(_state!._zoom, pan, animate: animate);

  /// Goes back to the initial zoom, with the front of the card in the
  /// middle.
  void reset({bool animate = true}) => _state?._reset(animate: animate);

  void _changed() => notifyListeners();
}

/// Lets the user look at a card from all sides: drag to turn it freely,
/// pinch or scroll to zoom, drag with two fingers to move it while it is
/// zoomed in, double-tap to zoom in and out.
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
/// It fills the space it is given and centres the card in it. A zoomed card
/// can be moved until its edge reaches the middle, so it is never lost. The
/// card's own touch input, and that of widgets on it, is off.
/// [showCardInspector] opens one over the whole screen.
///
/// Screen readers can zoom it like a slider. For keyboards, see [focusable].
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
    this.controller,
    this.initialZoom = 1,
    this.doubleTapZoom = 2,
    this.enableZoom = true,
    this.enablePan = true,
    this.enableRotation = true,
    this.direction = SpinDirection.both,
    this.focusable = false,
    this.focusNode,
    this.autofocus = false,
    this.backgroundBuilder,
    this.overlayBuilder,
  }) : assert(minZoom > 0 && minZoom <= 1),
       assert(maxZoom >= 1),
       assert(sensitivity > 0),
       assert(initialZoom > 0),
       assert(doubleTapZoom > 0);

  /// Builds the card. It must pass on the controller it is given.
  final ControlledCardBuilder builder;

  /// The smallest zoom.
  final double minZoom;

  /// The largest zoom.
  final double maxZoom;

  /// Degrees of rotation per logical pixel dragged.
  final double sensitivity;

  /// Whether the card turns on to its nearest face when it is let go. When
  /// false it stays at the angle where it was left. The arrow keys always
  /// leave it at its angle.
  final bool snapToFace;

  /// Called when the space around the card is tapped.
  final VoidCallback? onTapOutside;

  /// Optional controller to zoom and move the card from code.
  final CardInspectorController? controller;

  /// The zoom to start with.
  final double initialZoom;

  /// The zoom that a double tap goes to, and back from.
  final double doubleTapZoom;

  /// Whether the user can zoom.
  final bool enableZoom;

  /// Whether the user can move the card while it is zoomed in.
  final bool enablePan;

  /// Whether the user can turn the card. When false, one finger moves it as
  /// two do.
  final bool enableRotation;

  /// Which ways the user can turn the card.
  final SpinDirection direction;

  /// Whether the inspector can take keyboard focus. The arrow keys then turn
  /// the card, plus and minus zoom, and `0` resets.
  final bool focusable;

  /// Optional focus node, used when [focusable] is true.
  final FocusNode? focusNode;

  /// Whether the inspector requests focus when first built, if [focusable].
  final bool autofocus;

  /// Builds what lies behind the card. It gets no touches.
  final WidgetBuilder? backgroundBuilder;

  /// Builds what lies over the card, such as a close button or the zoom.
  /// Touches beside its widgets go to the card.
  ///
  /// ```dart
  /// overlayBuilder: (context, controller) => Align(
  ///   alignment: Alignment.bottomCenter,
  ///   child: Text('${(controller.zoom * 100).round()} %'),
  /// ),
  /// ```
  final InspectorOverlayBuilder? overlayBuilder;

  @override
  State<CardInspector> createState() => _CardInspectorState();
}

class _CardInspectorState extends State<CardInspector>
    with SingleTickerProviderStateMixin {
  static const double _keyTurn = 15;
  static const double _keyPan = 40;
  static const double _zoomStep = 1.25;
  static const Duration _keyDuration = Duration(milliseconds: 160);

  final TiltShineController _card = TiltShineController();
  final GlobalKey _cardKey = GlobalKey();
  late final AnimationController _zooming;
  late CardInspectorController _controller;

  late double _zoom = _limitZoom(widget.initialZoom);
  // Where the card was moved to. A card that is turned away or laid out
  // smaller may show closer to the middle: see [_shownPan].
  Offset _pan = Offset.zero;
  Size _cardSize = Size.zero;
  double _startZoom = 1;
  int _pointers = 0;
  (double, Offset) _zoomFrom = (1, Offset.zero);
  (double, Offset) _zoomGoal = (1, Offset.zero);

  // The angles the last arrow key turns the card to, and when it was hit.
  Offset _keyGoal = Offset.zero;
  Duration? _keyTime;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// The zoom that a card pinched smaller springs back to.
  double get _restZoom => math.min(1, _limitZoom(widget.initialZoom));

  double _limitZoom(double zoom) => zoom.clamp(widget.minZoom, widget.maxZoom);

  @override
  void initState() {
    super.initState();
    _zooming = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(_onZoomTick);
    _attach();
  }

  @override
  void didUpdateWidget(CardInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      _attach();
    }
    if (oldWidget.minZoom != widget.minZoom ||
        oldWidget.maxZoom != widget.maxZoom) {
      _zooming.stop();
      _zoom = _limitZoom(_zoom);
    }
  }

  @override
  void dispose() {
    _detach(widget.controller);
    _zooming.dispose();
    _card.dispose();
    super.dispose();
  }

  void _attach() {
    _controller = widget.controller ?? CardInspectorController();
    _controller._state = this;
  }

  void _detach(CardInspectorController? given) {
    if (identical(_controller._state, this)) _controller._state = null;
    if (given == null) _controller.dispose();
  }

  // ---- Zoom and pan ----

  /// How far a card of [size] may be moved from the middle, so that the
  /// middle of the inspector always lies on it. A card that is not zoomed in
  /// stays in the middle, and the way there is free of jumps.
  Offset _panLimit(Size size, double zoom) {
    final reach = math.max(0.0, math.min(zoom, 3 * (zoom - 1))) / 2;
    return Offset(size.width, size.height) * reach;
  }

  static Offset _limitPan(Offset pan, Offset limit) => Offset(
    pan.dx.clamp(-limit.dx, limit.dx),
    pan.dy.clamp(-limit.dy, limit.dy),
  );

  /// The pan that shows for a card of [size]. Seen from the side a card is
  /// narrow, so it comes closer to the middle as it turns.
  Offset _panFor(Size size) {
    if (_pan == Offset.zero) return _pan;
    final frame = _card.frame;
    final y = frame.spin * math.pi / 180, x = frame.spinX * math.pi / 180;
    final seen = Size(
      size.width * math.cos(y).abs(),
      size.height * math.cos(x).abs() +
          size.width * (math.sin(x) * math.sin(y)).abs(),
    );
    final flat = _panLimit(size, _zoom), turned = _panLimit(seen, _zoom);
    return _limitPan(
      _pan,
      Offset(math.min(flat.dx, turned.dx), math.min(flat.dy, turned.dy)),
    );
  }

  Offset get _shownPan => _panFor(_cardSize);

  Offset _onCardLayout(Size size) {
    _cardSize = size;
    return _panFor(size);
  }

  void _setView(double zoom, Offset pan) {
    if (zoom == _zoom && pan == _pan) return;
    setState(() {
      _zoom = zoom;
      _pan = pan;
    });
    _controller._changed();
  }

  void _onZoomTick() {
    final t = Curves.easeOutCubic.transform(_zooming.value);
    _setView(
      _zoomFrom.$1 + (_zoomGoal.$1 - _zoomFrom.$1) * t,
      Offset.lerp(_zoomFrom.$2, _zoomGoal.$2, t)!,
    );
  }

  /// Goes to a zoom and pan, as far as they are allowed.
  void _show(double zoom, Offset pan, {required bool animate}) {
    final to = _limitZoom(zoom);
    _zoomFrom = (_zoom, _shownPan);
    _zoomGoal = (to, _limitPan(pan, _panLimit(_cardSize, to)));
    if (!animate || _reduceMotion) {
      _zooming.stop();
      _setView(_zoomGoal.$1, _zoomGoal.$2);
    } else {
      _zooming.forward(from: 0);
    }
  }

  /// Zooms around [focal], counted from the middle, and moves the card by
  /// [move].
  void _zoomTo(
    double zoom,
    Offset focal, {
    Offset move = Offset.zero,
    required bool animate,
  }) {
    final to = _limitZoom(zoom);
    final around = widget.enablePan ? focal : Offset.zero;
    _show(
      to,
      around - (around - move - _shownPan) * (to / _zoom),
      animate: animate,
    );
  }

  /// Zooms in or out by one step, from the zoom that is being animated to.
  void _step({required bool larger}) => _zoomTo(
    (_zooming.isAnimating ? _zoomGoal.$1 : _zoom) *
        (larger ? _zoomStep : 1 / _zoomStep),
    Offset.zero,
    animate: true,
  );

  void _reset({required bool animate}) {
    _show(widget.initialZoom, Offset.zero, animate: animate);
    final moves = animate && !_reduceMotion;
    _keyTime = null;
    _card
      ..showFront(
        duration: moves ? const Duration(milliseconds: 450) : Duration.zero,
      )
      ..reset(animate: moves);
  }

  /// [local] counted from the middle of the inspector.
  Offset _fromMiddle(Offset local) =>
      local - (context.size ?? Size.zero).center(Offset.zero);

  // ---- Turning ----

  /// The angles, around the vertical and the horizontal axis, of a card at
  /// [from] that is dragged by [degrees]. The side toward the viewer follows
  /// the finger. Upside down, the card's vertical axis is upside down too.
  Offset _turned(Offset from, Offset degrees) {
    final flipped = math.cos(from.dy * math.pi / 180) < 0;
    final dx = widget.direction == SpinDirection.vertical ? 0.0 : degrees.dx;
    final dy = widget.direction == SpinDirection.horizontal ? 0.0 : degrees.dy;
    return Offset(from.dx + (flipped ? dx : -dx), from.dy + dy);
  }

  Offset get _angles => Offset(_card.spin, _card.spinX);

  void _turnTo(Offset angles, Duration duration) {
    final animate = duration > Duration.zero && !_reduceMotion;
    _card
      ..spinTo(
        angles.dx,
        animate: animate,
        duration: duration,
        curve: Curves.easeOutCubic,
      )
      ..spinXTo(
        angles.dy,
        animate: animate,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
  }

  // ---- Input ----

  void _onScaleStart(ScaleStartDetails details) {
    _startZoom = _zoom;
    _pointers = details.pointerCount;
    _keyTime = null;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    _pointers = details.pointerCount;
    if (details.pointerCount == 1 && widget.enableRotation) {
      _turnTo(
        _turned(_angles, details.focalPointDelta * widget.sensitivity),
        Duration.zero,
      );
      return;
    }
    _zoomTo(
      widget.enableZoom && details.pointerCount > 1
          ? _startZoom * details.scale
          : _zoom,
      _fromMiddle(details.localFocalPoint),
      move: widget.enablePan ? details.focalPointDelta : Offset.zero,
      animate: false,
    );
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (_pointers > 1) {
      if (_zoom < _restZoom) _show(_restZoom, Offset.zero, animate: true);
      return;
    }
    if (!widget.enableRotation) return;
    // Carry on with the speed of the finger for a moment.
    final speed = _reduceMotion
        ? Offset.zero
        : details.velocity.pixelsPerSecond * widget.sensitivity * 0.25;
    var to = _turned(_angles, speed);
    if (widget.snapToFace) {
      to = Offset(TiltMath.nearestFace(to.dx), TiltMath.nearestFace(to.dy));
    }
    _turnTo(to, const Duration(milliseconds: 650));
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (!widget.enableZoom) return;
    final double factor;
    if (event is PointerScrollEvent) {
      factor = math.exp(-event.scrollDelta.dy / 400);
    } else if (event is PointerScaleEvent) {
      factor = event.scale;
    } else {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _zoomTo(
        _zoom * factor,
        _fromMiddle(event.localPosition),
        animate: false,
      ),
    );
  }

  void _onDoubleTap() => _show(
    _zoom > 1.01 ? 1 : widget.doubleTapZoom,
    Offset.zero,
    animate: true,
  );

  void _onTapUp(TapUpDetails details) {
    final box = _cardKey.currentContext?.findRenderObject();
    if (box is! RenderBox) return;
    final local = box.globalToLocal(details.globalPosition);
    if (!(Offset.zero & box.size).contains(local)) widget.onTapOutside?.call();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        // Such as the zoom of a browser.
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        return _onArrow(const Offset(-1, 0), event.timeStamp);
      case LogicalKeyboardKey.arrowRight:
        return _onArrow(const Offset(1, 0), event.timeStamp);
      case LogicalKeyboardKey.arrowUp:
        return _onArrow(const Offset(0, -1), event.timeStamp);
      case LogicalKeyboardKey.arrowDown:
        return _onArrow(const Offset(0, 1), event.timeStamp);
      // Plus is on the same key as equals on many keyboards.
      case LogicalKeyboardKey.add ||
              LogicalKeyboardKey.equal ||
              LogicalKeyboardKey.numpadAdd
          when widget.enableZoom:
        _step(larger: true);
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract
          when widget.enableZoom:
        _step(larger: false);
      case LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0:
        _reset(animate: true);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _onArrow(Offset way, Duration time) {
    if (widget.enableRotation) {
      // Keys in quick succession, as from a key held down, add up although
      // the card is still turning to the last angle.
      final last = _keyTime;
      final from = last != null && time - last < _keyDuration
          ? _keyGoal
          : _angles;
      final to = _turned(from, way * _keyTurn);
      if (to == from) return KeyEventResult.ignored;
      _keyGoal = to;
      _keyTime = time;
      _turnTo(to, _keyDuration);
      return KeyEventResult.handled;
    }
    if (!widget.enablePan) return KeyEventResult.ignored;
    _show(_zoom, _shownPan + way * _keyPan, animate: false);
    return KeyEventResult.handled;
  }

  // ---- Build ----

  String _percent(double zoom) => '${(_limitZoom(zoom) * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final zooms = widget.enableZoom;
    final view = Listener(
      onPointerSignal: _onPointerSignal,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: _onScaleStart,
        onScaleUpdate: _onScaleUpdate,
        onScaleEnd: _onScaleEnd,
        onDoubleTap: zooms ? _onDoubleTap : null,
        onTapUp: widget.onTapOutside == null ? null : _onTapUp,
        child: Center(
          child: ListenableBuilder(
            listenable: _card,
            builder: (context, child) =>
                _CardView(zoom: _zoom, panFor: _onCardLayout, child: child),
            child: KeyedSubtree(
              key: _cardKey,
              child: IgnorePointer(child: widget.builder(context, _card)),
            ),
          ),
        ),
      ),
    );
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus && widget.focusable,
      canRequestFocus: widget.focusable,
      skipTraversal: !widget.focusable,
      includeSemantics: widget.focusable,
      onKeyEvent: widget.focusable ? _onKey : null,
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child:
                  widget.backgroundBuilder?.call(context) ??
                  const SizedBox.shrink(),
            ),
          ),
          Semantics(
            container: true,
            value: zooms ? _percent(_zoom) : null,
            increasedValue: zooms ? _percent(_zoom * _zoomStep) : null,
            decreasedValue: zooms ? _percent(_zoom / _zoomStep) : null,
            onIncrease: zooms ? () => _step(larger: true) : null,
            onDecrease: zooms ? () => _step(larger: false) : null,
            child: view,
          ),
          if (widget.overlayBuilder case final overlay?)
            Positioned.fill(child: overlay(context, _controller)),
        ],
      ),
    );
  }
}

/// Zooms and moves the card. How far it may move depends on its size, which
/// is only known at layout.
class _CardView extends SingleChildRenderObjectWidget {
  const _CardView({required this.zoom, required this.panFor, super.child});

  final double zoom;
  final Offset Function(Size size) panFor;

  @override
  _RenderCardView createRenderObject(BuildContext context) =>
      _RenderCardView(zoom, panFor);

  @override
  void updateRenderObject(BuildContext context, _RenderCardView renderObject) =>
      renderObject.configure(zoom, panFor);
}

class _RenderCardView extends RenderTransform {
  _RenderCardView(this._zoom, this._panFor)
    : super(transform: Matrix4.identity(), alignment: Alignment.center);

  double _zoom;
  Offset Function(Size size) _panFor;
  Size? _laidOut;

  void configure(double zoom, Offset Function(Size size) panFor) {
    _zoom = zoom;
    _panFor = panFor;
    if (_laidOut case final size?) _apply(size);
  }

  @override
  void performLayout() {
    super.performLayout();
    _apply(_laidOut = Size.copy(size));
  }

  void _apply(Size size) {
    final pan = _panFor(size);
    transform = Matrix4.translationValues(pan.dx, pan.dy, 0)
      ..multiply(Matrix4.diagonal3Values(_zoom, _zoom, 1));
  }
}

/// Opens a [CardInspector] over the whole screen. Tapping beside the card,
/// the Escape key and the system's back gesture close it. The arrow keys turn
/// the card, plus and minus zoom and `0` resets, unless [keyboard] is false.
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
/// For the other parameters, see [CardInspector]. A close button:
///
/// ```dart
/// overlayBuilder: (context, controller) => SafeArea(
///   child: Align(
///     alignment: Alignment.topRight,
///     child: CloseButton(onPressed: () => Navigator.of(context).pop()),
///   ),
/// ),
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
  CardInspectorController? controller,
  double minZoom = 0.6,
  double initialZoom = 1,
  double doubleTapZoom = 2,
  double sensitivity = 0.5,
  bool enableZoom = true,
  bool enablePan = true,
  bool enableRotation = true,
  SpinDirection direction = SpinDirection.both,
  bool keyboard = true,
  WidgetBuilder? backgroundBuilder,
  InspectorOverlayBuilder? overlayBuilder,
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
    controller: controller,
    minZoom: minZoom,
    initialZoom: initialZoom,
    doubleTapZoom: doubleTapZoom,
    sensitivity: sensitivity,
    enableZoom: enableZoom,
    enablePan: enablePan,
    enableRotation: enableRotation,
    direction: direction,
    focusable: keyboard,
    autofocus: keyboard,
    backgroundBuilder: backgroundBuilder,
    overlayBuilder: overlayBuilder,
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
        // A background would not cover the screen while it grows.
        scale: Tween<double>(
          begin: backgroundBuilder == null ? 0.85 : 1,
          end: 1,
        ).animate(curved),
        child: child,
      ),
    );
  },
);
