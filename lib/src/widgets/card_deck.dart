import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Controls a [CardDeck].
class CardDeckController extends ChangeNotifier {
  _CardDeckState? _state;

  /// The index of the card on top, or `null` if the deck is empty or this
  /// controller is not attached.
  int? get topIndex {
    final order = _state?._order;
    return order == null || order.isEmpty ? null : order.first;
  }

  /// The indices of the cards in the deck, from the top down.
  List<int> get order => List.unmodifiable(_state?._order ?? const <int>[]);

  /// Whether the cards are fanned out.
  bool get isFanned => _state?._fanned ?? false;

  /// Sends the top card away, to the left or, with [toRight], to the right.
  void next({bool toRight = false}) => _state?._next(toRight: toRight);

  /// Brings back the card that was sent away last.
  void previous() => _state?._previous();

  /// Mixes the cards. Pass a seeded [random] for a repeatable order.
  void shuffle([math.Random? random]) => _state?._shuffle(random);

  /// Spreads the cards out like a hand of cards. Tapping one brings it to
  /// the top.
  void fan() => _state?._setFanned(true);

  /// Puts fanned cards back into a stack.
  void collapse() => _state?._setFanned(false);

  void _changed() => notifyListeners();
}

/// A stack of cards that can be swiped, shuffled and fanned out.
///
/// ```dart
/// SizedBox(
///   width: 360,
///   height: 420,
///   child: CardDeck(
///     cardSize: const Size(220, 310),
///     itemCount: cards.length,
///     itemBuilder: (context, index) => TiltShineCard(child: cards[index]),
///   ),
/// )
/// ```
///
/// The deck centres its cards. Make it larger than [cardSize] if the cards
/// should fan out: what lies outside the deck shows, but cannot be tapped.
///
/// The top card is swiped sideways, so do not give the cards a `spin` that
/// is swiped the same way. With the platform's reduce-motion setting on,
/// cards change places at once.
class CardDeck extends StatefulWidget {
  /// Creates a deck.
  const CardDeck({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.cardSize,
    this.controller,
    this.visibleCards = 4,
    this.stackOffset = const Offset(0, 14),
    this.stackScale = 0.05,
    this.fanAngle = 50,
    this.fanScale = 0.7,
    this.loop = true,
    this.duration = const Duration(milliseconds: 380),
    this.nextLabel = 'Next card',
    this.onTopChanged,
    this.onSwiped,
  }) : assert(itemCount >= 0),
       assert(visibleCards > 0);

  /// The number of cards.
  final int itemCount;

  /// Builds the card at an index. Cards keep their state while they are
  /// among the ones that show.
  final IndexedWidgetBuilder itemBuilder;

  /// The size of each card.
  final Size cardSize;

  /// Optional controller to turn over, shuffle and fan the cards from code.
  final CardDeckController? controller;

  /// How many cards show at once, stacked or fanned.
  final int visibleCards;

  /// How far each card sticks out from under the one above it.
  final Offset stackOffset;

  /// How much smaller each card is than the one above it.
  final double stackScale;

  /// The angle between the first and the last fanned card, in degrees.
  final double fanAngle;

  /// The scale of fanned cards.
  final double fanScale;

  /// Whether cards that are swiped away go to the bottom of the deck. When
  /// false they leave it.
  final bool loop;

  /// How long cards take to move.
  final Duration duration;

  /// The label of the accessibility action that sends the top card away.
  final String nextLabel;

  /// Called with the index of the new top card, or `null` when the deck has
  /// run out.
  final ValueChanged<int?>? onTopChanged;

  /// Called with the index of a card that was sent away, and whether it went
  /// to the right.
  final void Function(int index, {required bool toRight})? onSwiped;

  @override
  State<CardDeck> createState() => _CardDeckState();
}

class _CardDeckState extends State<CardDeck> with TickerProviderStateMixin {
  // Moves the top card: back into place, or away.
  late final AnimationController _move;
  // From 0, a stack, to 1, a fan. Unbounded, because it overshoots.
  late final AnimationController _fan;
  // Runs while the cards are shuffled.
  late final AnimationController _mix;
  late final Listenable _changes;

  late final List<int> _order;
  // Cards that have left a deck that does not loop, and the side they left.
  final List<(int, bool)> _gone = [];
  List<int>? _mixFrom;

  Offset _drag = Offset.zero;
  Offset _dragStart = Offset.zero;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  bool _dragging = false;
  VoidCallback? _afterMove;
  bool _fanned = false;

  Duration get _duration =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? Duration.zero
      : widget.duration;

