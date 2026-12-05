import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class TribeSiegeFire extends StatefulWidget {
  const TribeSiegeFire({
    super.key,
    required this.anchors,
    required this.age,
    required this.size,
  });

  final List<Offset> anchors;
  final double age;
  final double size;

  @override
  State<TribeSiegeFire> createState() => _TribeSiegeFireState();
}

class _TribeSiegeFireState extends State<TribeSiegeFire>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _FirePainter(widget.anchors, widget.age, widget.size, _motion),
    ),
  );
}

class _FirePainter extends CustomPainter {
  _FirePainter(this.anchors, this.age, this.flameSize, this.motion)
    : super(repaint: motion);

  final List<Offset> anchors;
  final double age;
  final double flameSize;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final t = motion.value * 12;
    final intensity = (age * 2).clamp(0.0, 1.0);
    if (intensity <= 0) return;
    for (var i = 0; i < anchors.length; i++) {
      final base = Offset(
        anchors[i].dx * size.width,
        anchors[i].dy * size.height,
      );
      final scale = flameSize * (i == 0 ? 1 : .72);
      final glow = Rect.fromCircle(center: base, radius: scale * 1.35);
      canvas.drawOval(
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFF731F).withValues(alpha: .44 * intensity),
              const Color(0x00FF731F),
            ],
          ).createShader(glow),
      );
      for (var cloud = 0; cloud < 10; cloud++) {
        final lift = (t / 4 + cloud * .13 + i * .23) % 1;
        final x =
            base.dx - scale * lift * .62 + math.sin(cloud * 3.2) * scale * .42;
        final y = base.dy - scale * (.57 + lift * 1.8);
        final plume = Rect.fromCenter(
          center: Offset(x, y),
          width: scale * (.35 + lift * 1.35),
          height: scale * (.58 + lift * .88),
        );
        canvas.drawOval(
          plume,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(
                  0xFF302925,
                ).withValues(alpha: math.sin(lift * math.pi) * .36 * intensity),
                const Color(0x00302925),
              ],
            ).createShader(plume),
        );
      }
      for (var tongue = 0; tongue < 6; tongue++) {
        final phase = t * math.pi * (4 + tongue % 2) + tongue * 2.1 + i;
        final width = scale * (.17 + (tongue % 3) * .045);
        final height =
            scale * (.50 + .22 * math.sin(phase) + (tongue == 3 ? .35 : 0));
        final x = base.dx + (tongue - 2.5) * scale * .13;
        final y = base.dy;
        final bend = math.sin(phase * 2) * width;
        final flame = Path()
          ..moveTo(x - width, y)
          ..cubicTo(
            x - width * 1.3,
            y - height * .5,
            x + bend,
            y - height * .65,
            x + bend,
            y - height,
          )
          ..cubicTo(
            x + bend + width * .7,
            y - height * .54,
            x + width * 1.45,
            y - height * .27,
            x + width,
            y,
          )
          ..quadraticBezierTo(x, y + width * .24, x - width, y)
          ..close();
        final bounds = flame.getBounds();
        canvas.drawPath(
          flame,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                const Color(0xFFFFF4B2).withValues(alpha: .94 * intensity),
                const Color(0xFFFFAA31).withValues(alpha: .87 * intensity),
                const Color(0x00FA4815),
              ],
              stops: const [0, .41, 1],
            ).createShader(bounds)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .65),
        );
      }
      for (var spark = 0; spark < 17; spark++) {
        final lift = (t * .5 + spark * .17 + i * .13) % 1;
        final x = base.dx + math.sin(spark * 4.3) * scale * (.12 + lift);
        final y = base.dy - scale * (.3 + lift * (1 + spark % 4 * .16));
        canvas.drawCircle(
          Offset(x, y),
          scale * (spark % 4 == 0 ? .023 : .012),
          Paint()
            ..color = const Color(0xFFFFBC65)
                .withValues(alpha: (1 - lift) * intensity),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FirePainter oldDelegate) =>
      oldDelegate.age != age ||
      oldDelegate.flameSize != flameSize ||
      oldDelegate.anchors != anchors;
}
