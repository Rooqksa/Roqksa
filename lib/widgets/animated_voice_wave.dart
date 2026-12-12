import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/voice_wave_catalog.dart';

enum _WavePattern {
  neonPulse,
  radialEqualizer,
  orbitSparkles,
  liquidFlower,
  spectrum,
}

const _colors = [
  [Color(0xFF00E5FF), Color(0xFF0077FF)],
  [Color(0xFFFFD700), Color(0xFFFF8C00)],
  [Color(0xFFFF2A85), Color(0xFFFF0055)],
  [Color(0xFF00FF87), Color(0xFF60EFFF)],
  [Color(0xFFB5179E), Color(0xFF7209B7)],
  [Color(0xFFFF4D00), Color(0xFFFFC107)],
  [Color(0xFFFFFFFF), Color(0xFF90E0EF)],
  [Color(0xFF39FF14), Color(0xFF008F11)],
  [Color(0xFFFF0000), Color(0xFF800000)],
  [Color(0xFFFF0080), Color(0xFF7928CA), Color(0xFF00DFD8)],
];

class AnimatedVoiceWave extends StatefulWidget {
  const AnimatedVoiceWave({
    super.key,
    required this.id,
    required this.size,
    required this.animate,
    required this.volume,
  });

  final int id;
  final double size;
  final bool animate;
  final double volume;

  @override
  State<AnimatedVoiceWave> createState() => _AnimatedVoiceWaveState();
}

class _AnimatedVoiceWaveState extends State<AnimatedVoiceWave>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, value: .24);
  int get _index => widget.id - VoiceWaveCollection.firstAnimatedId;

  void _syncAnimation() {
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      if (!_pulse.isAnimating) {
        final speed = .8 + ((_index + 1) % _WavePattern.values.length) * .15;
        _pulse.repeat(period: Duration(milliseconds: (2000 / speed).round()));
      }
    } else if (_pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = .24;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AnimatedVoiceWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _pulse.stop();
    _syncAnimation();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _AnimatedWavePainter(
          pulse: _pulse,
          pattern: _WavePattern.values[_index % _WavePattern.values.length],
          colors: _colors[_index ~/ _WavePattern.values.length],
          volume: widget.volume.clamp(0.0, 1.0).toDouble(),
        ),
      ),
    ),
  );
}

class _AnimatedWavePainter extends CustomPainter {
  _AnimatedWavePainter({
    required this.pulse,
    required this.pattern,
    required this.colors,
    required this.volume,
  }) : super(repaint: pulse);

  final Animation<double> pulse;
  final _WavePattern pattern;
  final List<Color> colors;
  final double volume;

  static const _turn = 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = size.shortestSide;
    if (diameter == 0) return;
    final center = size.center(Offset.zero);
    final radius = diameter * .42;
    final spread = diameter * (.035 + .04 * volume);
    final progress = pulse.value;
    final primary = colors.first;
    final secondary = colors.last;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = diameter * .025;
    Offset point(double angle, double r) =>
        center + Offset(math.cos(angle), math.sin(angle)) * r;

    switch (pattern) {
      case _WavePattern.neonPulse:
        paint.style = PaintingStyle.stroke;
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, diameter * .013);
        for (var i = 0; i < 3; i++) {
          final phase = (progress + i / 3) % 1;
          paint.color = Color.lerp(
            primary,
            secondary,
            phase,
          )!.withValues(alpha: 1 - phase);
          canvas.drawCircle(center, radius + phase * spread, paint);
        }
      case _WavePattern.radialEqualizer:
        for (var i = 0; i < 36; i++) {
          final angle = _turn * (i / 36 + progress);
          final strength =
              .24 + .76 * math.sin(i * 3 + progress * _turn * 2).abs();
          paint.color = Color.lerp(primary, secondary, strength)!;
          canvas.drawLine(
            point(angle, radius),
            point(angle, radius + spread * strength),
            paint,
          );
        }
      case _WavePattern.orbitSparkles:
        canvas.drawCircle(
          center,
          radius + .2 * spread,
          paint
            ..style = PaintingStyle.stroke
            ..color = primary.withValues(alpha: .45),
        );
        paint.style = PaintingStyle.fill;
        for (var i = 0; i < 12; i++) {
          final angle = _turn * (i / 12 + progress);
          final strength = math.sin(progress * _turn + i).abs();
          paint.color = Color.lerp(primary, secondary, strength)!;
          canvas.drawCircle(
            point(angle, radius + spread * .72),
            diameter * (.009 + .011 * strength),
            paint,
          );
        }
      case _WavePattern.liquidFlower:
        paint.style = PaintingStyle.stroke;
        for (var layer = 0; layer < 2; layer++) {
          final path = Path();
          final phase = _turn * progress * (layer == 0 ? 1 : -1);
          for (var i = 0; i <= 72; i++) {
            final angle = i / 72 * _turn;
            final r =
                radius + spread * (.55 + .45 * math.sin(angle * 6 + phase));
            final offset = point(angle, r);
            if (i == 0) {
              path.moveTo(offset.dx, offset.dy);
            } else {
              path.lineTo(offset.dx, offset.dy);
            }
          }
          canvas.drawPath(
            path..close(),
            paint..color = colors[layer].withValues(alpha: .78),
          );
        }
      case _WavePattern.spectrum:
        final r = radius + spread * (.55 + .20 * math.sin(progress * _turn));
        final bounds = Rect.fromCircle(center: center, radius: r);
        final palette = colors.length > 2
            ? colors
            : [
                primary,
                secondary,
                const Color(0xFFFF54AF),
                const Color(0xFFFFCB63),
              ];
        canvas.drawCircle(
          center,
          r,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = diameter * (.025 + .015 * volume)
            ..shader = SweepGradient(
              colors: [...palette, palette.first],
              transform: GradientRotation(progress * _turn),
            ).createShader(bounds),
        );
    }
  }

  @override
  bool shouldRepaint(_AnimatedWavePainter oldDelegate) =>
      oldDelegate.pulse != pulse ||
      oldDelegate.pattern != pattern ||
      oldDelegate.colors != colors ||
      oldDelegate.volume != volume;
}
