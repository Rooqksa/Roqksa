// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class TransparentRoomGift extends StatelessWidget {
  const TransparentRoomGift({
    super.key,
    required this.asset,
    required this.sound,
    required this.startAt,
  });

  final String asset;
  final bool sound;
  final Duration startAt;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