  @override
  void initState() {
    super.initState();
    _move = AnimationController(vsync: this)..addListener(_onMoveTick);
    _fan = AnimationController.unbounded(vsync: this);
    _mix = AnimationController(vsync: this);
    _changes = Listenable.merge([_move, _fan, _mix]);
    _order = List.generate(widget.itemCount, (i) => i);
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(CardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
    if (oldWidget.itemCount != widget.itemCount) {
      _finishMove();
      _mix.value = 0;
      _mixFrom = null;
      final count = widget.itemCount;
      _order.removeWhere((i) => i >= count);
      _gone.removeWhere((g) => g.$1 >= count);
      // New cards go to the bottom.
      for (var i = oldWidget.itemCount; i < count; i++) {
        _order.add(i);
      }
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _move.dispose();
    _fan.dispose();
    _mix.dispose();
    super.dispose();
  }

  void _onMoveTick() {
    _drag = Offset.lerp(
      _from,
      _to,
      Curves.easeOutCubic.transform(_move.value),
    )!;
  }

  /// Moves the top card from where it is to [target], then calls [after].
  void _moveTo(Offset target, {VoidCallback? after}) {
    _from = _drag;
    _to = target;
    _afterMove = after;
    final duration = _duration;
    if (duration == Duration.zero) {
      _finishMove();
      return;
    }
    _move
      ..duration = duration
      ..forward(from: 0).then((_) {
        if (mounted) _finishMove();
      });
  }

  /// Jumps to the end of the move that is going on, if any.
  void _finishMove() {
    final after = _afterMove;
    _afterMove = null;
    if (_move.isAnimating || after != null) {
      _move.stop();
      _drag = _to;
    }
    after?.call();
    if (mounted) setState(() {});
  }

  Offset _away({required bool toRight}) =>
      Offset(widget.cardSize.width * (toRight ? 1.6 : -1.6), _drag.dy * 1.5);

  void _topChanged() {
    widget.controller?._changed();
    widget.onTopChanged?.call(_order.isEmpty ? null : _order.first);
  }

  void _next({required bool toRight}) {
    if (_fanned) _setFanned(false);
    _finishMove();
    if (_order.isEmpty || (widget.loop && _order.length < 2)) {
      _moveTo(Offset.zero);
      return;
    }
    _moveTo(
      _away(toRight: toRight),
      after: () {
        final index = _order.removeAt(0);
        if (widget.loop) {
          _order.add(index);
        } else {
          _gone.add((index, toRight));
        }
        _drag = Offset.zero;
        widget.onSwiped?.call(index, toRight: toRight);
        _topChanged();
      },
    );
  }

  void _previous() {
    _finishMove();
    var toRight = false;
    if (widget.loop) {
      if (_order.length < 2) return;
      _order.insert(0, _order.removeLast());
    } else {
      if (_gone.isEmpty) return;
      final (index, side) = _gone.removeLast();
      _order.insert(0, index);
      toRight = side;
    }
    _drag = _away(toRight: toRight);
    _moveTo(Offset.zero);
    _topChanged();
  }

  void _shuffle(math.Random? random) {
    if (_order.length < 2) return;
    _finishMove();
    _drag = Offset.zero;
    final before = List.of(_order);
    // A shuffle that changes nothing looks like a bug.
    do {
      _order.shuffle(random);
    } while (_same(before, _order));
    final duration = _duration * 2;
    if (duration == Duration.zero) {
      setState(() {});
    } else {
      setState(() => _mixFrom = before);
      _mix
        ..duration = duration
        ..forward(from: 0).then((_) {
          if (mounted) setState(() => _mixFrom = null);
        });
    }
    if (before.first != _order.first) {
      _topChanged();
    } else {
      widget.controller?._changed();
    }
  }

  static bool _same(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _setFanned(bool value) {
    if (_fanned == value) return;
    _finishMove();
    setState(() => _fanned = value);
    final target = value ? 1.0 : 0.0;
    final duration = _duration;
    if (duration == Duration.zero) {
      _fan.value = target;
    } else {
      _fan.animateTo(
        target,
        duration: duration,
        curve: value ? Curves.easeOutBack : Curves.easeInOutCubic,
      );
    }
    widget.controller?._changed();
  }

  /// Brings a tapped card of the fan to the top.
  void _pick(int index) {
    final changes = _order.first != index;
    _order
      ..remove(index)
      ..insert(0, index);
    _setFanned(false);
    if (changes) _topChanged();
  }

  void _onDragStart(DragStartDetails details) {
    _finishMove();
    if (_order.isEmpty) return;
    _dragging = true;
    _dragStart = details.globalPosition;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    setState(() => _drag = details.globalPosition - _dragStart);
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    final speed = details.primaryVelocity ?? 0;
    final fling = speed.abs() > 600 && speed.sign == _drag.dx.sign;
    if (fling || _drag.dx.abs() > widget.cardSize.width * 0.4) {
      _next(toRight: _drag.dx > 0);
    } else {
      _moveTo(Offset.zero);
    }
  }

  void _onDragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _moveTo(Offset.zero);
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      minWidth: widget.cardSize.width,
      minHeight: widget.cardSize.height,
    ),
    child: AnimatedBuilder(
      animation: _changes,
      builder: (context, _) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: _buildCards(context),
      ),
    ),
  );

