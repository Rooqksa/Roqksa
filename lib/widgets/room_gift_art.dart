// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/vip_entrance_clips.dart';
import 'vip_svga_entrance.dart';

import '../services/room_gift_catalog.dart';

class RoomGiftArt extends StatelessWidget {
  const RoomGiftArt({super.key, required this.design, required this.size});

  final RoomGiftDesign design;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (design.svgaSlot case final slot? when Firebase.apps.isNotEmpty) {
      return SizedBox.square(
        dimension: size,
        child: VipSvgaEntrance(
          key: ValueKey(slot),
          load: () => const VipEntranceClips().playbackSlot(slot),
          repeat: true,
        ),
      );
    }
    if (design.posterAsset case final String poster) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * .14),
        child: Image.asset(
          poster,
          width: size,
          height: size,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      );
    }
    if (!design.illustrated) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: Text(design.symbol, style: TextStyle(fontSize: size * .65)),
        ),
      );
    }
    final index = design.id - 1;
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .14),
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size * 7,
          maxWidth: size * 7,
          minHeight: size * 6,
          maxHeight: size * 6,
          child: Transform.translate(
            offset: Offset(-(index % 7) * size, -(index ~/ 7) * size),
            child: Image.asset(
              'assets/room-gifts/catalog.webp',
              fit: BoxFit.fill,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}
