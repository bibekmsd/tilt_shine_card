import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../controllers/tilt_controller.dart';
import '../effects/parallax_effect.dart';
import '../models/tilt_quality.dart';
import '../widgets/tilt_shine_card.dart';
import 'portable_card.dart';

/// Builds a picture of a [PortableCard], or returns `null` to leave it out.
typedef PortableImageBuilder =
    Widget? Function(BuildContext context, PortableImage image);

/// Builds an element of a [PortableCard], or returns `null` to have it built
/// as usual.
typedef PortableElementBuilder =
    Widget? Function(BuildContext context, PortableElement element);

/// Shows a [PortableCard] as a [TiltShineCard].
///
/// ```dart
/// PortableCardView(
///   card: PortableCard.fromLink(link),
///   imageBuilder: (context, image) => image.uri.host == 'cdn.example.com'
///       ? PortableCardView.networkImage(context, image)
///       : null,
/// )
/// ```
///
/// It has the size of the card, or is scaled down to the space it is given.
class PortableCardView extends StatefulWidget {
  /// Creates a view of [card].
  const PortableCardView({
    super.key,
    required this.card,
    this.controller,
    this.imageBuilder,
    this.elementBuilder,
    this.textStyle,
    this.quality = TiltQuality.high,
    this.focusable = false,
  });

  /// The card to show.
  final PortableCard card;

  /// Optional controller. The card then starts as the controller says, not
  /// in its [PortableCard.pose]: use [PortableCard.createController] to get
  /// one that has it.
  final TiltShineController? controller;

  /// Builds the pictures of the card. Without it, or when it returns `null`,
  /// a plain area shows and nothing is loaded.
  ///
  /// A card from a link can name any address, and loading a picture tells
  /// its server who looks at the card. Check the address, then use
  /// [networkImage] or a widget of your own.
  final PortableImageBuilder? imageBuilder;

  /// Builds elements your way, above all each [PortableCustom]. The widget
  /// is given the size of the element's rectangle, and its rotation and
  /// depth.
  final PortableElementBuilder? elementBuilder;

  /// The style that the texts start from, for example with a font family.
  /// Their size, weight, colour and letter spacing come from the card.
  final TextStyle? textStyle;

  /// How much work the card may do to draw its shine.
  final TiltQuality quality;

  /// Whether the card can take keyboard focus. See
  /// [TiltShineCard.focusable].
  final bool focusable;

  /// Loads [image] from the network, for [imageBuilder].
  static Widget networkImage(BuildContext context, PortableImage image) =>
      Image.network(
        image.url,
        fit: image.fit,
        errorBuilder: (_, _, _) => const _NoImage(),
      );

  @override
  State<PortableCardView> createState() => _PortableCardViewState();
}

