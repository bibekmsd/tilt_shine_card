import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

import 'designs.dart';
import 'options.dart';
import 'showroom.dart';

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

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _scroll = ScrollController();
  int _selected = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(int index) => setState(() => _selected = index);

  void _openInPlayground(int index) {
    _select(index);
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('tilt_shine_card')),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          const _SectionTitle('Playground'),
          Playground(design: cardDesigns[_selected]),
          const SizedBox(height: 16),
          _DesignPicker(selected: _selected, onSelected: _select),
          const SizedBox(height: 32),
          const _SectionTitle('Showroom'),
          const Showroom(),
          const SizedBox(height: 32),
          const _SectionTitle('Gallery'),
          Gallery(selected: _selected, onOpen: _openInPlayground),
        ],
      ),
    );
  }
}

/// Chips for choosing which design the playground shows.
class _DesignPicker extends StatelessWidget {
  const _DesignPicker({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Card', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < cardDesigns.length; i++)
              ChoiceChip(
                label: Text(cardDesigns[i].name),
                selected: i == selected,
                onSelected: (_) => onSelected(i),
              ),
          ],
        ),
      ],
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
  const Playground({super.key, required this.design});

  /// The card shown. Changing it applies the design's recommended shine.
  final CardDesign design;

  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  final _controller = TiltShineController();
  // The option in use, or null for the design's own shine.
  Option<ShineConfig>? _shineOption;
  late double _intensity;
  Option<TiltAnimation?> _animation = animationOptions.first;
  double _thickness = 0;
  double _bevel = 0;

  @override
  void initState() {
    super.initState();
    _applyDesignDefaults();
    // Rebuild the sliders whenever the card moves.
    _controller.addListener(_onTilt);
  }

  @override
  void didUpdateWidget(Playground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.design != widget.design) {
      _applyDesignDefaults();
      _controller
        ..unfreeze(reset: false)
        ..reset()
        ..showFront();
    }
  }

  void _applyDesignDefaults() {
    _shineOption = null;
    _intensity = widget.design.intensity;
  }

  void _onTilt() => setState(() {});

  @override
  void dispose() {
    _controller
      ..removeListener(_onTilt)
      ..dispose();
    super.dispose();
  }

  /// The option that the shown shine corresponds to.
  Option<ShineConfig> get _selectedShine =>
      _shineOption ??
      switch (widget.design.shine) {
        ShineType.metallic => shineOptions.firstWhere((o) => o.code == 'gold'),
        final type => shineOptions.firstWhere((o) => o.value.type == type),
      };

  ShineConfig get _shine =>
      _shineOption?.value.copyWith(intensity: _intensity) ??
      widget.design.shineConfig(intensity: _intensity);

  void _selectShine(Option<ShineConfig> option) => setState(() {
    _shineOption = option;
    if (option.value.type != ShineType.none) {
      _intensity = option.value.intensity;
    }
  });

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
    final design = widget.design;
    final maxAngle = design.maxAngle;
    final card = Column(
      children: [
        // As tall as the tallest design, so the controls below stay put.
        SizedBox(
          height: 360,
          child: Center(
            child: SizedBox.fromSize(
              size: design.size,
              child: TiltShineCard(
                controller: _controller,
                tilt: TiltConfig(maxAngle: design.maxAngle),
                shine: _shine,
                shadow: const ShadowConfig(),
                edge: _thickness > 0
                    ? EdgeConfig(
                        thickness: _thickness,
                        bevel: _bevel,
                        highlight: _bevel > 0 ? 0.8 : 0,
                      )
                    : null,
                animation: _animation.value,
                borderRadius: BorderRadius.circular(design.radius),
                shape: design.shape,
                spin: const SpinConfig(),
                back: design.back,
                // Tab to the card, then turn it with the arrow keys; Enter
                // or Space flips it.
                focusable: true,
                keyboardRotation: const KeyboardRotation(),
                child: design.front,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '${design.name} · ${design.description}\n'
          'Swipe sideways to spin · ${_controller.showsBack ? 'back' : 'front'}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final option in shineOptions)
              ChoiceChip(
                label: Text(option.label),
                selected: option == _selectedShine,
                onSelected: (_) => _selectShine(option),
              ),
          ],
        ),
        const Divider(height: 24),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final option in animationOptions)
              ChoiceChip(
                label: Text(option.label),
                selected: option == _animation,
                onSelected: (_) => setState(() => _animation = option),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _LabeledSlider(
          label: 'Rotation X',
          value: angles.x,
          display: '${angles.x.round()}°',
          min: -maxAngle,
          max: maxAngle,
          onChanged: (v) =>
              _controller.setAngles(x: v, y: angles.y, animate: false),
        ),
        _LabeledSlider(
          label: 'Rotation Y',
          value: angles.y,
          display: '${angles.y.round()}°',
          min: -maxAngle,
          max: maxAngle,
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
        _LabeledSlider(
          label: 'Thickness',
          value: _thickness,
          display: '${_thickness.round()} px',
          min: 0,
          max: 24,
          onChanged: (v) => setState(() => _thickness = v.roundToDouble()),
        ),
        _LabeledSlider(
          label: 'Bevel',
          value: _bevel,
          display: '${_bevel.round()} px',
          min: 0,
          max: 12,
          onChanged: (v) => setState(() => _bevel = v.roundToDouble()),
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
            OutlinedButton.icon(
              onPressed: () => _controller.flip(),
              icon: const Icon(Icons.flip),
              label: const Text('Flip'),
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
            OutlinedButton.icon(
              onPressed: () =>
                  unawaited(_controller.play(const TiltAnimation.celebrate())),
              icon: const Icon(Icons.celebration),
              label: const Text('Celebrate'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _CodePanel(
          cardCode(
            shine: _selectedShine,
            intensity: _intensity,
            animation: _animation,
            maxAngle: maxAngle,
            size: design.size,
            radius: design.radius,
            round: design.round,
            thickness: _thickness,
            bevel: _bevel,
            twoSided: design.back != null,
          ),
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

/// The code for the card in the playground, ready to copy.
class _CodePanel extends StatelessWidget {
  const _CodePanel(this.code);

  final String code;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black26,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 48, 16),
          child: SelectableText(
            code,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: IconButton(
            tooltip: 'Copy code',
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () =>
                unawaited(Clipboard.setData(ClipboardData(text: code))),
          ),
        ),
      ],
    ),
  );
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

/// Every design, each with its recommended settings.
class Gallery extends StatelessWidget {
  const Gallery({super.key, required this.selected, required this.onOpen});

  /// Index of the design currently in the playground.
  final int selected;

  /// Called with a design's index to show it in the playground.
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 32,
      runSpacing: 40,
      alignment: WrapAlignment.center,
      // The cards differ in height; line up their captions.
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        for (var i = 0; i < cardDesigns.length; i++)
          _GalleryItem(
            design: cardDesigns[i],
            inPlayground: i == selected,
            onOpen: () => onOpen(i),
            theme: theme,
          ),
      ],
    );
  }
}

class _GalleryItem extends StatelessWidget {
  const _GalleryItem({
    required this.design,
    required this.inPlayground,
    required this.onOpen,
    required this.theme,
  });

  final CardDesign design;
  final bool inPlayground;
  final VoidCallback onOpen;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.fromSize(
          size: design.size,
          child: TiltShineCard(
            tilt: TiltConfig(maxAngle: design.maxAngle),
            shine: design.shineConfig(),
            shadow: const ShadowConfig(),
            borderRadius: BorderRadius.circular(design.radius),
            shape: design.shape,
            spin: const SpinConfig(),
            back: design.back,
            child: design.front,
          ),
        ),
        const SizedBox(height: 12),
        Text(design.name, style: theme.textTheme.titleSmall),
        Text(design.description, style: theme.textTheme.bodySmall),
        Text(design.sizeLabel, style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        inPlayground
            ? const TextButton(onPressed: null, child: Text('In playground'))
            : TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_full, size: 18),
                label: const Text('Open in playground'),
              ),
      ],
    );
  }
}
