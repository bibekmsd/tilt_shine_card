import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../models/bend_config.dart';
import 'tilt_scope.dart';

/// A flat card curled around a cylinder and seen through a perspective
/// transform.
class BendGeometry {
  /// Creates the geometry of a card of [size] whose two sides along
  /// [direction] are turned by [bend] radians. Positive values curl them
  /// toward the viewer of the front.
  ///
  /// [transform] maps the flat card, with depth, to where it is painted.
  BendGeometry({
    required this.size,
    required Matrix4 transform,
    required double direction,
    required this.bend,
    this.light = const Offset(-0.35, -0.6),
  }) : _m = Float64List.fromList(transform.storage),
       _dx = math.cos(direction),
       _dy = math.sin(direction) {
    final reach = size.width / 2 * _dx.abs() + size.height / 2 * _dy.abs();
    _curvature = reach == 0 || bend.abs() < 1e-6 ? 0 : bend / reach;
    // Keeps the average depth of the card where it was, so that bending
    // does not make it look larger or smaller.
    _depth = _curvature == 0 ? 0 : (1 - math.sin(bend) / bend) / _curvature;
  }

  /// The size of the flat card.
  final Size size;

  /// How far the sides are turned out of the plane, in radians.
  final double bend;

  /// Where the light is, as seen by the viewer, on the scale of a tilt.
  final Offset light;

  final Float64List _m;
  final double _dx;
  final double _dy;
  late final double _curvature;
  late final double _depth;

  /// Where the point ([x], [y]) of the flat card is painted. The third value
  /// grows with the distance from the viewer.
  (double, double, double) project(double x, double y) {
    var px = x, py = y, z = 0.0;
    if (_curvature != 0) {
      final cx = x - size.width / 2, cy = y - size.height / 2;
      final along = cx * _dx + cy * _dy;
      final turned = _curvature * along;
      final moved = math.sin(turned) / _curvature - along;
      px += moved * _dx;
      py += moved * _dy;
      // The viewer of the front is toward -z.
      z = _depth - (1 - math.cos(turned)) / _curvature;
    }
    final m = _m;
    // Points behind the viewer have no image; keep them far outside instead.
    final w = math.max(0.05, m[3] * px + m[7] * py + m[11] * z + m[15]);
    return (
      (m[0] * px + m[4] * py + m[8] * z + m[12]) / w,
      (m[1] * px + m[5] * py + m[9] * z + m[13]) / w,
      m[2] * px + m[6] * py + m[10] * z + m[14],
    );
  }

