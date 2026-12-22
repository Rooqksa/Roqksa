// ignore_for_file: deprecated_member_use

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/vip_avatar_frames_service.dart';
import '../vip_kit/vip_kit_collection.dart';
import '../services/vip_entrance_clips.dart';
import 'vip_svga_entrance.dart';

class VipAvatarFrame extends StatefulWidget {
  const VipAvatarFrame({
    super.key,
    required this.level,
    required this.size,
    required this.portrait,
  });

  final int level;
  final double size;
  final Widget portrait;

  @override
  State<VipAvatarFrame> createState() => _VipAvatarFrameState();
}

class _VipAvatarFrameState extends State<VipAvatarFrame> {
  late final _frames = Firebase.apps.isEmpty
      ? null
      : const VipAvatarFramesService().watch();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<int>>(
    stream: _frames,
    builder: (context, snapshot) => VipAvatarFramePreview(
      frame: (snapshot.data ?? VipAvatarFramesService.defaults)[widget.level - 1],
      size: widget.size,
      portrait: widget.portrait,
    ),
  );
}

class VipAvatarFramePreview extends StatelessWidget {
  const VipAvatarFramePreview({
    super.key,
    required this.frame,
    required this.size,
    this.portrait,
  });

  final int frame;
  final double size;
  final Widget? portrait;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (portrait case final content?)
          SizedBox.square(
            dimension: size * .74,
            child: ClipOval(child: content),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: frame == 20 && Firebase.apps.isNotEmpty
                ? VipSvgaEntrance(
                    key: const ValueKey('ring'),
                    load: () => const VipEntranceClips().playbackSlot('ring'),
                    repeat: true,
                  )
                : Image.asset(
              VipKitCollection.forLevel(frame)?.asset('profile') ??
                  'assets/profile/vip-frames/${frame == 20 ? 1 : frame}.webp',
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ],
    ),
  );
}
