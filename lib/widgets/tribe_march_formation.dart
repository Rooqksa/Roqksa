// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import '../services/tribe_world_service.dart';
import 'tribe_march_path.dart';
import 'tribe_world_terrain.dart';

class TribeMarchFormation extends StatefulWidget {
  const TribeMarchFormation({
    super.key,
    required this.route,
    required this.march,
    required this.now,
    required this.terrain,
  });

  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;
  final TribeWorldTerrain terrain;

  @override
  State<TribeMarchFormation> createState() => _TribeMarchFormationState();
}

class _TribeMarchFormationState extends State<TribeMarchFormation> {
  static const _atlas = AssetImage('assets/tribes/world-march-directions.webp');

  final _frames = ValueNotifier(DateTime.now());
  Timer? _animation;
  ImageStream? _stream;
  ImageInfo? _image;
  late final ImageStreamListener _listener = ImageStreamListener(
    _onImage,
    onError: (
      error,
      stackTrace,
    ) {}, // Leave the existing map markers visible if decoding fails.
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = _atlas.resolve(createLocalImageConfiguration(context));
    if (_stream?.key != stream.key) {
      _stream?.removeListener(_listener);
      _stream = stream..addListener(_listener);
    }
    _syncAnimation();
  }

  void _onImage(ImageInfo image, bool synchronousCall) {
    final previous = _image;
    setState(() => _image = image);
    // The previous painter can still hold this image until the frame ends.
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    final animate = _image != null && !MediaQuery.disableAnimationsOf(context);
    if (animate) {
      _animation ??= Timer.periodic(
        const Duration(milliseconds: 55),
        (_) => _frames.value = DateTime.now(),
      );
    } else {
      _animation?.cancel();
      _animation = null;
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    _animation?.cancel();
    _frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atlas = _image?.image;
    if (atlas == null) {
      final at = widget.route.pointAt(widget.march.progressAt(widget.now));
      return Stack(
        children: [
          Positioned(
            left: at.dx - 16,
            top: at.dy - 29,
            child: Image.asset(
              'assets/tribes/world-horse.webp',
              width: 32,
              height: 32,
            ),
          ),
        ],
      );
    }
    return RepaintBoundary(
      child: CustomPaint(
        painter: _MarchFormationPainter(
          atlas: atlas,
          route: widget.route,
          march: widget.march,
          now: widget.now,
          terrain: widget.terrain,
          frames: _animation == null ? null : _frames,
        ),
      ),
    );
  }
}

enum _Sprite {
  archer(0, 24, 23, 1.05),
  horse(24, 24, 32, .94),
  catapult(48, 16, 31, .82),
  infantry(64, 24, 23, 1.01);

  const _Sprite(
    this.firstFrame,
    this.frameCount,
    this.size,
    this.cyclesPerSecond,
  );

  final int firstFrame;
  final int frameCount;
  final double size;
  final double cyclesPerSecond;
}

class _Troop {
  const _Troop(
    this.sprite,
    this.along,
    this.across,
    this.phase, {
    this.standard = false,
  });

  final _Sprite sprite;
  final double along;
  final double across;
  final double phase;
  final bool standard;
}

class _MarchFormationPainter extends CustomPainter {
  _MarchFormationPainter({
    required this.atlas,
    required this.route,
    required this.march,
    required this.now,
    required this.frames,
    required this.terrain,
  }) : _troops = _formation(march),
       super(repaint: frames);

  final ui.Image atlas;
  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;
  final ValueListenable<DateTime>? frames;
  final TribeWorldTerrain terrain;
  final List<_Troop> _troops;

  // The atlas contains equally sized cells with a shared ground anchor.
  static const _cell = 144.0;
  static const _columns = 8;