  /// [outline], a path on the flat card or around it, bent with the card.
  Path projectPath(Path outline) {
    final path = Path()..fillType = outline.fillType;
    for (final metric in outline.computeMetrics()) {
      final steps = (metric.length / 6).ceil().clamp(8, 600);
      for (var i = 0; i < steps; i++) {
        final flat = metric
            .getTangentForOffset(metric.length * i / steps)
            ?.position;
        if (flat == null) continue;
        final (x, y, _) = project(flat.dx, flat.dy);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      path.close();
    }
    return path;
  }

  /// The surface as a grid of cells, covering the card and [margin] around
  /// it.
  late final BendMesh mesh = BendMesh._(this);

  /// Room around the card in the mesh, in logical pixels. The transparent
  /// pixels there give the bent outline smooth edges.
  static const double margin = 2;

  /// How much more light than a flat card the surface gets at [along] pixels
  /// from the middle, from about -1 to 1. [facing] is 1 when the front is
  /// turned to the viewer and -1 when the back is.
  double _lightAt(double along, double facing) {
    if (_curvature == 0) return 0;
    final turned = _curvature * along;
    // The change of the normal, (0, 0, -1) on the flat card.
    final slope = -math.sin(turned);
    final nx = slope * _dx, ny = slope * _dy, nz = 1 - math.cos(turned);
    final m = _m;
    final scale = math.sqrt(m[0] * m[0] + m[1] * m[1] + m[2] * m[2]);
    if (scale == 0) return 0;
    double turn(int row) =>
        facing * (m[row] * nx + m[4 + row] * ny + m[8 + row] * nz) / scale;
    final length = math.sqrt(light.distanceSquared + 1);
    return (turn(0) * light.dx + turn(1) * light.dy - turn(2)) / length;
  }
}

/// The curved surface of a [BendGeometry] as triangles.
class BendMesh {
  BendMesh._(BendGeometry geometry) {
    final size = geometry.size;
    // Cells are needed along the curve for its shape, and across it because
    // images are not stretched in perspective within a triangle.
    columns = _cells(geometry._dx);
    rows = _cells(geometry._dy);
    final count = (columns + 1) * (rows + 1);
    flat = Float32List(count * 2);
    positions = Float32List(count * 2);
    light = Float32List(count);
    final depths = Float64List(count);

    final (cx, cy, _) = geometry.project(size.width / 2, size.height / 2);
    final (ax, ay, _) = geometry.project(size.width / 2 + 1, size.height / 2);
    final (bx, by, _) = geometry.project(size.width / 2, size.height / 2 + 1);
    facing = _cross(ax - cx, ay - cy, bx - cx, by - cy) < 0 ? -1 : 1;

    const margin = BendGeometry.margin;
    var i = 0;
    for (var row = 0; row <= rows; row++) {
      final y = -margin + (size.height + 2 * margin) * row / rows;
      for (var column = 0; column <= columns; column++, i++) {
        final x = -margin + (size.width + 2 * margin) * column / columns;
        flat[i * 2] = x;
        flat[i * 2 + 1] = y;
        final (px, py, depth) = geometry.project(x, y);
        positions[i * 2] = px;
        positions[i * 2 + 1] = py;
        depths[i] = depth;
        light[i] = geometry._lightAt(
          (x - size.width / 2) * geometry._dx +
              (y - size.height / 2) * geometry._dy,
          facing,
        );
      }
    }
    _order(depths);
  }

  static int _cells(double alongCurve) => 12 + (24 * alongCurve.abs()).round();

  static double _cross(double ax, double ay, double bx, double by) =>
      ax * by - ay * bx;

  /// The number of cells across the card.
  late final int columns;

  /// The number of cells down the card.
  late final int rows;

  /// The corners of the cells on the flat card, as x and y pairs.
  late final Float32List flat;

  /// The corners of the cells as painted, as x and y pairs.
  late final Float32List positions;

  /// The change in light at each corner.
  late final Float32List light;

  /// 1 when the front of the unbent card is turned to the viewer, -1 when
  /// its back is.
  late final double facing;

  /// The corners of the triangles in the order to paint them.
  late final Uint16List indices;

  /// How open to the viewer the steepest part of the surface is, from 0
  /// (edge-on, or turned away) to about 1 (flat).
  late final double narrowest;

  void _order(Float64List depths) {
    final cells = List<int>.generate(columns * rows, (i) => i);
    int corner(int cell) => cell ~/ columns * (columns + 1) + cell % columns;
    double x(int i) => positions[i * 2];
    double y(int i) => positions[i * 2 + 1];

    // Nothing can be hidden unless some cells are seen from the other side.
    var least = double.infinity;
    for (final cell in cells) {
      final a = corner(cell), b = a + 1, c = a + columns + 1, d = c + 1;
      final painted = _cross(
        x(d) - x(a),
        y(d) - y(a),
        x(c) - x(b),
        y(c) - y(b),
      );
      final width = flat[d * 2] - flat[a * 2];
      final height = flat[d * 2 + 1] - flat[a * 2 + 1];
      least = math.min(least, painted * facing / (2 * width * height));
    }
    narrowest = math.max(0, least);
    final overlaps = least < 0;
    if (overlaps) {
      double depth(int cell) {
        final a = corner(cell), c = a + columns + 1;
        return depths[a] + depths[a + 1] + depths[c] + depths[c + 1];
      }

      final byCell = [for (final cell in cells) depth(cell)];
      cells.sort((a, b) => byCell[b].compareTo(byCell[a]));
    }

    indices = Uint16List(cells.length * 6);
    var i = 0;
    for (final cell in cells) {
      final a = corner(cell), c = a + columns + 1;
      indices
        ..[i++] = a
        ..[i++] = a + 1
        ..[i++] = c
        ..[i++] = a + 1
        ..[i++] = c + 1
        ..[i++] = c;
    }
  }

