// ignore_for_file: deprecated_member_use

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const ownerNameColor = 'owner';
const customNameMotionPrefix = 'motion:';
const animatedNameStyles = {
  'effect:1': (label: 'ناري', colors: [Color(0xFFFF424A), Color(0xFFFF8630), Color(0xFFFFDB68)]),
  'effect:2': (label: 'أزرق ثلجي', colors: [Color(0xFF538BFF), Color(0xFF56DDFF), Color(0xFFEDF9FF)]),
  'effect:3': (label: 'بنفسجي وردي', colors: [Color(0xFFA66AFF), Color(0xFFE87DFF), Color(0xFFFFBCE8)]),
  'effect:4': (label: 'زمردي', colors: [Color(0xFF32DB92), Color(0xFF63F8D4), Color(0xFFD9FFCA)]),
  'effect:5': (label: 'ملكي', colors: [Color(0xFF6655F5), Color(0xFFA9B2FF), Color(0xFFFFE09A)]),
  'effect:6': (label: 'قوس قزح', colors: [Color(0xFFE98CFF), Color(0xFFFF88A6), Color(0xFFFFCA66), Color(0xFF80F7B4), Color(0xFF6ECBFF), Color(0xFFB28AFF)]),
  'effect:7': (label: 'ذهبي', colors: [Color(0xFFD7A538), Color(0xFFFFD75A), Color(0xFFFFF2D5)]),
  'effect:8': (label: 'ياقوتي', colors: [Color(0xFFF54B76), Color(0xFFFF6687), Color(0xFFFFE3ED)]),
  'effect:9': (label: 'فوشيا', colors: [Color(0xFFDC4AF7), Color(0xFFFF68D8), Color(0xFFFFE5F7)]),
  'effect:10': (label: 'نيلي', colors: [Color(0xFF7358EF), Color(0xFFA69BFF), Color(0xFFDFE3FF)]),
  'effect:11': (label: 'فيروزي', colors: [Color(0xFF27BFC9), Color(0xFF5FEFD8), Color(0xFFD9FFFD)]),
  'effect:12': (label: 'نعناعي', colors: [Color(0xFF5BD7AF), Color(0xFF97F5C8), Color(0xFFDFFFEA)]),
  'effect:13': (label: 'وردي لؤلؤي', colors: [Color(0xFFF38CC4), Color(0xFFFFBDDA), Color(0xFFFFF0F6)]),
  'effect:14': (label: 'لافندر', colors: [Color(0xFFA98AE7), Color(0xFFD0B8FF), Color(0xFFF9EDFF)]),
  'effect:15': (label: 'مشمشي', colors: [Color(0xFFFF9D70), Color(0xFFFFB390), Color(0xFFFFF0D1)]),
  'effect:16': (label: 'برتقالي متوهج', colors: [Color(0xFFFF7138), Color(0xFFFFAD53), Color(0xFFFFE7AA)]),
  'effect:17': (label: 'عنبر', colors: [Color(0xFFC88732), Color(0xFFFEB844), Color(0xFFFFE3A1)]),
  'effect:18': (label: 'نحاسي', colors: [Color(0xFFC57B55), Color(0xFFE7A580), Color(0xFFFFDABD)]),
  'effect:19': (label: 'برونزي', colors: [Color(0xFFA87759), Color(0xFFD3A27E), Color(0xFFF8DFBB)]),
  'effect:20': (label: 'شامبين', colors: [Color(0xFFCDB184), Color(0xFFEDD29D), Color(0xFFFFF3DB)]),
  'effect:21': (label: 'عاجي', colors: [Color(0xFFC8C1A5), Color(0xFFE9E4C9), Color(0xFFFFFFF0)]),
  'effect:22': (label: 'فضي', colors: [Color(0xFFA0ACCB), Color(0xFFCBD5E8), Color(0xFFFFFFFF)]),
  'effect:23': (label: 'بلاتيني', colors: [Color(0xFFACBFD1), Color(0xFFE6EBF3), Color(0xFFF0FAFF)]),
  'effect:24': (label: 'دخاني', colors: [Color(0xFF8290A8), Color(0xFFB9C0CE), Color(0xFFDDE5F5)]),
  'effect:25': (label: 'فولاذي', colors: [Color(0xFF6A8FB7), Color(0xFF97B9DD), Color(0xFFE0EAF8)]),
  'effect:26': (label: 'كوبالت', colors: [Color(0xFF4079FE), Color(0xFF65ADFF), Color(0xFFE2F0FF)]),
  'effect:27': (label: 'ياقوت أزرق', colors: [Color(0xFF4764DC), Color(0xFF7298FF), Color(0xFFBDE1FF)]),
  'effect:28': (label: 'بحري', colors: [Color(0xFF278EBC), Color(0xFF5BCADB), Color(0xFFDDFFF9)]),
  'effect:29': (label: 'سماوي', colors: [Color(0xFF60B9EF), Color(0xFF91D8FF), Color(0xFFECFBFF)]),
  'effect:30': (label: 'أزرق ليلي', colors: [Color(0xFF6477DB), Color(0xFF8EA3F8), Color(0xFFE4E5FF)]),
  'effect:31': (label: 'أرجواني', colors: [Color(0xFF9B53D3), Color(0xFFCC8AF4), Color(0xFFF1D0FF)]),
  'effect:32': (label: 'جمشتي', colors: [Color(0xFF8660BF), Color(0xFFB798E5), Color(0xFFEFD7FF)]),
  'effect:33': (label: 'توتي', colors: [Color(0xFFCB457F), Color(0xFFEE75AD), Color(0xFFFFCEE6)]),
  'effect:34': (label: 'قرمزي', colors: [Color(0xFFF0545E), Color(0xFFFC7C8B), Color(0xFFFFD8D2)]),
  'effect:35': (label: 'مرجاني', colors: [Color(0xFFFF716C), Color(0xFFFFA490), Color(0xFFFFE8DC)]),
  'effect:36': (label: 'خوخي', colors: [Color(0xFFE89881), Color(0xFFFFC1A0), Color(0xFFFFF0DB)]),
  'effect:37': (label: 'كرزي', colors: [Color(0xFFD6426C), Color(0xFFFB6188), Color(0xFFFFD1D9)]),
  'effect:38': (label: 'عنابي', colors: [Color(0xFFAB4165), Color(0xFFE66D95), Color(0xFFFFADCB)]),
  'effect:39': (label: 'أحمر نحاسي', colors: [Color(0xFFCA4F46), Color(0xFFF27E56), Color(0xFFFFD2A8)]),
  'effect:40': (label: 'شروق', colors: [Color(0xFFE07A48), Color(0xFFFFB954), Color(0xFFFFF4B6)]),
  'effect:41': (label: 'غروب', colors: [Color(0xFFFF8586), Color(0xFFF370AD), Color(0xFFFFCE8A)]),
  'effect:42': (label: 'ليموني', colors: [Color(0xFFA5D245), Color(0xFFC9F065), Color(0xFFF6FFCA)]),
  'effect:43': (label: 'زيتوني', colors: [Color(0xFF879F4D), Color(0xFFB8C969), Color(0xFFE9F4B3)]),
  'effect:44': (label: 'يشمي', colors: [Color(0xFF40B786), Color(0xFF7DE1A6), Color(0xFFE0FFE5)]),
  'effect:45': (label: 'مائي', colors: [Color(0xFF3BBFC6), Color(0xFF74F1EE), Color(0xFFC4FFFF)]),
  'effect:46': (label: 'أخضر فسفوري', colors: [Color(0xFF76D13E), Color(0xFFB5F45A), Color(0xFFF3FFD9)]),
  'effect:47': (label: 'أزرق وبنفسجي', colors: [Color(0xFF537DFF), Color(0xFFA96CFF), Color(0xFFF5D2FF)]),
  'effect:48': (label: 'وردي وذهبي', colors: [Color(0xFFD770B5), Color(0xFFFBB6CE), Color(0xFFFFE59E)]),
  'effect:49': (label: 'قزحية لؤلؤية', colors: [Color(0xFF83C5ED), Color(0xFFF5C4F5), Color(0xFFFFF1CB), Color(0xFFD1FFED)]),
  'effect:50': (label: 'شفق قطبي', colors: [Color(0xFF7666DD), Color(0xFF70EBC8), Color(0xFF8EC9FF), Color(0xFFEAC6FF)]),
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

  static String? assignedEffect(Map<String, dynamic>? profile) {
    final effect = profile?['ownerNameEffect'];
    return effect is String && effect.isNotEmpty ? effect : null;
  }

  static Object? appearanceOf(Map<String, dynamic>? profile) =>
      profile?.containsKey('ownerNameEffect') == true
      ? assignedEffect(profile)
      : profile?['nameColor'];

  List<Color>? get _motionColors {
    final preset = animatedNameStyles[appearance];
    if (preset != null) return preset.colors;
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
            variant: (int.tryParse(hexForChoice(appearance.toString()).split(':').last) ?? 1) % 4,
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
  const _NameSweep({
    required this.colors,
    required this.variant,
    required this.child,
  });

  final List<Color> colors;
  final int variant;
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
        final halfSweep = width * switch (widget.variant) {
          0 => .19,
          1 => .27,
          2 => .36,
          _ => .47,
        };
        final right = bounds.right + halfSweep;
        final left = bounds.left - halfSweep;
        final center = right + (left - right) * _animation.value;
        return ui.Gradient.linear(
          Offset(center - halfSweep, widget.variant.isEven ? bounds.height : 0),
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
