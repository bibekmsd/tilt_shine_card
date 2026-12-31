import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../widgets/tilt_bend.dart';

/// A [RepaintBoundary] that can capture content painted outside its bounds,
/// such as the corners of a card in perspective and its shadow.
class CaptureBoundary extends SingleChildRenderObjectWidget {
  /// Creates a capture boundary.
  const CaptureBoundary({super.key, super.child});

  @override
  RenderCaptureBoundary createRenderObject(BuildContext context) =>
      RenderCaptureBoundary();
}

/// Render object of [CaptureBoundary].
class RenderCaptureBoundary extends RenderRepaintBoundary {
  // Tracked here because [debugNeedsPaint] only works in debug builds.
  bool _paintPending = true;

  /// Whether a change has not been painted yet, so the layer is stale.
  bool get paintPending => _paintPending;

  @override
  void markNeedsPaint() {
    _paintPending = true;
    super.markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    _paintPending = false;
  }

  /// How long [capture] waits for a pending frame. Frames stop while the
  /// app is in the background, so the wait must end.
  static const Duration frameTimeout = Duration(seconds: 1);

  /// Captures the boundary's layer, grown by [padding] on every side.
  ///
  /// Without a [padding], [measurePadding] is asked for one. It is called
  /// when the card is painted, so it can go by what is on the screen.
  ///
  /// If a change has not been painted yet, or a frame is already scheduled
  /// (for example by a child with its own repaint boundary), waits for that
  /// frame first, so the image never shows an earlier state. Throws a
  /// [StateError] if the card is still not painted after [frameTimeout], for
  /// example because the app is in the background or the card is offstage.
  Future<ui.Image> capture({
    double pixelRatio = 1,
    EdgeInsets? padding,
    EdgeInsets Function(Size size)? measurePadding,
  }) async {
    final scheduler = SchedulerBinding.instance;
    if (_paintPending || scheduler.hasScheduledFrame) {
      scheduler.scheduleFrame();
      await scheduler.endOfFrame.timeout(frameTimeout, onTimeout: () {});
    }
    final layer = this.layer;
    if (_paintPending || !attached || layer is! OffsetLayer) {
      throw StateError(
        'The card could not be painted, so it was not captured.',
      );
    }
    final room = padding ?? measurePadding?.call(size) ?? EdgeInsets.zero;
    return BendLayer.sharpen(
      layer,
      pixelRatio,
      () => layer.toImage(
        room.inflateRect(Offset.zero & size),
        pixelRatio: pixelRatio,
      ),
    );
  }
}

/// Finds the room that a card in perspective needs around its own rectangle.
class CardExtent {
  /// Starts with a card of [size], transformed around [pivot], that needs no
  /// room. [limit] is the most that a side may need.
  CardExtent(this.size, {required this.pivot, required this.limit});

  /// The card's size.
  final Size size;

  /// The point that transforms keep in place.
  final Alignment pivot;

  /// The most room on a side. Corners close to the viewer are projected very
  /// far out, and those behind the viewer nowhere, so without it a card could
  /// ask for an image of any size.
  final double limit;

  /// The room needed on the left and right.
  double get horizontal => math.min(_horizontal, limit);
  double _horizontal = 0;

  /// The room needed at the top and bottom.
  double get vertical => math.min(_vertical, limit);
  double _vertical = 0;

  /// Below this, a corner counts as behind the viewer. At flat it is 1.
  static const double _nearest = 0.05;

  /// Makes room for [rect], in the card's coordinates and at depth [z], drawn
  /// with [transform] and then moved by [offset].
  void add(
    Rect rect,
    Matrix4 transform, {
    double z = 0,
    Offset offset = Offset.zero,
  }) {
    final m = transform.storage;
    final origin = pivot.alongSize(size);
    for (final corner in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      final x = corner.dx - origin.dx, y = corner.dy - origin.dy;
      final w = m[3] * x + m[7] * y + m[11] * z + m[15];
      if (!(w > _nearest)) {
        _horizontal = _vertical = double.infinity;
        return;
      }
      final px = (m[0] * x + m[4] * y + m[8] * z + m[12]) / w;
      final py = (m[1] * x + m[5] * y + m[9] * z + m[13]) / w;
      _addPoint(Offset(px, py) + origin + offset);
    }
  }

  /// Makes room for [rect], in the card's coordinates, drawn flat.
  void addFlat(Rect rect) {
    _addPoint(rect.topLeft);
    _addPoint(rect.bottomRight);
  }

  void _addPoint(Offset p) {
    _horizontal = math.max(_horizontal, math.max(-p.dx, p.dx - size.width));
    _vertical = math.max(_vertical, math.max(-p.dy, p.dy - size.height));
  }
}

/// Image helpers used by [TiltShineController].
abstract final class CardCapture {
  /// Encodes [image] as PNG bytes and disposes it.
  static Future<Uint8List> encodePng(ui.Image image) async {
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('The image could not be encoded as PNG.');
      }
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}