  /// The affine transform from the flat card to the painted triangle that
  /// contains [position], the front one if there are several, or `null` if
  /// [position] is beside the surface.
  Matrix4? transformAt(Offset position) {
    for (var i = indices.length - 3; i >= 0; i -= 3) {
      final a = indices[i] * 2, b = indices[i + 1] * 2, c = indices[i + 2] * 2;
      final ax = positions[a], ay = positions[a + 1];
      final ux = positions[b] - ax, uy = positions[b + 1] - ay;
      final vx = positions[c] - ax, vy = positions[c + 1] - ay;
      final area = _cross(ux, uy, vx, vy);
      if (area == 0) continue;
      final px = position.dx - ax, py = position.dy - ay;
      final s = _cross(px, py, vx, vy) / area;
      final t = _cross(ux, uy, px, py) / area;
      if (s < 0 || t < 0 || s + t > 1) continue;
      // The same triangle on the flat card: its sides are along the axes for
      // the first of a cell, but not for the second.
      final fx = flat[a], fy = flat[a + 1];
      final fux = flat[b] - fx, fuy = flat[b + 1] - fy;
      final fvx = flat[c] - fx, fvy = flat[c + 1] - fy;
      final flatArea = _cross(fux, fuy, fvx, fvy);
      if (flatArea == 0) continue;
      final m00 = (ux * fvy - vx * fuy) / flatArea;
      final m01 = (vx * fux - ux * fvx) / flatArea;
      final m10 = (uy * fvy - vy * fuy) / flatArea;
      final m11 = (vy * fux - uy * fvx) / flatArea;
      return Matrix4.identity()
        ..setEntry(0, 0, m00)
        ..setEntry(0, 1, m01)
        ..setEntry(1, 0, m10)
        ..setEntry(1, 1, m11)
        ..setEntry(0, 3, ax - m00 * fx - m01 * fy)
        ..setEntry(1, 3, ay - m10 * fx - m11 * fy);
    }
    return null;
  }

  /// Draws [image], which shows the card and the margin around it at
  /// [pixelRatio], on the surface.
  void paint(Canvas canvas, ui.Image image, double pixelRatio, double shading) {
    final texture = Float32List(flat.length);
    for (var i = 0; i < flat.length; i++) {
      texture[i] = (flat[i] + BendGeometry.margin) * pixelRatio;
    }
    final shader = ui.ImageShader(
      image,
      TileMode.clamp,
      TileMode.clamp,
      Matrix4.identity().storage,
      filterQuality: FilterQuality.medium,
    );
    final paint = Paint()..shader = shader;

    // Two passes, because multiplying can only darken: the second adds the
    // image to itself where the surface is turned toward the light. It would
    // show through parts that hide others, so it fades out before any do.
    final gain = math.min(1.0, narrowest * 5);
    final dark = Int32List(light.length);
    final bright = Int32List(light.length);
    var brightens = false;
    for (var i = 0; i < light.length; i++) {
      final change = light[i] * shading * 1.5;
      final keep = ((1 + math.min(0, change)) * 255).round().clamp(0, 255);
      dark[i] = 0xFF000000 | keep << 16 | keep << 8 | keep;
      final add = (change * gain * 255).round().clamp(0, 160);
      bright[i] = add << 24 | 0x00FFFFFF;
      brightens = brightens || add > 0;
    }
    void draw(Int32List colors) {
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: texture,
        colors: colors,
        indices: indices,
      );
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
      vertices.dispose();
    }

    draw(dark);
    if (brightens) {
      paint.blendMode = BlendMode.plus;
      draw(bright);
    }
    shader.dispose();
  }
}

/// Paints its child under a perspective [transform] like a [Transform], and
/// curled as [bend] says. Without a bend the child is painted live; with one
/// an image of it is.
class BendSurface extends SingleChildRenderObjectWidget {
  /// Creates a surface.
  const BendSurface({
    super.key,
    required this.bend,
    required this.frame,
    required this.transform,
    required this.alignment,
    this.shadow,
    super.child,
  });

  /// How the child is bent.
  final BendConfig bend;

  /// The tilt of the card.
  final TiltFrame frame;

