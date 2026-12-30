import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

/// Moves 1, 10 or 50 cards at once and shows how long frames take. Run it
/// with `flutter run --profile` on a real device: debug builds and
/// simulators say little about the speed of an app.
class BenchmarkPage extends StatefulWidget {
  const BenchmarkPage({super.key});

  @override
  State<BenchmarkPage> createState() => _BenchmarkPageState();
}

class _BenchmarkPageState extends State<BenchmarkPage> {
  static const _shines = <(String, ShineConfig)>[
    ('No shine', ShineConfig.none),
    ('Gold (gradient)', ShineConfig.gold()),
    ('Holographic', ShineConfig.holographic()),
    ('Cracked ice', ShineConfig.crackedIce()),
    (
      'Three layers',
      ShineConfig.layered([
        ShineConfig.brushedMetal(),
        ShineConfig.diamond(intensity: 0.3),
        ShineConfig.silver(intensity: 0.2),
      ]),
    ),
  ];

  /// Frames in the running average.
  static const _window = 120;

  int _count = 10;
  int _shine = 2;
  TiltQuality _quality = TiltQuality.high;
  final List<FrameTiming> _timings = [];
  int _sinceUpdate = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    _timings.addAll(timings);
    if (_timings.length > _window) {
      _timings.removeRange(0, _timings.length - _window);
    }
    _sinceUpdate += timings.length;
    if (_sinceUpdate < 30) return;
    _sinceUpdate = 0;
    setState(() {});
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _timings.clear();
  });

  String _describe(String name, Duration Function(FrameTiming) part) {
    if (_timings.isEmpty) return '$name: measuring';
    final ms = [for (final t in _timings) part(t).inMicroseconds / 1000]
      ..sort();
    final average = ms.reduce((a, b) => a + b) / ms.length;
    final slow = ms[(ms.length * 0.95).floor().clamp(0, ms.length - 1)];
    return '$name: ${average.toStringAsFixed(1)} ms on average, '
        '${slow.toStringAsFixed(1)} ms at the 95th percentile';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Benchmark')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final n in const [1, 10, 50])
                      ChoiceChip(
                        label: Text('$n'),
                        selected: n == _count,
                        onSelected: (_) => _change(() => _count = n),
                      ),
                    for (var i = 0; i < _shines.length; i++)
                      ChoiceChip(
                        label: Text(_shines[i].$1),
                        selected: i == _shine,
                        onSelected: (_) => _change(() => _shine = i),
                      ),
                    for (final q in TiltQuality.values)
                      ChoiceChip(
                        label: Text(q.name),
                        selected: q == _quality,
                        onSelected: (_) => _change(() => _quality = q),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(_describe('Build', (t) => t.buildDuration)),
                Text(_describe('Raster', (t) => t.rasterDuration)),
                if (!kProfileMode)
                  const Text('Run with --profile for meaningful numbers.'),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = math.max(
                  1,
                  math
                      .sqrt(
                        _count * constraints.maxWidth / constraints.maxHeight,
                      )
                      .ceil(),
                );
                final rows = (_count / columns).ceil();
                return Column(
                  children: [
                    for (var r = 0; r < rows; r++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var c = 0; c < columns; c++)
                              Expanded(
                                child: r * columns + c < _count
                                    ? Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: _card(r * columns + c),
                                      )
                                    : const SizedBox(),
                              ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(int index) => TiltShineCard(
    animation: const TiltAnimation.orbit(duration: Duration(seconds: 3)),
    shine: _shines[_shine].$2,
    quality: _quality,
    borderRadius: BorderRadius.circular(12),
    child: ColoredBox(color: Colors.primaries[index % 18].shade900),
  );
}
