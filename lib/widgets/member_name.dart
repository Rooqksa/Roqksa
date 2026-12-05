// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const ownerNameColor = 'owner';
const nameGradientLabels = {
  'fantasy': 'خيالي',
  'rose-shine': 'وردي لؤلؤي',
  'violet-shine': 'بنفسجي ملكي',
  'ice-shine': 'أزرق ثلجي',
  'mint-shine': 'أخضر زمردي',
  'gold-shine': 'ذهبي لامع',
  'sunset-shine': 'وردي مشمشي',
};

const _gradientColors = {
  ownerNameColor: [Color(0xFFFFD36C), Color(0xFFFFF4CD), Color(0xFF68F4EC)],
  'fantasy': [Color(0xFFDEA8FF), Color(0xFFFF9EDA), Color(0xFF96DFFF)],
  'rose-shine': [Color(0xFFFFC2E5), Color(0xFFFFF1FB), Color(0xFFFF6FBB)],
  'violet-shine': [Color(0xFFD2B5FF), Color(0xFFF0E5FF), Color(0xFFAC8CFF)],
  'ice-shine': [Color(0xFF88D9FF), Color(0xFFE8FBFF), Color(0xFF83A9FF)],
  'mint-shine': [Color(0xFF8BF6B7), Color(0xFFE9FFE0), Color(0xFF35DCB4)],
  'gold-shine': [Color(0xFFFFBC5B), Color(0xFFFFF4BD), Color(0xFFEAA655)],
  'sunset-shine': [Color(0xFFFFB99B), Color(0xFFFFE9BA), Color(0xFFFF8AA7)],
};
final _hexNameColor = RegExp(r'^[0-9A-Fa-f]{6}$');

class MemberName extends StatelessWidget {
  const MemberName(
    this.name, {
    super.key,
    this.appearance,
    this.style,
    this.maxLines,
    this.overflow,
  });

  final String name;
  final Object? appearance;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  static Color? solidColor(Object? value) =>
      value is String && _hexNameColor.hasMatch(value)
      ? Color(0xFF000000 | int.parse(value, radix: 16))
      : null;

  @override
  Widget build(BuildContext context) {
    final color = solidColor(appearance);
    final colors = _gradientColors[appearance];
    final textStyle = style ?? const TextStyle();

    Widget label(TextStyle style) => Text(
      name,
      maxLines: maxLines,
      overflow: overflow,
      style: style,
    );

    if (colors == null) return label(textStyle.copyWith(color: color));

    final gradient = LinearGradient(
      begin: AlignmentDirectional.topStart.resolve(Directionality.of(context)),
      end: AlignmentDirectional.bottomEnd.resolve(Directionality.of(context)),
      colors: colors,
      stops: const [0, .45, 1],
    );

    return Stack(
      children: [
        ExcludeSemantics(
          child: label(textStyle.copyWith(
            color: colors.first,
            shadows: [
              const Shadow(color: Color(0xD9000000), blurRadius: 2),
              Shadow(color: colors.last.withValues(alpha: .65), blurRadius: 7),
            ],
          )),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: gradient.createShader,
          child: label(textStyle.copyWith(color: Colors.white, shadows: const [])),
        ),
      ],
    );
  }
}
