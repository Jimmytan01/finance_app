import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/category_visuals.dart';

/// Shows an HSV color picker dialog and returns the selected `#RRGGBB` hex string.
Future<String?> showColorPickerDialog(
  BuildContext context, {
  required Color initialColor,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ColorPickerDialog(initialColor: initialColor),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  final Color initialColor;
  const _ColorPickerDialog({required this.initialColor});

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv;
  late final TextEditingController _hexCtrl;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
    _hexCtrl = TextEditingController(
      text: CategoryVisuals.colorToHex(widget.initialColor).substring(1),
    );
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  void _updateHsv(HSVColor next, {bool syncHex = true}) {
    setState(() {
      _hsv = next;
      if (syncHex) {
        final hex = CategoryVisuals.colorToHex(next.toColor()).substring(1);
        _hexCtrl.value = TextEditingValue(
          text: hex,
          selection: TextSelection.collapsed(offset: hex.length),
        );
      }
    });
  }

  void _onHexChanged(String value) {
    final cleaned = value.trim().replaceFirst('#', '');
    if (cleaned.length == 6 && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) {
      final color = CategoryVisuals.hexToColor('#$cleaned');
      _updateHsv(HSVColor.fromColor(color), syncHex: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentColor = _hsv.toColor();
    final currentHex = CategoryVisuals.colorToHex(currentColor);

    return AlertDialog(
      title: const Text('Pilih Warna'),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 2D Saturation / Value picker
            _SaturationValueBox(
              hsv: _hsv,
              onChanged: _updateHsv,
            ),
            const SizedBox(height: 14),

            // Hue slider
            _HueSlider(
              hue: _hsv.hue,
              onChanged: (hue) => _updateHsv(_hsv.withHue(hue)),
            ),
            const SizedBox(height: 14),

            // Preview + Hex field
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: currentColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const ValueKey('color-picker-hex-field'),
                    controller: _hexCtrl,
                    maxLength: 6,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F]')),
                    ],
                    onChanged: _onHexChanged,
                    decoration: const InputDecoration(
                      prefixText: '#',
                      labelText: 'Hex',
                      counterText: '',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const ValueKey('color-picker-confirm'),
          onPressed: () => Navigator.of(context).pop(currentHex),
          child: const Text('Pilih'),
        ),
      ],
    );
  }
}

class _SaturationValueBox extends StatelessWidget {
  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  const _SaturationValueBox({
    required this.hsv,
    required this.onChanged,
  });

  void _handleGesture(Offset localPosition, Size size) {
    final s = (localPosition.dx / size.width).clamp(0.0, 1.0);
    final v = (1.0 - localPosition.dy / size.height).clamp(0.0, 1.0);
    onChanged(hsv.withSaturation(s).withValue(v));
  }

  @override
  Widget build(BuildContext context) {
    const height = 160.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final thumbX = hsv.saturation * width;
        final thumbY = (1.0 - hsv.value) * height;
        final pureHueColor = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();

        return GestureDetector(
          onPanDown: (d) => _handleGesture(d.localPosition, Size(width, height)),
          onPanUpdate: (d) => _handleGesture(d.localPosition, Size(width, height)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                children: [
                  Container(color: pureHueColor),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.white, Colors.transparent],
                      ),
                    ),
                  ),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black],
                      ),
                    ),
                  ),
                  Positioned(
                    left: (thumbX - 10).clamp(0.0, width - 20),
                    top: (thumbY - 10).clamp(0.0, height - 20),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hsv.toColor(),
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: const [
                          BoxShadow(blurRadius: 3, color: Colors.black38),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HueSlider extends StatelessWidget {
  final double hue;
  final ValueChanged<double> onChanged;

  const _HueSlider({required this.hue, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          colors: [
            Color(0xFFFF0000),
            Color(0xFFFFFF00),
            Color(0xFF00FF00),
            Color(0xFF00FFFF),
            Color(0xFF0000FF),
            Color(0xFFFF00FF),
            Color(0xFFFF0000),
          ],
        ),
      ),
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 24,
          activeTrackColor: Colors.transparent,
          inactiveTrackColor: Colors.transparent,
          thumbColor: Colors.white,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
          overlayShape: SliderComponentShape.noOverlay,
        ),
        child: Slider(
          min: 0,
          max: 360,
          value: hue.clamp(0, 360),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
