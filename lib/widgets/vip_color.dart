// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import '../widgets/official_rank_art.dart';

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
  const VipRankBadge({
    super.key,
    required this.level,
    required this.color,
    this.compact = false,
  });

  final int level;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (level < 1 || level > VipService.defaultColors.length) {
      return const SizedBox.shrink();
    }
    return Semantics(label: 'VIP $level', child: SizedBox(
      width: compact ? 25 : 42, height: compact ? 16 : 28,
      child: RankArt(level, RankPart.badge),
    ));
  }
}