  /// See [Transform.transform].
  final Matrix4 transform;

  /// See [Transform.alignment].
  final Alignment alignment;

  /// A shadow to paint under the child, bent like it. Only the shadows and
  /// the shape of a [BoxDecoration] or [ShapeDecoration] are used.
  final Decoration? shadow;

  @override
  RenderBendSurface createRenderObject(BuildContext context) =>
      RenderBendSurface(
        bend: bend,
        frame: frame,
        transform: transform,
        alignment: alignment,
        shadow: shadow,
        textDirection: Directionality.maybeOf(context),
        devicePixelRatio: _pixelRatio(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderBendSurface renderObject,
  ) => renderObject
    ..bend = bend
    ..frame = frame
    ..transform = transform
    ..alignment = alignment
    ..shadow = shadow
    ..textDirection = Directionality.maybeOf(context)
    ..devicePixelRatio = _pixelRatio(context);

  static double _pixelRatio(BuildContext context) =>
      MediaQuery.maybeDevicePixelRatioOf(context) ??
      View.maybeOf(context)?.devicePixelRatio ??
      1;
}

/// Render object of [BendSurface].
class RenderBendSurface extends RenderProxyBox {
  /// Creates the render object.
  RenderBendSurface({
    required BendConfig bend,
    required TiltFrame frame,
    required Matrix4 transform,
    required Alignment alignment,
    required Decoration? shadow,
    required TextDirection? textDirection,
    required double devicePixelRatio,
  }) : _bend = bend,
       _frame = frame,
       _transform = transform,
       _alignment = alignment,
       _shadow = shadow,
       _textDirection = textDirection,
       _devicePixelRatio = devicePixelRatio {
    _amount = bend.amountFor(frame);
  }

  /// Bends smaller than this cannot be seen, and are not worth an image.
  static const double _minAmount = 1e-3;

  late double _amount;
  BoxPainter? _shadowPainter;
  BendGeometry? _geometry;

  /// See [BendSurface.bend].
  set bend(BendConfig value) {
    if (value == _bend) return;
    final old = _bend;
    _bend = value;
    if (attached && old.animation != value.animation) {
      old.animation?.removeListener(_updateAmount);
      value.animation?.addListener(_updateAmount);
    }
    _updateAmount();
    _changed();
  }

  BendConfig _bend;

  /// See [BendSurface.frame].
  set frame(TiltFrame value) {
    if (value == _frame) return;
    _frame = value;
    _updateAmount();
    _changed();
  }

  TiltFrame _frame;

  /// See [BendSurface.transform].
  set transform(Matrix4 value) {
    if (value == _transform) return;
    _transform = value;
    _changed();
    markNeedsSemanticsUpdate();
  }

  Matrix4 _transform;

  /// See [BendSurface.alignment].
  set alignment(Alignment value) {
    if (value == _alignment) return;
    _alignment = value;
    _changed();
    markNeedsSemanticsUpdate();
  }

  Alignment _alignment;

  /// See [BendSurface.shadow].
  set shadow(Decoration? value) {
    if (value == _shadow) return;
    _shadow = value;
    _shadowPainter?.dispose();
    _shadowPainter = null;
    markNeedsPaint();
  }

  Decoration? _shadow;

  /// The reading direction, for shapes that depend on it.
  set textDirection(TextDirection? value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsPaint();
  }

  TextDirection? _textDirection;

  /// The resolution of the image of the child.
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  double _devicePixelRatio;

  /// Whether the child is painted curled at the moment.
  bool get bent => _amount.abs() >= _minAmount;

  void _changed() {
    _geometry = null;
    markNeedsPaint();
  }

  void _updateAmount() {
    final wasBent = bent;
    final amount = _bend.amountFor(_frame);
    if (amount == _amount) return;
    _amount = amount;
    if (bent != wasBent) markNeedsCompositingBitsUpdate();
    _changed();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _bend.animation?.addListener(_updateAmount);
    _updateAmount();
  }

  @override
  void detach() {
    _bend.animation?.removeListener(_updateAmount);
    super.detach();
  }

  @override
  void dispose() {
    _shadowPainter?.dispose();
    super.dispose();
  }

