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

  @override
  Widget build(BuildContext context) {
    final dark = ThemeData.estimateBrightnessForColor(color) == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: dark ? Colors.white38 : Colors.black38,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          'VIP $level',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: dark ? Colors.white : Colors.black,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
