import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../models/light_config.dart';
import '../utils/tilt_math.dart';
import 'tilt_scope.dart';

/// Raises its child out of the card, or presses it in: text, a logo, an
/// icon or a transparent image, without a height map.
///
/// The borders of the child's opaque pixels are lit by the card's light:
/// bright on the side that faces it, dark on the other, and changing sides
/// as the card tilts.
///
/// ```dart
/// TiltShineCard(
///   child: Center(
///     child: TiltEmboss(
///       depth: 2.5,
///       child: Text('GOLD MEMBER', style: titleStyle),
///     ),
///   ),
/// )
/// ```
///
/// The child is painted once, as usual, and stays live: it can be animated
/// or interactive. Its shape is copied into a small image whenever it
/// repaints, not when the card moves. What it paints far outside its own
/// bounds gets no relief, and neither do platform views.
///
/// Works anywhere below a [TiltShineCard]. Without one, the light comes from
/// the top left.
class TiltEmboss extends StatefulWidget {
  /// Creates a relief.
  const TiltEmboss({
    super.key,
    required this.child,
    this.depth = 2,
    this.softness = 1.2,
    this.sunken = false,
    this.intensity = 0.8,
    this.shadow = 0.5,
    this.highlightColor = const Color(0xFFFFFFFF),
    this.shadeColor = const Color(0xFF000000),
  }) : assert(depth >= 0),
       assert(softness >= 0),
       assert(intensity >= 0 && intensity <= 1),
       assert(shadow >= 0 && shadow <= 1);

  /// What to emboss. Its transparency gives the shape.
  final Widget child;

  /// How far the child stands out, or is pressed in, in logical pixels:
  /// the width of the lit and shaded borders. `0` draws no relief.
  final double depth;

  /// How rounded the borders are, in logical pixels. `0` is a sharp cut.
  final double softness;

  /// Whether the child is pressed into the card instead of raised.
  final bool sunken;

  /// The strength of the light and shade on the child, from 0 to 1.
  final double intensity;

  /// The strength of what the relief does to the surface around the child,
  /// from 0 to 1: the shadow of a raised child, or the bright lip of a
  /// sunken one.
  final double shadow;

  /// The colour of the lit borders, under a white light.
  final Color highlightColor;

  /// The colour of the shaded borders and of the shadow.
  final Color shadeColor;

  @override
  State<TiltEmboss> createState() => _TiltEmbossState();
}

class _TiltEmbossState extends State<TiltEmboss> {
  final GlobalKey _relief = GlobalKey();

