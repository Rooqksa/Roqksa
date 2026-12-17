// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tribe_map_viewport.dart';

const _goldText = Color(0xFFFFE9B3);
const _palace = Offset(55, 55);

class TribeCoordinateControls extends StatefulWidget {
  const TribeCoordinateControls({super.key, required this.onGo});

  final ValueChanged<Offset> onGo;

  @override
  State<TribeCoordinateControls> createState() => _TribeCoordinateControlsState();
}

class _TribeCoordinateControlsState extends State<TribeCoordinateControls> {
  final _x = TextEditingController(text: '55');
  final _y = TextEditingController(text: '55');

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  double? _coordinate(String text) {
    final normalized = text.trim().replaceAllMapped(
      RegExp(r'[٠-٩۰-۹]'),
      (match) => (match[0]!.codeUnitAt(0) & 15).toString(),
    );
    final value = double.tryParse(normalized.replaceAll('٫', '.'));
    return value != null && value.isFinite && value >= 0 && value <= tribeMapGridMax
        ? value
        : null;
  }

  void _go() {
    final x = _coordinate(_x.text);
    final y = _coordinate(_y.text);
    if (x == null || y == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل إحداثيات X وY بين 0 و110.')),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onGo(Offset(x, y));
  }

  void _goToPalace() {
    _x.text = '55';
    _y.text = '55';
    FocusScope.of(context).unfocus();
    widget.onGo(_palace);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field('X', _x),
          const SizedBox(width: 4),
          _field('Y', _y),
          IconButton(
            tooltip: 'انتقال إلى الإحداثيات',
            icon: const Icon(Icons.my_location, color: _goldText),
            onPressed: _go,
          ),
          IconButton(
            tooltip: 'إحداثيات القصر X 55، Y 55',
            icon: const Icon(Icons.fort_outlined, color: _goldText),
            onPressed: _goToPalace,
          ),
        ],
      ),
    ),
  );

  Widget _field(String axis, TextEditingController controller) => SizedBox(
    width: 57,
    child: TextField(
      controller: controller,
      textInputAction: TextInputAction.go,
      onSubmitted: (_) => _go(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.center,
      style: const TextStyle(color: _goldText, fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        labelText: axis,
        labelStyle: const TextStyle(color: _goldText, fontSize: 12),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
        enabledBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xFFC89D4D)),
        ),
      ),
    ),
  );
}

class TribeCastleCompass extends StatelessWidget {
  const TribeCastleCompass({
    super.key,
    required this.transform,
    required this.viewport,
    required this.castle,
    this.onPressed,
  });

  final TransformationController transform;
  final Size viewport;
  final Offset? castle;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Matrix4>(
    valueListenable: transform,
    builder: (context, matrix, _) {
      final target = castle;
      if (target == null) return const SizedBox.shrink();
      final direction = MatrixUtils.transformPoint(matrix, target) -
          viewport.center(Offset.zero);
      final centered = direction.distanceSquared < 16;
      return IconButton(
        tooltip: centered ? 'قلعتك في المنتصف' : 'بوصلة قلعتك · العودة لقلعتي',
        onPressed: onPressed,
        icon: centered
            ? const Icon(Icons.my_location, color: _goldText)
            : Transform.rotate(
                angle: math.atan2(direction.dy, direction.dx) + math.pi / 2,
                child: const Icon(Icons.navigation, color: _goldText),
              ),
      );
    },
  );
}
