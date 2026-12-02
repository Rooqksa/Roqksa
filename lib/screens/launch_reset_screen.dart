// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class LaunchResetScreen extends StatefulWidget {
  const LaunchResetScreen({super.key});

  @override
  State<LaunchResetScreen> createState() => _LaunchResetScreenState();
}

class _LaunchResetScreenState extends State<LaunchResetScreen> {
  static const _phrase = 'تصفير عند التدشين';
  static const _stages = [
    'الحسابات',
    'الملفات العامة',
    'محافظ الكونزات',
    'الغرف',
    'القبائل',
  ];
  final _confirmation = TextEditingController();
  ({String status, int stage, int processed})? _progress;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run('status');
  }

  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _run(String action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      final token = await user?.getIdToken();
      if (token == null) throw StateError('سجّل الدخول بحساب المالك.');
      var operation = action;
      while (mounted) {
        if (FirebaseAuth.instance.currentUser?.uid != user?.uid) {
          throw StateError('تغيّر الحساب. افتح لوحة التحكم مرة أخرى.');
        }
        final response = await http
            .post(
              Uri.https(
                'roqksa-agora.j222j2222.workers.dev',
                '/owner/launch-reset',
              ),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'action': operation,
                if (operation == 'start')
                  'confirmation': _confirmation.text.trim(),
              }),
            )
            .timeout(const Duration(seconds: 25));
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (response.statusCode != 200) {
          throw StateError(data['error'] as String? ?? 'تعذر تحديث التصفير.');
        }
        if (!mounted) return;
        final progress = (
          status: data['status'] as String,
          stage: data['stage'] as int,
          processed: data['processed'] as int,
        );
        setState(() => _progress = progress);
        if (action == 'status' || progress.status != 'running') break;
        operation = 'advance';
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is StateError
              ? error.message.toString()
              : 'تعذر الاتصال بالخادم. حدّث الحالة قبل المتابعة.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تصفير التدشين')),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              'يُصفّر VIP والكونزات ومستويات الغرف والقبائل للجميع. '
              'هذه عملية لمرة واحدة ولا يمكن التراجع عنها.',
            ),
            const SizedBox(height: 16),
            if (_busy) const LinearProgressIndicator(),
            if (_error case final String message) ...[
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              OutlinedButton(
                onPressed: _busy ? null : () => _run('status'),
                child: const Text('تحديث الحالة'),
              ),
            ],
            if (progress != null) ...[
              if (progress.status == 'completed')
                Text('اكتمل التصفير. السجلات المعالجة: ${progress.processed}'),
              if (progress.status == 'running') ...[
                Text('المرحلة الحالية: ${_stages[progress.stage]}'),
                Text('السجلات المعالجة: ${progress.processed}'),
                FilledButton(
                  onPressed: _busy || _error != null
                      ? null
                      : () => _run('advance'),
                  child: const Text('متابعة التصفير'),
                ),
              ],
              if (progress.status == 'ready') ...[
                TextField(
                  controller: _confirmation,
                  enabled: !_busy && _error == null,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'اكتب عبارة «تصفير عند التدشين»',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed:
                      _busy ||
                          _error != null ||
                          _confirmation.text.trim() != _phrase
                      ? null
                      : () => _run('start'),
                  child: const Text('تصفير الجميع'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