  // The copies may live only on the GPU, which some devices reset while the
  // app is in the background.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () =>
        (_relief.currentContext?.findRenderObject() as _RenderRelief?)
            ?.markShapeChanged(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// The lights on the relief: where they come from on the screen, their
  /// colour and strength.
  static List<_ReliefLight> _lightsOf(TiltFrame frame) {
    // The content reads correctly on either side of the card, so the turn
    // is mirrored along with it.
    final m = TiltMath.transform(
      tilt: frame.tilt,
      maxAngleRadians: frame.maxAngle * math.pi / 180,
      perspective: 0,
      spinRadians: frame.spin * math.pi / 180,
      spinXRadians: frame.spinX * math.pi / 180,
    ).storage;
    final turn = Offset(
      m[0] < 0 ? -frame.turn.dx : frame.turn.dx,
      m[5] < 0 ? -frame.turn.dy : frame.turn.dy,
    );
    Offset toward(Offset position, double followTilt) {
      final d = position + turn * followTilt + frame.lightOffset;
      return d.distance > 1 ? d / d.distance : d;
    }

    final key = frame.lighting;
    return [
      if (key == null)
        _ReliefLight(
          toward(const Offset(-0.45, -0.6), 1),
          const Color(0xFFFFFFFF),
          1,
        )
      else if (key.intensity > 0)
        _ReliefLight(
          toward(key.position, key.followTilt),
          key.color,
          math.min(key.intensity, 1.5),
        ),
      for (final light in key?.extra ?? const <CardLight>[])
        if (light.intensity > 0)
          _ReliefLight(
            toward(light.position, light.followTilt),
            light.color,
            math.min(light.intensity, 1.5) * light.color.a * 0.8,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) => _Relief(
    key: _relief,
    emboss: widget,
    lights: _lightsOf(TiltScope.of(context)),
    pixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
    child: _Shape(child: widget.child),
  );
}

@immutable
class _ReliefLight {
  const _ReliefLight(this.toward, this.color, this.strength);

  final Offset toward;
  final Color color;
  final double strength;

  @override
  bool operator ==(Object other) =>
      other is _ReliefLight &&
      other.toward == toward &&
      other.color == color &&
      other.strength == strength;

  @override
  int get hashCode => Object.hash(toward, color, strength);
}

class _Relief extends SingleChildRenderObjectWidget {
  const _Relief({
    super.key,
    required this.emboss,
    required this.lights,
    required this.pixelRatio,
    required _Shape super.child,
  });

  final TiltEmboss emboss;
  final List<_ReliefLight> lights;
  final double pixelRatio;

  @override
  _RenderRelief createRenderObject(BuildContext context) =>
      _RenderRelief(emboss, lights, pixelRatio);

  @override
  void updateRenderObject(BuildContext context, _RenderRelief renderObject) =>
      renderObject.update(emboss, lights, pixelRatio);
}

/// Paints the child, then light and shade over its borders.
class _RenderRelief extends RenderProxyBox {
  _RenderRelief(this._emboss, this._lights, this._pixelRatio);

  TiltEmboss _emboss;
  List<_ReliefLight> _lights;
  double _pixelRatio;

  // The child's pixels, and a blurred copy of them. Only their alpha is
  // used. Both cover [_area].
  ui.Image? _sharp;
  ui.Image? _soft;
  bool _changed = true;
  bool _recaptureScheduled = false;

  void update(TiltEmboss emboss, List<_ReliefLight> lights, double pixelRatio) {
    final old = _emboss;
    if (old.depth != emboss.depth ||
        old.softness != emboss.softness ||
        _pixelRatio != pixelRatio) {
      _changed = true;
    } else if (old.sunken == emboss.sunken &&
        old.intensity == emboss.intensity &&
        old.shadow == emboss.shadow &&
        old.highlightColor == emboss.highlightColor &&
        old.shadeColor == emboss.shadeColor &&
        listEquals(_lights, lights)) {
      return;
    }
    _emboss = emboss;
    _lights = lights;
    _pixelRatio = pixelRatio;
    markNeedsPaint();
  }

  /// The child looks different now: copies its shape with the next paint.
  void markShapeChanged() {
    _changed = true;
    markNeedsPaint();
  }

  /// Part of the child has repainted on its own, below a repaint boundary,
  /// while this frame was being put together. The relief follows with the
  /// next one.
  void _onShapeComposited() {
    // Without a copy there is nothing to keep up to date.
    if (_recaptureScheduled || _sharp == null) return;
    _recaptureScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _recaptureScheduled = false;
      if (attached) markShapeChanged();
    });
  }

  // Moving the light must repaint neither the content around it nor the
  // child.
  @override
  bool get isRepaintBoundary => true;

  /// How far the relief reaches beyond the child.
  double get _margin =>
      (_emboss.depth * 1.8 + _emboss.softness * 3).ceilToDouble() + 1;

  Rect get _area => (Offset.zero & size).inflate(_margin);

  @override
  Rect get paintBounds => _area;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final emboss = _emboss;
    if (child == null ||
        size.isEmpty ||
        emboss.depth <= 0 ||
        (emboss.intensity <= 0 && emboss.shadow <= 0)) {
      _forget();
      _changed = true;
      return;
    }
    if (_changed) _capture();
    final sharp = _sharp, soft = _soft;
    if (sharp == null || soft == null) return;

    final area = _area;
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    final whole =
        Offset.zero & Size(sharp.width.toDouble(), sharp.height.toDouble());
    void draw(ui.Image image, Offset shift, Paint paint) =>
        canvas.drawImageRect(
          image,
          whole,
          area.shift(shift),
          paint..filterQuality = FilterQuality.low,
        );
    void subtract(ui.Image image, Offset shift) =>
        draw(image, shift, Paint()..blendMode = BlendMode.dstOut);
    Paint filled(Color color, double opacity) => Paint()
      ..colorFilter = ColorFilter.mode(
        color.withValues(alpha: (color.a * opacity).clamp(0.0, 1.0)),
        BlendMode.srcIn,
      );

    // The border of the child on the side of [toward]: where the child is,
    // but its soft copy, moved away from there, is not.
    void border(Offset toward, Color color, double opacity) {
      if (opacity <= 0 || color.a <= 0) return;
      canvas.saveLayer(area, Paint());
      draw(sharp, Offset.zero, filled(color, opacity));
      subtract(soft, -toward * emboss.depth);
      canvas.restore();
    }

    // The soft copy, moved by [shift], around the child but not on it.
    void halo(Offset shift, Color color, double opacity) {
      if (opacity <= 0 || color.a <= 0) return;
      canvas.saveLayer(area.inflate(shift.distance), Paint());
      draw(soft, shift, filled(color, opacity));
      subtract(sharp, Offset.zero);
      canvas.restore();
    }

    final side = emboss.sunken ? -1.0 : 1.0;
    for (var i = 0; i < _lights.length; i++) {
      final light = _lights[i];
      final lit = _multiply(emboss.highlightColor, light.color);
      // Only the first light casts shadows; the others soften them.
      if (i == 0) {
        final away = -light.toward * emboss.depth;
        if (emboss.sunken) {
          halo(away * 0.7, lit, emboss.shadow * 0.7 * light.strength);
        } else {
          halo(away * 1.8, emboss.shadeColor, emboss.shadow);
        }
        border(
          -light.toward * side,
          emboss.shadeColor,
          emboss.intensity * 0.65,
        );
      }
      border(light.toward * side, lit, emboss.intensity * light.strength);
    }
    canvas.restore();
  }

