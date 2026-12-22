import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Golden tests here compare with a tolerance, because CPU rasterizers on
/// different machines (for example arm64 and x64) round gradients and
/// antialiasing slightly differently. The scenes contain no text, so fonts
/// play no part.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final comparator = goldenFileComparator;
  if (comparator is LocalFileComparator) {
    goldenFileComparator = TolerantGoldenComparator(
      comparator.basedir.resolve('goldens_test.dart'),
    );
  }
  await testMain();
}

/// Passes when at most [maxDifferentPixels] of the pixels differ by more
/// than [channelTolerance] in any channel.
class TolerantGoldenComparator extends LocalFileComparator {
  /// Creates a comparator for goldens next to [testFile].
  TolerantGoldenComparator(
    super.testFile, {
    this.channelTolerance = 3,
    this.maxDifferentPixels = 0.002,
  });

  /// Largest per-channel difference, out of 255, that still counts as equal.
  final int channelTolerance;

  /// Fraction of pixels allowed to differ by more than [channelTolerance].
  final double maxDifferentPixels;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final goldenBytes = Uint8List.fromList(await getGoldenBytes(golden));
    final actual = await _decode(imageBytes);
    final expected = await _decode(goldenBytes);
    if (actual.width == expected.width && actual.height == expected.height) {
      final a = actual.rgba, e = expected.rgba;
      var different = 0;
      for (var i = 0; i < a.length; i += 4) {
        for (var c = 0; c < 4; c++) {
          if ((a[i + c] - e[i + c]).abs() > channelTolerance) {
            different++;
            break;
          }
        }
      }
      final pixels = a.length ~/ 4;
      if (different <= pixels * maxDifferentPixels) return true;
      debugPrint(
        '$golden: $different of $pixels pixels differ by more than '
        '$channelTolerance.',
      );
    }
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      goldenBytes,
    );
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }

  static Future<({int width, int height, Uint8List rgba})> _decode(
    Uint8List png,
  ) async {
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final data = await image.toByteData();
    final result = (
      width: image.width,
      height: image.height,
      rgba: data!.buffer.asUint8List(),
    );
    image.dispose();
    codec.dispose();
    return result;
  }
}
