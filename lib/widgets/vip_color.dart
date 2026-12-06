// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/vip_service.dart';

class VipColor extends StatefulWidget {
  const VipColor({super.key, required this.level, required this.builder});

  final int level;
  final Widget Function(Color color) builder;

  @override
  State<VipColor> createState() => _VipColorState();
}

class _VipColorState extends State<VipColor> {
  late Stream<int> _color = const VipService().watchColor(widget.level);

  @override
  void didUpdateWidget(covariant VipColor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.level != widget.level) {
      _color = const VipService().watchColor(widget.level);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    key: ValueKey(widget.level),
    stream: _color,
    builder: (context, snapshot) => widget.builder(
      Color(0xFF000000 | (snapshot.data ?? VipService.defaultColors[widget.level - 1])),
    ),
  );
}

class VipRankBadge extends StatelessWidget {
  const VipRankBadge({super.key, required this.level, required this.color});

  final int level;
  final Color color;

  static const _emblems = [
    Icons.star_outline_rounded,
    Icons.eco_rounded,
    Icons.light_mode_rounded,
    Icons.water_drop_rounded,
    Icons.diamond_outlined,
    Icons.auto_awesome_rounded,
    Icons.favorite_rounded,
    Icons.local_fire_department_rounded,
    Icons.shield_rounded,
    Icons.military_tech_rounded,
    Icons.workspace_premium_rounded,
    Icons.emoji_events_rounded,
    Icons.hexagon_outlined,
    Icons.stars_rounded,
    Icons.ac_unit_rounded,
    Icons.castle_rounded,
    Icons.diamond_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    if (level < 1 || level > _emblems.length) return const SizedBox.shrink();
    final accent = Color.lerp(color, Colors.white, .27)!;
    final side = BorderSide(color: accent, width: level >= 13 ? 1.2 : .8);
    final shape = switch (level) {
      1 || 2 || 7 || 11 => StadiumBorder(side: side),
      3 || 8 || 9 || 12 || 16 => RoundedRectangleBorder(
        side: side,
        borderRadius: BorderRadius.circular(level >= 12 ? 5 : 3),
      ),
      _ => BeveledRectangleBorder(
        side: side,
        borderRadius: BorderRadius.circular(level >= 13 ? 8 : 5),
      ),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(color.withValues(alpha: .28), const Color(0xFF101626)),
            const Color(0xFF101320),
            Color.alphaBlend(color.withValues(alpha: .2), const Color(0xFF101626)),
          ],
        ),
        shadows: [
          if (level >= 13)
            BoxShadow(color: accent.withValues(alpha: .28), blurRadius: level >= 16 ? 8 : 4),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: level >= 13 ? 8 : 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            Text(
              'VIP $level',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: Color(0xFFF7F8FF),
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 4),
            Icon(_emblems[level - 1], color: accent, size: level >= 13 ? 14 : 12),
          ],
        ),
      ),
    );
  }
}
