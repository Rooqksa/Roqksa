// ignore_for_file: deprecated_member_use

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const ownerNameColor = 'owner';
const customNameMotionPrefix = 'motion:';
const animatedNameLabels = {
  'flame-motion': 'ناري',
  'ice-motion': 'أزرق ثلجي',
  'violet-motion': 'بنفسجي وردي',
  'emerald-motion': 'زمردي',
  'rainbow-motion': 'قوس قزح',
};

const _motionPalettes = <String, List<Color>>{
  'flame-motion': [Color(0xFFFF424A), Color(0xFFFF8630), Color(0xFFFFDB68)],
  'ice-motion': [Color(0xFF538BFF), Color(0xFF56DDFF), Color(0xFFEDF9FF)],
  'violet-motion': [Color(0xFFA66AFF), Color(0xFFE87DFF), Color(0xFFFFBCE8)],
  'emerald-motion': [Color(0xFF32DB92), Color(0xFF63F8D4), Color(0xFFD9FFCA)],
  'rainbow-motion': [
    Color(0xFFE98CFF), Color(0xFFFF88A6), Color(0xFFFFCA66),
    Color(0xFF80F7B4), Color(0xFF6ECBFF), Color(0xFFB28AFF),
  ],
};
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

  static String hexForChoice(String choice) =>
      choice.startsWith(customNameMotionPrefix)
      ? choice.substring(customNameMotionPrefix.length)
      : choice;

  List<Color>? get _motionColors {
    final preset = _motionPalettes[appearance];
    if (preset != null) return preset;
    final choice = appearance;
    if (choice is! String || !choice.startsWith(customNameMotionPrefix)) {
      return null;
    }
    final base = solidColor(hexForChoice(choice));
    if (base == null) return null;
    final gleam = base.computeLuminance() > .7
        ? const Color(0xFF7D96BB)
        : Colors.white;
    return [base, Color.lerp(base, gleam, .42)!, gleam];
  }

  @override
  Widget build(BuildContext context) {
    final color = solidColor(appearance);
    final motion = _motionColors;
    final colors = motion ?? _gradientColors[appearance];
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
      stops: colors.length == 3 ? const [0, .45, 1] : null,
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
        if (motion != null && !MediaQuery.disableAnimationsOf(context))
          _NameSweep(
            colors: motion,
            child: label(textStyle.copyWith(color: Colors.white, shadows: const [])),
          )
        else
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: gradient.createShader,
            child: label(textStyle.copyWith(color: Colors.white, shadows: const [])),
          ),
      ],
    );
  }
}


class _NameSweep extends StatefulWidget {
  const _NameSweep({required this.colors, required this.child});

  final List<Color> colors;
  final Widget child;

  @override
  State<_NameSweep> createState() => _NameSweepState();
}

class _NameSweepState extends State<_NameSweep>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    child: widget.child,
    builder: (context, child) => ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) {
        final width = bounds.width.clamp(1.0, double.infinity).toDouble();
        final halfSweep = width * (widget.colors.length == 3 ? .27 : .48);
        final right = bounds.right + halfSweep;
        final left = bounds.left - halfSweep;
        final center = right + (left - right) * _animation.value;
        return ui.Gradient.linear(
          Offset(center - halfSweep, 0),
          Offset(center + halfSweep, 0),
          [...widget.colors, widget.colors.first],
          [
            for (var index = 0; index <= widget.colors.length; index++)
              index / widget.colors.length,
          ],
        );
      },
      child: child,
    ),
  );
}
