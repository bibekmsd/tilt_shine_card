import 'package:flutter/material.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'cards.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'tilt_shine_card',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF345747),
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0E1012),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('tilt_shine_card')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: const [
          _SectionTitle('Playground'),
          Playground(),
          SizedBox(height: 32),
          _SectionTitle('Gallery'),
          Gallery(),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16, top: 8),
    child: Text(text, style: Theme.of(context).textTheme.headlineSmall),
  );
}

/// One card driven by sliders, like the web prototype.
class Playground extends StatefulWidget {
  const Playground({super.key});

  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  final _controller = TiltShineController();
  ShineType _type = ShineType.holographic;
  double _intensity = 0.4;

  @override
  void initState() {
    super.initState();
    // Rebuild the sliders whenever the card moves.
    _controller.addListener(_onTilt);
  }

  void _onTilt() => setState(() {});

  @override
  void dispose() {
    _controller
      ..removeListener(_onTilt)
      ..dispose();
    super.dispose();
  }

  ShineConfig get _shine => ShineConfig(
    type: _type,
    intensity: _intensity,
    colors: _type == ShineType.metallic ? ShineConfig.goldColors : null,
    alwaysVisible: _type != ShineType.glare,
  );

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final png = await _controller.capturePng(pixelRatio: 2);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Exported PNG (${(png.length / 1024).round()} KB)'),
          content: Image.memory(png, height: 360),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final angles = _controller.angles;
    final card = Center(
      child: SizedBox(
        width: 260,
        height: 360,
        child: TiltShineCard(
          controller: _controller,
          tilt: const TiltConfig(maxAngle: 20),
          shine: _shine,
          shadow: const ShadowConfig(),
          borderRadius: BorderRadius.circular(24),
          child: const CollectibleCard(),
        ),
      ),
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<ShineType>(
          segments: const [
            ButtonSegment(value: ShineType.glare, label: Text('Glare')),
            ButtonSegment(value: ShineType.metallic, label: Text('Metal')),
            ButtonSegment(value: ShineType.holographic, label: Text('Holo')),
          ],
          selected: {_type},
          onSelectionChanged: (s) => setState(() => _type = s.first),
        ),
        const SizedBox(height: 12),
        _LabeledSlider(
          label: 'Rotation X',
          value: angles.x,
          display: '${angles.x.round()}°',
          min: -20,
          max: 20,
          onChanged: (v) =>
              _controller.setAngles(x: v, y: angles.y, animate: false),
        ),
        _LabeledSlider(
          label: 'Rotation Y',
          value: angles.y,
          display: '${angles.y.round()}°',
          min: -20,
          max: 20,
          onChanged: (v) =>
              _controller.setAngles(x: angles.x, y: v, animate: false),
        ),
        _LabeledSlider(
          label: 'Shine intensity',
          value: _intensity,
          display: '${(_intensity * 100).round()}%',
          min: 0,
          max: 1,
          onChanged: (v) => setState(() => _intensity = v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _controller.reset(),
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset card'),
            ),
            FilterChip(
              label: const Text('Freeze'),
              selected: _controller.isFrozen,
              onSelected: (v) =>
                  v ? _controller.freeze() : _controller.unfreeze(),
            ),
            FilledButton.icon(
              onPressed: _export,
              icon: const Icon(Icons.ios_share),
              label: const Text('Export PNG'),
            ),
          ],
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 720) {
          return Row(
            children: [
              Expanded(child: card),
              const SizedBox(width: 32),
              SizedBox(width: 360, child: controls),
            ],
          );
        }
        return Column(children: [card, const SizedBox(height: 32), controls]);
      },
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.value,
    required this.display,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final String display;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 120, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
        SizedBox(width: 44, child: Text(display, textAlign: TextAlign.end)),
      ],
    );
  }
}

/// A grid of card styles.
class Gallery extends StatelessWidget {
  const Gallery({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <(String, Widget)>[
      (
        'TiltCard (simple)',
        TiltCard(
          maxTilt: 0.35,
          shineIntensity: 0.5,
          borderRadius: 24,
          child: const PremiumCard(),
        ),
      ),
      (
        'Gold metallic',
        TiltShineCard(
          shine: const ShineConfig.gold(),
          shadow: const ShadowConfig(),
          borderRadius: BorderRadius.circular(18),
          child: const MembershipCard(),
        ),
      ),
      (
        'Holographic shader',
        TiltShineCard(
          shine: const ShineConfig.holographic(intensity: 0.6),
          shadow: const ShadowConfig(),
          child: const CollectibleCard(),
        ),
      ),
      (
        'Parallax layers',
        TiltShineCard(
          tilt: const TiltConfig(maxAngle: 14),
          shine: ShineConfig.glare(intensity: 0.25),
          shadow: const ShadowConfig(),
          child: const ParallaxCard(),
        ),
      ),
      (
        'Selective shine',
        TiltShineCard(
          shine: ShineConfig.none,
          shadow: const ShadowConfig(),
          child: const SelectiveShineCard(),
        ),
      ),
    ];

    return Wrap(
      spacing: 32,
      runSpacing: 40,
      alignment: WrapAlignment.center,
      children: [
        for (final (label, card) in items)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 240, height: 340, child: card),
              const SizedBox(height: 12),
              Text(label),
            ],
          ),
      ],
    );
  }
}
