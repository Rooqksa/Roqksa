// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/gifted_mic_wave_service.dart';
import 'gifted_fire_mic_wave.dart';

class OwnerMicWaveControl extends StatefulWidget {
  const OwnerMicWaveControl({super.key, required this.uid});
  final String uid;

  @override
  State<OwnerMicWaveControl> createState() => _OwnerMicWaveControlState();
}

class _OwnerMicWaveControlState extends State<OwnerMicWaveControl> {
  final _service = const GiftedMicWaveService();
  late final _wave = _service.watch(widget.uid);
  bool _busy = false;

  Future<void> _change({required String? current, bool revoke = false}) async {
    final next = await showDialog<String>(
      context: context,
      builder: (_) => _GiftedWaveDialog(current: current, revoke: revoke),
    );
    if (!mounted || next == null) return;
    setState(() => _busy = true);
    try {
      if (revoke) {
        await _service.revoke(widget.uid);
      } else {
        await _service.grant(widget.uid, next);
      }
      _feedback(revoke ? 'تم سحب موجة المايك.' : 'تم إهداء موجة المايك.');
    } catch (_) {
      _feedback('تعذّر حفظ الموجة. تحقّق من الاتصال وصلاحية المالك.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _feedback(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
    stream: _wave,
    builder: (context, snapshot) {
      final current = snapshot.data;
      return ListTile(
        leading: const Icon(Icons.local_fire_department_outlined),
        title: Text(
          current == null ? 'إهداء موجة المايك' : 'تعديل موجة المايك',
        ),
        subtitle: current == null ? null : Text(current),
        onTap: _busy ? null : () => _change(current: current),
        trailing: current == null
            ? null
            : IconButton(
                tooltip: 'سحب موجة المايك',
                onPressed: _busy
                    ? null
                    : () => _change(current: current, revoke: true),
                icon: const Icon(Icons.remove_circle_outline),
              ),
      );
    },
  );
}

class _GiftedWaveDialog extends StatefulWidget {
  const _GiftedWaveDialog({required this.current, required this.revoke});
  final String? current;
  final bool revoke;

  @override
  State<_GiftedWaveDialog> createState() => _GiftedWaveDialogState();
}

class _GiftedWaveDialogState extends State<_GiftedWaveDialog> {
  late final _label = TextEditingController(text: widget.current ?? '');
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.revoke ? 'سحب موجة المايك' : 'نص موجة المايك'),
    content: widget.revoke
        ? const Text('هل تريد سحب هذه الموجة من العضو؟')
        : Form(
            key: _form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GiftedFireMicWave(
                    label: _label.text.trim().isEmpty
                        ? 'نار'
                        : _label.text.trim(),
                    size: 135,
                  ),
                  TextFormField(
                    controller: _label,
                    maxLength: GiftedMicWaveService.maxTextLength,
                    maxLines: 1,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'اكتب الكلمة أو العبارة',
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      return text.isEmpty ||
                              text.length >
                                  GiftedMicWaveService.maxTextLength ||
                              RegExp(r'[\r\n\u2028\u2029]').hasMatch(text)
                          ? 'اكتب نصًا قصيرًا من سطر واحد.'
                          : null;
                    },
                  ),
                ],
              ),
            ),
          ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () {
          if (widget.revoke || _form.currentState?.validate() == true) {
            Navigator.pop(context, widget.revoke ? '' : _label.text.trim());
          }
        },
        child: Text(widget.revoke ? 'سحب الموجة' : 'حفظ وإهداء'),
      ),
    ],
  );
}
