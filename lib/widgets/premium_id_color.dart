// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const premiumIdPalette = <String, ({String label, List<Color> colors})>{
  'ember': (
    label: 'لهب أحمر وبرتقالي',
    colors: [Color(0xFFFF3442), Color(0xFFFFC32F), Color(0xFFFF4B47)],
  ),
  'gold': (
    label: 'ذهبي لامع',
    colors: [
      Color(0xFFC98214),
      Color(0xFFFFD76C),
      Color(0xFFFFFBCC),
      Color(0xFFF2BD42),
      Color(0xFFC98214),
    ],
  ),
  'ocean': (label: 'أزرق بحري', colors: [Color(0xFF5D9DFF), Color(0xFF55F0EC)]),
  'emerald': (label: 'زمردي', colors: [Color(0xFF24D397), Color(0xFFADFFD1)]),
  'ruby': (label: 'ياقوتي', colors: [Color(0xFFFF627D), Color(0xFFFF304C)]),
  'sapphire': (
    label: 'ياقوت أزرق',
    colors: [Color(0xFF729AFF), Color(0xFF9DC6FF)],
  ),
  'diamond': (label: 'ماسي', colors: [Color(0xFFE7FEFF), Color(0xFF7FE7FF)]),
  'violet': (
    label: 'بنفسجي ملكي',
    colors: [Color(0xFFA789FF), Color(0xFFF5A4FF)],
  ),
  'pink': (label: 'وردي', colors: [Color(0xFFFF6DB9), Color(0xFFFFBCDB)]),
  'sunset': (label: 'غروب', colors: [Color(0xFFFFC75C), Color(0xFFFF6B8A)]),
  'mint': (label: 'نعناعي', colors: [Color(0xFF9CF1D5), Color(0xFFE4FF91)]),
  'silver': (label: 'فضي', colors: [Color(0xFF9DB1C6), Color(0xFFF7FAFF)]),
  'roseGold': (
    label: 'ذهب وردي',
    colors: [Color(0xFFF0998C), Color(0xFFFFDFB5)],
  ),
  'pearl': (label: 'لؤلؤي', colors: [Color(0xFFFFF9E7), Color(0xFFECCFE6)]),
  'lavender': (label: 'خزامى', colors: [Color(0xFFACA7FC), Color(0xFFE7D8FF)]),
  'copper': (label: 'نحاسي', colors: [Color(0xFFE69252), Color(0xFFFFBF8F)]),
  'lime': (label: 'ليموني', colors: [Color(0xFF9AEF4A), Color(0xFFF2FB78)]),
  'midnight': (label: 'نيلي', colors: [Color(0xFF8889F5), Color(0xFFC5A8FF)]),
  'coral': (label: 'مرجاني', colors: [Color(0xFFFF7970), Color(0xFFFFC4A2)]),
  'northernLights': (
    label: 'شفق',
    colors: [Color(0xFF53F1B2), Color(0xFF7BBFFF), Color(0xFFD59BFF)],
  ),
};

final _customColor = RegExp(r'^#[0-9A-Fa-f]{6}$');

List<Color> premiumIdColors(String style) {
  if (_customColor.hasMatch(style)) {
    final color = Color(0xFF000000 | int.parse(style.substring(1), radix: 16));
    return [color, color];
  }
  return (premiumIdPalette[style] ?? premiumIdPalette['ember']!).colors;
}

String premiumIdColorName(String style) =>
    premiumIdPalette[style]?.label ?? 'لون مخصص $style';

class PremiumIdInk extends StatefulWidget {
  const PremiumIdInk({
    super.key,
    required this.id,
    required this.style,
    this.size = 18,
    this.animate = true,
  });

  final String id;
  final String style;
  final double size;
  final bool animate;

  @override
  State<PremiumIdInk> createState() => _PremiumIdInkState();
}

class _PremiumIdInkState extends State<PremiumIdInk>
    with SingleTickerProviderStateMixin {
  late final _shine = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  void _syncShine() {
    if (widget.animate &&
        widget.style == 'gold' &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (!_shine.isAnimating) _shine.repeat();
    } else {
      _shine.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShine();
  }

  @override
  void didUpdateWidget(covariant PremiumIdInk oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncShine();
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = premiumIdColors(widget.style);
    final label = Text(
      widget.id,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(widget.id)
          ? TextDirection.rtl
          : TextDirection.ltr,
      style: TextStyle(
        color: Colors.white,
        fontSize: widget.size,
        fontWeight: FontWeight.w900,
      ),
    );
    return AnimatedBuilder(
      animation: _shine,
      child: label,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) {
          final shift = _shine.isAnimating ? -2 + 4 * _shine.value : 0.0;
          return LinearGradient(
            begin: Alignment(-1 + shift, 0),
            end: Alignment(1 + shift, 0),
            colors: colors,
          ).createShader(bounds);
        },
        child: child,
      ),
    );
  }
}

Future<String?> choosePremiumIdColor(
  BuildContext context, {
  required String id,
  required String current,
}) => showDialog<String>(
  context: context,
  builder: (_) => _PremiumIdColorDialog(id: id, current: current),
);

class _PremiumIdColorDialog extends StatefulWidget {
  const _PremiumIdColorDialog({required this.id, required this.current});

  final String id;
  final String current;

  @override
  State<_PremiumIdColorDialog> createState() => _PremiumIdColorDialogState();
}

class _PremiumIdColorDialogState extends State<_PremiumIdColorDialog> {
  late String _choice = premiumIdPalette.containsKey(widget.current)
      ? widget.current
      : 'custom';
  late final _hex = TextEditingController(
    text: _customColor.hasMatch(widget.current) ? widget.current : '#FF5350',
  );

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _choice == 'custom'
        ? _hex.text.trim().toUpperCase()
        : _choice;
    final valid = _choice != 'custom' || _customColor.hasMatch(value);
    return AlertDialog(
      title: const Text('لون الآيدي المميز'),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: PremiumIdInk(
                  id: widget.id,
                  style: valid ? value : 'ember',
                  size: 24,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButton<String>(
                isExpanded: true,
                value: _choice,
                onChanged: (choice) =>
                    setState(() => _choice = choice ?? 'ember'),
                items: [
                  for (final entry in premiumIdPalette.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 7,
                            backgroundColor: entry.value.colors.first,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(entry.value.label)),
                        ],
                      ),
                    ),
                  const DropdownMenuItem(
                    value: 'custom',
                    child: Text('لون مخصص'),
                  ),
                ],
              ),
              if (_choice == 'custom')
                TextField(
                  controller: _hex,
                  textDirection: TextDirection.ltr,
                  maxLength: 7,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'رمز اللون مثل #FF5350',
                    errorText: valid ? null : 'اكتب # متبوعة بست خانات',
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, value) : null,
          child: const Text('اختيار اللون'),
        ),
      ],
    );
  }
}
