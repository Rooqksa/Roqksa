// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'mic_seat_style.dart';

class BalancedMicWave extends StatefulWidget {
  const BalancedMicWave({
    super.key,
    required this.volume,
    required this.color,
    this.rings = 2,
  });

  final double volume;
  final Color color;
  final int rings;

  @override
  State<BalancedMicWave> createState() => _BalancedMicWaveState();
}

class _BalancedMicWaveState extends State<BalancedMicWave>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = .35;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SymmetricWavePainter(
      pulse: _pulse,
      volume: widget.volume,
      color: widget.color,
      rings: widget.rings,
    ),
  );
}

class _SymmetricWavePainter extends CustomPainter {
  _SymmetricWavePainter({
    required this.pulse,
    required this.volume,
    required this.color,
    required this.rings,
  }) : super(repaint: pulse);

  final Animation<double> pulse;
  final double volume;
  final Color color;
  final int rings;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2;
    final baseRadius = maxRadius * micPortraitDiameter / micWaveDiameter;
    final frameRadius = maxRadius * micFrameDiameter / micWaveDiameter;
    final outerRadius =
        frameRadius + (maxRadius - frameRadius) * (.35 + volume * .65);
    final spread = outerRadius - baseRadius;
    final lineWidth = size.shortestSide / 30;
    final ring = Paint()..style = PaintingStyle.stroke;

    for (var i = 0; i < rings; i++) {
      final phase = (pulse.value + i / rings) % 1;
      final strength = 1 - phase;
      final radius = baseRadius + spread * phase;
      ring
        ..color = color.withValues(alpha: strength * .75)
        ..strokeWidth = lineWidth * strength
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, lineWidth * .55);
      canvas.drawCircle(center, radius, ring);
    }
  }

  @override
  bool shouldRepaint(_SymmetricWavePainter oldDelegate) =>
      oldDelegate.pulse != pulse ||
      oldDelegate.rings != rings ||
      oldDelegate.volume != volume ||
      oldDelegate.color != color;
}
