// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

class GiftedFireMicWave extends StatefulWidget {
  const GiftedFireMicWave({super.key, required this.label, required this.size});

  final String label;
  final double size;

  @override
  State<GiftedFireMicWave> createState() => _GiftedFireMicWaveState();
}

class _GiftedFireMicWaveState extends State<GiftedFireMicWave>
    with SingleTickerProviderStateMixin {
  late final _rotation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _rotation.stop();
    } else if (!_rotation.isAnimating) {
      _rotation.repeat();
    }
  }

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'موجة ${widget.label}',
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TickerMode(
                enabled: !reduceMotion,
                child: Image.asset(
                  'assets/voice-waves/gifted-fire-wave.webp',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
              CustomPaint(
                painter: _FireRingPainter(
                  label: widget.label,
                  rotation: _rotation,
                  reduceMotion: reduceMotion,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FireRingPainter extends CustomPainter {
  _FireRingPainter({
    required this.label,
    required this.rotation,
    required this.reduceMotion,
  }) : super(repaint: rotation);

  final String label;
  final Animation<double> rotation;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final dial = size.shortestSide;
    final radius = dial * .324;
    final trim = Rect.fromCircle(center: center, radius: dial * .370);
    final metal = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = dial * .087
      ..shader = const SweepGradient(
        colors: [
          Color(0xFF502007),
          Color(0xFFE8982F),
          Color(0xFF7F360A),
          Color(0xFFFFD580),
          Color(0xFF8C3D0D),
          Color(0xFF502007),
        ],
      ).createShader(trim);
    canvas.drawCircle(center, radius, metal);

    for (final (position, width, color) in [
      (.277, .009, const Color(0xFF732607)),
      (.285, .005, const Color(0xFFFFCB68)),
      (.294, .005, const Color(0xFFC46B24)),
      (.356, .007, const Color(0xFFFFCF69)),
      (.365, .005, const Color(0xFFFFE5A5)),
      (.372, .006, const Color(0xFF68270A)),
    ]) {
      canvas.drawCircle(
        center,
        dial * position,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = dial * width
          ..color = color,
      );
    }

    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: const Color(0xFFFFE4A1),
          fontSize: dial * .061,
          fontWeight: FontWeight.w800,
          shadows: [
            Shadow(color: const Color(0xFF241103), blurRadius: dial * .011),
          ],
        ),
      ),
      textDirection: RegExp(r'[\u0590-\u08FF]').hasMatch(label)
          ? TextDirection.rtl
          : TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final textScale = math.min(1.0, dial * .40 / math.max(1.0, text.width));
    final stripWidth = text.width / 14;
    final textOffset = Offset(-text.width / 2, -text.height / 2);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate((reduceMotion ? 0 : rotation.value) * 2 * math.pi);
    for (var i = 0; i < 4; i++) {
      // Paint slices of the shaped paragraph so joined Arabic letters follow
      // the rim without laying out individual characters.
      for (var strip = 0; strip < 14; strip++) {
        final along = (strip + .5) * stripWidth - text.width / 2;
        canvas.save();
        canvas.rotate(i * math.pi / 2 + along * textScale / radius);
        canvas.translate(0, -radius);
        canvas.scale(textScale);
        canvas.translate(-along, 0);
        canvas.clipRect(
          Rect.fromLTWH(
            along - stripWidth / 2 - .15,
            -text.height / 2,
            stripWidth + .30,
            text.height,
          ),
          doAntiAlias: false,
        );
        text.paint(canvas, textOffset);
        canvas.restore();
      }

      canvas.save();
      canvas.rotate((i + .5) * math.pi / 2);
      final gem = Offset(0, -radius);
      final gemRadius = dial * .026;
      canvas.drawCircle(
        gem,
        gemRadius,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.25, -.35),
            colors: [Color(0xFFFFF2A9), Color(0xFFFDB02C), Color(0xFF9B2605)],
          ).createShader(Rect.fromCircle(center: gem, radius: gemRadius)),
      );
      canvas.restore();
    }
    canvas.restore();
    text.dispose();
  }

  @override
  bool shouldRepaint(_FireRingPainter oldDelegate) =>
      oldDelegate.label != label ||
      oldDelegate.rotation != rotation ||
      oldDelegate.reduceMotion != reduceMotion;
}
