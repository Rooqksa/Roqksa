// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class KingArmorScreen extends StatefulWidget {
  const KingArmorScreen({super.key});

  @override
  State<KingArmorScreen> createState() => _KingArmorScreenState();
}

class _KingArmorScreenState extends State<KingArmorScreen> {
  static const _worker = 'roqksa-agora.j222j2222.workers.dev';
  static const _groups = {
    'chest': 'درع الصدر',
    'headHands': 'الخوذة والقفازات',
    'legsFeet': 'السروال والنعال',
  };
  static const _ranks = ['white', 'green', 'blue', 'gold', 'red'];
  static const _titles = ['أبيض', 'أخضر', 'أزرق', 'ذهبي', 'أحمر'];
  static const _colors = [
    Color(0xFFECE5D6), Color(0xFF62BE83), Color(0xFF6CB3E8),
    Color(0xFFEDC163), Color(0xFFF37865),
  ];

  Map<String, dynamic>? _state;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _request('status');
  }

  Future<void> _request(String action, [Map<String, String> payload = const {}]) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw StateError('سجّل الدخول لعرض الدروع.');
      final response = await http.post(
        Uri.https(_worker, '/king-armor/$action'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw StateError(data['error'] as String? ?? 'تعذّر تحديث الدروع.');
      }
      if (mounted) setState(() => _state = data);
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر الاتصال. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _armor(String group, String title, Map state) {
    final rank = _ranks.indexOf(state['armor'][group] as String);
    final last = rank == _ranks.length - 1;
    final next = last ? null : _ranks[rank + 1];
    final costs = state['costs'] as Map;
    final (amount, material) = switch (next) {
      'gold' => ((costs['gold'] as Map)[group] as int?, 'كرستال ذهبي'),
      'red' => ((costs['red'] as Map)['red'] as int?, 'كرستال أحمر'),
      'green' || 'blue' => ((costs[next] as Map)['mine'] as int?, 'مادة المنجم'),
      _ => (null, ''),
    };
    return Card(child: ListTile(
      leading: Icon(Icons.shield, color: _colors[rank]),
      title: Text(title),
      subtitle: Text(last ? _titles[rank] : amount == null
          ? '${_titles[rank]} · تكلفة الدمج في انتظار التحديد'
          : '${_titles[rank]} ← ${_titles[rank + 1]} · $amount $material'),
      trailing: last ? null : FilledButton(
        onPressed: _busy || amount == null ? null : () => _request('merge', {'group': group}),
        child: const Text('دمج'),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final crystals = state?['crystals'] as Map? ?? const {};
    final next = state?['nextCollectionAt'] as int?;
    final until = next == null ? null : DateTime.fromMillisecondsSinceEpoch(next).toLocal();
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(
        title: const Text('دروع الملك'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _busy ? null : () => _request('status'),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?) Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (state != null) ...[
            Text('مادة المنجم ${crystals['mine']} · ذهبي ${crystals['gold']} · أحمر ${crystals['red']}'),
            ListTile(
              title: const Text('منجم مادة الدمج'),
              subtitle: Text(until == null
                  ? '٦ حبات لكل ساعة جمع'
                  : 'الحصاد التالي · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(until))}'),
              trailing: FilledButton(
                onPressed: _busy ? null : () => _request(next == null ? 'start-mine' : 'collect'),
                child: Text(next == null ? 'بدء الجمع' : 'جمع'),
              ),
            ),
            for (final group in _groups.entries) _armor(group.key, group.value, state),
          ],
        ],
      ),
    ));
  }
}
