import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// How a [CardCarousel] places its cards.
enum CarouselLayout {
  /// On the outside of a ring: cards turn away and recede to both sides.
  ring,

  /// Side cards stand in rows behind the front one and face the middle.
  coverflow,
}

/// Controls a [CardCarousel].
///
/// It notifies its listeners whenever the carousel moves, so that dots or
/// other UI can follow [position].
class CardCarouselController extends ChangeNotifier {
  _CardCarouselState? _state;

  /// The index of the card in front, or `null` if there are no cards or
  /// this controller is not attached.
  int? get index => _state?._index;

  /// Where the carousel is, as an index: `1.5` is halfway between the
  /// second and the third card. In a carousel that loops, it is between the
  /// last and the first card from `itemCount - 1` to `itemCount`.
  double get position => _state?._wrappedPosition ?? 0;

  /// Turns to the next card. Does nothing at the end, unless it loops.
  void next() => unawaited(_state?._step(1));

  /// Turns to the previous card. Does nothing at the start, unless it loops.
  void previous() => unawaited(_state?._step(-1));

  /// Turns to the card at [index], the shorter way round if the carousel
  /// loops. Completes when it is there or something else moves the carousel.
  ///
  /// [duration] and [curve] default to the carousel's. With the platform's
  /// reduce-motion setting on, it is there at once.
  Future<void> animateTo(int index, {Duration? duration, Curve? curve}) =>
      _state?._animateToIndex(index, duration, curve) ?? Future<void>.value();

  /// Shows the card at [index] at once.
  void jumpTo(int index) =>
      unawaited(_state?._animateToIndex(index, Duration.zero, null));

  void _changed() => notifyListeners();
}

/// Cards on a ring in 3D that turns by swiping.
///
/// ```dart
/// SizedBox(
///   height: 360,
///   child: CardCarousel(
///     cardSize: const Size(200, 280),
///     itemCount: cards.length,
///     itemBuilder: (context, index) => TiltShineCard(child: cards[index]),
///   ),
/// )
/// ```
///
/// It turns by dragging or flinging it sideways, with a trackpad or the
/// horizontal wheel, with the arrow, Home and End keys, by tapping a card at
/// the side, or with a [controller]. It settles with one card in front. Only
/// the cards that show are built.
///
/// It takes the width it is given and centres its cards. What lies outside
/// it shows, but cannot be tapped; wrap it in a [ClipRect] to cut it off.
///
/// The card in front reacts to touch as usual and tilts under the finger
/// that turns the carousel; the others only react to taps, which bring them
/// to the front. A sideways drag belongs to the carousel, so a card should
/// not have a `spin` that is swiped sideways: a drag that starts on such a
/// card spins it, and the carousel only turns by its other means. Use
/// [SpinDirection.vertical], or let a tap or a button flip the card.
///
/// With the platform's reduce-motion setting on, the carousel follows the
/// finger, but changes cards at once instead of gliding.
class CardCarousel extends StatefulWidget {
  /// Creates a carousel.
  const CardCarousel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.cardSize,
    this.controller,
    this.initialIndex = 0,
    this.layout = CarouselLayout.ring,
    this.loop = false,
    this.sideCards = 2,
    this.spacing,
    this.angle,
    this.perspective = 0.001,
    this.shade = 0.45,
    this.duration = const Duration(milliseconds: 450),
    this.curve = Curves.easeOutCubic,
    this.focusable = true,
    this.focusNode,
    this.autofocus = false,
    this.semanticValue = _defaultSemanticValue,
    this.onChanged,
  }) : assert(itemCount >= 0),
       assert(initialIndex >= 0),
       assert(sideCards > 0),
       assert(spacing == null || spacing > 0),
       assert(angle == null || (angle > 0 && angle < 90)),
       assert(perspective >= 0),
       assert(shade >= 0 && shade <= 1);

  /// The number of cards.
  final int itemCount;

  /// Builds the card at an index. A card keeps its state while it is among
  /// those that show.
  final IndexedWidgetBuilder itemBuilder;

  /// The size of each card.
  final Size cardSize;

  /// Optional controller to turn the carousel from code.
  final CardCarouselController? controller;

  /// The card that is in front at first.
  final int initialIndex;

  /// How the cards are placed.
  final CarouselLayout layout;

  /// Whether the first card follows the last one. Needs at least three
  /// cards; with fewer, the carousel ends at both sides.
  final bool loop;

  /// How many cards show on each side of the front one.
  final int sideCards;

  /// The distance between the centres of the front card and the one next to
  /// it, in logical pixels before perspective. By default it follows from
  /// the width of the cards and the [layout].
  final double? spacing;

  /// In a [CarouselLayout.ring], the angle between neighbours on the ring,
  /// 28 by default; smaller angles make a wider ring. In a
  /// [CarouselLayout.coverflow], the angle of the side cards, 52 by default.
  /// In degrees.
  final double? angle;

  /// Strength of the perspective, as in `TiltConfig.perspective`.
  final double perspective;

  /// How much darker cards get to the sides, from 0 to 1.
  final double shade;

  /// How long the carousel takes to turn to the next card.
  final Duration duration;

  /// The curve of turning to another card, other than after a swipe.
  final Curve curve;

  /// Whether the carousel can take keyboard focus. The arrow keys turn it
  /// while it, or something in the card in front, has the focus.
  final bool focusable;

  /// Optional focus node, for example to show when it has the focus.
  final FocusNode? focusNode;

  /// Whether to request focus when first built, if [focusable].
  final bool autofocus;

  /// What screen readers say for the card in front, from its index and the
  /// number of cards, such as "2 of 5". Translate it for your app's
  /// languages.
  final String Function(int index, int count) semanticValue;

  /// Called with the index of the card that has come to the front, each time
  /// that changes, also for cards that only pass by.
  final ValueChanged<int>? onChanged;

  static String _defaultSemanticValue(int index, int count) =>
      '${index + 1} of $count';

  @override
  State<CardCarousel> createState() => _CardCarouselState();
}