class _PortableCardViewState extends State<PortableCardView> {
  TiltShineController? _own;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _own = widget.card.createController();
  }

  @override
  void didUpdateWidget(PortableCardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != null) {
      _own?.dispose();
      _own = null;
    } else if (_own == null || oldWidget.card.pose != widget.card.pose) {
      _own?.dispose();
      _own = widget.card.createController();
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final back = card.back;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox.fromSize(
        size: card.size,
        child: TiltShineCard(
          controller: widget.controller ?? _own,
          tilt: card.tilt,
          shine: card.shine,
          backShine: card.backShine,
          spin: card.spin,
          edge: card.edge,
          shadow: card.shadow,
          light: card.light,
          shape: card.shape == PortableOutline.rectangle
              ? null
              : card.shape.toBorder(cornerRadius: card.cornerRadius),
          borderRadius: BorderRadius.circular(card.cornerRadius),
          animation: card.animation?.toAnimation(card.animationDuration),
          semanticLabel: card.semanticLabel,
          quality: widget.quality,
          focusable: widget.focusable,
          back: back == null ? null : _Face(back, widget),
          child: _Face(card.front, widget),
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(this.face, this.view);

  final PortableFace face;
  final PortableCardView view;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: CustomPaint(
          painter: _FillPainter(
            face.fill,
            PortableOutline.rectangle.toBorder(),
          ),
        ),
      ),
      for (final element in face.elements) _place(context, element),
    ],
  );

  Widget _place(BuildContext context, PortableElement element) {
    final size = view.card.size;
    final rect = element.rect;
    Widget child =
        view.elementBuilder?.call(context, element) ??
        switch (element) {
          PortableText() => _text(element, rect?.width ?? size.width),
          PortableImage() => _image(context, element),
          PortableShape() => CustomPaint(
            painter: _FillPainter(
              element.fill,
              element.shape.toBorder(cornerRadius: element.cornerRadius),
              element.stroke,
            ),
          ),
          _ => const SizedBox.shrink(),
        };
    if (element.rotation != 0) {
      child = Transform.rotate(
        angle: element.rotation * math.pi / 180,
        child: child,
      );
    }
    final depth = element.depth;
    if (depth != 0) {
      child = TiltParallax(
        depth: depth,
        scale: rect == null ? 1 + 2 * depth.abs() / size.shortestSide : 1,
        child: child,
      );
    }
    return rect == null
        ? Positioned.fill(child: child)
        : Positioned.fromRect(rect: rect, child: child);
  }

  Widget _text(PortableText element, double width) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: switch (element.align) {
      TextAlign.center => Alignment.topCenter,
      TextAlign.right => Alignment.topRight,
      _ => Alignment.topLeft,
    },
    child: SizedBox(
      width: width,
      child: Text(
        element.text,
        textAlign: element.align,
        // The card is a picture of a fixed size; so is its text.
        textScaler: TextScaler.noScaling,
        // Not the style around the view, which outside of a Material is made
        // to look like an error.
        style: const TextStyle(inherit: false)
            .merge(view.textStyle)
            .copyWith(
              fontSize: element.size,
              fontWeight: element.weight,
              color: element.color,
              letterSpacing: element.letterSpacing,
            ),
      ),
    ),
  );

  Widget _image(BuildContext context, PortableImage element) {
    final label = element.semanticLabel;
    final image = view.imageBuilder?.call(context, element) ?? const _NoImage();
    return Semantics(
      image: label != null,
      label: label,
      child: ExcludeSemantics(
        child: element.cornerRadius == 0
            ? image
            : ClipRRect(
                borderRadius: BorderRadius.circular(element.cornerRadius),
                child: image,
              ),
      ),
    );
  }
}

class _NoImage extends StatelessWidget {
  const _NoImage();

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0x33808080), child: SizedBox.expand());
}

class _FillPainter extends CustomPainter {
  const _FillPainter(this.fill, this.border, [this.stroke = 0]);

  final PortableFill fill;
  final ShapeBorder border;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || fill.colors.isEmpty) return;
    final rect = Offset.zero & size;
    final paint = Paint();
    if (fill.colors.length == 1) {
      paint.color = fill.colors.single;
    } else {
      final angle = fill.angle * math.pi / 180;
      final way = Offset(math.cos(angle), math.sin(angle));
      // To the edge of the rectangle, so that 45 degrees is corner to corner.
      final end = way / math.max(way.dx.abs(), way.dy.abs());
      final gradient = fill.radial
          ? RadialGradient(
              colors: fill.colors,
              // To the edge of an oval, and into the corners of others.
              radius:
                  (border is OvalBorder
                      ? size.longestSide
                      : size.bottomRight(Offset.zero).distance) /
                  2 /
                  size.shortestSide,
            )
          : LinearGradient(
              begin: Alignment(-end.dx, -end.dy),
              end: Alignment(end.dx, end.dy),
              colors: fill.colors,
            );
      paint.shader = gradient.createShader(rect);
    }
    if (stroke <= 0) {
      canvas.drawPath(border.getOuterPath(rect), paint);
      return;
    }
    // Inside the outline: twice as wide, with the outer half cut off.
    final path = border.getOuterPath(rect);
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(
        path,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 2,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FillPainter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.border != border ||
      oldDelegate.stroke != stroke;
}
