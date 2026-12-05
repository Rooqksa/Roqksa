// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const ownerNameColor = 'owner';
const fantasyNameColor = 'fantasy';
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
    final gradient = switch (appearance) {
      ownerNameColor => const LinearGradient(
        colors: [Color(0xFFFFD36C), Color(0xFFFFF4CD), Color(0xFF68F4EC)],
      ),
      fantasyNameColor => const LinearGradient(
        colors: [Color(0xFFDEA8FF), Color(0xFFFF9EDA), Color(0xFF96DFFF)],
      ),
      _ => null,
    };

    Widget label(Color? color, {bool gradient = false}) {
      final textStyle = style ?? const TextStyle();
      return Text(
        name,
        maxLines: maxLines,
        overflow: overflow,
        style: textStyle.copyWith(
          color: color,
          shadows: gradient ? const [] : null,
        ),
      );
    }

    if (gradient == null) return label(color);

    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: gradient.createShader,
      child: label(Colors.white, gradient: true),
    );
  }
}
