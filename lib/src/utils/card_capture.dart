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
  /// If a change has not been painted yet, or a frame is already scheduled
  /// (for example by a child with its own repaint boundary), waits for that
  /// frame first, so the image never shows an earlier state. Throws a
  /// [StateError] if the card is still not painted after [frameTimeout], for
  /// example because the app is in the background or the card is offstage.
  Future<ui.Image> capture({
    double pixelRatio = 1,
    EdgeInsets padding = EdgeInsets.zero,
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
    return BendLayer.sharpen(
      layer,
      pixelRatio,
      () => layer.toImage(
        padding.inflateRect(Offset.zero & size),
        pixelRatio: pixelRatio,
      ),
    );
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
