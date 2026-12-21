// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'vip_kit_design.dart';

class VipMascot extends StatelessWidget {
  const VipMascot(this.design, {super.key});

  final VipKitDesign design;

  @override
  Widget build(BuildContext context) {
    final custom = design.image;
    if (custom != null) return Image.memory(custom, fit: BoxFit.contain);
    return Image.asset(
      'assets/royal-vip/studio/${design.creature.asset}.webp',
      fit: BoxFit.contain,
      color: design.metal == VipMetal.fire || design.metal == VipMetal.emerald
          ? null
          : design.metal.metal,
      colorBlendMode: BlendMode.modulate,
    );
  }
}

class VipKitBadge extends StatelessWidget {
  const VipKitBadge(this.design, {super.key});

  final VipKitDesign design;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 73,
        height: 32,
        child: CustomPaint(
          painter: _Plaque(design.metal),
          child: Center(
            child: Text(
              'VIP ${design.level}',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: design.metal.metal,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                height: 1,
                shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
              ),
            ),
          ),
        ),
      );
}

class _Plaque extends CustomPainter {
  const _Plaque(this.metal);
  final VipMetal metal;

  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(0, s.height * .5)
      ..lineTo(s.width * .16, s.height * .12)
      ..lineTo(s.width * .84, s.height * .12)
      ..lineTo(s.width, s.height * .5)
      ..lineTo(s.width * .84, s.height * .88)
      ..lineTo(s.width * .5, s.height)
      ..lineTo(s.width * .16, s.height * .88)
      ..close();
    canvas.drawPath(path, Paint()..color = metal.shade);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(colors: metal.reflection)
            .createShader(Offset.zero & s)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant _Plaque oldDelegate) =>
      metal != oldDelegate.metal;
}

class VipKitFrame extends StatelessWidget {
  const VipKitFrame({
    super.key,
    required this.design,
    required this.motion,
    required this.avatar,
    this.mic = false,
  });

  final VipKitDesign design;
  final Animation<double> motion;
  final Widget avatar;
  final bool mic;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, box) {
              final side = box.maxWidth;
              final mascot = side * (mic ? .32 : .40) * design.size;
              return Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                        painter: _FramePainter(design, motion, mic)),
                  ),
                  SizedBox.square(
                    dimension: side * .48,
                    child: ClipOval(child: avatar),
                  ),
                  Positioned(
                    top: side * .15 - mascot * .27,
                    left: (side - mascot) / 2,
                    child: SizedBox.square(
                      dimension: mascot,
                      child: VipMascot(design),
                    ),
                  ),
                  Positioned(bottom: side * .055, child: VipKitBadge(design)),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _Sparks(design, motion)),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.design, this.motion, this.mic) : super(repaint: motion);

  final VipKitDesign design;
  final Animation<double> motion;
  final bool mic;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .29;
    final metal = design.metal;
    final phase = motion.value * math.pi * 2;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius * 1.43,
      Paint()
        ..shader = RadialGradient(
          colors: [
            metal.glow.withValues(alpha: .03),
            metal.glow.withValues(alpha: .55 + .22 * math.sin(phase)),
            metal.glow.withValues(alpha: 0),
          ],
          stops: const [.34, .71, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.43)),
    );

    final patternCount = 8 + (design.level ~/ 3) * 2;
    final angleStep = math.pi * 2 / patternCount;
    final outer = radius * (mic ? 1.43 : 1.53);
    final armPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: metal.reflection,
      ).createShader(Rect.fromCircle(center: center, radius: outer));
    for (var index = 0; index < patternCount; index++) {
      final angle = angleStep * index;
      final extent = outer * (index.isEven ? 1 : .79 + design.level * .006);
      Offset at(double radial, double offset) =>
          center + Offset.fromDirection(angle + offset, radial);
      final blade = Path()
        ..moveTo(at(radius * .86, -.22).dx, at(radius * .86, -.22).dy)
        ..quadraticBezierTo(
          at(extent * .85, -.34).dx,
          at(extent * .85, -.34).dy,
          at(extent, -.12).dx,
          at(extent, -.12).dy,
        )
        ..cubicTo(
          at(extent * .9, .13).dx,
          at(extent * .9, .13).dy,
          at(radius * 1.13, .24).dx,
          at(radius * 1.13, .24).dy,
          at(radius * .9, .28).dx,
          at(radius * .9, .28).dy,
        )
        ..close();
      canvas.drawPath(blade, armPaint);
      canvas.drawPath(
        blade,
        Paint()
          ..color = metal.metal.withValues(alpha: .61)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .7,
      );
      final jewel = at(radius * 1.15, -.1);
      canvas.drawCircle(jewel, radius * .042, Paint()..color = metal.glow);
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(
          colors: metal.reflection,
          transform: GradientRotation(phase),
        ).createShader(bounds)
        ..strokeWidth = radius * (mic ? .22 : .18)
        ..style = PaintingStyle.stroke,
    );
    for (final outline in [.84, .91, 1.10, 1.16]) {
      canvas.drawCircle(
        center,
        radius * outline,
        Paint()
          ..color = metal.metal.withValues(alpha: outline == 1.10 ? .9 : .46)
          ..strokeWidth = outline == 1.10 ? 1.8 : .8
          ..style = PaintingStyle.stroke,
      );
    }
    final runePaint = Paint()..color = metal.shade;
    for (var index = 0; index < patternCount * 3; index++) {
      final angle = index * angleStep / 3;
      final start = center + Offset.fromDirection(angle, radius * .952);
      final end = center + Offset.fromDirection(angle + .025, radius * 1.042);
      canvas.drawLine(start, end, runePaint..strokeWidth = 1);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter oldDelegate) =>
      design != oldDelegate.design || mic != oldDelegate.mic;
}

