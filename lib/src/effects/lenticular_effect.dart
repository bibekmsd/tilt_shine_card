import 'package:flutter/widgets.dart';

import '../widgets/tilt_scope.dart';

/// Shows a different child at each angle, like a ribbed lenticular print.
///
/// The first child shows with the card turned fully left (or up), the last
/// one fully right (or down). In between, one picture takes over from the
/// other in fine strips.
///
/// ```dart
/// TiltShineCard(
///   child: TiltLenticular(children: [dayArtwork, nightArtwork]),
/// )
/// ```
///
/// All children are laid out at the same size and keep their state. Only
/// the one that shows most receives taps and is read by screen readers.
class TiltLenticular extends StatelessWidget {
  /// Creates a lenticular picture.
  const TiltLenticular({
    super.key,
    required this.children,
    this.axis = Axis.horizontal,
    this.lensWidth = 5,
    this.transition = 0.5,
  }) : assert(lensWidth > 0),
       assert(transition > 0 && transition <= 1);

  /// The pictures, from one end of the tilt to the other. At least one.
  final List<Widget> children;

  /// The direction of the tilt that changes the picture. The strips run
  /// across it.
  final Axis axis;

  /// Width of the strips, in logical pixels.
  final double lensWidth;

  /// How much of the way between two pictures is spent changing, from just
  /// above 0 (sudden) to 1 (all the way).
  final double transition;

  @override
  Widget build(BuildContext context) {
    assert(children.isNotEmpty, 'TiltLenticular needs at least one child.');
    final tilt = TiltScope.of(context).tilt;
    final along = axis == Axis.horizontal ? tilt.dx : tilt.dy;
    final position =
        (along.clamp(-1.0, 1.0) + 1) / 2 * (children.length - 1).toDouble();
    final lower = position.floor().clamp(0, children.length - 1);
    // How far the next picture has taken over.
    final next = ((position - lower - 0.5) / transition + 0.5).clamp(0.0, 1.0);
    final main = next > 0.5 ? lower + 1 : lower;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        for (var i = 0; i < children.length; i++)
          Visibility(
            visible: (i == lower && next < 1) || (i == lower + 1 && next > 0),
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: IgnorePointer(
              ignoring: i != main,
              child: ExcludeSemantics(
                excluding: i != main,
                child: ClipPath(
                  clipper: i == lower + 1 && next < 1
                      ? _LensClipper(next, lensWidth, axis)
                      : null,
                  clipBehavior: i == lower + 1 && next < 1
                      ? Clip.hardEdge
                      : Clip.none,
                  child: children[i],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LensClipper extends CustomClipper<Path> {
  const _LensClipper(this.share, this.lensWidth, this.axis);

  final double share;
  final double lensWidth;
  final Axis axis;

  @override
  Path getClip(Size size) {
    final path = Path();
    final length = axis == Axis.horizontal ? size.width : size.height;
    for (var at = 0.0; at < length; at += lensWidth) {
      path.addRect(
        axis == Axis.horizontal
            ? Rect.fromLTWH(at, 0, lensWidth * share, size.height)
            : Rect.fromLTWH(0, at, size.width, lensWidth * share),
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_LensClipper oldClipper) =>
      oldClipper.share != share ||
      oldClipper.lensWidth != lensWidth ||
      oldClipper.axis != axis;
}