  @override
  void performLayout() {
    super.performLayout();
    _geometry = null;
  }

  Matrix4 get _effectiveTransform {
    final pivot = _alignment.alongSize(size);
    return Matrix4.translationValues(pivot.dx, pivot.dy, 0)
      ..multiply(_transform)
      ..multiply(Matrix4.translationValues(-pivot.dx, -pivot.dy, 0));
  }

  BendGeometry _geometryFor(double amount) => BendGeometry(
    size: size,
    transform: _effectiveTransform,
    direction: _bend.angle * math.pi / 180,
    bend: amount * _bend.maxAngle * math.pi / 180,
    light: _frame.lighting?.position ?? const Offset(-0.35, -0.6),
  );

  @override
  bool get alwaysNeedsCompositing => child != null && bent;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_effectiveTransform);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      // Like a Transform, whose child can be painted outside its own bounds.
      hitTestChildren(result, position: position);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!hasSize || size.isEmpty) return false;
    final transform = bent && !_paintedFlat
        ? (_geometry ??= _geometryFor(_amount)).mesh.transformAt(position)
        : _effectiveTransform;
    if (transform == null) return false;
    return result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (result, position) =>
          super.hitTestChildren(result, position: position),
    );
  }

  bool get _paintedFlat {
    final layer = this.layer;
    return layer is BendLayer && layer.paintedFlat;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final transform = _effectiveTransform;
    final determinant = transform.determinant();
    if (!determinant.isFinite || determinant == 0) {
      layer = null;
      return;
    }
    if (!bent || size.isEmpty) {
      final translation = MatrixUtils.getAsTranslation(transform);
      if (translation != null) {
        layer = null;
        _paintLive(context, offset + translation);
      } else {
        layer = context.pushTransform(
          needsCompositing,
          offset,
          transform,
          _paintLive,
          oldLayer: layer is TransformLayer ? layer as TransformLayer? : null,
        );
      }
      return;
    }
    final current = layer;
    final bend = current is BendLayer ? current : BendLayer();
    layer = bend;
    bend.configure(
      geometry: _geometry ??= _geometryFor(_amount),
      flatTransform: transform,
      offset: offset,
      pixelRatio: _devicePixelRatio,
      shading: _bend.shading,
      shadow: _shadow,
      textDirection: _textDirection,
    );
    context.pushLayer(bend, (context, _) {
      context.paintChild(child, Offset.zero);
    }, Offset.zero);
  }

  void _paintLive(PaintingContext context, Offset offset) {
    final shadow = _shadow;
    if (shadow != null) {
      (_shadowPainter ??= shadow.createBoxPainter(markNeedsPaint)).paint(
        context.canvas,
        offset,
        ImageConfiguration(size: size, textDirection: _textDirection),
      );
    }
    context.paintChild(child!, offset);
  }
}

/// Draws its children as an image on the curved surface of a
/// [BendGeometry].
///
/// The image is taken while the scene is built, so it is taken again
/// whenever anything below this layer has changed, also behind a
/// [RepaintBoundary], and not otherwise.
class BendLayer extends ContainerLayer {
  late BendGeometry _geometry;
  late Matrix4 _flatTransform;
  late Offset _offset;
  late double _pixelRatio;
  late double _shading;
  Decoration? _shadow;
  TextDirection? _textDirection;
  double? _capturePixelRatio;
  ui.Picture? _picture;

  /// Whether the children could not be made into an image, for example
  /// because they contain a platform view, and are shown flat.
  bool get paintedFlat => _paintedFlat;
  bool _paintedFlat = false;

  /// The largest side of the image, in pixels, that every GPU can handle.
  static const double _maxImageSide = 4096;

  /// Sets what to draw.
  void configure({
    required BendGeometry geometry,
    required Matrix4 flatTransform,
    required Offset offset,
    required double pixelRatio,
    required double shading,
    required Decoration? shadow,
    required TextDirection? textDirection,
  }) {
    _geometry = geometry;
    _flatTransform = flatTransform;
    _offset = offset;
    _pixelRatio = pixelRatio;
    _shading = shading;
    _shadow = shadow;
    _textDirection = textDirection;
    markNeedsAddToScene();
  }