class _CardCarouselState extends State<CardCarousel>
    with SingleTickerProviderStateMixin {
  // The position, counted in cards and not wrapped when the carousel loops.
  late final AnimationController _position;

  late final FocusNode _ownFocusNode = FocusNode(debugLabel: 'CardCarousel');
  FocusNode get _focusNode => widget.focusNode ?? _ownFocusNode;

  // Built cards, kept so that turning the carousel does not rebuild them.
  final Map<int, Widget> _cards = {};

  // Where the carousel is or is going to rest.
  int _target = 0;
  int? _index;
  bool _dragging = false;
  double _dragStart = 0;
  // The finger's way, as opposed to where the ends let the cards go.
  double _dragged = 0;
  Completer<void>? _arriving;
  Timer? _wheelIdle;

  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 170,
    damping: 26,
  );

  bool get _loops => widget.loop && widget.itemCount > 2;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// 1 if the next card comes from the right, -1 from the left.
  double get _direction =>
      Directionality.maybeOf(context) == TextDirection.rtl ? -1 : 1;

  double get _wrappedPosition =>
      _loops ? _position.value % widget.itemCount : _position.value;

  @override
  void initState() {
    super.initState();
    _target = math.max(0, math.min(widget.initialIndex, widget.itemCount - 1));
    _index = _indexAt(_target.toDouble());
    _position = AnimationController.unbounded(
      vsync: this,
      value: _target.toDouble(),
    )..addListener(_onMoved);
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(CardCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cards.clear();
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
    if (oldWidget.itemCount != widget.itemCount ||
        oldWidget.loop != widget.loop) {
      _onCountChanged();
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _wheelIdle?.cancel();
    _arrive();
    _position.dispose();
    _ownFocusNode.dispose();
    super.dispose();
  }

  /// Stays with the card that is in front, or the last one if it is gone.
  void _onCountChanged() {
    _wheelIdle?.cancel();
    _dragging = false;
    _arrive();
    final before = _index;
    final index = math.max(0, math.min(before ?? 0, widget.itemCount - 1));
    _target = index;
    _index = _indexAt(index.toDouble());
    _position
      ..removeListener(_onMoved)
      ..value = index.toDouble()
      ..addListener(_onMoved);
    // Listeners may call setState, which they cannot during a build.
    scheduleMicrotask(() {
      if (!mounted) return;
      widget.controller?._changed();
      final now = _index;
      if (now != null && now != before) widget.onChanged?.call(now);
    });
  }

  int? _indexAt(double position) {
    final count = widget.itemCount;
    if (count == 0) return null;
    final nearest = position.round();
    return _loops ? nearest % count : nearest.clamp(0, count - 1);
  }

  void _onMoved() {
    final index = _indexAt(_position.value);
    final changed = index != _index;
    _index = index;
    widget.controller?._changed();
    if (!changed || index == null) return;
    // The card that had the focus is no longer in front and loses it.
    if (_focusNode.hasFocus && !_focusNode.hasPrimaryFocus) {
      _focusNode.requestFocus();
    }
    widget.onChanged?.call(index);
  }

  // ---- Moving ----

  void _arrive() {
    final arriving = _arriving;
    _arriving = null;
    arriving?.complete();
  }

  int _bounded(int target) =>
      _loops ? target : target.clamp(0, math.max(0, widget.itemCount - 1));

  Future<void> _step(int by) => _goTo(_target + by);

  Future<void> _animateToIndex(int index, Duration? duration, Curve? curve) {
    final count = widget.itemCount;
    if (count == 0) return Future.value();
    var target = index.clamp(0, count - 1);
    if (_loops) {
      final way = (target - _target) % count;
      target = _target + (way > count / 2 ? way - count : way);
    }
    return _goTo(target, duration: duration, curve: curve);
  }

  Future<void> _goTo(int target, {Duration? duration, Curve? curve}) {
    _wheelIdle?.cancel();
    _dragging = false;
    _arrive();
    _target = _bounded(target);
    final end = _target.toDouble();
    final time = _reduceMotion ? Duration.zero : duration ?? widget.duration;
    if (time == Duration.zero || _position.value == end) {
      _position.value = end;
      return Future.value();
    }
    final arriving = _arriving = Completer<void>();
    _position
        .animateTo(end, duration: time, curve: curve ?? widget.curve)
        .whenCompleteOrCancel(() {
          if (_arriving == arriving) _arrive();
        });
    return arriving.future;
  }

  /// Settles on a card after a swipe that ended with [velocity], in cards
  /// per second.
  void _settle(double velocity) {
    final position = _position.value;
    var target = (position + velocity * 0.18).round();
    // A flick turns by one card even if it was short.
    if (velocity.abs() > 1.2 && target == _dragStart.round()) {
      target += velocity.sign.toInt();
    }
    final reach = widget.sideCards + 1;
    target = _bounded(
      target.clamp(position.round() - reach, position.round() + reach),
    );
    _target = target;
    final end = target.toDouble();
    if (_reduceMotion) {
      _position.value = end;
      return;
    }
    if (position == end) return;
    _position.animateWith(SpringSimulation(_spring, position, end, velocity))
    // The spring stops within a tolerance; land exactly on the card.
    .then((_) {
      if (mounted) _position.value = end;
    });
  }

  /// [position] held back beyond the first and the last card.
  double _resisted(double position) {
    if (_loops) return position;
    final end = math.max(0, widget.itemCount - 1).toDouble();
    final over = position < 0
        ? position
        : position > end
        ? position - end
        : 0.0;
    if (over == 0) return position;
    // Never gets further than a third of a card.
    return position - over + over.sign * (1 - 1 / (1 + over.abs())) / 3;
  }

  // ---- Input ----

  /// How far a finger moves to turn by one card.
  double get _extent => _place(1).projected(widget.perspective).abs();

  void _onDragStart(DragStartDetails details) {
    if (widget.itemCount == 0) return;
    _wheelIdle?.cancel();
    _arrive();
    _position.stop();
    _dragging = true;
    _dragStart = _dragged = _position.value;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_dragging) _dragBy(details.primaryDelta!);
  }

  void _dragBy(double pixels) {
    _dragged -= pixels * _direction / _extent;
    _position.value = _resisted(_dragged);
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    _settle(-(details.primaryVelocity ?? 0) * _direction / _extent);
  }

  void _onDragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _settle(0);
  }

  /// A horizontal wheel, or a trackpad on the web, which has no gesture end.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || widget.itemCount == 0) return;
    if (_wheel(event) == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      if (!mounted || _dragging) return;
      if (!(_wheelIdle?.isActive ?? false)) {
        _arrive();
        _position.stop();
        _dragStart = _dragged = _position.value;
      }
      _dragBy(-_wheel(event as PointerScrollEvent));
      _wheelIdle?.cancel();
      _wheelIdle = Timer(const Duration(milliseconds: 120), () => _settle(0));
    });
  }

  /// The sideways part of [event], or 0 if it is meant for scrolling up and
  /// down.
  static double _wheel(PointerScrollEvent event) {
    final delta = event.scrollDelta;
    if (delta.dx.abs() > delta.dy.abs()) return delta.dx;
    return HardwareKeyboard.instance.isShiftPressed ? delta.dy : 0;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || widget.itemCount == 0) {
      return KeyEventResult.ignored;
    }
    final right = _direction > 0 ? 1 : -1;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        unawaited(_step(right));
      case LogicalKeyboardKey.arrowLeft:
        unawaited(_step(-right));
      case LogicalKeyboardKey.home:
        unawaited(_animateToIndex(0, null, null));
      case LogicalKeyboardKey.end:
        unawaited(_animateToIndex(widget.itemCount - 1, null, null));
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---- Layout ----

  /// Where a card stands that is [distance] cards after the front one.
  _Place _place(double distance) {
    final width = widget.cardSize.width;
    final side = distance.sign, d = distance.abs();
    switch (widget.layout) {
      case CarouselLayout.ring:
        final step = (widget.angle ?? 28) * math.pi / 180;
        final radius = (widget.spacing ?? width * 1.02) / math.sin(step);
        final a = step * distance;
        return _Place(
          x: radius * math.sin(a),
          z: radius * (1 - math.cos(a)),
          turn: -a,
        );
      case CarouselLayout.coverflow:
        final turn = (widget.angle ?? 52) * math.pi / 180;
        final spacing = widget.spacing ?? width * 0.72;
        // The front card turns into its place in the row; the row itself
        // moves on in smaller steps.
        final aside = math.min(d, 1.0), along = math.max(0.0, d - 1);
        return _Place(
          x: side * (spacing * aside + width * 0.36 * along),
          z: width * (0.55 * aside + 0.12 * along),
          turn: side * aside * turn,
        );
    }
  }

  /// The cards to show, as their index and their distance from the front,
  /// furthest first.
  List<(int, double)> _visible() {
    final count = widget.itemCount;
    final position = _position.value;
    final reach = _reach;
    final cards = [
      for (
        var i = (position - reach).floor();
        i <= (position + reach).ceil();
        i++
      )
        if ((i - position).abs() < reach && (_loops || (i >= 0 && i < count)))
          (i, i - position),
    ];
    // At equal distances the order is that of the positions, so it does not
    // depend on where the list started.
    cards.sort((a, b) {
      final byDistance = b.$2.abs().compareTo(a.$2.abs());
      return byDistance != 0 ? byDistance : a.$1.compareTo(b.$1);
    });
    return [
      for (final (i, distance) in cards) (_loops ? i % count : i, distance),
    ];
  }

  /// The distance at which cards are gone. In a loop, no card may show at
  /// both ends.
  double get _reach {
    final reach = widget.sideCards + 1.0;
    return _loops ? math.min(reach, widget.itemCount / 2) : reach;
  }

  double _opacityAt(double distance) {
    final reach = _reach;
    // The last card that shows at rest shows fully.
    final last = reach.ceil() - 1;
    return ((reach - distance.abs()) / (reach - last)).clamp(0.0, 1.0);
  }

  // ---- Build ----

  @override
  Widget build(BuildContext context) {
    final count = widget.itemCount;
    final size = widget.cardSize;
    final stack = AnimatedBuilder(
      animation: _position,
      builder: (context, _) {
        final index = _index;
        final visible = _visible();
        _cards.removeWhere((i, _) => visible.every((v) => v.$1 != i));
        final Widget cards = Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Takes the width there is, so that side cards can be tapped.
            Align(heightFactor: 1, child: SizedBox.fromSize(size: size)),
            for (final (i, distance) in visible)
              _buildCard(i, distance, front: i == index),
          ],
        );
        if (index == null) return cards;
        String? value(int i) => _loops || (i >= 0 && i < count)
            ? widget.semanticValue(i % count, count)
            : null;
        final next = value(index + 1), previous = value(index - 1);
        return Semantics(
          container: true,
          explicitChildNodes: true,
          value: value(index),
          increasedValue: next,
          decreasedValue: previous,
          onIncrease: next == null ? null : () => unawaited(_step(1)),
          onDecrease: previous == null ? null : () => unawaited(_step(-1)),
          child: cards,
        );
      },
    );
    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus && widget.focusable,
      canRequestFocus: widget.focusable,
      skipTraversal: !widget.focusable,
      onKeyEvent: _onKey,
      child: Listener(
        onPointerSignal: _onPointerSignal,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: _onDragStart,
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: _onDragEnd,
          onHorizontalDragCancel: _onDragCancel,
          excludeFromSemantics: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: size.width,
              minHeight: size.height,
            ),
            child: stack,
          ),
        ),
      ),
    );
  }

  Widget _buildCard(int index, double distance, {required bool front}) {
    final card = _cards[index] ??= SizedBox.fromSize(
      size: widget.cardSize,
      // Its own context, so that what it depends on rebuilds it.
      child: Builder(builder: (context) => widget.itemBuilder(context, index)),
    );
    final place = _place(distance * _direction);
    final shade = widget.shade * (1 - 1 / (1 + distance.abs() * 1.5));
    return Transform(
      key: ValueKey(index),
      // Outermost: every other widget refuses taps beyond the place where
      // the card was laid out.
      alignment: Alignment.center,
      transform: place.transform(widget.perspective),
      child: IgnorePointer(
        ignoring: place.turn.abs() >= math.pi / 2,
        child: Opacity(
          opacity: place.turn.abs() >= math.pi / 2 ? 0 : _opacityAt(distance),
          child: _Shade(
            amount: shade,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: front
                  ? null
                  : () => unawaited(_animateToIndex(index, null, null)),
              excludeFromSemantics: true,
              child: IgnorePointer(
                ignoring: !front,
                child: ExcludeFocus(
                  excluding: !front,
                  child: ExcludeSemantics(excluding: !front, child: card),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a card stands: to the right, away from the viewer, and turned
/// around its vertical axis, in radians.
@immutable
class _Place {
  const _Place({required this.x, required this.z, required this.turn});

  final double x;
  final double z;
  final double turn;

  /// How far to the right the centre of the card appears.
  double projected(double perspective) => x / (1 + perspective * z);

  Matrix4 transform(double perspective) => Matrix4.identity()
    ..setEntry(3, 2, perspective)
    ..multiply(Matrix4.translationValues(x, 0, z))
    ..rotateY(turn);
}

/// Darkens what [child] paints, leaving what is transparent as it is.
/// Without an [amount], it costs nothing.
class _Shade extends SingleChildRenderObjectWidget {
  const _Shade({required this.amount, super.child});

  final double amount;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShade(amount);

  @override
  void updateRenderObject(BuildContext context, _RenderShade renderObject) =>
      renderObject.amount = amount;
}

class _RenderShade extends RenderProxyBox {
  _RenderShade(this._amount);

  double _amount;

  set amount(double value) {
    if (value == _amount) return;
    if ((value == 0) != (_amount == 0)) markNeedsCompositingBitsUpdate();
    _amount = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _amount > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_amount == 0) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushColorFilter(
      offset,
      ColorFilter.mode(
        Color.from(alpha: _amount, red: 0, green: 0, blue: 0),
        BlendMode.srcATop,
      ),
      super.paint,
      oldLayer: layer as ColorFilterLayer?,
    );
  }
}
