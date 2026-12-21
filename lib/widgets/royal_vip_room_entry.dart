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
    this.allowRemote = true,
    this.photoUrl = '',
  });

  final String id;
  final String memberName;
  final String photoUrl;
  final VipKitCollection collection;
  final VideoPlayerController Function()? createVideo;
  final bool allowRemote;
}

class RoyalVipRoomEntry extends StatefulWidget {
  const RoyalVipRoomEntry({
    super.key,
    required this.arrival,
    required this.sound,
    this.enabled = true,
  });

  final RoyalVipArrival? arrival;
  final bool sound;
  final bool enabled;

  @override
  State<RoyalVipRoomEntry> createState() => _RoyalVipRoomEntryState();
}

class _RoyalVipRoomEntryState extends State<RoyalVipRoomEntry>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(seconds: 8);
  late final _clock = AnimationController(vsync: this, duration: _duration)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _stop();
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
    if (widget.arrival?.id != oldWidget.arrival?.id) {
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
          ? await const VipEntranceClips().playback(arrival.collection.level)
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
      final elapsed = _duration * _clock.value;
      if (elapsed >= video.value.duration) return;
      await video.seekTo(elapsed);
      if (!_isCurrent(generation)) return;
      try {
        await video.play();
      } catch (_) {
        if (!_isCurrent(generation)) return;
        await video.setVolume(0);
        if (!_isCurrent(generation)) return;
        await video.play();
      }
      if (_isCurrent(generation)) setState(() => _showVideo = true);
    } catch (_) {
      // A clip failure leaves the entry bar usable.
    }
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
            final seconds = _clock.value * 8;
            final slide = Curves.easeOutCubic.transform(
              (seconds / .32).clamp(0, 1),
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                if (!reduced &&
                    _showVideo &&
                    video != null &&
                    video.value.isInitialized &&
                    !video.value.isCompleted)
                  Opacity(
                    key: const ValueKey('royal-vip-entry-cinematic'),
                    opacity: ((8 - seconds) / .35).clamp(0, 1),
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
                if (seconds < 4)
                  Positioned(
                    top: 5,
                    left: 10,
                    right: 10,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: FractionalTranslation(
                          translation: Offset(
                            reduced ? 0 : (1 - slide) * .28,
                            0,
                          ),
                          child: Opacity(
                            opacity: slide * ((4 - seconds) / .40).clamp(0, 1),
                            child: bar,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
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
    final photo = Uri.tryParse(arrival.photoUrl);
    const fallback = Icon(
      Icons.person_rounded,
      color: Color(0xFFFFDC94),
      size: 17,
    );
    return SizedBox(
      key: const ValueKey('royal-vip-entry-bar'),
      height: 60,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Image.asset(arrival.collection.asset('entry'),
                fit: BoxFit.fill),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(23, 0, 30, 0),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: arrival.collection.metal.shade,
                    shape: BoxShape.circle,
                    border: Border.all(color: arrival.collection.metal.metal),
                  ),
                  child: ClipOval(
                    child: photo?.scheme == 'https'
                        ? Image.network(
                            arrival.photoUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                fallback,
                          )
                        : fallback,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'دخل ${arrival.memberName} الغرفة',
                    textDirection: TextDirection.rtl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: arrival.collection.metal.metal,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 7)
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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
