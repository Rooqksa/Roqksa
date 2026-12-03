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
    final radius = BorderRadius.circular(compact ? 6 : 9);
    final shieldSize = compact ? 18.0 : 24.0;
    final shieldColor = Color.lerp(color, const Color(0xFF401026), .58)!;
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
                    Color(0xFF682039),
                    Color(0xFF270D20),
                    Color(0xFF170C17),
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
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(Icons.shield, color: shieldColor, size: shieldSize),
                      Icon(Icons.shield_outlined, color: gold, size: shieldSize),
                      Text(
                        '${tribe.level}',
                        style: TextStyle(
                          color: gold,
                          fontSize: compact ? 8 : 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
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
                  if (!compact && onTap != null) ...[
                    const SizedBox(width: 3),
                    const Icon(Icons.chevron_left, color: gold, size: 14),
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