  List<Widget> _buildCards(BuildContext context) {
    final mix = _mixFrom == null ? 1.0 : _mix.value;
    // Halfway through shuffling, the cards are apart and change places.
    final layers = mix < 0.5 ? _mixFrom! : _order;
    // One more than show, for the card that comes up from below.
    final count = math.min(layers.length, widget.visibleCards + 1);
    // How far the top card is out of the way.
    final leaving = (_drag.dx.abs() / (widget.cardSize.width * 0.8)).clamp(
      0.0,
      1.0,
    );
    return [
      for (var i = count - 1; i >= 0; i--)
        _buildCard(context, layers[i], i, mix, leaving),
    ];
  }

  Widget _buildCard(
    BuildContext context,
    int index,
    int layer,
    double mix,
    double leaving,
  ) {
    final fan = _fan.value;
    final top = layer == 0;
    var depth = layer.toDouble();
    var offset = Offset.zero;
    var turn = 0.0;
    if (mix < 1) {
      final before = _mixFrom!.indexOf(index), after = _order.indexOf(index);
      depth = before + (after - before) * Curves.easeInOut.transform(mix);
      final side = index.isEven ? 1 : -1;
      final apart = math.sin(math.pi * mix);
      offset = Offset(widget.cardSize.width * 0.55 * side * apart, 0);
      turn = 0.12 * side * apart;
    } else if (top) {
      offset = _drag;
      turn = _drag.dx / widget.cardSize.width * 0.22;
    } else {
      depth -= leaving;
    }

    final last = widget.visibleCards - 1;
    final opacity = (last + 1 - depth).clamp(0.0, 1.0);
    final shown = math.min(_order.length, widget.visibleCards);
    final place = shown < 2 ? 0.0 : 0.5 - math.min(depth, last) / (shown - 1);
    final angle = place * widget.fanAngle * math.pi / 180 * fan;
    final stackScale = math.max(0.0, 1 - widget.stackScale * depth);
    final scale = stackScale + (widget.fanScale - stackScale) * fan;

    final transform = Matrix4.identity();
    final shift = offset + widget.stackOffset * depth * (1 - fan);
    transform
      ..multiply(Matrix4.translationValues(shift.dx, shift.dy, 0))
      ..rotateZ(turn)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1));

    Widget card = SizedBox.fromSize(
      size: widget.cardSize,
      child: widget.itemBuilder(context, index),
    );
    // Same widgets for every card, so it keeps its state when it moves.
    card = IgnorePointer(ignoring: !top || _fanned, child: card);
    card = ExcludeFocus(excluding: !top, child: card);
    card = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _fanned ? () => _pick(index) : null,
      onHorizontalDragStart: top && !_fanned ? _onDragStart : null,
      onHorizontalDragUpdate: top && !_fanned ? _onDragUpdate : null,
      onHorizontalDragEnd: top && !_fanned ? _onDragEnd : null,
      onHorizontalDragCancel: top && !_fanned ? _onDragCancel : null,
      excludeFromSemantics: !_fanned,
      dragStartBehavior: DragStartBehavior.down,
      child: card,
    );
    card = Semantics(
      container: true,
      customSemanticsActions: top && !_fanned
          ? {
              CustomSemanticsAction(label: widget.nextLabel): () =>
                  _next(toRight: false),
            }
          : null,
      child: card,
    );
    return Transform.rotate(
      key: ValueKey(index),
      // The fan opens around a point below the cards.
      angle: angle,
      alignment: const Alignment(0, 2.4),
      // Transforms go outside: every other widget refuses taps beyond the
      // place where the card was laid out.
      child: Transform(
        alignment: Alignment.center,
        transform: transform,
        child: IgnorePointer(
          ignoring: !top && !_fanned,
          child: ExcludeSemantics(
            excluding: !top && !_fanned,
            child: Opacity(opacity: opacity, child: card),
          ),
        ),
      ),
    );
  }
}
