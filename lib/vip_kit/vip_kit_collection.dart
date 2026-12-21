// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'vip_kit_design.dart';

enum VipKitCollection {
  gold('الذهبي الناري', VipMetal.fire, 18),
  ice('الثلجي', VipMetal.royal, 19);

  const VipKitCollection(this.label, this.metal, this.level);
  final String label;
  final VipMetal metal;
  final int level;

  static VipKitCollection? forLevel(int? level) => switch (level) {
        18 => gold,
        19 => ice,
        _ => null,
      };

  String asset(String part) => 'assets/royal-vip/studio/$name-$part.webp';
}

class VipCollectionArt extends StatelessWidget {
  const VipCollectionArt(this.collection, this.part, {super.key});
  final VipKitCollection collection;
  final String part;

  @override
  Widget build(BuildContext context) => Image.asset(
        collection.asset(part),
        fit: BoxFit.contain,
        gaplessPlayback: true,
      );
}

class VipCollectionWave extends StatelessWidget {
  const VipCollectionWave(this.collection, this.motion, {super.key});

  final VipKitCollection collection;
  final Animation<double> motion;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: motion,
              child: VipCollectionArt(collection, 'wave'),
              builder: (context, image) => Transform.rotate(
                angle: motion.value * math.pi * 2,
                child: Transform.scale(
                  scale: .82 + .09 * math.sin(motion.value * math.pi * 2),
                  child: image,
                ),
              ),
            ),
            CustomPaint(painter: _WavePainter(collection, motion)),
          ],
        ),
      );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.collection, this.motion) : super(repaint: motion);
  final VipKitCollection collection;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final tint = collection.metal.metal;
    final glow = collection.metal.glow;
    final phase = motion.value * math.pi * 2;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .39;
    for (var n = 0; n < 10; n++) {
      final t = (n / 10 + motion.value) % 1;
      final angle = n * 2.399 + t * .6;
      final p = center + Offset.fromDirection(angle, radius * (.73 + t * .57));
      canvas.drawCircle(
        p,
        size.shortestSide * .012,
        Paint()..color = glow.withValues(alpha: math.sin(t * math.pi) * .87),
      );
    }
    final line = Path();
    for (var i = 0; i <= 28; i++) {
      final x = i / 28;
      final y =
          math.sin(x * math.pi * 5 + phase * 2) * math.sin(x * math.pi) * .10;
      final point = Offset(
        size.width * (.16 + x * .68),
        size.height * (.5 + y),
      );
      if (i == 0) {
        line.moveTo(point.dx, point.dy);
      } else {
        line.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = glow.withValues(alpha: .78)
        ..strokeWidth = size.shortestSide * .056
        ..style = PaintingStyle.stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = tint
        ..strokeWidth = size.shortestSide * .014
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) =>
      collection != oldDelegate.collection || motion != oldDelegate.motion;
}

class VipCollectionLettering extends StatelessWidget {
  const VipCollectionLettering({
    super.key,
    required this.collection,
    required this.motion,
    required this.part,
    required this.title,
  });

  final VipKitCollection collection;
  final Animation<double> motion;
  final String part;
  final String title;

  @override
  Widget build(BuildContext context) {
    final horizontal = part == 'entry' || part == 'bubble';
    final ratio = switch (part) {
      'entry' => 4.5,
      'bubble' => 4.2,
      'name' => 1.24,
      _ => 1.1,
    };
    return AspectRatio(
      aspectRatio: ratio,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          VipCollectionArt(collection, part),
          if (horizontal)
            IgnorePointer(
              child: CustomPaint(painter: _LetteringSparks(collection, motion)),
            ),
          if (title.isNotEmpty)
            FractionallySizedBox(
              widthFactor: .65,
              heightFactor: horizontal ? .43 : .36,
              child: Center(
                child: AnimatedBuilder(
                  animation: motion,
                  builder: (context, _) {
                    final metal = collection.metal;
                    final phase = math.sin(motion.value * math.pi * 2);
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: horizontal ? 21 : 30,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(
                              color: metal.glow,
                              blurRadius: 3 + 5 * (.5 + .5 * phase),
                            ),
                            const Shadow(
                              color: Colors.black,
                              blurRadius: 3,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ).copyWith(
                          color: Color.lerp(
                            metal.metal,
                            const Color(0xFFFFF7EA),
                            .32 + .18 * phase,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LetteringSparks extends CustomPainter {
  _LetteringSparks(this.collection, this.motion) : super(repaint: motion);
  final VipKitCollection collection;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final glow = collection.metal.glow;
    final bright = collection.metal.metal;
    for (var i = 0; i < 14; i++) {
      final age = (motion.value * (1 + i % 2) + i * .618) % 1;
      final x = (i * .381 + age * .088) % 1;
      final y = (i.isEven ? .27 : .79) - age * (i.isEven ? .22 : .12);
      final alpha = math.sin(age * math.pi);
      final point = Offset(size.width * (.06 + .88 * x), size.height * y);
      final spark = Paint()..color = bright.withValues(alpha: .82 * alpha);
      canvas.drawCircle(point, .6 + alpha * 1.15, spark);
      if (i % 4 == 0) {
        canvas.drawLine(
          point.translate(0, 3),
          point.translate(-1, -3),
          Paint()
            ..color = glow.withValues(alpha: .8 * alpha)
            ..strokeWidth = 1.2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LetteringSparks oldDelegate) =>
      collection != oldDelegate.collection || motion != oldDelegate.motion;
}

class VipCinematicFrame extends StatelessWidget {
  const VipCinematicFrame({
    super.key,
    required this.collection,
    required this.child,
  });
  final VipKitCollection collection;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AspectRatio(
          aspectRatio: .555,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, size) => Padding(
                    padding: EdgeInsets.fromLTRB(
                      size.maxWidth * .103,
                      size.maxHeight * .108,
                      size.maxWidth * .103,
                      size.maxHeight * .109,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: child,
                    ),
                  ),
                ),
              ),
              IgnorePointer(child: VipCollectionArt(collection, 'card')),
            ],
          ),
        ),
      );
}
