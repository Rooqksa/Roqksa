// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/room_gift_catalog.dart';

class RoomGiftVideo extends StatefulWidget {
  const RoomGiftVideo({
    super.key,
    required this.design,
    required this.sender,
    required this.recipient,
    required this.sound,
    required this.startAt,
  });

  final RoomGiftDesign design;
  final String sender;
  final String recipient;
  final bool sound;
  final Duration startAt;

  @override
  State<RoomGiftVideo> createState() => _RoomGiftVideoState();
}

class _RoomGiftVideoState extends State<RoomGiftVideo> {
  late final _player = VideoPlayerController.asset(
    widget.design.videoAsset!,
    videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
  );
  bool _playing = false;
  bool _webSound = false;

  @override
  void initState() {
    super.initState();
    unawaited(_play());
  }

  Future<void> _play() async {
    try {
      await _player.initialize();
      if (!mounted) return;
      if (widget.startAt > Duration.zero) {
        await _player.seekTo(widget.startAt);
      }
      if (!mounted) return;
      await _setVolume();
      if (!mounted) return;
      await _player.play();
      if (mounted) setState(() => _playing = true);
    } catch (_) {
      // Keep the poster and sender visible when video playback is unavailable.
    }
  }

  Future<void> _setVolume() => _player.setVolume(
    widget.sound && (!kIsWeb || _webSound) ? .65 : 0,
  );

  void _toggleWebSound() {
    setState(() => _webSound = !_webSound);
    unawaited(_setVolume().catchError((Object _) {}));
  }

  @override
  void didUpdateWidget(RoomGiftVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sound != widget.sound && _player.value.isInitialized) {
      unawaited(_setVolume().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final width = ((bounds.maxHeight - 55) * 1.2).clamp(0.0, 360.0);
        if (width < 60) return const SizedBox.shrink();
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width.toDouble()),
          child: _frame(),
        );
      },
    ),
  );

  Widget _frame() => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xF5251724),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFFFB78D)),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20)],
    ),
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: _playing ? _player.value.aspectRatio : 690 / 576,
              child: _playing
                  ? IgnorePointer(child: VideoPlayer(_player))
                  : Image.asset(
                      widget.design.posterAsset!,
                      fit: BoxFit.cover,
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 5),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                Expanded(
                  child: Text(
                    '${widget.sender} أرسل ${widget.design.name} إلى ${widget.recipient}',
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                if (kIsWeb && widget.sound && _playing)
                  IconButton(
                    tooltip: _webSound ? 'كتم صوت المقطع' : 'تشغيل صوت المقطع',
                    icon: Icon(
                      _webSound ? Icons.volume_up : Icons.volume_off,
                      size: 17,
                      color: const Color(0xFFFFB78D),
                    ),
                    constraints: const BoxConstraints.tightFor(
                      width: 34,
                      height: 30,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: _toggleWebSound,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
