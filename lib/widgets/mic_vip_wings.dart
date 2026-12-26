import 'dart:math' as math;
import 'package:flutter/material.dart';

const micRankColors = [0xff589d98,0xff599992,0xff579b94,0xff21ba62,
    0xff24c368,0xff00f67c,0xff12f960,0xff77e8a5,0xff428dff,0xff418aff,
    0xff98caff,0xffdfacff,0xffffd253,0xffffbc52,0xffff3838,0xffff5159,
    0xffff83bd,0xffdc74ff,0xffff6223];

class MicVipWings extends StatefulWidget {
  const MicVipWings({super.key, required this.level, required this.diameter});
  final int level;
  final double diameter;

  @override
  State<MicVipWings> createState() => _MicVipWingsState();
}

class _MicVipWingsState extends State<MicVipWings>
    with SingleTickerProviderStateMixin {
  late final beat = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 2800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      beat.reset();
    } else if (!beat.isAnimating) {
      beat.repeat();
    }
  }

  @override
  void dispose() {
    beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Color(micRankColors[widget.level - 1]);
    final span = widget.diameter * 1.58;
    return IgnorePointer(child: OverflowBox(
      minWidth: span, maxWidth: span, minHeight: span, maxHeight: span,
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: _Metal(color, beat))),
        RepaintBoundary(child: CustomPaint(painter: _Metal(color, null))),
      ]),
    ));
  }
}

// Portrait diameter = 100 units. The stationary bezel and gems have no ticker.
class _Metal extends CustomPainter {
  _Metal(this.color, this.beat) : super(repaint: beat);
  final Color color;
  final Animation<double>? beat;

  @override
  void paint(Canvas c, Size size) {
    final u = size.width / 158;
    c.translate(size.width / 2, size.height / 2);
    c.scale(u);
    final shade = Color.lerp(color, Colors.black, .72)!;
    final light = Color.lerp(color, Colors.white, .75)!;
    final face = Paint();
    final edge = Paint()..style = PaintingStyle.stroke..strokeWidth = .58
      ..color = light..strokeJoin = StrokeJoin.round;
    final metal = LinearGradient(begin: Alignment.topLeft,
      end: Alignment.bottomRight, colors: [shade, color, light, color, shade, light],
      stops: const [0, .19, .35, .49, .8, 1]);
    void jewel(Path p) {
      face.shader = metal.createShader(p.getBounds());
      c.drawPath(p, face);
      c.drawPath(p, edge);
    }
    if (beat == null) {
      final ring = Paint()..style = PaintingStyle.stroke
        ..shader = SweepGradient(colors: [shade, light, color, shade, light,
          color, light, shade]).createShader(const Rect.fromLTWH(-52,-52,104,104));
      for (final r in [49.0, 51.0]) {
        ring.strokeWidth = r == 49 ? 2.6 : 1.3;
        c.drawCircle(Offset.zero, r, ring);
      }
      for (final sign in [1.0, -1.0]) {
        c.save();
        c.scale(1, sign);
        if (sign > 0) {
          jewel(Path()..moveTo(-19,-47)..quadraticBezierTo(-10,-51,-13,-59)
            ..lineTo(0,-52)..lineTo(13,-59)..quadraticBezierTo(10,-51,19,-47)
            ..quadraticBezierTo(0,-54,-19,-47)..close());
        }
        final tip = sign > 0 ? -68.0 : -61.0;
        jewel(Path()..moveTo(0,tip)..quadraticBezierTo(12,-54,0,-47)
          ..quadraticBezierTo(-12,-54,0,tip)..close());
        c.drawCircle(const Offset(0,-55), 2.7, Paint()..color = color);
        c.drawCircle(const Offset(-1,-56), .95, Paint()..color = Colors.white);
        c.restore();
      }
      return;
    }
    c.clipPath(Path()..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTWH(-79,-79,158,158))
      ..addOval(const Rect.fromLTWH(-51,-51,102,102)));
    final t = (1 - math.cos(beat!.value * 2 * math.pi)) / 2;
    final glow = Paint()..color = color.withAlpha((90 + 95*t).round())
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.1 + 2.9*t);
    final vein = Paint()..style = PaintingStyle.stroke..strokeWidth = .68
      ..color = Color.lerp(color, Colors.white, .45 + .5*t)!;
    for (final side in [1.0,-1.0]) {
      c.save();
      c.scale(side,1);
      // Feather roots stay on the ring. Tips lift and fan out independently.
      final feathers = <Path>[];
      final veins = <Path>[];
      final halo = Path();
      for (var i=0; i<9; i++) {
        final a = (-36 + i*11) * math.pi / 180;
        final x = 51*math.cos(a), y = 51*math.sin(a);
        final lift = (9-i)/9;
        final tx = 72.5*math.cos(a-.11);
        final ty = 62*math.sin(a) - 17 - t*(2+6*lift);
        final p = Path()..moveTo(x,y)
          ..cubicTo(x+3,y-13,tx-4,ty+13,tx,ty)
          ..cubicTo(tx+4,ty+14,x+12,y+9,x,y)..close();
        halo.addPath(p, Offset.zero);
        feathers.add(p);
        veins.add(Path()..moveTo(x,y)..quadraticBezierTo(tx-1,ty+14,tx,ty));
      }
      c.drawPath(halo, glow);
      for (var i=0; i<feathers.length; i++) {
        jewel(feathers[i]);
        c.drawPath(veins[i], vein);
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Metal oldDelegate) =>
      oldDelegate.color != color || oldDelegate.beat != beat;
}
