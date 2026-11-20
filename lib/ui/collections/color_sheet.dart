import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../theme.dart';

/// Lets the user pick any color for the collection [name]: the app's
/// swatches as quick picks, then hue, saturation and lightness sliders and
/// a hex code, with a preview of the tile. Returns null when cancelled.
Future<Color?> pickCollectionColor(
  BuildContext context, {
  required String name,
  required Color initial,
}) =>
    showModalBottomSheet<Color>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ColorSheet(name: name, initial: initial),
    );

class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.name, required this.initial});

  final String name;
  final Color initial;

  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends State<_ColorSheet> {
  // Kept as HSL so a gray doesn't lose its hue while dragging.
  late HSLColor _hsl = HSLColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: _hexOf(widget.initial));

  Color get _color => _hsl.toColor().withValues(alpha: 1);

  static String _hexOf(Color c) =>
      (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _set(HSLColor hsl, {bool fromHex = false}) {
    setState(() => _hsl = hsl);
    if (!fromHex) _hex.text = _hexOf(_color);
  }

  void _setColor(Color c) => _set(HSLColor.fromColor(c));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final kitchen = KitchenColors.of(context);
    final glaze = Glaze.on(_color);
    final selected = _color.toARGB32();

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.collectionColor, style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            // Preview, like the tile on Home.
            Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: glaze.background,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(Icons.folder_outlined, color: glaze.foreground),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 17, color: glaze.foreground),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final swatch in kitchen.swatches)
                  _Swatch(
                    glaze: swatch,
                    selected: swatch.background.toARGB32() == selected,
                    onTap: () => _setColor(swatch.background),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            _GradientSlider(
              label: l10n.colorHue,
              value: _hsl.hue / 360,
              colors: [
                for (var h = 0; h <= 360; h += 60)
                  _hsl.withHue(h.toDouble()).toColor(),
              ],
              onChanged: (v) => _set(_hsl.withHue(v * 360)),
            ),
            _GradientSlider(
              label: l10n.colorSaturation,
              value: _hsl.saturation,
              colors: [
                _hsl.withSaturation(0).toColor(),
                _hsl.withSaturation(1).toColor(),
              ],
              onChanged: (v) => _set(_hsl.withSaturation(v)),
            ),
            _GradientSlider(
              label: l10n.colorLightness,
              value: _hsl.lightness,
              colors: [
                _hsl.withLightness(0).toColor(),
                _hsl.withLightness(0.5).toColor(),
                _hsl.withLightness(1).toColor(),
              ],
              onChanged: (v) => _set(_hsl.withLightness(v)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _hex,
              decoration: InputDecoration(
                labelText: l10n.colorHex,
                prefixText: '#',
              ),
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
              ],
              onChanged: (text) {
                if (text.length == 6) {
                  _set(
                    HSLColor.fromColor(
                        Color(0xFF000000 | int.parse(text, radix: 16))),
                    fromHex: true,
                  );
                }
              },
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(_color),
                  child: Text(l10n.save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.glaze,
    required this.selected,
    required this.onTap,
  });

  final Glaze glaze;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkResponse(
          onTap: onTap,
          radius: 28,
          child: CircleAvatar(
            radius: 22,
            backgroundColor: glaze.background,
            child:
                selected ? Icon(Icons.check, color: glaze.foreground) : null,
          ),
        ),
      );
}

/// A 0–1 slider drawn as a color gradient, with a round thumb.
class _GradientSlider extends StatelessWidget {
  const _GradientSlider({
    required this.label,
    required this.value,
    required this.colors,
    required this.onChanged,
  });

  final String label;
  final double value;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  static const _height = 28.0;
  static const _keyboardStep = 0.05;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Semantics(
            label: label,
            value: '${(value * 100).round()}%',
            increasedValue:
                '${((value + _keyboardStep).clamp(0, 1) * 100).round()}%',
            decreasedValue:
                '${((value - _keyboardStep).clamp(0, 1) * 100).round()}%',
            onIncrease: () => onChanged((value + _keyboardStep).clamp(0, 1)),
            onDecrease: () => onChanged((value - _keyboardStep).clamp(0, 1)),
            child: LayoutBuilder(builder: (context, constraints) {
              final width = constraints.maxWidth;
              void update(Offset local) =>
                  onChanged((local.dx / width).clamp(0.0, 1.0));
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => update(d.localPosition),
                onHorizontalDragStart: (d) => update(d.localPosition),
                onHorizontalDragUpdate: (d) => update(d.localPosition),
                child: SizedBox(
                  height: _height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(_height / 2),
                            border: Border.all(
                                color: theme.colorScheme.outlineVariant),
                            gradient: LinearGradient(colors: colors),
                          ),
                        ),
                      ),
                      Positioned(
                        left: (value * width - _height / 2)
                            .clamp(0.0, width - _height),
                        top: 0,
                        child: Container(
                          width: _height,
                          height: _height,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(color: Colors.black38, blurRadius: 3),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
