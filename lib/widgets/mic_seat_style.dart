// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const micFrameDiameter = 78.0;
const micPortraitDiameter = 60.0;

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
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: colors),
                  boxShadow: [
                    BoxShadow(
                      color: colors.first.withValues(alpha: .6),
                      blurRadius: size * .15,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox.square(dimension: portraitSize, child: child),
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
