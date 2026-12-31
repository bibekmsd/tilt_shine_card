import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../effects/shader_programs.dart';
import '../models/refraction_config.dart';
import 'shine_layer.dart';
import 'tilt_scope.dart';

/// The outline of a card: a [shape], or a rectangle with rounded corners.
@immutable
class GlassOutline {
  /// Creates an outline.
  const GlassOutline({
    required this.shape,
    required this.borderRadius,
    required this.textDirection,
  });

  /// See `TiltShineCard.shape`.
  final ShapeBorder? shape;

  /// See `TiltShineCard.borderRadius`.
  final BorderRadiusGeometry borderRadius;

  /// The reading direction, for shapes and radii that depend on it.
  final TextDirection? textDirection;

  /// The outline of a card that fills [rect].
  Path path(Rect rect) =>
      shape?.getOuterPath(rect, textDirection: textDirection) ??
      (Path()..addRRect(borderRadius.resolve(textDirection).toRRect(rect)));

  /// The outline of a card of [size] as a rectangle with round corners, for
  /// the border that bends light. Exact for circles and capsules; for shapes
  /// that have no such form it is the rectangle around them.
  RRect rounded(Size size) {
    final rect = Offset.zero & size;
    final capsule = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.shortestSide / 2),
    );
    return switch (shape) {
      null => borderRadius.resolve(textDirection).toRRect(rect),
      RoundedRectangleBorder(:final borderRadius) =>
        borderRadius.resolve(textDirection).toRRect(rect),
      StadiumBorder() => capsule,
      CircleBorder() => RRect.fromRectAndRadius(
        Rect.fromCircle(center: rect.center, radius: size.shortestSide / 2),
        Radius.circular(size.shortestSide / 2),
      ),
      _ => RRect.fromRectAndRadius(rect, Radius.zero),
    }.scaleRadii();
  }

  @override
  bool operator ==(Object other) =>
      other is GlassOutline &&
      other.shape == shape &&
      other.borderRadius == borderRadius &&
      other.textDirection == textDirection;

  @override
  int get hashCode => Object.hash(shape, borderRadius, textDirection);
}

/// Shows what is behind the card as seen through a plate of glass, under its
/// child, the card in perspective.
///
/// Belongs outside the card's transform, whose place it is told, because
/// Skia does not blur backgrounds in perspective correctly, and outside of
/// anything that paints the card into a buffer of its own, such as the
/// shine: a backdrop filter sees only what is in the same buffer.
class RefractionSurface extends StatefulWidget {
  /// Creates a plate of glass.
  const RefractionSurface({
    super.key,
    required this.config,
    required this.frame,
    required this.outline,
    required this.clipper,
    required this.transform,
    required this.alignment,
    required this.child,
  });

  /// The look of the glass.
  final RefractionConfig config;

  /// The tilt of the card.
  final TiltFrame frame;

  /// The outline of the card, along which the glass is rounded.
  final GlassOutline outline;

  /// The part of the card to fill with glass, before the [transform].
  final CustomClipper<Path> clipper;

  /// See [Transform.transform].
  final Matrix4 transform;

  /// See [Transform.alignment].
  final Alignment alignment;

  /// The card in perspective.
  final Widget child;

  @override
  State<RefractionSurface> createState() => _RefractionSurfaceState();
}

