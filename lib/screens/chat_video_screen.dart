import 'dart:async';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/moment_media_native.dart'
    if (dart.library.js_interop) '../services/moment_media_web.dart';

class ChatVideoScreen extends StatefulWidget {
  const ChatVideoScreen({
    super.key,
    required this.load,
    required this.type,
    this.preview = false,
  });

  final Future<Uint8List> Function() load;
  final String type;
  final bool preview;

  @override
  State<ChatVideoScreen> createState() => _ChatVideoScreenState();
}

class _ChatVideoScreenState extends State<ChatVideoScreen> {
  MomentVideo? _video;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    MomentVideo? opened;
    try {
      final bytes = await widget.load();
      if (!mounted) return;
      opened = await openMomentVideo(bytes, widget.type);
      if (!mounted) return;
      await opened.player.initialize().timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final player = opened.player;
      if (widget.preview &&
          (player.value.duration <= Duration.zero ||
              player.value.duration > const Duration(seconds: 10))) {
        setState(() => _error = 'اختر مقطعًا مدته ١٠ ثوانٍ أو أقل.');
        return;
      }
      setState(() {
        _video = opened;
        _ready = true;
      });
      opened = null;
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'تعذّر تشغيل المقطع. جرّب فيديو MP4.');
      }
    } finally {
      await opened?.dispose();
    }
  }

  @override
  void dispose() {
    final video = _video;
    if (video != null) unawaited(video.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _video?.player;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.preview ? 'معاينة الفيديو' : 'مقطع فيديو'),
      ),
      body: Center(
        child: _error != null
            ? Padding(padding: const EdgeInsets.all(20), child: Text(_error!))
            : player == null
            ? const CircularProgressIndicator()
            : Column(
                children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: player.value.aspectRatio,
                        child: VideoPlayer(player),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: player,
                    builder: (context, value, _) => IconButton(
                      tooltip: value.isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                      icon: Icon(
                        value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                      onPressed: () async {
                        if (value.isPlaying) {
                          await player.pause();
                        } else {
                          if (value.isCompleted)
                            await player.seekTo(Duration.zero);
                          await player.play();
                        }
                      },
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: widget.preview
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  onPressed: _ready ? () => Navigator.pop(context, true) : null,
                  icon: const Icon(Icons.send),
                  label: const Text('إرسال الفيديو'),
                ),
              ),
            )
          : null,
    );
  }
}
