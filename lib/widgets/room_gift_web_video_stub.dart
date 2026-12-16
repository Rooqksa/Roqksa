import 'package:flutter/widgets.dart';

class RoomGiftWebVideo extends StatelessWidget {
  const RoomGiftWebVideo({
    super.key,
    required this.motionAsset,
    required this.audioAsset,
    required this.poster,
    required this.duration,
    required this.allowSound,
    required this.soundEnabled,
    required this.onPlaying,
    required this.onEnded,
  });

  final String motionAsset;
  final String audioAsset;
  final String poster;
  final Duration duration;
  final bool allowSound;
  final ValueNotifier<bool> soundEnabled;
  final VoidCallback onPlaying;
  final VoidCallback onEnded;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
