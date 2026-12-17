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
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x66150F0A),
        border: Border.all(color: const Color(0x88C89D4D)),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            _field('X', _x),
            _field('Y', _y),
            _button('انتقال إلى الإحداثيات', Icons.my_location, _go),
            _button('إحداثيات القصر X 55، Y 55', Icons.fort_outlined, _goToPalace),
          ],
        ),
      ),
    ),
  );

  Widget _button(String tooltip, IconData icon, VoidCallback action) => IconButton(
    tooltip: tooltip,
    iconSize: 17,
    color: _goldText,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(32),
      minimumSize: const Size.square(32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      padding: EdgeInsets.zero,
    ),
    icon: Icon(icon),
    onPressed: action,
  );

  Widget _field(String axis, TextEditingController controller) => SizedBox(
    width: 39,
    height: 34,
    child: TextField(
      controller: controller,
      textInputAction: TextInputAction.go,
      onSubmitted: (_) => _go(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.center,
      style: const TextStyle(color: _goldText, fontSize: 13, fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        labelText: axis,
        labelStyle: const TextStyle(color: _goldText, fontSize: 10),
        isDense: true,
        filled: true,
        fillColor: const Color(0x55150F0A),
        contentPadding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(4)),
          borderSide: BorderSide(color: Color(0x99C89D4D)),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(4)),
          borderSide: BorderSide(color: _goldText),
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
