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
    this.roomHeader = false,
  });

  final Tribe tribe;
  final VoidCallback? onTap;
  final bool compact;
  final bool roomHeader;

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
    if (roomHeader) return _roomBadge(color);
    if (!compact) return _profileBadge(color);
    final radius = BorderRadius.circular(8);
    return Semantics(
      button: onTap != null,
      onTap: onTap,
      label: '${tribe.name}، المستوى ${tribe.level}',
      child: ExcludeSemantics(
        child: Material(
          color: color,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${tribe.level}',
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      tribe.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _profileBadge(Color levelColor) {
    const gold = Color(0xFFF7D590);
    const radius = BorderRadius.all(Radius.circular(14));
    final shieldColor = Color.lerp(levelColor, const Color(0xFF401026), .58)!;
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
                border: Border.all(color: gold, width: 1.5),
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
              padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 10, 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(Icons.shield, color: shieldColor, size: 40),
                      const Icon(Icons.shield_outlined, color: gold, size: 40),
                      Text(
                        '${tribe.level}',
                        style: const TextStyle(
                          color: gold,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      tribe.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFFFECC1),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_left, color: gold, size: 19),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roomBadge(Color color) {
    final radius = BorderRadius.circular(8);
    final edge = Color.lerp(color, Colors.white, .55)!;
    return Semantics(
      button: onTap != null,
      onTap: onTap,
      label: 'قبيلة ${tribe.name}، المستوى ${tribe.level}',
      child: ExcludeSemantics(
        child: Material(
          color: color,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: edge),
                gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, .35)!]),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(
                  tribe.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                )),
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x38FFFFFF),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text('${tribe.level}',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                ),
              ]),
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
