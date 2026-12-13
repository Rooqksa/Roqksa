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
    final accent = Color.lerp(color, Colors.white, .38)!;
    final rim = StadiumBorder(side: BorderSide(color: accent, width: .85));
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: rim,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(const Color(0xFF10131C), color, .30)!,
            const Color(0xFF08090E),
            Color.lerp(const Color(0xFF10131C), color, .20)!,
          ],
          stops: const [0, .48, 1],
        ),
        shadows: [
          if (!compact && level >= 9)
            BoxShadow(color: accent.withValues(alpha: .30), blurRadius: 5),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 1 : 2),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: StadiumBorder(
              side: BorderSide(color: accent.withValues(alpha: .22), width: .6),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 3 : 6,
              vertical: compact ? 1 : 2,
            ),
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white,
                  accent,
                  const Color(0xFFAAB4C8),
                  Colors.white,
                ],
                stops: const [0, .33, .68, 1],
              ).createShader,
              child: Text(
                compact ? 'V$level' : 'VIP $level',
                semanticsLabel: compact ? 'VIP $level' : null,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
