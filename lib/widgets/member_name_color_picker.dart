// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'member_name.dart';

class MemberNameColorPicker extends StatefulWidget {
  const MemberNameColorPicker({
    super.key,
    required this.name,
    required this.initialColor,
    required this.isOwner,
    this.assigning = false,
  });

  final String name;
  final String initialColor;
  final bool isOwner;
  final bool assigning;

  @override
  State<MemberNameColorPicker> createState() => _MemberNameColorPickerState();
}

class _MemberNameColorPickerState extends State<MemberNameColorPicker> {
  static const _presets = {
    'FF6B79': 'أحمر',
    'FFB66E': 'برتقالي',
    'FFE17D': 'ذهبي',
    '86F5A4': 'أخضر',
    '69F3E8': 'فيروزي',
    '89C8FF': 'أزرق',
    'C5A4FF': 'بنفسجي',
    'FFA5DB': 'وردي',
    'FFFFFF': 'أبيض',
  };

  late String _choice = widget.initialColor;
  late bool _customMotion = _choice.startsWith(customNameMotionPrefix);
  late bool _custom = _customMotion;
  late final TextEditingController _hex = TextEditingController(
    text: _initialCustomColor == null
        ? ''
        : MemberName.hexForChoice(widget.initialColor),
  );
  Color? get _initialCustomColor =>
      MemberName.solidColor(MemberName.hexForChoice(widget.initialColor));
  late HSVColor _customColor = switch (_initialCustomColor) {
    final color? => HSVColor.fromColor(color),
    null => const HSVColor.fromAHSV(1, 195, .55, 1),
  };

  String _customChoice(String hex) =>
      _customMotion ? '$customNameMotionPrefix$hex' : hex;

  void _updateCustomColor(HSVColor color) {
    final hex = (color.toColor().toARGB32() & 0xFFFFFF)
        .toRadixString(16).padLeft(6, '0').toUpperCase();
    setState(() {
      _customColor = color;
      _choice = _customChoice(hex);
      _hex.text = hex;
    });
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = !_custom ||
        MemberName.solidColor(MemberName.hexForChoice(_choice)) != null;
    return AlertDialog(
      title: Text(widget.assigning ? 'تعيين لون الاسم' : 'لون الاسم'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF0A1020),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: MemberName(
                  widget.name,
                  appearance: valid ? _choice : null,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (widget.assigning) ...[
            const Text('الألوان المتحركة'),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final (index, effect) in animatedNameStyles.entries.indexed)
                  _option(effect.key, '${index + 1} · ${effect.value.label}',
                    swatch: effect.value.colors.first),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _option('', widget.assigning ? 'إزالة اللون المعيّن' : 'الافتراضي'),
              if (widget.isOwner)
                _option(ownerNameColor, 'تدرّج المالك', gradient: true),
              for (final gradient in nameGradientLabels.entries)
                _option(gradient.key, gradient.value, gradient: true),
              for (final preset in _presets.entries)
                _option(preset.key, preset.value),
              ChoiceChip(
                label: const Text('لون مخصص'),
                selected: _custom,
                onSelected: (_) {
                  final color = MemberName.solidColor(MemberName.hexForChoice(_choice));
                  _custom = true;
                  _updateCustomColor(
                    color == null ? _customColor : HSVColor.fromColor(color),
                  );
                },
              ),
            ],
          ),
          if (_custom) ...[
            if (widget.assigning) SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('لمعة متحركة'),
              value: _customMotion,
              onChanged: (value) => setState(() {
                _customMotion = value;
                _choice = _customChoice(_hex.text);
              }),
            ),
            _slider('درجة اللون', _customColor.hue, 360,
                (value) => _customColor.withHue(value)),
            _slider('التشبّع', _customColor.saturation, 1,
                (value) => _customColor.withSaturation(value)),
            _slider('السطوع', _customColor.value, 1,
                (value) => _customColor.withValue(value)),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _hex,
                decoration: const InputDecoration(
                  prefixText: '#',
                  hintText: 'B3E6FF',
                  labelText: 'رمز اللون (HEX)',
                ),
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9A-Fa-f]')),
                ],
                onChanged: (value) => setState(() {
                  _choice = value.toUpperCase();
                  final color = MemberName.solidColor(MemberName.hexForChoice(_choice));
                  if (color != null) _customColor = HSVColor.fromColor(color);
                }),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.of(context).pop(_choice) : null,
          child: const Text('حفظ'),
        ),
      ],
    );
  }

  Widget _slider(
    String label,
    double value,
    double max,
    HSVColor Function(double) change,
  ) => Row(
    children: [
      Text(label),
      Expanded(
        child: Slider(
          value: value,
          max: max,
          activeColor: _customColor.toColor(),
          semanticFormatterCallback: (value) =>
              '$label ${(value * 100 / max).round()}٪',
          onChanged: (value) => _updateCustomColor(change(value)),
        ),
      ),
    ],
  );

  Widget _option(String value, String label, {bool gradient = false, Color? swatch}) {
    final color = swatch ?? MemberName.solidColor(value);
    return ChoiceChip(
      avatar: color == null ? null : CircleAvatar(backgroundColor: color),
      label: gradient ? MemberName(label, appearance: value) : Text(label),
      selected: !_custom && _choice == value,
      onSelected: (_) => setState(() {
        _custom = false;
        _choice = value;
      }),
    );
  }
}