class _Sparks extends CustomPainter {
  _Sparks(this.design, this.motion) : super(repaint: motion);
  final VipKitDesign design;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final count = (36 * design.sparks).round();
    final brush = Paint();
    for (var index = 0; index < count; index++) {
      final age = (motion.value * (1 + index % 2) + index * .618) % 1;
      final angle = index * 2.39996 + age * .34;
      final position = center +
          Offset.fromDirection(angle, size.shortestSide * (.34 + .15 * age));
      final opacity = math.sin(age * math.pi) * .9;
      brush.color = design.metal.metal.withValues(alpha: opacity);
      final radius = .65 + index % 3 * .42;
      canvas.drawCircle(position, radius, brush);
      if (index % 5 == 0) {
        canvas.drawLine(
          position.translate(-3, 0),
          position.translate(3, 0),
          brush..strokeWidth = .6,
        );
        canvas.drawLine(
          position.translate(0, -3),
          position.translate(0, 3),
          brush,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Sparks oldDelegate) =>
      design != oldDelegate.design;
}

class VipKitStrip extends StatelessWidget {
  const VipKitStrip({
    super.key,
    required this.design,
    required this.motion,
    required this.title,
    this.entrance = false,
  });

  final VipKitDesign design;
  final Animation<double> motion;
  final String title;
  final bool entrance;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox(
          height: entrance ? 76 : 60,
          child: Stack(
            children: [
              Positioned.fill(
                child:
                    CustomPaint(painter: _StripPainter(design.metal, entrance)),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      Transform.scale(
                        scale: design.size * (entrance ? 1.15 : 1),
                        child: SizedBox.square(
                          dimension: entrance ? 59 : 44,
                          child: VipMascot(design),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFFFFF3E3),
                            fontSize: entrance ? 16 : 14,
                            fontWeight: FontWeight.w700,
                            shadows: const [Shadow(blurRadius: 8)],
                          ),
                        ),
                      ),
                      if (entrance) VipKitBadge(design),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _StripShimmer(design.metal, entrance, motion),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _StripPainter extends CustomPainter {
  const _StripPainter(this.metal, this.entrance);
  final VipMetal metal;
  final bool entrance;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 4.0;
    final bounds = (Offset.zero & size).deflate(inset);
    final shape = _stripShape(bounds, entrance);
    if (entrance) {
      canvas.drawPath(
        shape,
        Paint()
          ..color = metal.glow.withValues(alpha: .46)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [metal.shade, const Color(0xFF100D18), metal.shade],
        ).createShader(bounds),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(colors: metal.reflection).createShader(bounds)
        ..style = PaintingStyle.stroke
        ..strokeWidth = entrance ? 3 : 2,
    );
  }

  @override
  bool shouldRepaint(covariant _StripPainter oldDelegate) =>
      metal != oldDelegate.metal || entrance != oldDelegate.entrance;
}

Path _stripShape(Rect bounds, bool entrance) {
  final cut = entrance ? 20.0 : 13.0;
  return Path()
    ..moveTo(bounds.left, bounds.center.dy)
    ..lineTo(bounds.left + cut, bounds.top)
    ..lineTo(bounds.right - cut, bounds.top)
    ..lineTo(bounds.right, bounds.center.dy)
    ..lineTo(bounds.right - cut, bounds.bottom)
    ..lineTo(bounds.left + cut, bounds.bottom)
    ..close();
}

class _StripShimmer extends CustomPainter {
  _StripShimmer(this.metal, this.entrance, this.motion)
      : super(repaint: motion);
  final VipMetal metal;
  final bool entrance;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(4);
    final beam = size.width * (motion.value * 1.5 - .25);
    canvas.save();
    canvas.clipPath(_stripShape(bounds, entrance));
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            metal.metal.withValues(alpha: .36),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(beam - 36, 0, 72, size.height)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StripShimmer oldDelegate) =>
      metal != oldDelegate.metal || entrance != oldDelegate.entrance;
}
