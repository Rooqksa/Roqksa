// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const micWaveDiameter = 90.0;
const micFrameDiameter = micWaveDiameter * .84;
const micPortraitDiameter = micWaveDiameter * .62;

const micSeatStyles = [
  (name: 'نيون أزرق', colors: [Color(0xFF20CFFF), Color(0xFF3769FF)]),
  (name: 'نيون أحمر', colors: [Color(0xFFFF6654), Color(0xFFDF234D)]),
  (name: 'نيون بنفسجي', colors: [Color(0xFFE779FF), Color(0xFF7953FF)]),
  (name: 'عرش ذهبي', colors: [Color(0xFFFFE092), Color(0xFFAC6F20)]),
  (name: 'عرش بلوري', colors: [Color(0xFFB2F0FF), Color(0xFF4964CE)]),
  (name: 'عرش ياقوتي', colors: [Color(0xFFFFA4BC), Color(0xFFAB1644)]),
];

class MicSeatStyle extends StatelessWidget {
  const MicSeatStyle({
    super.key,
    required this.design,
    required this.child,
    this.rgb,
  });

  final int design;
  final int? rgb;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = design == 7 && rgb != null
        ? [Color(0xFF000000 | rgb!), Color(0xFF000000 | rgb!)]
        : micSeatStyles[design - 1].colors;
    final throne = design >= 4 && design <= 6;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest.shortestSide;
        final portraitSize = size * micPortraitDiameter / micFrameDiameter;
        return Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.square(dimension: portraitSize, child: child),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _MicFramePainter(
                    colors: colors,
                    portraitDiameter: portraitSize,
                  ),
                ),
              ),
            ),
            if (throne)
              Positioned(
                top: 0,
                child: Icon(
                  Icons.workspace_premium_rounded,
                  size: size * .25,
                  color: colors.first,
                  shadows: const [Shadow(color: Colors.black87, blurRadius: 5)],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MicFramePainter extends CustomPainter {
  const _MicFramePainter({
    required this.colors,
    required this.portraitDiameter,
  });

  final List<Color> colors;
  final double portraitDiameter;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final center = bounds.center;
    final opening = Rect.fromCircle(
      center: center,
      radius: portraitDiameter / 2,
    );
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(bounds)
      ..addOval(opening);
    canvas
      ..save()
      // Keep the glow out of the portrait opening.
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(bounds.inflate(size.shortestSide))
          ..addOval(opening),
      )
      ..drawPath(
        ring,
        Paint()
          ..color = colors.first.withValues(alpha: .55)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            size.shortestSide * .06,
          ),
      )
      ..restore()
      ..drawPath(
        ring,
        Paint()..shader = LinearGradient(colors: colors).createShader(bounds),
      );
  }

  @override
  bool shouldRepaint(_MicFramePainter oldDelegate) =>
      oldDelegate.portraitDiameter != portraitDiameter ||
      oldDelegate.colors[0] != colors[0] ||
      oldDelegate.colors[1] != colors[1];
}
