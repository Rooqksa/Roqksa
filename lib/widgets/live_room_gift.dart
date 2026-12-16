// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/room_gift_audio.dart';
import '../services/room_gift_catalog.dart';
import '../services/room_gift_service.dart';
import 'room_gift_art.dart';
import 'room_gift_video.dart';
import 'transparent_room_gift_stub.dart'
    if (dart.library.js_interop) 'transparent_room_gift_web.dart';

typedef _GiftEvent = ({String id, Map<String, dynamic> data});

class LiveRoomGift extends StatefulWidget {
  const LiveRoomGift({
    super.key,
    required this.service,
    required this.sound,
    required this.typing,
  });

  final RoomGiftService service;
  final bool sound;
  final bool typing;

  @override
  State<LiveRoomGift> createState() => _LiveRoomGiftState();
}

class _LiveRoomGiftState extends State<LiveRoomGift>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _design = null);
      }
    });
  late final StreamSubscription<List<_GiftEvent>> _gifts;
  AudioPlayer? _player;
  Future<void> _soundWork = Future.value();
  RoomGiftDesign? _design;
  String? _eventId;
  Duration _videoStart = Duration.zero;
  String _sender = '';
  String _recipient = '';

  @override
  void initState() {
    super.initState();
    _gifts = widget.service
        .live(DateTime.now().subtract(const Duration(seconds: 2)))
        .listen(_showLatest, onError: (Object _) {});
  }

  void _showLatest(List<_GiftEvent> events) {
    if (!mounted) return;
    final now = DateTime.now();
    for (final event in events) {
      final data = event.data;
      final design = RoomGiftDesign.find(data['design'] as int?);
      final timestamp = data['createdAt'] as Timestamp?;
      if (design == null || timestamp == null) continue;
      final age = now.difference(timestamp.toDate());
      final transparent = kIsWeb && design.transparentVideoAsset != null;
      final freshness = transparent
          ? const Duration(seconds: 15)
          : design.duration;
      if (age >= freshness || age < const Duration(seconds: -5)) continue;
      setState(() {
        _design = design;
        _eventId = event.id;
        _videoStart = age.isNegative ? Duration.zero : age;
        _sender = data['senderName'] as String? ?? 'عضو همس الخليج';
        _recipient = data['recipientName'] as String? ?? 'عضو همس الخليج';
      });
      if (transparent) {
        // Start the video at the beginning even when Firestore delivers it late.
        // Allow a short window for the browser to prepare its first frame.
        _motion.duration = design.duration + const Duration(seconds: 3);
        _motion.forward(from: 0);
      } else {
        _motion.duration = design.duration;
        _motion.forward(
          from: (age.inMilliseconds / design.duration.inMilliseconds)
              .clamp(0.0, .99)
              .toDouble(),
        );
      }
      if (design.videoAsset != null) {
        _soundWork = _soundWork.then((_) => _stopSound());
      } else if (widget.sound && age < const Duration(seconds: 3)) {
        _soundWork = _soundWork.then((_) => _play(design, event.id));
      }
      break;
    }
  }

  Future<void> _play(RoomGiftDesign design, String eventId) async {
    if (!mounted || !widget.sound || _eventId != eventId) return;
    try {
      final player = _player ??= AudioPlayer();
      if (!kIsWeb) {
        await player.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
              .build(),
        );
      }
      if (!mounted || !widget.sound || _eventId != eventId) return;
      await player.stop();
      if (!mounted || !widget.sound || _eventId != eventId) return;
      final sound = roomGiftSound(design);
      final source = kIsWeb
          ? UrlSource(
              Uri.dataFromBytes(sound, mimeType: 'audio/wav').toString(),
            )
          : BytesSource(sound, mimeType: 'audio/wav');
      await player.play(source, volume: .28);
    } catch (_) {
      // Playback restrictions never suppress the visual gift.
    }
  }

  Future<void> _stopSound() async {
    try {
      await _player?.stop();
    } catch (_) {}
  }

  @override
  void didUpdateWidget(LiveRoomGift oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sound && !widget.sound) {
      _soundWork = _soundWork.then((_) => _stopSound());
    }
  }

  @override
  void dispose() {
    unawaited(_gifts.cancel());
    _motion.dispose();
    final player = _player;
    if (player != null) unawaited(_soundWork.whenComplete(player.dispose));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = _design;
    if (design == null) return const SizedBox.shrink();
    if (design.videoAsset != null) {
      final transparent = kIsWeb && design.transparentVideoAsset != null;
      return Visibility(
        visible: transparent || !widget.typing,
        maintainState: true,
        child: Align(
          alignment: Alignment(0, transparent ? .06 : .24),
          child: transparent
              ? LayoutBuilder(
                  builder: (_, bounds) {
                    final eventId = _eventId;
                    return SizedBox(
                      width: math.min(280, bounds.maxWidth * .70),
                      child: TransparentRoomGift(
                        key: ValueKey(eventId),
                        asset: design.transparentVideoAsset!,
                        posterAsset: design.posterAsset,
                        label: design.name,
                        sound: widget.sound,
                        onEnded: () {
                          if (!mounted || eventId != _eventId) return;
                          _motion.stop();
                          setState(() => _design = null);
                        },
                      ),
                    );
                  },
                )
              : RoomGiftVideo(
                  key: ValueKey(_eventId),
                  design: design,
                  sender: _sender,
                  recipient: _recipient,
                  sound: widget.sound,
                  startAt: _videoStart,
                ),
        ),
      );
    }
    if (widget.typing) return const SizedBox.shrink();
    final reduce = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (_, bounds) {
          final small = design.id == 2;
          final size = math.min(
            small ? 118.0 : 145.0,
            (bounds.maxWidth * (small ? .27 : .34)),
          );
          return Align(
            alignment: Alignment(small ? -.65 : 0, .43),
            child: AnimatedBuilder(
              animation: _motion,
              builder: (_, child) {
                final v = _motion.value;
                final enter = (v * design.duration.inSeconds / .55)
                    .clamp(0.0, 1.0)
                    .toDouble();
                final exit = ((1 - v) * design.duration.inSeconds / .7)
                    .clamp(0.0, 1.0)
                    .toDouble();
                final time = v * design.duration.inSeconds;
                final motion = reduce
                    ? Offset.zero
                    : switch (design.effect) {
                        GiftEffect.drive => Offset(
                          (enter - 1) * 46,
                          math.sin(time * 12) * 1.8,
                        ),
                        GiftEffect.launch => Offset(
                          0,
                          (1 - enter) * 22 - (1 - exit) * 30,
                        ),
                        GiftEffect.float || GiftEffect.wings => Offset(
                          math.sin(time * 2) * (design.id % 5 + 4),
                          math.sin(time * 2.6) * 5,
                        ),
                        GiftEffect.kiss => Offset((enter - 1) * 16, 0),
                        _ => Offset(
                          0,
                          (1 - enter) * (12 + design.id % 6) +
                              math.sin(time * 3) * 2,
                        ),
                      };
                return Opacity(
                  opacity: math.min(enter, exit),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: motion,
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            if (!reduce)
                              CustomPaint(
                                size: Size.square(size + 16),
                                painter: _GiftParticles(design, time),
                              ),
                            Transform.scale(
                              scale: reduce ? 1 : .86 + enter * .14,
                              child: RoomGiftArt(design: design, size: size),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        constraints: BoxConstraints(
                          maxWidth: (bounds.maxWidth - 24)
                              .clamp(0.0, 215.0)
                              .toDouble(),
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE9312034),
                          border: Border.all(
                            color: design.accent.withValues(alpha: .65),
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        child: Text(
                          '$_sender أرسل ${design.name} إلى $_recipient',
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _GiftParticles extends CustomPainter {
  _GiftParticles(this.design, this.time);
  final RoomGiftDesign design;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()..strokeWidth = 1.2;
    final radius = size.width / 2;
    for (var i = 0; i < 5 + design.id % 6; i++) {
      final progress = (time * (.43 + design.id % 6 * .07) + i * .157) % 1;
      final angle = i * 2.39996 + design.id * .57;
      final directed = switch (design.effect) {
        GiftEffect.launch => Offset(
          math.cos(angle) * progress * 15,
          progress * radius + 15,
        ),
        GiftEffect.drive => Offset(
          -progress * radius,
          18 + math.sin(angle) * 12,
        ),
        GiftEffect.water || GiftEffect.pour => Offset(
          math.cos(angle) * progress * radius,
          (progress - .4) * radius,
        ),
        _ => Offset(
          math.cos(angle) * radius * (.68 + progress * .33),
          math.sin(angle) * radius * (.68 + progress * .33),
        ),
      };
      final pos = center + directed;
      final extent = 1.4 + i % 3 * .7;
      paint.color = Color.lerp(
        design.accent,
        Colors.white,
        .35,
      )!.withValues(alpha: math.sin(math.pi * progress) * .8);
      if ((design.id + i) % 3 == 0) {
        canvas.drawLine(
          pos - Offset(extent, 0),
          pos + Offset(extent, 0),
          paint,
        );
        canvas.drawLine(
          pos - Offset(0, extent),
          pos + Offset(0, extent),
          paint,
        );
      } else {
        canvas.drawCircle(pos, extent * .63, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_GiftParticles oldDelegate) =>
      oldDelegate.design != design || oldDelegate.time != time;
}
