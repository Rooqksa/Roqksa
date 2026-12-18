// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/royal_convoy_service.dart';

const _prizes = {
  'food': 'قمح', 'wood': 'خشب', 'stone': 'حجر', 'coins': 'كوينز',
  'gold': 'قطع ذهبية للدرع', 'red': 'قطع حمراء للدرع', 'custom': 'جائزة إضافية',
};

class RoyalConvoyAdminScreen extends StatefulWidget {
  const RoyalConvoyAdminScreen({super.key});

  @override
  State<RoyalConvoyAdminScreen> createState() => _RoyalConvoyAdminScreenState();
}

class _RoyalConvoyAdminScreenState extends State<RoyalConvoyAdminScreen> {
  final _name = TextEditingController();
  final _hold = TextEditingController();
  final _rewards = <Map<String, Object?>>[];
  bool _busy = false;
  bool _loaded = false;
  String? _message;
  String? _phase;

  @override
  void initState() {
    super.initState();
    _request('owner-state');
  }

  @override
  void dispose() {
    _name.dispose();
    _hold.dispose();
    super.dispose();
  }

  Future<void> _request(String action) async {
    if (_busy) return;
    if (_loaded) FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _busy = true; _message = null; });
    try {
      final data = await royalConvoyRequest(action, {
        'name': _name.text.trim(), 'holdSeconds': int.tryParse(_hold.text),
        'prizes': _rewards,
      });
      if (!mounted) return;
      setState(() {
        if (data['settings'] case final Map settings) {
          _name.text = settings['name']!.toString();
          _hold.text = settings['holdSeconds']!.toString();
          _rewards
            ..clear()
            ..addAll((settings['prizes'] as List).map((item) => Map<String, Object?>.from(item as Map)));
        }
        _phase = (data['raid'] as Map?)?['phase'] as String?;
        _message = switch (action) {
          'start' => 'انطلقت القافلة ووصل إعلانها للسيرفر.',
          'settings' => 'تم حفظ الإعدادات للقافلة التالية.',
          _ => null,
        };
        _loaded = true;
      });
    } on StateError catch (error) {
      if (mounted) setState(() => _message = error.message.toString());
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذّر تحميل إعدادات القافلة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final label = TextEditingController();
    final amount = TextEditingController();
    var kind = 'gold';
    try {
      final item = await showDialog<Map<String, Object?>>(
        context: context,
        builder: (dialog) => StatefulBuilder(builder: (context, change) => AlertDialog(
          title: const Text('إضافة جائزة'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(
              value: kind,
              items: _prizes.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (next) => change(() => kind = next ?? kind),
            ),
            if (kind == 'custom')
              TextField(controller: label, decoration: const InputDecoration(labelText: 'اسم الجائزة')),
            TextField(controller: amount, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الكمية')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء')),
            FilledButton(onPressed: () {
              final quantity = int.tryParse(amount.text);
              if (quantity == null || quantity <= 0 || (kind == 'custom' && label.text.trim().isEmpty)) return;
              Navigator.pop(dialog, {'kind': kind, 'quantity': quantity, if (kind == 'custom') 'label': label.text.trim()});
            }, child: const Text('إضافة')),
          ],
        )),
      );
      if (mounted && item != null) setState(() => _rewards.add(item));
    } finally {
      label.dispose();
      amount.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('قافلة المملكة'), actions: [
      IconButton(onPressed: _busy ? null : () => _request('owner-state'), tooltip: 'تحديث', icon: const Icon(Icons.refresh)),
    ]),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      if (_busy) const LinearProgressIndicator(),
      if (_message case final message?) Text(message),
      if (_loaded) ...[
        TextField(controller: _name, maxLength: 28,
          decoration: const InputDecoration(labelText: 'الاسم على العربة والإشعار')),
        TextField(controller: _hold, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'مدة تثبيت السيطرة (ثانية)')),
        const SizedBox(height: 10),
        for (final (index, item) in _rewards.indexed)
          ListTile(
            title: Text(item['label']?.toString() ?? _prizes[item['kind']] ?? ''),
            subtitle: Text('${item['quantity']}'),
            trailing: IconButton(onPressed: _busy ? null : () => setState(() => _rewards.removeAt(index)),
              icon: const Icon(Icons.delete_outline), tooltip: 'إزالة الجائزة'),
          ),
        OutlinedButton.icon(onPressed: _busy || _rewards.length >= 15 ? null : _add,
          icon: const Icon(Icons.add), label: const Text('إضافة جائزة')),
        FilledButton.tonal(onPressed: _busy ? null : () => _request('settings'), child: const Text('حفظ الإعدادات')),
        FilledButton(onPressed: _busy || _phase == 'protected' || _phase == 'open' ? null : () => _request('start'),
          child: const Text('إطلاق القافلة وإشعار السيرفر')),
      ],
    ]),
  ));
}
