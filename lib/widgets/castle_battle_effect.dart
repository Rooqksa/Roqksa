// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

class CastleBattleEffect extends StatelessWidget {
  const CastleBattleEffect({
    super.key,
    required this.frames,
    required this.startedAt,
    this.attackDirection,
    this.defensiveFire = false,
  });

  static const width = 240.0;
  static const height = 215.0;
  static const anchor = Offset(width / 2, 170);

  final ValueNotifier<DateTime> frames;
  final DateTime startedAt;
  final Offset? attackDirection;
  final bool defensiveFire;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(width, height),
        painter: _BattlePainter(
          frames: frames,
          startedAt: startedAt,
          direction: attackDirection,
          defensiveFire: defensiveFire,
          reducedMotion: reducedMotion,
        ),
      ),
    );
  }
}

class _BattlePainter extends CustomPainter {
  _BattlePainter({
    required this.frames,
    required this.startedAt,
    required this.direction,
    required this.defensiveFire,
    required this.reducedMotion,
  }) : super(repaint: reducedMotion ? null : frames);

  final ValueNotifier<DateTime> frames;
  final DateTime startedAt;
  final Offset? direction;
  final bool defensiveFire;
  final bool reducedMotion;

  static const _anchor = CastleBattleEffect.anchor;
  static const _walls = [
    Offset(-30, -30),
    Offset(-18, -52),
    Offset(15, -25),
    Offset(33, -40),
  ];
  static const _towers = [Offset(-26, -63), Offset(28, -60)];

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed = frames.value.difference(startedAt).inMilliseconds / 1000;
    if (elapsed < 0) return;
    if (direction case final Offset heading) {
      if (reducedMotion) {
        canvas.drawCircle(
          _anchor + const Offset(0, -38),
          8,
          Paint()..color = const Color(0x88E18C49),
        );
      } else {
        _volley(canvas, elapsed, heading);
      }
    } else {
      _burn(canvas, reducedMotion ? 4 : elapsed);
    }
  }

  void _volley(Canvas canvas, double time, Offset heading) {
    final side = Offset(-heading.dy, heading.dx);
    final launch = _anchor - heading * 86 + const Offset(0, -12);
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final counter = i >= 6;
      if (counter && !defensiveFire) continue;
      final wall = _anchor + _walls[i % _walls.length];
      final lane = side * ((i % 3 - 1) * 9);
      final begins = counter ? .66 + (i - 6) * 1.1 : .2 + i * .57;
      final elapsed = time - begins;
      if (elapsed < 0) continue;
      final from = counter ? _anchor + _towers[i % 2] : launch + lane;
      final to = counter ? launch + lane : wall;
      const flight = .56;
      if (elapsed < flight) {
        final u = elapsed / flight;
        final head = _arc(from, to, u);
        final tail = _arc(from, to, math.max(0.0, u - .22));
        paint
          ..color = const Color(0x88FE641F)
          ..strokeWidth = 4;
        canvas.drawLine(tail, head, paint);
        paint
          ..color = const Color(0xFFFFD988)
          ..strokeWidth = 1.5;
        canvas.drawLine(Offset.lerp(tail, head, .53)!, head, paint);
        canvas.drawCircle(head, 2.2, paint);
      } else if (elapsed < flight + .84) {
        _burst(canvas, to, (elapsed - flight) / .84, paint);
      }
    }
  }

  Offset _arc(Offset from, Offset to, double fraction) =>
      Offset.lerp(from, to, fraction)! -
      Offset(0, 34 * fraction * (1 - fraction));

  void _burst(Canvas canvas, Offset center, double age, Paint paint) {
    final fade = 1 - age;
    if (age < .32) {
      paint.color = Color.lerp(
        const Color(0xFFFFE9B4),
        const Color(0x00FF6015),
        age / .32,
      )!;
      canvas.drawCircle(center, 3 + age * 17, paint);
    }
    for (var i = 0; i < 7; i++) {
      final angle = i * math.pi * 2 / 7;
      final offset = Offset(math.cos(angle), math.sin(angle) * .65);
      paint.color = const Color(0xFF6A5852).withValues(alpha: .47 * fade);
      canvas.drawCircle(
        center + offset * (3 + age * 13) - Offset(1, age * 9),
        2.2 + age * 3,
        paint,
      );
      paint.color = const Color(0xFFFFAF48).withValues(alpha: fade);
      canvas.drawCircle(center + offset * (4 + age * 17), fade * 1.45, paint);
    }
  }

  void _burn(Canvas canvas, double time) {
    final paint = Paint();
    for (var i = 0; i < _walls.length; i++) {
      final point = _anchor + _walls[i];
      for (var j = 0; j < 8; j++) {
        final age = (time + i * .31 + j * .37) % 3;
        if (age > time) continue;
        final fade = math.min(1.0, age * 2) * (1 - age / 3);
        final center = point +
            Offset(age * 10 + math.sin(j * 2.2) * age * 2, -12 - age * 23);
        final radius = 4 + age * 4.5;
        paint.shader = RadialGradient(
          colors: [
            const Color(0xFF262326).withValues(alpha: .62 * fade),
            const Color(0x00262326),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
        canvas.drawCircle(center, radius, paint);
      }
      paint.shader = null;
      for (var j = 0; j < 4; j++) {
        final x = point.dx + (j - 1.5) * 4.3;
        final phase = math.sin(time * (10 + j) + i * 2 + j * 3);
        final length = (13 + phase * 4 + j % 2 * 5) * math.min(1.0, .4 + time * 2);
        final y = point.dy;
        paint.color = const Color(0xEAF45C1C);
        canvas.drawPath(
          Path()
            ..moveTo(x - 3.4, y)
            ..quadraticBezierTo(x - 6, y - length * .52, x + phase * 2, y - length)
            ..quadraticBezierTo(x + 5, y - length * .25, x + 3.4, y)
            ..close(),
          paint,
        );
        paint.color = const Color(0xF8FFBF52);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x, y - length * .25),
            width: 3.8,
            height: length * .55,
          ),
          paint,
        );
        final spark = (time * 1.25 + j * .28 + i * .12) % 1;
        paint.color = const Color(0xFFFFCB62).withValues(alpha: 1 - spark);
        canvas.drawCircle(point + Offset(j * 2 + spark * 16, -spark * 45), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_BattlePainter old) =>
      frames != old.frames ||
      startedAt != old.startedAt ||
      direction != old.direction ||
      defensiveFire != old.defensiveFire ||
      reducedMotion != old.reducedMotion;
}