  void _capture() {
    _forget();
    final layer = (child! as _RenderShape).shapeLayer;
    // A platform view cannot be copied.
    if (layer == null || !layer.supportsRasterization()) return;
    final area = _area;
    // Blurred borders need no more detail than this.
    final ratio = math.min(_pixelRatio, 2048 / area.longestSide);
    layer.copying = true;
    final sharp = _sharp = layer.toImageSync(area, pixelRatio: ratio);
    layer.copying = false;
    _changed = false;

    final recorder = ui.PictureRecorder();
    final sigma = math.max(_emboss.softness * ratio, 0.01);
    Canvas(recorder).drawImage(
      sharp,
      Offset.zero,
      Paint()
        ..imageFilter = _emboss.softness <= 0
            ? null
            : ui.ImageFilter.blur(
                sigmaX: sigma,
                sigmaY: sigma,
                tileMode: TileMode.decal,
              ),
    );
    final picture = recorder.endRecording();
    _soft = picture.toImageSync(sharp.width, sharp.height);
    picture.dispose();
  }

  void _forget() {
    _sharp?.dispose();
    _soft?.dispose();
    _sharp = _soft = null;
  }

  static Color _multiply(Color c, Color by) => Color.from(
    alpha: c.a,
    red: c.r * by.r,
    green: c.g * by.g,
    blue: c.b * by.b,
  );

  @override
  void detach() {
    super.detach();
    // Copied again if it comes back.
    _forget();
    _changed = true;
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }
}

/// Keeps the child in a layer of its own, which can be copied into an image,
/// and tells the [_RenderRelief] when it looks different.
class _Shape extends SingleChildRenderObjectWidget {
  const _Shape({super.child});

  @override
  _RenderShape createRenderObject(BuildContext context) => _RenderShape();
}

class _RenderShape extends RenderProxyBox {
  _ShapeLayer? get shapeLayer => layer as _ShapeLayer?;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _ShapeLayer? oldLayer,
  }) =>
      oldLayer ??
      _ShapeLayer(() => (parent as _RenderRelief?)?._onShapeComposited());

  @override
  void markNeedsPaint() {
    super.markNeedsPaint();
    (parent as _RenderRelief?)?.markShapeChanged();
  }
}

class _ShapeLayer extends OffsetLayer {
  _ShapeLayer(this.onChanged);

  /// Called when the layer is put into a frame anew: something below it has
  /// changed since it was last copied.
  final VoidCallback onChanged;

  /// Whether the layer is just being copied into an image.
  bool copying = false;

  @override
  void addToScene(ui.SceneBuilder builder) {
    super.addToScene(builder);
    if (!copying) onChanged();
  }
}
