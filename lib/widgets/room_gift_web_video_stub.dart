import 'package:flutter/material.dart';

class RoomGiftWebVideo extends StatelessWidget {
  const RoomGiftWebVideo({
    super.key,
    required this.asset,
    required this.poster,
    required this.sound,
    required this.onPlaying,
    required this.onEnded,
  });

  final String asset;
  final String poster;
  final bool sound;
  final VoidCallback onPlaying;
  final VoidCallback onEnded;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
