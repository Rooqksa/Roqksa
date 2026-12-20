// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../games/room_eight_ball.dart';

class RoomEightBallBoard extends StatelessWidget {
  const RoomEightBallBoard({
    super.key,
    required this.game,
    required this.aim,
    required this.repaint,
    this.onAim,
  });

  final RoomEightBall game;
  final Offset aim;
  final Listenable repaint;
  final ValueChanged<Offset>? onAim;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: RoomEightBall.width / RoomEightBall.height,
    child: LayoutBuilder(
      builder: (context, bounds) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: onAim == null
            ? null
            : (event) {
                final point =
                    event.localPosition *
                    (RoomEightBall.width / bounds.maxWidth);
                final direction =
                    point - Offset(game.cue.position.x, game.cue.position.y);
                if (direction.distance >= 3)
                  onAim!(direction / direction.distance);
              },
        child: CustomPaint(
          painter: _PoolPainter(game, onAim == null ? null : aim, repaint),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _PoolPainter extends CustomPainter {
  _PoolPainter(this.game, this.aim, Listenable repaint)
    : super(repaint: repaint);

  final RoomEightBall game;
  final Offset? aim;
  static const colors = [
    Color(0xFFFFF6D3),
    Color(0xFFF0BC3B),
    Color(0xFF4A7BC4),
    Color(0xFFC84745),
    Color(0xFF8F5BA9),
    Color(0xFFE67C41),
    Color(0xFF59A27F),
    Color(0xFF843940),
    Color(0xFF161F26),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / RoomEightBall.width,
      size.height / RoomEightBall.height,
    );
    const table = Rect.fromLTWH(
      0,
      0,
      RoomEightBall.width,
      RoomEightBall.height,
    );
    final paint = Paint();
    canvas.drawRRect(
      RRect.fromRectAndRadius(table, const Radius.circular(25)),
      paint..color = const Color(0xFF51311F),
    );
    final felt = table.deflate(15);
    paint.shader = const RadialGradient(
      colors: [Color(0xFF328E72), Color(0xFF175449)],
    ).createShader(felt);
    canvas.drawRRect(
      RRect.fromRectAndRadius(felt, const Radius.circular(14)),
      paint,
    );
    paint.shader = null;
    for (final hole in RoomEightBall.pockets) {
      final center = Offset(hole.x, hole.y);
      canvas.drawCircle(center, 20, paint..color = const Color(0xFF192523));
      canvas.drawCircle(center, 16, paint..color = const Color(0xFF080F13));
    }
    if (aim case final direction?) {
      final cue = Offset(game.cue.position.x, game.cue.position.y);
      canvas.save();
      canvas.clipRect(felt);
      for (var distance = 15.0; distance < 115; distance += 9) {
        canvas.drawLine(
          cue + direction * distance,
          cue + direction * (distance + 4),
          paint
            ..color = const Color(0xD9FFF6D3)
            ..strokeWidth = 2,
        );
      }
      canvas.restore();
    }
    for (final ball in game.balls) {
      if (ball.pocketed) continue;
      final point = Offset(ball.position.x, ball.position.y);
      final striped = ball.number >= 9;
      final color = colors[striped ? ball.number - 8 : ball.number];
      canvas.drawCircle(
        point + const Offset(1, 2),
        10.5,
        paint..color = Colors.black38,
      );
      canvas.drawCircle(
        point,
        RoomEightBall.radius,
        paint..color = striped ? colors[0] : color,
      );
      if (striped) {
        canvas.save();
        canvas.clipPath(
          Path()..addOval(
            Rect.fromCircle(center: point, radius: RoomEightBall.radius),
          ),
        );
        canvas.drawRect(
          Rect.fromCenter(center: point, width: 20, height: 8),
          paint..color = color,
        );
        canvas.restore();
      }
      if (ball.number != 0) {
        canvas.drawCircle(point, 4.7, paint..color = colors[0]);
        final label = TextPainter(
          text: TextSpan(
            text: '${ball.number}',
            style: const TextStyle(
              color: Color(0xFF182423),
              fontSize: 6.8,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, point - Offset(label.width / 2, label.height / 2));
        label.dispose();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PoolPainter oldDelegate) =>
      oldDelegate.game != game || oldDelegate.aim != aim;
}
