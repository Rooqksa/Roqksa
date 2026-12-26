// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import '../widgets/official_rank_art.dart';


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
    if (level < 1 || level > 19) return messageContent ?? Text(text);
    return Stack(alignment: Alignment.center, children: [
      Positioned.fill(child: RankArt(level, RankPart.bubble)),
      Container(
        constraints: const BoxConstraints(minWidth: 124, minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 13),
        child: messageContent ?? Text(text, textDirection: TextDirection.rtl,
          style: const TextStyle(color: Colors.white, fontSize: 16,
            fontWeight: FontWeight.bold, shadows: [
              Shadow(blurRadius: 5), Shadow(blurRadius: 3),
            ])),
      ),
    ]);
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
