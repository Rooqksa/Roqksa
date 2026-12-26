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
    final counts = <ArmyUnit, int>{};
    var total = 0;
    for (final unit in ArmyUnit.values) {
      final count = units[unit.name] ?? 0;
      if (count <= 0) continue;
      final type = unit.formationType;
      counts[type] = (counts[type] ?? 0) + count;
      total += count;
    }
    final rows = <ArmyUnit>[];
    for (final type in const [
      ArmyUnit.infantry,
      ArmyUnit.archers,
      ArmyUnit.cavalry,
      ArmyUnit.catapults,
    ]) {
      final count = counts[type] ?? 0;
      if (count > 0) rows.add(type);
      if (count >= 20000) rows.add(type);
    }
    final columns = total >= 50000 ? 5 : total >= 10000 ? 3 : 2;
    return (rows: rows, columns: rows.isEmpty ? 0 : columns);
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
    _resolveAtlas();
  }

  @override
  void didUpdateWidget(TribeMarchFormation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.march.isAttack != widget.march.isAttack) {
      _image?.dispose();
      _image = null;
      _resolveAtlas();
    }
  }

  void _resolveAtlas() {
    final asset = widget.march.isAttack
        ? const AssetImage('assets/tribes/kingdom-ranks.webp')
        : _atlas;
    final stream = asset.resolve(createLocalImageConfiguration(context));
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
    this.phase,
  );

  final _Sprite sprite;
  final double along;
  final double across;
  final double phase;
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
            ((rows.length - 1) / 2 - row) * 18,
            (column - (columns - 1) / 2) * 18,
            row * .19 + column * .29,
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
    final spread = math.min(1.0, edge / math.max(45.0, _troops.first.along));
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
          width: march.isAttack ? 12 : item.troop.sprite.size * .6,
          height: march.isAttack ? 4 : item.troop.sprite.size * .16,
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
    for (final item in positions) {
      final troop = item.troop;
      final sprite = troop.sprite;
      final phase = (phaseTime * sprite.cyclesPerSecond + troop.phase) % 1;
      final heading = item.heading;
      if (march.isAttack) {
        final cell = atlas.width / 2;
        final index = switch (sprite) {
          _Sprite.infantry => 0,
          _Sprite.archer => 1,
          _Sprite.horse => 2,
          _Sprite.catapult => 3,
        };
        final source = Rect.fromLTWH(
          (index % 2) * cell, (index ~/ 2) * cell, cell, cell,
        );
        final stride = sprite == _Sprite.catapult ? 0.0 : .8;
        final step = math.sin(phase * math.pi * 2) * stride;
        canvas.save();
        canvas.translate(item.foot.dx, item.foot.dy - step.abs());
        if (heading.dx < 0) canvas.scale(-1, 1);
        canvas.rotate(step * .055);
        canvas.drawImageRect(
          atlas, source, Rect.fromLTWH(index == 0 ? -11 : -10, -19, 20, 20), paint,
        );
        canvas.restore();
        continue;
      }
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
    final forward = troop.along * spread;
    final cross = Offset(-direction.dy, direction.dx) * lateral;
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