class _RefractionSurfaceState extends State<RefractionSurface> {
  static const String _program = 'refraction';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RefractionSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    _load();
  }

  void _load() {
    if (!widget.config.useShader ||
        !ui.ImageFilter.isShaderFilterSupported ||
        ShaderPrograms.get(_program) != null) {
      return;
    }
    ShaderPrograms.load(_program).then((program) {
      if (program != null && mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => _Refraction(
    surface: widget,
    program: widget.config.useShader && ui.ImageFilter.isShaderFilterSupported
        ? ShaderPrograms.get(_program)
        : null,
    child: widget.child,
  );
}

class _Refraction extends SingleChildRenderObjectWidget {
  const _Refraction({
    required this.surface,
    required this.program,
    super.child,
  });

  final RefractionSurface surface;
  final ui.FragmentProgram? program;

  @override
  RenderRefraction createRenderObject(BuildContext context) =>
      RenderRefraction(surface, program);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderRefraction renderObject,
  ) => renderObject.update(surface, program);
}

/// Render object of [RefractionSurface].
class RenderRefraction extends RenderProxyBox {
  /// Creates the render object.
  RenderRefraction(this._surface, this._program);

  RefractionSurface _surface;
  ui.FragmentProgram? _program;
  final LayerHandle<ClipPathLayer> _clip = LayerHandle<ClipPathLayer>();

  /// Sets what to draw.
  void update(RefractionSurface surface, ui.FragmentProgram? program) {
    final old = _surface;
    final same =
        program == _program &&
        surface.config == old.config &&
        surface.frame == old.frame &&
        surface.outline == old.outline &&
        surface.transform == old.transform &&
        surface.alignment == old.alignment &&
        !surface.clipper.shouldReclip(old.clipper);
    _surface = surface;
    _program = program;
    if (!same) markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) {
      layer = null;
      _clip.layer = null;
      return;
    }
    final pivot = _surface.alignment.alongSize(size);
    final transform = Matrix4.translationValues(pivot.dx, pivot.dy, 0)
      ..multiply(_surface.transform)
      ..multiply(Matrix4.translationValues(-pivot.dx, -pivot.dy, 0));
    final path = _surface.clipper.getClip(size).transform(transform.storage);
    _clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      path.getBounds(),
      path,
      (context, offset) {
        final old = layer;
        final glass = old is GlassLayer && old.program == _program
            ? old
            : GlassLayer(_program);
        layer = glass;
        glass.configure(
          config: _surface.config,
          rounded: _surface.outline.rounded(size),
          size: size,
          transform: Matrix4.translationValues(offset.dx, offset.dy, 0)
            ..multiply(transform),
          shift: _surface.frame.turn * (_surface.config.thickness / 2),
        );
        context.pushLayer(glass, (_, _) {}, offset);
      },
      oldLayer: _clip.layer,
    );
    super.paint(context, offset);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// Paints the surface of the glass: its tint and the light that the rounded
/// border catches.
class GlassPainter extends CustomPainter {
  /// Creates a painter.
  const GlassPainter({
    required this.config,
    required this.frame,
    required this.outline,
  });

  /// The look of the glass.
  final RefractionConfig config;

  /// The tilt of the card, for the light.
  final TiltFrame frame;

  /// The outline of the card.
  final GlassOutline outline;

  /// [passes] so that they show on the glass and not only on what is
  /// painted on it. On opaque content the two blend modes are the same.
  static List<ShinePass> shineOnGlass(List<ShinePass> passes) => [
    for (final pass in passes)
      pass.blendMode == BlendMode.srcATop
          ? ShinePass(pass.shaderCallback, BlendMode.srcOver)
          : pass,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = outline.path(Offset.zero & size);
    // Never fully transparent: the shine reaches only as far as something is
    // painted.
    final tint = config.tint.a < 1 / 255
        ? config.tint.withValues(alpha: 1 / 255)
        : config.tint;
    canvas.drawPath(path, Paint()..color = tint);
    if (config.rim == 0) return;

    final light = frame.light + const Offset(-0.45, -0.7);
    final toLight = light.distance < 0.05
        ? const Offset(0, -1)
        : light / light.distance;
    final color = frame.lighting?.color ?? const Color(0xFFFFFFFF);
    Color at(double strength) =>
        color.withValues(alpha: (config.rim * strength).clamp(0.0, 1.0));
    final center = size.center(Offset.zero);
    final reach = size.longestSide / 2;
    // Bright toward the light, and again opposite, where light that went
    // through the glass leaves it.
    ui.Gradient gradient(double strength) => ui.Gradient.linear(
      center + toLight * reach,
      center - toLight * reach,
      [
        at(strength),
        at(strength * 0.12),
        at(strength * 0.12),
        at(strength / 2),
      ],
      const [0, 0.45, 0.6, 1],
    );
    final bevel = math.min(config.bevel, size.shortestSide / 2);
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = bevel * 0.5
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, bevel * 0.22)
          ..shader = gradient(0.4),
      )
      // Half of it is outside and cut off.
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..shader = gradient(1),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(GlassPainter oldDelegate) =>
      oldDelegate.config != config ||
      oldDelegate.frame != frame ||
      oldDelegate.outline != outline;

  @override
  bool hitTest(Offset position) => false;
}

/// Replaces what is behind it with the same seen through glass.
class GlassLayer extends ContainerLayer {
  /// Creates a layer that bends the background with [program], or only blurs
  /// it if that is `null`.
  GlassLayer(this.program);

  /// The refraction shader.
  final ui.FragmentProgram? program;

  late RefractionConfig _config;
  late RRect _rounded;
  late Size _size;
  late Matrix4 _transform;
  late Offset _shift;
  ui.FragmentShader? _shader;

  /// Whether the last scene showed the background bent rather than blurred.
  bool get refracts => _refracts;
  bool _refracts = false;

  /// Lets an image of the root of the layer tree, which covers the same
  /// pixels as the screen, show the background bent too.
  @visibleForTesting
  static bool debugRefractInImages = false;

  /// The shader needs to know where on the screen the card is, which changes
  /// without this layer being painted, for example as a list scrolls.
  @override
  bool get alwaysNeedsAddToScene => program != null;

  /// Sets what to draw: a card of [size], placed in this layer by
  /// [transform], whose glass is displaced by [shift].
  void configure({
    required RefractionConfig config,
    required RRect rounded,
    required Size size,
    required Matrix4 transform,
    required Offset shift,
  }) {
    _config = config;
    _rounded = rounded;
    _size = size;
    _transform = transform;
    _shift = shift;
    if (!alwaysNeedsAddToScene) markNeedsAddToScene();
  }

  /// The transform from the card to the pixels of the screen, or `null` if
  /// the shader could not find the background there.
  Matrix4? _toScreen() {
    if (!attached) return null;
    // Outside of a frame, the scene is for an image of a part of the tree,
    // whose place in the image is not known here.
    if (!debugRefractInImages &&
        SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.persistentCallbacks) {
      return null;
    }
    final layers = <ContainerLayer>[];
    for (var layer = parent; layer != null; layer = layer.parent) {
      if (_hasOwnBuffer(layer)) return null;
      layers.add(layer);
    }
    final transform = Matrix4.identity();
    for (var i = layers.length - 1; i >= 0; i--) {
      layers[i].applyTransform(i == 0 ? this : layers[i - 1], transform);
    }
    return transform..multiply(_transform);
  }

  /// Whether the children of [layer] are painted into a buffer that does not
  /// contain what is behind them.
  static bool _hasOwnBuffer(ContainerLayer layer) => switch (layer) {
    OpacityLayer(:final alpha) => alpha != null && alpha < 255,
    ClipRectLayer(:final clipBehavior) ||
    ClipRRectLayer(:final clipBehavior) ||
    ClipRSuperellipseLayer(:final clipBehavior) ||
    ClipPathLayer(
      :final clipBehavior,
    ) => clipBehavior == Clip.antiAliasWithSaveLayer,
    ShaderMaskLayer() ||
    ColorFilterLayer() ||
    ImageFilterLayer() ||
    BackdropFilterLayer() => true,
    _ => false,
  };

  ui.ImageFilter? _lens() {
    final program = this.program;
    if (program == null || _config.thickness == 0) return null;
    final m = _toScreen()?.storage;
    if (m == null) return null;
    // The card is flat, so its perspective is a projection of the plane.
    final toScreen = [
      m[0], m[4], m[12], //
      m[1], m[5], m[13], //
      m[3], m[7], m[15],
    ];
    final toCard = _invert(toScreen);
    if (toCard == null) return null;

    final shader = _shader ??= program.fragmentShader();
    // The first two are the size of the input, set by the engine.
    var i = 2;
    for (final value in [
      ...toCard,
      ...toScreen,
      _size.width,
      _size.height,
      math.min(_rounded.tlRadiusX, _rounded.tlRadiusY),
      math.min(_rounded.trRadiusX, _rounded.trRadiusY),
      math.min(_rounded.brRadiusX, _rounded.brRadiusY),
      math.min(_rounded.blRadiusX, _rounded.blRadiusY),
      _shift.dx,
      _shift.dy,
      math.max(1.0, math.min(_config.bevel, _size.shortestSide / 2)),
      _config.thickness,
      _config.dispersion,
    ]) {
      shader.setFloat(i++, value);
    }
    return ui.ImageFilter.shader(shader);
  }

  /// The inverse of a 3x3 matrix in rows, or `null` if it has none, as for a
  /// card seen edge-on.
  static List<double>? _invert(List<double> m) {
    final a = m[4] * m[8] - m[5] * m[7];
    final b = m[5] * m[6] - m[3] * m[8];
    final c = m[3] * m[7] - m[4] * m[6];
    final determinant = m[0] * a + m[1] * b + m[2] * c;
    if (!determinant.isFinite || determinant.abs() < 1e-6) return null;
    return [
      a, m[2] * m[7] - m[1] * m[8], m[1] * m[5] - m[2] * m[4], //
      b, m[0] * m[8] - m[2] * m[6], m[2] * m[3] - m[0] * m[5], //
      c, m[1] * m[6] - m[0] * m[7], m[0] * m[4] - m[1] * m[3],
    ].map((v) => v / determinant).toList();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushOffset(
      0,
      0,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    final lens = _lens();
    _refracts = lens != null;
    final blur = lens == null
        ? math.max(_config.blur, RefractionConfig.fallbackBlur)
        : _config.blur;
    // The blur is a filter of its own rather than composed with the lens, so
    // that the input of the shader is always the whole screen.
    if (blur > 0) {
      builder
        ..pushBackdropFilter(
          ui.ImageFilter.blur(
            sigmaX: blur,
            sigmaY: blur,
            tileMode: TileMode.mirror,
          ),
        )
        ..pop();
    }
    if (lens != null) {
      builder
        ..pushBackdropFilter(lens)
        ..pop();
    }
    addChildrenToScene(builder);
    builder.pop();
  }

  @override
  void dispose() {
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }
}

/// Paints the shadows of [decoration] around, but not under, its child: a
/// shadow under glass would be seen through it.
class GlassShadow extends StatelessWidget {
  /// Creates a shadow.
  const GlassShadow({
    super.key,
    required this.decoration,
    required this.outline,
    this.child,
  });

  /// The shadows and their shape.
  final Decoration decoration;

  /// The part to leave out.
  final GlassOutline outline;

  /// The glass.
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GlassShadowPainter(decoration, outline),
    child: child,
  );
}

class _GlassShadowPainter extends CustomPainter {
  _GlassShadowPainter(this.decoration, this.outline);

  final Decoration decoration;
  final GlassOutline outline;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final painter = decoration.createBoxPainter(() {});
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(size.longestSide * 2 + 200))
          ..addPath(outline.path(rect), Offset.zero),
      );
    painter.paint(
      canvas,
      Offset.zero,
      ImageConfiguration(size: size, textDirection: outline.textDirection),
    );
    canvas.restore();
    painter.dispose();
  }

  @override
  bool shouldRepaint(_GlassShadowPainter oldDelegate) =>
      oldDelegate.decoration != decoration || oldDelegate.outline != outline;

  @override
  bool hitTest(Offset position) => false;
}
