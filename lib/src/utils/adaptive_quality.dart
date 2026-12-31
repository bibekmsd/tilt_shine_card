import 'dart:math' as math;
import 'dart:ui' show FrameTiming, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../models/tilt_quality.dart';

/// Chooses the quality for all cards with [TiltQuality.adaptive], from how
/// long the raster thread takes per frame. Measures only while a card
/// listens, and starts afresh once none does.
///
/// There is one level for all cards because there is one measurement: the
/// raster thread draws all of them, and everything else, in one go, so the
/// time of a frame does not tell which card was slow. Levels per card would
/// all move together, or punish the wrong card.
///
/// Not exported.
class AdaptiveQuality extends ChangeNotifier {
  /// Creates a measurement of its own. For tests; cards share [instance].
  @visibleForTesting
  AdaptiveQuality();

  /// The measurement shared by all cards.
  static final AdaptiveQuality instance = AdaptiveQuality();

  /// Frames per decision to step down.
  static const int window = 30;

  /// Calm frames in a row before stepping up.
  static const int calmFrames = 300;

  /// How often the quality may step up again quickly after a drop. Then it
  /// stays until a recovery has been earned back, so that a card does not
  /// switch back and forth.
  static const int maxRecoveries = 2;

  /// Frames without a slow [window] that earn one recovery back: 100 seconds
  /// at 60 frames per second.
  ///
  /// Each recovery that is earned at a lower quality doubles the frames for
  /// the next, up to [maxEarnFrames], as the drop it follows shows that the
  /// device could not hold the higher one. All is forgiven once the full
  /// quality has lasted long enough to earn every recovery back.
  static const int earnFrames = 6000;

  /// The most frames it takes to earn a recovery back.
  static const int maxEarnFrames = earnFrames * 8;

  static const List<TiltQuality> _levels = [
    TiltQuality.high,
    TiltQuality.medium,
    TiltQuality.low,
  ];

  int _level = 0;
  int _frames = 0;
  int _slow = 0;
  int _calm = 0;
  int _recoveries = 0;
  int _steady = 0;
  int _earnFrames = earnFrames;

  /// The current quality: high, medium or low.
  TiltQuality get value => _levels[_level];

  @override
  void addListener(VoidCallback listener) {
    if (!hasListeners) {
      SchedulerBinding.instance.addTimingsCallback(_onTimings);
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    final had = hasListeners;
    super.removeListener(listener);
    if (had && !hasListeners) {
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
      // The cards that were slow are gone, so nothing holds for the next.
      _level = _frames = _slow = _calm = _recoveries = _steady = 0;
      _earnFrames = earnFrames;
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    final views = PlatformDispatcher.instance.views;
    var rate = views.isEmpty ? 60.0 : views.first.display.refreshRate;
    // Some platforms do not know it.
    if (rate < 30) rate = 60;
    final budget = Duration(microseconds: (1e6 / rate).round());
    for (final timing in timings) {
      addFrame(timing.rasterDuration, budget);
    }
  }

  /// Counts one frame that took [raster] of its [budget].
  @visibleForTesting
  void addFrame(Duration raster, Duration budget) {
    _frames++;
    if (raster > budget) _slow++;
    _calm = raster * 2 < budget ? _calm + 1 : 0;
    _steady++;
    if (_frames >= window) {
      final tooSlow = _slow * 4 > _frames;
      _frames = _slow = 0;
      if (tooSlow) _steady = 0;
      if (tooSlow && _level < _levels.length - 1) {
        _calm = 0;
        _level++;
        notifyListeners();
        return;
      }
    }
    if (_recoveries > 0 && _steady >= _earnFrames) {
      _steady = 0;
      _recoveries--;
      if (_level > 0) {
        _earnFrames = math.min(_earnFrames * 2, maxEarnFrames);
      } else if (_recoveries == 0) {
        _earnFrames = earnFrames;
      }
    }
    if (_calm >= calmFrames && _level > 0 && _recoveries < maxRecoveries) {
      _calm = _frames = _slow = _steady = 0;
      _recoveries++;
      _level--;
      notifyListeners();
    }
  }
}
