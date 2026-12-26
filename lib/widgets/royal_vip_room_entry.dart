// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/vip_entrance_clips.dart';
import '../services/moment_media_native.dart'
    if (dart.library.js_interop) '../services/moment_media_web.dart';
import '../vip_kit/vip_kit_collection.dart';

class RoyalVipArrival {
  const RoyalVipArrival({
    required this.id,
    required this.memberName,
    required this.collection,
    this.createVideo,
    this.clipLevel,
    this.allowRemote = true,
    this.photoUrl = '',
  });

  final String id;
  final String memberName;
  final String photoUrl;
  final VipKitCollection collection;
  final VideoPlayerController Function()? createVideo;
  final bool allowRemote;
  final int? clipLevel;
}

class RoyalVipRoomEntry extends StatefulWidget {
  const RoyalVipRoomEntry({
    super.key,
    required this.arrival,
    required this.sound,
    this.enabled = true,
    this.onFinished,
  });

  final RoyalVipArrival? arrival;
  final bool sound;
  final bool enabled;
  final VoidCallback? onFinished;

  @override
  State<RoyalVipRoomEntry> createState() => _RoyalVipRoomEntryState();
}

class _RoyalVipRoomEntryState extends State<RoyalVipRoomEntry>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 7500);
  late final _clock = AnimationController(vsync: this, duration: _duration)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish();
    });
  VideoPlayerController? _video;
  MomentVideo? _downloadedVideo;
  String? _shownId;
  bool _active = false;
  bool _showVideo = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.enabled && widget.arrival != null) _start();
  }

  @override
  void didUpdateWidget(covariant RoyalVipRoomEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      if (oldWidget.enabled) _stop();
      return;
    }
    if (!oldWidget.enabled || widget.arrival?.id != oldWidget.arrival?.id) {
      if (widget.arrival == null) {
        _stop();
      } else {
        _start();
      }
    } else if (widget.sound != oldWidget.sound && _showVideo) {
      final video = _video;
      if (video != null)
        unawaited(
          video.setVolume(widget.sound ? .70 : 0).catchError((Object _) {}),
        );
    }
  }

  void _start() {
    final arrival = widget.arrival;
    if (arrival == null || _shownId == arrival.id) return;
    _releaseVideo();
    _shownId = arrival.id;
    final generation = ++_generation;
    _active = true;
    _showVideo = false;
    _clock.duration = _duration;
    _clock.forward(from: 0);
    unawaited(_play(arrival, generation));
  }

  bool _isCurrent(int generation) =>
      mounted && widget.enabled && _active && generation == _generation;

  Future<void> _play(RoyalVipArrival arrival, int generation) async {
    try {
      final factory = arrival.createVideo;
      if (factory == null && !arrival.allowRemote) return;
      final bytes = factory == null
          ? await const VipEntranceClips().playback(arrival.clipLevel ?? arrival.collection.level)
              .timeout(const Duration(seconds: 5))
          : null;
      if (!_isCurrent(generation) || (bytes == null && factory == null)) return;
      VideoPlayerController video;
      if (factory != null) {
        video = factory();
      } else {
        final opened =
            await openMomentVideo(bytes!, 'video/mp4', mixWithOthers: true);
        if (!_isCurrent(generation)) {
          await opened.dispose();
          return;
        }
        _downloadedVideo = opened;
        video = opened.player;
      }
      _video = video;
      await video.initialize();
      if (!_isCurrent(generation)) return;
      await video.setLooping(false);
      if (!_isCurrent(generation)) return;
      await video.setVolume(widget.sound ? .70 : 0);
      if (!_isCurrent(generation)) return;
      final duration = video.value.duration;
      if (duration <= Duration.zero) return;
      await video.seekTo(Duration.zero);
      if (!_isCurrent(generation)) return;
      try {
        await video.play();
      } catch (_) {
        if (!_isCurrent(generation)) return;
        await video.setVolume(0);
        if (!_isCurrent(generation)) return;
        await video.play();
      }
      if (_isCurrent(generation)) {
        video.addListener(_onVideoChanged);
        _clock.duration = duration < _duration ? duration : _duration;
        setState(() => _showVideo = true);
        _clock.forward(from: 0);
      }
    } catch (_) {
      // A clip failure leaves the entry bar usable.
    }
  }

  void _onVideoChanged() {
    if (_active && _video?.value.isCompleted == true) _finish();
  }

  void _finish() {
    if (!_active) return;
    _stop();
    if (mounted) setState(() {});
    widget.onFinished?.call();
  }

  void _stop() {
    ++_generation;
    _active = false;
    _clock.stop();
    _releaseVideo();
  }

  void _releaseVideo() {
    final video = _video;
    final downloaded = _downloadedVideo;
    video?.removeListener(_onVideoChanged);
    _video = null;
    _downloadedVideo = null;
    if (downloaded != null) {
      unawaited(downloaded.dispose().catchError((Object _) {}));
    } else if (video != null) {
      unawaited(video.dispose().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    ++_generation;
    _clock.dispose();
    _releaseVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final arrival = widget.arrival;
    if (arrival == null || !widget.enabled) return const SizedBox.shrink();
    final video = _video;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _clock,
          child: _RoyalVipBar(arrival: arrival),
          builder: (context, bar) {
            if (!_active || _shownId != arrival.id)
              return const SizedBox.shrink();
            final progress = _clock.value;
            final fadeIn = (progress / .08).clamp(0.0, 1.0).toDouble();
            final fadeOut = ((1 - progress) / .10).clamp(0.0, 1.0).toDouble();
            final opacity = reduced ? 1.0 : math.min(fadeIn, fadeOut);
            final hasVideo = !reduced && _showVideo && video != null &&
                video.value.isInitialized && !video.value.isCompleted;
            return Opacity(
              opacity: opacity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasVideo)
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [Color(0x1AD4AF37), Color(0xB8000000)],
                        ),
                      ),
                    ),
                  LayoutBuilder(builder: (context, bounds) {
                    return Center(
                      child: SizedBox(
                        width: math.min(bounds.maxWidth, 480.0),
                        height: bounds.maxHeight,
                        child: Transform.scale(
                          scale: reduced ? 1.0 : .92 + .08 * fadeIn + .03 * (1 - fadeOut),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (hasVideo && video != null)
                                ShaderMask(
                                  key: const ValueKey('royal-vip-entry-cinematic'),
                                  blendMode: BlendMode.dstIn,
                                  shaderCallback: (rect) => const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Colors.black,
                                      Colors.black, Colors.transparent],
                                    stops: [0, .12, .88, 1],
                                  ).createShader(rect),
                                  child: ClipRect(
                                    child: FittedBox(
                                      fit: BoxFit.cover,
                                      child: SizedBox(
                                        width: video.value.size.width,
                                        height: video.value.size.height,
                                        child: VideoPlayer(video),
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                top: bounds.maxHeight * .13,
                                left: 12,
                                right: 12,
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  child: bar!,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RoyalVipBar extends StatelessWidget {
  const _RoyalVipBar({required this.arrival});
  final RoyalVipArrival arrival;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('royal-vip-entry-bar'),
      constraints: const BoxConstraints(maxWidth: 440),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        gradient: const LinearGradient(colors: [
          Color(0xEB1A1200), Color(0xFFD4AF37), Color(0xFFFFF1A8),
          Color(0xFFD4AF37), Color(0xEB1A1200),
        ]),
        border: Border.all(color: const Color(0xFFFFF3B0)),
        boxShadow: const [
          BoxShadow(color: Color(0xBFD4AF37), blurRadius: 25, offset: Offset(0, 6)),
        ],
      ),
      child: Text(
        'دخل ${arrival.memberName} الغرفة',
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFF1A1200),
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class RoyalVipMicFrame extends StatefulWidget {
  const RoyalVipMicFrame(
      {super.key, required this.size, required this.collection});
  final double size;
  final VipKitCollection collection;

  @override
  State<RoyalVipMicFrame> createState() => _RoyalVipMicFrameState();
}

class _RoyalVipMicFrameState extends State<RoyalVipMicFrame>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) {
                    final alpha =
                        .25 + .16 * math.sin(_pulse.value * math.pi * 2);
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: widget.collection.metal.glow
                                .withValues(alpha: alpha),
                            blurRadius: widget.size * .17,
                            spreadRadius: -widget.size * .14,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                Image.asset(
                  widget.collection.asset('profile'),
                  fit: BoxFit.contain,
                ),
              ],
            ),
          ),
        ),
      );
}
