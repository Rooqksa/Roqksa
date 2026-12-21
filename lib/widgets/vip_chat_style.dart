// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../vip_kit/vip_kit_collection.dart';

class VipChatAvatarFrame extends StatelessWidget {
  const VipChatAvatarFrame({
    super.key,
    required this.level,
    required this.color,
    required this.child,
  });

  final int level;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = Color.lerp(color, Colors.white, .30)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [color, accent, const Color(0xFF111626), color, accent, color],
        ),
        border: Border.all(color: accent, width: level >= 9 ? 1 : .65),
        boxShadow: [
          if (level >= 5)
            BoxShadow(color: accent.withValues(alpha: .45), blurRadius: level >= 13 ? 8 : 4),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(level >= 9 ? 3 : 2),
        child: child,
      ),
    );
  }
}

class VipChatBubble extends StatelessWidget {
  const VipChatBubble({
    super.key,
    required this.level,
    required this.color,
    required this.text,
    this.backgroundColors,
    this.messageContent,
  });

  factory VipChatBubble.catalog({
    required int level,
    required List<int> palette,
    String text = '',
    Widget? messageContent,
  }) => VipChatBubble(
    level: level,
    color: Color(0xFF000000 | palette[level - 1]),
    text: text,
    messageContent: messageContent,
  );

  final int level;
  final Color color;
  final String text;
  final List<Color>? backgroundColors;
  final Widget? messageContent;

  @override
  Widget build(BuildContext context) {
    final accent = Color.lerp(color, Colors.white, .36)!;
    final radius = BorderRadiusDirectional.only(
      topStart: const Radius.circular(5),
      topEnd: Radius.circular(level >= 9 ? 14 : 11),
      bottomStart: const Radius.circular(12),
      bottomEnd: const Radius.circular(15),
    );
    final dark = Color.lerp(const Color(0xFF12141E), color, .25)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        image: switch (VipKitCollection.forLevel(level)) {
          final kit? => DecorationImage(image: AssetImage(kit.asset('bubble')), fit: BoxFit.fill),
          null => null,
        },
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: backgroundColors ?? [
            dark,
            const Color(0xFF11131B),
            if (level >= 9) dark,
          ],
        ),
        borderRadius: radius,
        border: Border.all(
          color: backgroundColors != null
              ? color
              : accent.withValues(alpha: level >= 5 ? .84 : .62),
        ),
        boxShadow: [
          if (level >= 13)
            BoxShadow(color: color.withValues(alpha: .28), blurRadius: 7),
        ],
      ),
      child: Container(
        margin: EdgeInsets.all(level >= 9 ? 2 : 0),
        decoration: level >= 9
            ? BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: accent.withValues(alpha: .24)),
              )
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: messageContent ?? Text(
          text,
          textDirection: TextDirection.rtl,
          style: const TextStyle(
            color: Color(0xFFF7F8FF),
            fontSize: 16,
            height: 1.34,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class VipEntranceEffect extends StatelessWidget {
  const VipEntranceEffect({super.key, required this.style, required this.child});

  final int style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (style) {
      2 => (Icons.workspace_premium, const Color(0xFFFFD480)),
      3 => (Icons.diamond_outlined, const Color(0xFFA6DFFF)),
      _ => (Icons.auto_awesome, const Color(0xFFFFEBAC)),
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, value, content) => Transform.scale(
          alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
          scale: .9 + value * .1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color.withValues(alpha: .11),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: .48)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: color, size: 18),
                  const SizedBox(width: 5),
                  Flexible(child: content!),
                ],
              ),
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}
