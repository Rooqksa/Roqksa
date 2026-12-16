import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data' show Uint8List;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class RoomGiftWebVideo extends StatefulWidget {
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
  State<RoomGiftWebVideo> createState() => _RoomGiftWebVideoState();
}

class _RoomGiftWebVideoState extends State<RoomGiftWebVideo> {
  final _clock = Stopwatch();
  MemoryImage? _motion;
  Timer? _finish;
  web.HTMLAudioElement? _audio;
  bool _firstFrameScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.soundEnabled.addListener(_updateAudio);
    unawaited(_loadAnimation());
  }

  Future<void> _loadAnimation() async {
    try {
      final bytes = await rootBundle.load(widget.motionAsset);
      if (!mounted) return;
      // Give each send its own animation timeline and release it on close.
      final image = MemoryImage(
        Uint8List.fromList(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
      );
      setState(() => _motion = image);
    } catch (_) {
      // The poster remains in place if the animation cannot be downloaded.
    }
  }

  void _startClock() {
    if (_firstFrameScheduled) return;
    _firstFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _clock.start();
      _finish = Timer(widget.duration, widget.onEnded);
      widget.onPlaying();
    });
  }

  void _updateAudio() {
    if (!widget.allowSound || !widget.soundEnabled.value) {
      _audio?.pause();
      return;
    }
    if (!_clock.isRunning || _clock.elapsed >= widget.duration) return;
    final audio = _audio ??= web.HTMLAudioElement()
      ..preload = 'metadata'
      ..volume = .65
      ..src = Uri.parse(web.document.baseURI)
          .resolve('assets/${widget.audioAsset}')
          .toString();
    try {
      audio.currentTime = _clock.elapsedMilliseconds / 1000;
    } catch (_) {
      // Some browsers only accept seeking after the audio metadata is ready.
    }
    unawaited(_play(audio));
  }

  Future<void> _play(web.HTMLAudioElement audio) async {
    try {
      await audio.play().toDart;
    } catch (_) {
      // Keep the motion visible even if browser audio is unavailable.
    }
  }

  @override
  void didUpdateWidget(RoomGiftWebVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.allowSound != widget.allowSound) _updateAudio();
  }

  @override
  void dispose() {
    widget.soundEnabled.removeListener(_updateAudio);
    _finish?.cancel();
    _audio
      ?..pause()
      ..removeAttribute('src')
      ..load();
    if (_motion case final image?) unawaited(image.evict());
    super.dispose();
  }

  Widget _poster() => Image.asset(
    widget.poster,
    fit: BoxFit.contain,
    width: double.infinity,
    height: double.infinity,
  );

  @override
  Widget build(BuildContext context) {
    final image = _motion;
    if (image == null) return _poster();
    return Image(
      image: image,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.contain,
      frameBuilder: (context, child, frame, _) {
        if (frame == null) return _poster();
        _startClock();
        return child;
      },
      errorBuilder: (_, _, _) => _poster(),
    );
  }
}
