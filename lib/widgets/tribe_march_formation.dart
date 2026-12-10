import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../services/tribe_world_service.dart';
import 'tribe_march_path.dart';

class TribeMarchFormation extends StatelessWidget {
  const TribeMarchFormation({
    super.key,
    required this.route,
    required this.march,
    required this.now,
  });

  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _MarchFormationPainter(
      route: route,
      march: march,
      now: now,
      animate: !MediaQuery.disableAnimationsOf(context),
    ),
  );
}

class _MarchFormationPainter extends CustomPainter {
  const _MarchFormationPainter({
    required this.route,
    required this.march,
    required this.now,
    required this.animate,
  });

  final TribeMarchPath route;
  final TribeMarch march;
  final DateTime now;
  final bool animate;

  @override
  void paint(Canvas canvas, Size size) {
    final roles = <String>[
      if (!march.isAttack) 'scout',
      if (march.isAttack)
        for (final role in ['cavalry', 'infantry', 'archers', 'catapults'])
          for (var i = 0; i < (march.units[role] ?? 0).clamp(0, 3); i++)
            role,
    ];
    final elapsed = now.difference(march.sentAt).inMilliseconds;
    final progress = march.progressAt(now);
    final fill = Paint();

    for (final (index, role) in roles.indexed) {
      final back = (index ~/ 3) * 22;
      final position = (progress - back / math.max(1.0, route.distance)).clamp(0.0, 1.0);
      final direction = route.directionAt(position);
      final lane = (index % 3 - 1) * 17.0;
      final at = route.pointAt(position) + Offset(-direction.dy, direction.dx) * lane;
      final step = animate && ((elapsed ~/ 150 + index) % 2 == 0) ? 3.0 : -3.0;
      final color = switch (role) {
        'cavalry' => const Color(0xFFC35F42),
        'archers' => const Color(0xFF71BA85),
        'catapults' => const Color(0xFFDCA354),
        'scout' => const Color(0xFF75CDBD),
        _ => const Color(0xFF7FA6EC),
      };

      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(direction.dx < 0 ? -1 : 1, 1);
      canvas.drawOval(
        const Rect.fromLTWH(-10, -2, 20, 6),
        fill..color = const Color(0x660F1114),
      );
      if (role == 'cavalry' || role == 'scout') {
        canvas.drawOval(
          const Rect.fromLTWH(-11, -14, 23, 10),
          fill..color = const Color(0xFF724C41),
        );
        canvas.drawCircle(const Offset(10, -14), 4, fill);
      }
      if (role == 'catapults') {
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-10, -13, 20, 8), const Radius.circular(2)),
          fill..color = color,
        );
        fill.color = const Color(0xFF30221D);
        canvas.drawCircle(const Offset(-6, -4), 4, fill);
        canvas.drawCircle(const Offset(6, -4), 4, fill);
      } else {
        final mounted = role == 'cavalry' || role == 'scout';
        final lift = mounted ? 8.0 : 0.0;
        fill
          ..color = const Color(0xFF242331)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-2, -9), Offset(-3 + step, 0), fill);
        canvas.drawLine(const Offset(2, -9), Offset(3 - step, 0), fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(-5, -17 - lift, 10, 10), const Radius.circular(3)),
          fill..color = color,
        );
        canvas.drawCircle(Offset(0, -19 - lift), 4, fill..color = const Color(0xFFF6DBAB));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MarchFormationPainter oldDelegate) =>
      now != oldDelegate.now || march != oldDelegate.march ||
      route.from != oldDelegate.route.from || route.to != oldDelegate.route.to ||
      animate != oldDelegate.animate;
}
