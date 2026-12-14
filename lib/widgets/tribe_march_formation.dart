// ignore_for_file: deprecated_member_use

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
    required this.frames,
    required this.transform,
    required this.viewport,
  });

  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;
  final TribeWorldTerrain terrain;
  final ValueListenable<DateTime> frames;
  final TransformationController transform;
  final Size viewport;

  static ({List<ArmyUnit> rows, int columns}) layoutFor(
    Map<String, int> units,
  ) {
    final ranks = [
      for (final unit in const [
        ArmyUnit.cavalry,
        ArmyUnit.infantry,
        ArmyUnit.archers,
        ArmyUnit.catapults,
      ])
        if (ArmyUnit.values.any(
          (entry) =>
              entry.formationType == unit && (units[entry.name] ?? 0) > 0,
        ))
          unit,
    ];
    // The roster chooses the ranks; troop counts never multiply the sprites.
    return switch (ranks.length) {
      0 => (rows: const [], columns: 0),
      1 => (rows: [ranks.first, ranks.first], columns: 2),
      2 => (rows: [ranks.first, ranks.first, ranks.last], columns: 3),
      _ => (rows: ranks, columns: 3),
    };
  }

  @override
  State<TribeMarchFormation> createState() => _TribeMarchFormationState();
}

class _TribeMarchFormationState extends State<TribeMarchFormation> {
  static const _atlas = AssetImage('assets/tribes/world-march-directions.webp');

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
  }

  void _onImage(ImageInfo image, bool synchronousCall) {
    final previous = _image;
    setState(() => _image = image);
    // The previous painter can still hold this image until the frame ends.
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atlas = _image?.image;
    if (atlas == null) {
      if (widget.march.isAttack) return const SizedBox.shrink();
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
          frames: MediaQuery.disableAnimationsOf(context)
              ? null
              : widget.frames,
          transform: widget.transform,
          viewport: widget.viewport,
        ),
      ),
    );
  }
}

enum _Sprite {
  archer(0, 24, 30, 1.05),
  horse(24, 24, 39, .94),
  catapult(48, 16, 38, .82),
  infantry(64, 24, 30, 1.01);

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
    required this.transform,
    required this.viewport,
  }) : _troops = _formation(march),
       super(repaint: Listenable.merge([frames, transform]));

  final ui.Image atlas;
  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;
  final ValueListenable<DateTime>? frames;
  final TribeWorldTerrain terrain;
  final TransformationController transform;
  final Size viewport;
  final List<_Troop> _troops;

  // The atlas contains equally sized cells with a shared ground anchor.
  static const _cell = 144.0;
  static const _columns = 8;

  static List<_Troop> _formation(TribeMarch march) {
    if (!march.isAttack) return const [_Troop(_Sprite.horse, 0, 0, 0)];

    final layout = TribeMarchFormation.layoutFor(march.units);
    final columns = layout.columns;
    final rows = [
      for (final unit in layout.rows)
        switch (unit) {
          ArmyUnit.cavalry => _Sprite.horse,
          ArmyUnit.infantry => _Sprite.infantry,
          ArmyUnit.archers => _Sprite.archer,
          _ => _Sprite.catapult,
        },
    ];
    return [
      for (var row = 0; row < rows.length; row++)
        for (var column = 0; column < columns; column++)
          _Troop(
            rows[row],
            ((rows.length - 1) / 2 - row) * 22,
            (column - (columns - 1) / 2) * 22,
            row * .19 + column * .29,
            standard:
                row == 0 &&
                column == columns ~/ 2 &&
                (rows.first == _Sprite.horse || rows.first == _Sprite.infantry),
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
    final center = route.pointAt(progress);
    final visible = Rect.fromPoints(
      transform.toScene(Offset.zero),
      transform.toScene(viewport.bottomRight(Offset.zero)),
    );
    if (!visible.inflate(100).contains(center)) return;
    final edge = math.min(progress, 1 - progress) * distance;
    // Compress the convoy at the gates without sending units beyond the route.
    final spread = math.min(1.0, edge / 45);
    final opacity = math.min(1.0, edge / 9);
    final phaseTime = frames == null ? 0.0 : elapsed;
    final positions = [
      for (final troop in _troops)
        _position(troop, center, direction, progress, spread, distance),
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
        final height = -sprite.size - 6;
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
    Offset center,
    Offset direction,
    double progress,
    double spread,
    double distance,
  ) {
    final lateral = troop.across * spread;
    final forward = troop.along * spread + lateral * .34;
    final cross = Offset(-direction.dy, direction.dx) * (lateral * .78);
    final projected = center + direction * forward + cross;
    final middle = Offset.lerp(center, projected, .5)!;
    if (terrain.canMarch(projected) && terrain.canMarch(middle)) {
      return (troop: troop, foot: projected, heading: direction);
    }
    final along = (progress + forward / distance).clamp(0.0, 1.0);
    return (
      troop: troop,
      foot: route.pointAt(along),
      heading: route.directionAt(along),
    );
  }

  @override
  bool shouldRepaint(_MarchFormationPainter oldDelegate) =>
      terrain.size != oldDelegate.terrain.size ||
      atlas != oldDelegate.atlas ||
      route != oldDelegate.route ||
      march != oldDelegate.march ||
      frames != oldDelegate.frames ||
      transform != oldDelegate.transform ||
      viewport != oldDelegate.viewport ||
      (frames == null && now != oldDelegate.now);
}
