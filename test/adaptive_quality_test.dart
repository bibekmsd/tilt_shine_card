import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/src/utils/adaptive_quality.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

const _budget = Duration(microseconds: 16667);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void frames(AdaptiveQuality quality, int count, int milliseconds) {
    for (var i = 0; i < count; i++) {
      quality.addFrame(Duration(milliseconds: milliseconds), _budget);
    }
  }

  test('steps down while frames are slow, but not for a hiccup', () {
    final quality = AdaptiveQuality();
    var changes = 0;
    quality.addListener(() => changes++);
    for (var i = 0; i < 20; i++) {
      frames(quality, 27, 10);
      frames(quality, 3, 40);
    }
    expect(quality.value, TiltQuality.high);
    frames(quality, AdaptiveQuality.window, 20);
    expect(quality.value, TiltQuality.medium);
    frames(quality, AdaptiveQuality.window * 5, 20);
    expect(quality.value, TiltQuality.low);
    expect(changes, 2);
    quality.dispose();
  });

  test('recovers after a calm time, a limited number of times', () {
    final quality = AdaptiveQuality();
    for (var i = 0; i < AdaptiveQuality.maxRecoveries; i++) {
      frames(quality, AdaptiveQuality.window, 20);
      expect(quality.value, TiltQuality.medium);
      // Within the budget, but without room to spare.
      frames(quality, 1000, 12);
      expect(quality.value, TiltQuality.medium);
      frames(quality, AdaptiveQuality.calmFrames, 4);
      expect(quality.value, TiltQuality.high);
    }
    frames(quality, AdaptiveQuality.window, 20);
    frames(quality, 5000, 4);
    expect(quality.value, TiltQuality.medium);
    quality.dispose();
  });

  /// Uses up the quick recoveries, and ends at medium quality.
  AdaptiveQuality exhausted() {
    final quality = AdaptiveQuality();
    for (var i = 0; i < AdaptiveQuality.maxRecoveries; i++) {
      frames(quality, AdaptiveQuality.window, 20);
      frames(quality, AdaptiveQuality.calmFrames, 4);
    }
    frames(quality, AdaptiveQuality.window, 20);
    expect(quality.value, TiltQuality.medium);
    return quality;
  }

  /// Calm frames until the quality steps up.
  int untilRecovery(AdaptiveQuality quality) {
    final from = quality.value;
    var count = 0;
    while (quality.value == from && count < 200000) {
      frames(quality, 1, 4);
      count++;
    }
    return count;
  }

  test('one bad patch does not lower the quality forever', () {
    final quality = exhausted();
    expect(untilRecovery(quality), AdaptiveQuality.earnFrames);
    expect(quality.value, TiltQuality.high);
    quality.dispose();
  });

  test('a device that cannot keep up tries ever less often', () {
    final quality = exhausted();
    final waits = <int>[];
    for (var i = 0; i < 6; i++) {
      waits.add(untilRecovery(quality) ~/ AdaptiveQuality.earnFrames);
      frames(quality, AdaptiveQuality.window, 20);
      expect(quality.value, TiltQuality.medium);
    }
    expect(waits, [1, 2, 4, 8, 8, 8]);
    quality.dispose();
  });

  test('slow frames at the lowest quality earn nothing', () {
    final quality = exhausted();
    for (var i = 0; i < 100; i++) {
      frames(quality, AdaptiveQuality.window * 10, 4);
      frames(quality, AdaptiveQuality.window, 20);
    }
    expect(quality.value, TiltQuality.low);
    quality.dispose();
  });

  test('a long time at full quality forgives the past', () {
    final quality = exhausted();
    untilRecovery(quality);
    frames(quality, AdaptiveQuality.maxEarnFrames, 10);
    expect(quality.value, TiltQuality.high);
    // The quick recoveries are back, and so is the first wait.
    for (var i = 0; i < AdaptiveQuality.maxRecoveries; i++) {
      frames(quality, AdaptiveQuality.window, 20);
      expect(untilRecovery(quality), AdaptiveQuality.calmFrames);
    }
    frames(quality, AdaptiveQuality.window, 20);
    expect(untilRecovery(quality), AdaptiveQuality.earnFrames);
    quality.dispose();
  });

  test('starts afresh once nothing listens', () {
    final quality = AdaptiveQuality();
    void first() {}
    void second() {}
    quality
      ..addListener(first)
      ..addListener(second);
    frames(quality, AdaptiveQuality.window * 3, 20);
    expect(quality.value, TiltQuality.low);
    quality.removeListener(first);
    expect(quality.value, TiltQuality.low);
    quality.removeListener(second);
    expect(quality.value, TiltQuality.high);
    quality.dispose();
  });
}
