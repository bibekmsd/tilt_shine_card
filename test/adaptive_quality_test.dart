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
}