  static List<_Troop> _formation(TribeMarch march) {
    if (!march.isAttack) return const [_Troop(_Sprite.horse, 0, 0, 0)];

    Iterable<_Troop> ranks(
      ArmyUnit unit,
      _Sprite sprite, {
      required double lead,
      required double lane,
      required int columns,
      required double spacing,
      required int maximum,
    }) sync* {
      final count = march.units[unit.name] ?? 0;
      if (count <= 0) return;
      final visible = math.min(maximum, count);
      final width = math.min(columns, visible);
      for (var i = 0; i < visible; i++) {
        yield _Troop(
          sprite,
          lead - (i ~/ width) * spacing,
          lane + (i % width - (width - 1) / 2) * spacing,
          i * .21 + unit.index * .14,
          standard:
              i == width ~/ 2 &&
              visible >= 5 &&
              sprite != _Sprite.horse &&
              sprite != _Sprite.catapult,
        );
      }
    }

    return [
      ...ranks(
        ArmyUnit.cavalry,
        _Sprite.horse,
        lead: 16,
        lane: 0,
        columns: 7,
        spacing: 11,
        maximum: 42,
      ),
      ...ranks(
        ArmyUnit.infantry,
        _Sprite.infantry,
        lead: -14,
        lane: 0,
        columns: 11,
        spacing: 9,
        maximum: 110,
      ),
      ...ranks(
        ArmyUnit.archers,
        _Sprite.archer,
        lead: -113,
        lane: 0,
        columns: 9,
        spacing: 9,
        maximum: 81,
      ),
      ...ranks(
        ArmyUnit.catapults,
        _Sprite.catapult,
        lead: -204,
        lane: 0,
        columns: 3,
        spacing: 16,
        maximum: 12,
      ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final distance = route.distance;
    if (distance == 0 || _troops.isEmpty) return;
    final current = frames?.value ?? now;
    final elapsed = current.difference(march.sentAt).inMilliseconds / 1000;
    final progress = march.progressAt(current);
    if (progress <= 0 || progress >= 1) return;

    final direction = route.directionAt(progress);
    final across = Offset(-direction.dy, direction.dx);
    final center = route.pointAt(progress);
    if (!canvas.getLocalClipBounds().inflate(260).contains(center)) return;
    final edge = math.min(progress, 1 - progress) * distance;
    // Compress the convoy at the gates without sending units beyond the route.
    final spread = math.min(1.0, edge / 225);
    final opacity = math.min(1.0, edge / 9);
    final phaseTime = frames == null ? 0.0 : elapsed;
    final positions = [
      for (final troop in _troops) _position(troop, progress, spread, distance),
    ]..sort((a, b) => a.foot.dy.compareTo(b.foot.dy));

    final shadow = Paint()
      ..color = const Color(0xFF251A13).withValues(alpha: .29 * opacity)
      ..isAntiAlias = true;
    for (final item in positions) {
      canvas.drawOval(
        Rect.fromCenter(
          center: item.foot + const Offset(3, 1),
          width: item.troop.sprite.size * .6,
          height: item.troop.sprite.size * .16,
        ),
        shadow,
      );
    }

    if (frames != null) {
      final dust = Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8);
      for (var i = 0; i < 9; i++) {
        final unit = positions[i % positions.length];
        final age = (elapsed * 1.5 + i * .37) % 1;
        final p =
            unit.foot -
            direction * (age * 19) +
            across * ((i % 3 - 1) * age * 6);
        dust.color = const Color(0xFFC4A478).withValues(
          alpha: math.sin(age * math.pi) * (1 - age) * .33 * opacity,
        );
        canvas.drawOval(
          Rect.fromCenter(center: p, width: 4 + age * 12, height: 2 + age * 5),
          dust,
        );
      }
    }

    final paint = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..colorFilter = const ColorFilter.matrix([
        1.11,
        0,
        0,
        0,
        0,
        0,
        1.11,
        0,
        0,
        0,
        0,
        0,
        1.11,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ])
      ..filterQuality = FilterQuality.medium;
    final cloth = Paint()
      ..color = const Color(0xFF16716C).withValues(alpha: opacity);
    final trim = Paint()
      ..color = const Color(0xFFDDC083).withValues(alpha: opacity)
      ..strokeWidth = 1.3;
    for (final item in positions) {
      final troop = item.troop;
      final sprite = troop.sprite;
      final phase = (phaseTime * sprite.cyclesPerSecond + troop.phase) % 1;
      final heading = item.heading;
      final sloped = heading.dy.abs() >= heading.dx.abs() * .85;
      final directionRow = heading.dy > 0 ? 11 : 15;
      final frame = sloped
          ? (directionRow + sprite.index) * _columns +
                (phase * _columns).floor()
          : sprite.firstFrame + (phase * sprite.frameCount).floor();
      final source = Rect.fromLTWH(
        (frame % _columns) * _cell,
        (frame ~/ _columns) * _cell,
        _cell,
        _cell,
      );
      canvas.save();
      canvas.translate(item.foot.dx, item.foot.dy);
      if (heading.dx < 0) canvas.scale(-1, 1);
      canvas.drawImageRect(
        atlas,
        source,
        Rect.fromLTWH(
          -sprite.size / 2,
          -sprite.size * .89,
          sprite.size,
          sprite.size,
        ),
        paint,
      );
      if (troop.standard) {
        final height = -sprite.size - 13;
        final end = height + 6 + math.sin(phaseTime * 7 + troop.phase) * 1.5;
        canvas.drawLine(Offset(-4, height), Offset(-4, -9), trim);
        canvas.drawPath(
          Path()
            ..moveTo(-4, height)
            ..quadraticBezierTo(-12, height - 2, -20, end - 4)
            ..lineTo(-17, end + 1)
            ..lineTo(-20, end + 4)
            ..quadraticBezierTo(-10, height + 6, -4, height + 8)
            ..close(),
          cloth,
        );
        canvas.drawCircle(Offset(-8, height + 4), 1.4, trim);
      }
      canvas.restore();
    }
  }

  ({_Troop troop, Offset foot, Offset heading}) _position(
    _Troop troop,
    double progress,
    double spread,
    double distance,
  ) {
    final along = (progress + troop.along * spread / distance).clamp(0.0, 1.0);
    final ground = route.pointAt(along);
    final heading = route.directionAt(along);
    final across = Offset(-heading.dy, heading.dx) * (troop.across * spread);
    final foot = ground + across;
    final middle = ground + across / 2;
    return (
      troop: troop,
      foot: terrain.canMarch(foot) && terrain.canMarch(middle)
          ? foot
          : terrain.canMarch(middle)
          ? middle
          : ground,
      heading: heading,
    );
  }

  @override
  bool shouldRepaint(_MarchFormationPainter oldDelegate) =>
      terrain.size != oldDelegate.terrain.size ||
      atlas != oldDelegate.atlas ||
      route != oldDelegate.route ||
      march != oldDelegate.march ||
      frames != oldDelegate.frames ||
      (frames == null && now != oldDelegate.now);
}