  /// Runs [capture], which must build its scene before it returns, with the
  /// images of all bent surfaces below [root] at [pixelRatio] or more, so
  /// that an image larger than the screen is sharp too.
  static T sharpen<T>(
    ContainerLayer root,
    double pixelRatio,
    T Function() capture,
  ) {
    final bent = <BendLayer>[];
    void visit(ContainerLayer layer) {
      if (layer is BendLayer && pixelRatio > layer._pixelRatio) {
        bent.add(layer);
      }
      var child = layer.firstChild;
      while (child != null) {
        if (child is ContainerLayer) visit(child);
        child = child.nextSibling;
      }
    }

    visit(root);
    for (final layer in bent) {
      layer
        .._capturePixelRatio = pixelRatio
        ..markNeedsAddToScene();
    }
    try {
      return capture();
    } finally {
      for (final layer in bent) {
        layer
          .._capturePixelRatio = null
          ..markNeedsAddToScene();
      }
    }
  }

  ui.Image? _snapshot(double pixelRatio) {
    if (!supportsRasterization()) return null;
    final bounds = (Offset.zero & _geometry.size).inflate(BendGeometry.margin);
    final builder = ui.SceneBuilder()
      ..pushTransform(
        (Matrix4.diagonal3Values(pixelRatio, pixelRatio, 1)..multiply(
              Matrix4.translationValues(-bounds.left, -bounds.top, 0),
            ))
            .storage,
      );
    addChildrenToScene(builder);
    builder.pop();
    final scene = builder.build();
    try {
      return scene.toImageSync(
        (bounds.width * pixelRatio).ceil(),
        (bounds.height * pixelRatio).ceil(),
      );
    } catch (_) {
      // Shown flat instead.
      return null;
    } finally {
      scene.dispose();
    }
  }

  void _paintShadows(Canvas canvas, BendGeometry geometry) {
    final (shadows, outline) = switch (_shadow) {
      BoxDecoration(:final boxShadow, :final borderRadius) => (
        boxShadow,
        (Rect rect) => Path()
          ..addRRect(
            (borderRadius ?? BorderRadius.zero)
                .resolve(_textDirection)
                .toRRect(rect),
          ),
      ),
      ShapeDecoration(:final shadows, :final shape) => (
        shadows,
        (Rect rect) => shape.getOuterPath(rect, textDirection: _textDirection),
      ),
      _ => (null, null),
    };
    if (shadows == null || outline == null) return;
    final bounds = Offset.zero & geometry.size;
    for (final shadow in shadows) {
      final rect = bounds.shift(shadow.offset).inflate(shadow.spreadRadius);
      if (rect.isEmpty) continue;
      canvas.drawPath(geometry.projectPath(outline(rect)), shadow.toPaint());
    }
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final longest = _geometry.size.longestSide + 2 * BendGeometry.margin;
    final pixelRatio = math.min(
      _capturePixelRatio ?? _pixelRatio,
      _maxImageSide / longest,
    );
    final image = _snapshot(pixelRatio);
    _paintedFlat = image == null;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (image == null) {
      _paintShadows(
        canvas,
        BendGeometry(
          size: _geometry.size,
          transform: _flatTransform,
          direction: 0,
          bend: 0,
        ),
      );
    } else {
      _paintShadows(canvas, _geometry);
      _geometry.mesh.paint(canvas, image, pixelRatio, _shading);
      image.dispose();
    }
    _picture?.dispose();
    final picture = _picture = recorder.endRecording();

    // A layer of its own, so that the engine can keep it while nothing below
    // changes.
    engineLayer = builder.pushOffset(
      _offset.dx,
      _offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    builder.addPicture(Offset.zero, picture);
    if (image == null) {
      builder.pushTransform(_flatTransform.storage);
      addChildrenToScene(builder);
      builder.pop();
    }
    builder.pop();
  }

  @override
  void applyTransform(Layer? child, Matrix4 transform) => transform
    ..multiply(Matrix4.translationValues(_offset.dx, _offset.dy, 0))
    ..multiply(_flatTransform);

  @override
  void dispose() {
    _picture?.dispose();
    _picture = null;
    super.dispose();
  }
}
