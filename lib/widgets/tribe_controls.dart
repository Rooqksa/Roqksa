// ignore_for_file: deprecated_member_use

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/tribe_service.dart';

class TribeBadge extends StatelessWidget {
  const TribeBadge({
    super.key,
    required this.tribe,
    this.onTap,
    this.compact = false,
  });

  final Tribe tribe;
  final VoidCallback? onTap;
  final bool compact;

  static const _colors = [
    Color(0xFF64748B),
    Color(0xFF147D75),
    Color(0xFF2D7C48),
    Color(0xFF426EAC),
    Color(0xFF544BC3),
    Color(0xFF7345AD),
    Color(0xFF8D3D9A),
    Color(0xFFA14176),
    Color(0xFFA54B44),
    Color(0xFF9A591F),
    Color(0xFF716919),
    Color(0xFF196780),
    Color(0xFF84355D),
    Color(0xFFAE263B),
    Color(0xFF55401B),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _colors[tribe.level - 1];
    const gold = Color(0xFFF7D590);
    final radius = BorderRadius.circular(24);
    final shieldSize = compact ? 16.0 : 24.0;
    final shieldColor = Color.lerp(color, const Color(0xFF731A19), .8)!;
    return Semantics(
      button: onTap != null,
      onTap: onTap,
      label: '${tribe.name}، المستوى ${tribe.level}',
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: gold),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color(0xFF9D3721),
                    Color(0xFF6B1713),
                    Color(0xFF410D0E),
                  ],
                ),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 4 : 6,
                vertical: compact ? 2 : 3,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      tribe.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFFFFECC1),
                        fontSize: compact ? 10 : 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  SizedBox.square(
                    dimension: shieldSize,
                    child: CustomPaint(painter: _TribeCrest(shieldColor)),
                  ),
                ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TribeCrest extends CustomPainter {
  const _TribeCrest(this.fill);

  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final shield = Path()
      ..moveTo(12, 1)
      ..lineTo(22, 4)
      ..lineTo(21, 12)
      ..quadraticBezierTo(20, 18, 12, 23)
      ..quadraticBezierTo(4, 18, 3, 12)
      ..lineTo(2, 4)
      ..close();
    canvas.drawPath(shield, Paint()..color = fill);
    final gold = Paint()
      ..color = const Color(0xFFFFD36C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(shield, gold);
    final emblem = Path()
      ..moveTo(12, 14)
      ..quadraticBezierTo(11.5, 9, 12, 5)
      ..moveTo(12, 6)
      ..quadraticBezierTo(9, 4.5, 6, 8)
      ..moveTo(12, 6)
      ..quadraticBezierTo(15, 4.5, 18, 8)
      ..moveTo(12, 6)
      ..quadraticBezierTo(9.5, 6, 8, 10)
      ..moveTo(12, 6)
      ..quadraticBezierTo(14.5, 6, 16, 10)
      ..moveTo(6, 14)
      ..quadraticBezierTo(10, 14, 16, 19)
      ..moveTo(18, 14)
      ..quadraticBezierTo(14, 14, 8, 19);
    canvas.drawPath(emblem, gold);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TribeCrest oldDelegate) => oldDelegate.fill != fill;
}

Future<bool> showTribeEditor(BuildContext context, {Tribe? tribe}) async {
  final result = await showDialog<({String name, String description})>(
    context: context,
    builder: (_) => _TribeEditor(tribe: tribe),
  );
  if (result == null || !context.mounted || FirebaseAuth.instance.currentUser == null) return false;
  try {
    await const TribeService().save(result.name, result.description, id: tribe?.id);
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        error is StateError ? error.message.toString() : 'تعذر حفظ القبيلة.',
      )));
    }
    return false;
  }
}

class _TribeEditor extends StatefulWidget {
  const _TribeEditor({this.tribe});
  final Tribe? tribe;

  @override
  State<_TribeEditor> createState() => _TribeEditorState();
}

class _TribeEditorState extends State<_TribeEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.tribe?.name);
  late final _description = TextEditingController(text: widget.tribe?.description);

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: AlertDialog(
      title: Text(widget.tribe == null ? 'إنشاء قبيلة' : 'إعدادات القبيلة'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: _name, maxLength: 32,
              decoration: const InputDecoration(labelText: 'اسم القبيلة'),
              validator: (value) => value == null || value.trim().isEmpty ? 'أدخل اسم القبيلة.' : null,
            ),
            TextFormField(
              controller: _description, maxLength: 240, maxLines: 3,
              decoration: const InputDecoration(labelText: 'نبذة عن القبيلة'),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          onPressed: () {
            if (_form.currentState?.validate() == true) {
              Navigator.pop(context, (name: _name.text.trim(), description: _description.text.trim()));
            }
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}
