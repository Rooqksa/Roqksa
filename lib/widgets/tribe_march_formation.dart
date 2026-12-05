// ignore_for_file: deprecated_member_use

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import '../services/tribe_world_service.dart';
import 'tribe_march_camera.dart';
import 'tribe_march_path.dart';

class TribeMarchFormation extends StatefulWidget {
  const TribeMarchFormation({
    super.key,
    required this.route,
    required this.march,
    required this.now,
    required this.fallback,
    this.camera,
  });

  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;
  final Widget fallback;
  final TransformationController? camera;

  @override
  State<TribeMarchFormation> createState() => _TribeMarchFormationState();
}

class _TribeMarchFormationState extends State<TribeMarchFormation>
    with SingleTickerProviderStateMixin {
  static const _atlas = AssetImage('assets/tribes/world-march-directions.webp');

  late final AnimationController _frames = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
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
    if (animate && !_frames.isAnimating) {
      _frames.repeat();
    } else if (!animate && _frames.isAnimating) {
      _frames.stop();
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    _frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atlas = _image?.image;
    if (atlas == null) return widget.fallback;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _MarchFormationPainter(
          atlas: atlas,
          route: widget.route,
          march: widget.march,
          now: widget.now,
          camera: widget.camera,
          frames: _frames.isAnimating ? _frames : null,
        ),
      ),
    );
  }
}

enum _Sprite {
  archer(0, 24, 40, 1.05),
  horse(24, 24, 52, .94),
  catapult(48, 16, 55, .82),
  infantry(64, 24, 39, 1.01);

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
    required this.camera,
  }) : _troops = _formation(march),
       super(repaint: Listenable.merge([frames, camera]));

  final ui.Image atlas;
  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;
  final Animation<double>? frames;
  final TransformationController? camera;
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
      // An army can contain many more units than a phone can draw individually.
      final visible = math.min(
        maximum,
        count <= 8 ? count : (8 + 5 * math.log(count / 8)).round(),
      );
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
        lead: 66,
        lane: 0,
        columns: 3,
        spacing: 20,
        maximum: 6,
      ),
      ...ranks(
        ArmyUnit.infantry,
        _Sprite.infantry,
        lead: 18,
        lane: -27,
        columns: 3,
        spacing: 15,
        maximum: 9,
      ),
      ...ranks(
        ArmyUnit.archers,
        _Sprite.archer,
        lead: 12,
        lane: 27,
        columns: 3,
        spacing: 15,
        maximum: 9,
      ),
      ...ranks(
        ArmyUnit.catapults,
        _Sprite.catapult,
        lead: -48,
        lane: 0,
        columns: 2,
        spacing: 27,
        maximum: 4,
      ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final distance = route.distance;
    if (distance == 0 || _troops.isEmpty) return;
    final current = frames == null ? now : DateTime.now();
    final elapsed = current.difference(march.sentAt).inMilliseconds / 1000;
    final progress = march.progressAt(current);
    if (progress <= 0 || progress >= 1) return;

    final direction = route.directionAt(progress);
    final across = Offset(-direction.dy, direction.dx);
    final center = route.pointAt(progress);
    if (!canvas.getLocalClipBounds().inflate(175).contains(center)) return;
    final edge = math.min(progress, 1 - progress) * distance;
    // Compress the convoy at the gates without sending units beyond the route.
    final spread = math.min(1.0, edge / 105);
    final opacity = math.min(1.0, edge / 9);
    // Horizontal routes use the side walk cycle. Sloped routes show the
    // front or rear of the same unit without tilting its body on the map.
    final view = camera?.value;
    final billboard = view == null ? null : tribeMarchBillboard(view);
    final visibleDirection = view == null
        ? direction
        : MatrixUtils.transformPoint(view, direction) -
              MatrixUtils.transformPoint(view, Offset.zero);
    final sloped = visibleDirection.dy.abs() >= visibleDirection.dx.abs() * .85;
    final directionRow = visibleDirection.dy > 0 ? 11 : 15;
    final flip = visibleDirection.dx < 0;
    final phaseTime = frames == null ? 0.0 : elapsed;

    final positions =
        [
          for (final troop in _troops)
            (
              troop: troop,
              foot:
                  center +
                  direction * (troop.along * spread) +
                  across * (troop.across * spread),
            ),
        ]..sort((a, b) {
          final first = view == null
              ? a.foot
              : MatrixUtils.transformPoint(view, a.foot);
          final second = view == null
              ? b.foot
              : MatrixUtils.transformPoint(view, b.foot);
          return first.dy.compareTo(second.dy);
        });

    final shadow = Paint()
      ..color = const Color(0xFF251A13).withValues(alpha: .29 * opacity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.1);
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
      if (billboard != null) canvas.transform(billboard.storage);
      if (flip) canvas.scale(-1, 1);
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

  @override
  bool shouldRepaint(_MarchFormationPainter oldDelegate) =>
      camera != oldDelegate.camera ||
      atlas != oldDelegate.atlas ||
      route.from != oldDelegate.route.from ||
      route.to != oldDelegate.route.to ||
      march != oldDelegate.march ||
      frames != oldDelegate.frames ||
      (frames == null && now != oldDelegate.now);
}
