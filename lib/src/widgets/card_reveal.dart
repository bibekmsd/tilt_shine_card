import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../controllers/tilt_controller.dart';
import '../models/tilt_animation.dart';

/// Builds a card that uses [controller].
typedef ControlledCardBuilder =
    Widget Function(BuildContext context, TiltShineController controller);

/// Shows a card face down and turns it over with a burst of sparkles when it
/// is tapped: for rewards, achievements and card packs.
///
/// ```dart
/// CardReveal(
///   onRevealed: () => print('Got it!'),
///   builder: (context, controller) => TiltShineCard(
///     controller: controller,
///     back: const MyCardBack(),
///     child: const MyPrize(),
///   ),
/// )
/// ```
///
/// The card needs a [TiltShineCard.back]; it is what shows at first. For an
/// entrance without a hidden side, use [TiltAnimation.reveal] instead.
class CardReveal extends StatefulWidget {
  /// Creates a card to reveal.
  const CardReveal({
    super.key,
    required this.builder,
    this.controller,
    this.revealOnTap = true,
    this.autoRevealAfter,
    this.duration = const Duration(milliseconds: 1500),
    this.turns = 1,
    this.sparkles = true,
    this.semanticLabel = 'Reveal card',
    this.onRevealed,
  }) : assert(turns >= 0);

  /// Builds the card. It must pass on the controller it is given.
  final ControlledCardBuilder builder;

  /// Lets you [CardRevealController.reveal] the card yourself.
  final CardRevealController? controller;

  /// Whether tapping the card reveals it.
  final bool revealOnTap;

  /// Reveals the card by itself after this time, if set.
  final Duration? autoRevealAfter;

  /// How long turning the card over takes.
  final Duration duration;

  /// Full turns the card makes besides the half turn to its front.
  final int turns;

  /// Whether sparkles fly out as the front appears.
  final bool sparkles;

  /// The label of the button that a hidden card is to screen readers.
  final String semanticLabel;

  /// Called when the front is fully shown.
  final VoidCallback? onRevealed;

  @override
  State<CardReveal> createState() => _CardRevealState();
}

/// Reveals and hides the card of a [CardReveal].
class CardRevealController extends ChangeNotifier {
  _CardRevealState? _state;

  /// Whether the card is, or is being, revealed.
  bool get isRevealed => _state?._revealed ?? false;

  /// Turns the card to its front. Completes when it is there.
  Future<void> reveal() => _state?._reveal() ?? Future<void>.value();

  /// Turns the card face down again.
  void hide() => _state?._hide();

  void _changed() => notifyListeners();
}

class _CardRevealState extends State<CardReveal> {
  final TiltShineController _card = TiltShineController()
    ..spinTo(180, animate: false);
  bool _revealed = false;
  Timer? _timer;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    final after = widget.autoRevealAfter;
    if (after != null) _timer = Timer(after, () => unawaited(_reveal()));
  }

  @override
  void didUpdateWidget(CardReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (widget.controller?._state == this) widget.controller?._state = null;
    _card.dispose();
    super.dispose();
  }

  Future<void> _reveal() async {
    if (_revealed || !mounted) return;
    _timer?.cancel();
    setState(() => _revealed = true);
    widget.controller?._changed();
    if (_reduceMotion) {
      _card.showFront(duration: Duration.zero);
    } else {
      await _card.play(
        _TurnOver(
          duration: widget.duration,
          turns: widget.turns,
          sparkles: widget.sparkles,
        ),
      );
    }
    // Hidden again, or gone, in the meantime.
    if (!mounted || !_revealed) return;
    // The animation did not run, or was cut short.
    if (_card.showsBack) _card.showFront();
    widget.onRevealed?.call();
  }

  void _hide() {
    if (!_revealed || !mounted) return;
    setState(() => _revealed = false);
    widget.controller?._changed();
    _card
      ..stop()
      ..showBack(
        duration: _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 700),
      );
  }

  @override
  Widget build(BuildContext context) {
    final hidden = !_revealed;
    final tappable = hidden && widget.revealOnTap;
    void reveal() => unawaited(_reveal());
    return Semantics(
      container: true,
      button: tappable ? true : null,
      label: hidden ? widget.semanticLabel : null,
      onTap: tappable ? reveal : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: tappable ? reveal : null,
        // The front must not be read, or turned to, before it is revealed.
        child: ExcludeSemantics(
          excluding: hidden,
          child: AbsorbPointer(
            absorbing: hidden,
            child: widget.builder(context, _card),
          ),
        ),
      ),
    );
  }
}

/// From the back to the front: it crouches, whirls round and lands with a
/// burst of sparkles. Ends half a turn from where it began.
class _TurnOver extends TiltAnimation {
  const _TurnOver({
    required super.duration,
    required this.turns,
    required this.sparkles,
  }) : super(repeat: false, pauseOnInteraction: false);

  final int turns;
  final bool sparkles;

  @override
  TiltPose poseAt(double t) {
    double part(double from, double to, Curve curve) =>
        curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));
    final crouch = math.sin(math.pi * part(0, 0.25, Curves.easeInOut));
    final jump = math.sin(math.pi * part(0.15, 0.85, Curves.easeInOut));
    return TiltPose(
      spin: (180 + 360 * turns) * part(0.12, 0.75, Curves.easeInOutCubic),
      scale: 1 - 0.07 * crouch + 0.14 * jump,
      glow: jump,
      sparkle: sparkles ? part(0.45, 1, Curves.linear) : 0,
    );
  }

  @override
  List<Object?> get props => [turns, sparkles];
}
