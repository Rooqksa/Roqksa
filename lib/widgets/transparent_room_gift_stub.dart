// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class TransparentRoomGift extends StatelessWidget {
  const TransparentRoomGift({
    super.key,
    required this.asset,
    required this.sound,
    required this.posterAsset,
    required this.label,
    required this.onEnded,
  });

  final String asset;
  final bool sound;
  final String? posterAsset;
  final String label;
  final VoidCallback onEnded;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
