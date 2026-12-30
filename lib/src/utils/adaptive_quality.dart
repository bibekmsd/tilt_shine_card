import 'dart:ui' show FrameTiming, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../models/tilt_quality.dart';

/// Chooses the quality for all cards with [TiltQuality.adaptive], from how
/// long the raster thread takes per frame. Measures only while a card
/// listens.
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

  /// How often the quality may step up again after a drop. Then it stays, so
  /// that a card does not switch back and forth.
  static const int maxRecoveries = 2;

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
      _frames = _slow = _calm = 0;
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
    if (_frames >= window) {
      final tooSlow = _slow * 4 > _frames;
      _frames = _slow = 0;
      if (tooSlow && _level < _levels.length - 1) {
        _calm = 0;
        _level++;
        notifyListeners();
        return;
      }
    }
    if (_calm >= calmFrames && _level > 0 && _recoveries < maxRecoveries) {
      _calm = _frames = _slow = 0;
      _recoveries++;
      _level--;
      notifyListeners();
    }
  }
}
