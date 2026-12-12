import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class VipMicFrame extends StatefulWidget {
  const VipMicFrame({super.key, required this.colors, required this.animate});

  final List<Color> colors;
  final bool animate;

  @override
  State<VipMicFrame> createState() => _VipMicFrameState();
}

class _VipMicFrameState extends State<VipMicFrame>
    with SingleTickerProviderStateMixin {
  late final _rotation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  void _syncMotion() {
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      if (!_rotation.isAnimating) _rotation.repeat();
    } else {
      _rotation.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant VipMicFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _syncMotion();
  }

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _FramePainter(colors: widget.colors, motion: _rotation),
    ),
  );
}

class _FramePainter extends CustomPainter {
  _FramePainter({required this.colors, required this.motion})
    : super(repaint: motion);

  final List<Color> colors;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = size.shortestSide;
    if (diameter <= 0) return;
    final center = size.center(Offset.zero);
    final radius = diameter * .46;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final stroke = diameter * .053;
    final palette = [
      ...colors,
      Color.lerp(colors.first, Colors.white, .52)!,
      colors.first,
    ];
    final gradient = SweepGradient(
      colors: palette,
      transform: GradientRotation(motion.value * math.pi * 2),
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..shader = gradient.createShader(bounds);
    canvas.drawCircle(
      center,
      radius,
      ring..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * .85),
    );
    canvas.drawCircle(center, radius, ring..maskFilter = null);
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.motion != motion;
}
