// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/room_gift_catalog.dart';
import 'room_gift_web_video_stub.dart'
    if (dart.library.js_interop) 'room_gift_web_video.dart';

class RoomGiftVideo extends StatefulWidget {
  const RoomGiftVideo({
    super.key,
    required this.design,
    required this.sound,
    required this.onEnded,
    required this.onPlaying,
  });

  final RoomGiftDesign design;
  final bool sound;
  final VoidCallback onEnded;
  final VoidCallback onPlaying;

  @override
  State<RoomGiftVideo> createState() => _RoomGiftVideoState();
}

class _RoomGiftVideoState extends State<RoomGiftVideo> {
  static const _headerHeight = 38.0;
  static const _frameInsets = 10.0;

  late final _player = VideoPlayerController.asset(
    widget.design.videoAsset!,
    videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
  );
  bool _playing = false;
  final _webSound = ValueNotifier(false);
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _player.addListener(_checkPlayback);
      unawaited(_play());
    }
  }

  Future<void> _play() async {
    try {
      await _player.initialize();
      if (!mounted) return;
      await _setVolume();
      if (!mounted) return;
      await _player.play();
      if (mounted) _markPlaying();
    } catch (_) {
      // Keep the poster visible when the browser cannot play the gift.
    }
  }

  void _markPlaying() {
    if (_playing) return;
    setState(() => _playing = true);
    widget.onPlaying();
  }

  void _checkPlayback() {
    final video = _player.value;
    if (_playing && !_ended && video.isCompleted) {
      _ended = true;
      widget.onEnded();
    }
  }

  bool get _allowSound => widget.sound && widget.design.hasVideoAudio;

  Future<void> _setVolume() => _player.setVolume(_allowSound ? .65 : 0);

  void _toggleWebSound() {
    setState(() => _webSound.value = !_webSound.value);
  }

  @override
  void didUpdateWidget(RoomGiftVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!kIsWeb &&
        oldWidget.sound != widget.sound &&
        _player.value.isInitialized) {
      unawaited(_setVolume().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      _player.removeListener(_checkPlayback);
      unawaited(_player.dispose());
    }
    _webSound.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final aspectRatio = widget.design.videoAspectRatio;
      final width = math.min(
        math.min(bounds.maxWidth * .84, 420.0),
        (bounds.maxHeight - _headerHeight - _frameInsets - 8) * aspectRatio +
            _frameInsets,
      );
      if (width < 70) return const SizedBox.shrink();
      return SizedBox(
        width: width,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xF524181E),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFDCAB78)),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20)],
          ),
          child: Padding(
            padding: const EdgeInsets.all(_frameInsets / 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: _headerHeight,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: kIsWeb && _allowSound ? 32 : 5,
                        ),
                        child: Text(
                          widget.design.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            color: Color(0xFFFFEBD9),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (kIsWeb && _allowSound && _playing)
                        Positioned(
                          left: 0,
                          child: IconButton(
                            tooltip: _webSound.value
                                ? 'كتم صوت الهدية'
                                : 'تشغيل صوت الهدية',
                            icon: Icon(
                              _webSound.value
                                  ? Icons.volume_up
                                  : Icons.volume_off,
                              size: 17,
                              color: const Color(0xFFFFB78D),
                            ),
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                            padding: EdgeInsets.zero,
                            onPressed: _toggleWebSound,
                          ),
                        ),
                    ],
                  ),
                ),
                AspectRatio(
                  aspectRatio: aspectRatio,
                  child: IgnorePointer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: kIsWeb
                          ? RoomGiftWebVideo(
                              motionAsset: widget.design.videoAsset!
                                  .replaceFirst('.mp4', '-motion.webp'),
                              audioAsset: widget.design.videoAsset!
                                  .replaceFirst('.mp4', '.m4a'),
                              poster: widget.design.posterAsset!,
                              duration: widget.design.duration,
                              allowSound: _allowSound,
                              soundEnabled: _webSound,
                              onPlaying: _markPlaying,
                              onEnded: widget.onEnded,
                            )
                          : _playing
                          ? VideoPlayer(_player)
                          : Image.asset(
                              widget.design.posterAsset!,
                              fit: BoxFit.contain,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
