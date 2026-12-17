// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class ConvoyPrisonScreen extends StatefulWidget {
  const ConvoyPrisonScreen({super.key});

  @override
  State<ConvoyPrisonScreen> createState() => _ConvoyPrisonScreenState();
}

class _ConvoyPrisonScreenState extends State<ConvoyPrisonScreen> {
  static const _worker = 'roqksa-agora.j222j2222.workers.dev';
  static const _labels = {'food': 'قمح', 'wood': 'خشب', 'coins': 'كوينز', 'stone': 'حجر'};
  static const _limits = {'food': 150000, 'wood': 30000, 'coins': 6000};

  Map<String, dynamic>? _records;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run('list');
  }

  Future<Map<String, dynamic>> _post(String action, Map<String, Object> body) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('سجّل الدخول لعرض السجن.');
    final token = await user.getIdToken();
    final response = await http.post(
      Uri.https(_worker, '/convoy-prison/$action'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 15));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw StateError(data['error'] as String? ?? 'تعذّر تحديث السجن.');
    }
    return data;
  }

  Future<void> _run(String action, [Map<String, Object> body = const {}]) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (action != 'list') await _post(action, body);
      final records = await _post('list', const {});
      if (mounted) {
        setState(() => _records = records);
        if (action == 'support') {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال صندوق الدعم')));
        }
      }
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل السجن. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRansom(String id) async {
    final fields = {for (final key in _limits.keys) key: TextEditingController(text: '0')};
    final values = await showDialog<Map<String, Object>>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('تحديد الفدية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in _limits.entries)
              TextField(
                controller: fields[entry.key],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: '${_labels[entry.key]} — الحد ${entry.value}',
                ),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, <String, Object>{
              'id': id,
              for (final entry in fields.entries)
                entry.key: int.tryParse(entry.value.text) ?? -1,
            }),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    for (final controller in fields.values) {
      controller.dispose();
    }
    if (mounted && values != null) await _run('set-ransom', values);
  }

  Future<void> _sendBox() async {
    final id = TextEditingController();
    final amount = TextEditingController();
    var resource = 'food';
    final box = await showDialog<Map<String, Object>>(
      context: context,
      builder: (dialog) => StatefulBuilder(builder: (context, change) => AlertDialog(
        title: const Text('إرسال صندوق دعم'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: id, decoration: const InputDecoration(labelText: 'رمز الأسر')),
            DropdownButton<String>(
              value: resource,
              items: [
                for (final entry in _labels.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) => change(() => resource = value ?? resource),
            ),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الكمية'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, <String, Object>{
              'id': id.text.trim(),
              'amount': int.tryParse(amount.text) ?? 0,
              'resource': resource,
              'requestId': '${DateTime.now().microsecondsSinceEpoch}-${math.Random.secure().nextInt(1 << 31)}',
            }),
            child: const Text('إرسال'),
          ),
        ],
      )),
    );
    id.dispose();
    amount.dispose();
    if (mounted && box != null) await _run('support', box);
  }

  String _amounts(Map values) => values.entries
      .where((entry) => entry.value is num && (entry.value as num) > 0)
      .map((entry) => '${entry.value} ${_labels[entry.key]}')
      .join('، ');

  Widget _case(Map record, {required bool captive}) {
    final id = record['id'] as String;
    final deadline = DateTime.fromMillisecondsSinceEpoch(record['deadline'] as int).toLocal();
    final ransom = record['ransom'];
    final missing = record['missing'];
    final elapsed = !DateTime.now().isBefore(deadline);
    final until = MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(deadline));
    return Card(child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(captive ? 'ملكك في الأسر' : 'ملك أسير لديك', style: Theme.of(context).textTheme.titleMedium),
          Text(elapsed ? 'انتهت مهلة الفدية' : 'تنتهي مهلة الفدية الساعة $until'),
          if (ransom is Map) Text('الفدية المطلوبة · ${_amounts(ransom)}'),
          if (missing is Map && missing.isNotEmpty) Text('الموارد الناقصة · ${_amounts(missing)}'),
          Wrap(
            spacing: 8,
            children: [
              if (captive)
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: id));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ رمز الأسر')));
                    }
                  },
                  child: const Text('نسخ رمز الدعم'),
                ),
              if (captive && ransom is Map && !elapsed)
                FilledButton(
                  onPressed: _busy ? null : () => _run('pay', {'id': id}),
                  child: const Text('دفع الفدية'),
                ),
              if (!captive && ransom == null && !elapsed)
                FilledButton(
                  onPressed: _busy ? null : () => _setRansom(id),
                  child: const Text('تحديد الفدية'),
                ),
              if (!captive)
                OutlinedButton(
                  onPressed: _busy ? null : () => _run('release', {'id': id}),
                  child: const Text('إطلاق بدون فدية'),
                ),
            ],
          ),
        ],
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final own = _records?['ownCase'];
    final captives = _records?['captives'] as List? ?? const [];
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(
        title: const Text('السجن والفدية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _busy ? null : () => _run('list'),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?) Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (own is Map) _case(own, captive: true),
          for (final record in captives) _case(record as Map, captive: false),
          if (_records != null && own == null && captives.isEmpty)
            const Center(child: Text('لا توجد حالات أسر حالية.')),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : _sendBox,
            child: const Text('إرسال صندوق دعم'),
          ),
        ],
      ),
    ));
  }
}
