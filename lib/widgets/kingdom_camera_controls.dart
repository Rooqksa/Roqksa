// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class KingdomCameraControls extends StatelessWidget {
  const KingdomCameraControls({
    super.key,
    required this.onPan,
    required this.onZoom,
    required this.onReset,
  });

  final ValueChanged<Offset> onPan;
  final ValueChanged<double> onZoom;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    const step = 150.0;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          _button('تحريك الكاميرا للأعلى', Icons.keyboard_arrow_up,
            () => onPan(const Offset(0, -step))),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              _button('تحريك الكاميرا لليسار', Icons.keyboard_arrow_left,
                () => onPan(const Offset(-step, 0))),
              _button('إعادة تمركز الخريطة', Icons.center_focus_strong, onReset),
              _button('تحريك الكاميرا لليمين', Icons.keyboard_arrow_right,
                () => onPan(const Offset(step, 0))),
            ],
          ),
          _button('تحريك الكاميرا للأسفل', Icons.keyboard_arrow_down,
            () => onPan(const Offset(0, step))),
          _button('تكبير خريطة القلاع', Icons.add, () => onZoom(1.3)),
          _button('تصغير خريطة القلاع', Icons.remove, () => onZoom(1 / 1.3)),
        ],
      ),
    );
  }

  Widget _button(String label, IconData icon, VoidCallback onPressed) =>
      Material(
        color: const Color(0xDF16241B),
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xFFD9AD4C), width: 1.4),
        ),
        child: IconButton(
          tooltip: label,
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 42, height: 42),
          icon: Icon(icon, color: const Color(0xFFFFE8A3), size: 20),
        ),
      );
}
