import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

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
  /// Captures the boundary's layer, grown by [padding] on every side.
  Future<ui.Image> capture({
    double pixelRatio = 1,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    assert(!debugNeedsPaint, 'Capture after the card has been painted.');
    final layer = this.layer! as OffsetLayer;
    return layer.toImage(
      padding.inflateRect(Offset.zero & size),
      pixelRatio: pixelRatio,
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
