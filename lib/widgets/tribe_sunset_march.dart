// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tribe_siege_fire.dart';

class TribeSunsetMarch extends StatefulWidget {
  const TribeSunsetMarch({
    super.key,
    required this.destination,
    required this.progress,
    required this.impactAge,
    required this.onExit,
  });

  final String destination;
  final double progress;
  final double impactAge;
  final VoidCallback onExit;

  @override
  State<TribeSunsetMarch> createState() => _TribeSunsetMarchState();
}

class _TribeSunsetMarchState extends State<TribeSunsetMarch> {
  static const _gold = Color(0xFFF4D397);
  static const _surface = Color(0xF50B3025);
  double _magnification = 1;
  double _pinchStart = 1;

  void _zoom(double value) => setState(() {
    _magnification = value.clamp(1.0, 1.7);
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final progress = widget.progress;
    final impact = widget.impactAge > 0;
    return Material(
      color: const Color(0xFF14231A),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: (_) => _pinchStart = _magnification,
            onScaleUpdate: (details) {
              if (details.pointerCount >= 2) _zoom(_pinchStart * details.scale);
            },
            child: ClipRect(
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = math.max(box.maxWidth, box.maxHeight / 2);
                  return OverflowBox(
                    minWidth: width,
                    maxWidth: width,
                    minHeight: width * 2,
                    maxHeight: width * 2,
                    child: AnimatedScale(
                      scale:
                          _magnification *
                          (reduceMotion ? 1 : 1 + progress * .22),
                      alignment: const Alignment(.28, -.18),
                      duration: Duration(milliseconds: reduceMotion ? 0 : 170),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/tribes/world-march-sunset.webp',
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                          ),
                          if (impact)
                            TribeSiegeFire(
                              anchors: const [
                                Offset(.658, .407),
                                Offset(.718, .398),
                                Offset(.414, .390),
                              ],
                              age: widget.impactAge,
                              size: width * .087,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: Material(
                    color: _surface,
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(color: _gold),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 9,
                      ),
                      child: Text(
                        'المسيرة إلى ${widget.destination}',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                Align(
                  alignment: Alignment.centerRight,
                  child: Column(
                    children: [
                      _control(
                        'تكبير المشهد',
                        Icons.add,
                        () => _zoom(_magnification * 1.18),
                      ),
                      const SizedBox(height: 6),
                      _control(
                        'تصغير المشهد',
                        Icons.remove,
                        () => _zoom(_magnification / 1.18),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _control(
                      'العودة إلى الخريطة',
                      Icons.map_outlined,
                      widget.onExit,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          color: _gold,
                          backgroundColor: _surface,
                          semanticsLabel: 'تقدّم المسيرة',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _control(String label, IconData icon, VoidCallback onPressed) =>
      Material(
        color: _surface,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: _gold),
          borderRadius: BorderRadius.circular(12),
        ),
        child: IconButton(
          tooltip: label,
          onPressed: onPressed,
          icon: Icon(icon, color: _gold),
        ),
      );
}
