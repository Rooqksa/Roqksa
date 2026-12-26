// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/friends_service.dart';

typedef _Gift = ({String id, int amount, String? memberId, String? uid});
typedef _Bulk = ({String id, int amount, int delivered, bool done});

class CoinGiftsScreen extends StatefulWidget {
  const CoinGiftsScreen({super.key, this.initialMemberId});
  final String? initialMemberId;

  @override
  State<CoinGiftsScreen> createState() => _CoinGiftsScreenState();
}

class _CoinGiftsScreenState extends State<CoinGiftsScreen> {
  final _allAmount = TextEditingController();
  final _memberAmount = TextEditingController();
  late final _memberId = TextEditingController(text: widget.initialMemberId);
  _Bulk? _bulk;
  _Gift? _pending;
  bool _busy = true;
  bool _loaded = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _allAmount.dispose();
    _memberAmount.dispose();
    _memberId.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _call(
    String action, [
    Map<String, Object?> body = const {},
  ]) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || user?.uid != auth.currentUser?.uid) {
      throw StateError('سجّل الدخول بحساب المالك.');
    }
    final response = await http.post(
      Uri.https('roqksa-agora.j222j2222.workers.dev', '/owner/coin-gifts/$action'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 25));
    if (user?.uid != auth.currentUser?.uid) throw StateError('تغيّر الحساب.');
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic> || response.statusCode != 200) {
      if (response.statusCode == 422 && mounted) {
        setState(() => _pending = null);
      }
      final error = data is Map ? data['error'] : null;
      throw StateError(error is String ? error : 'تعذّر تنفيذ الإهداء.');
    }
    return data;
  }

  _Bulk? _parseBulk(Map<String, dynamic> response) {
    final data = response['bulk'] as Map<String, dynamic>?;
    return data == null ? null : (
      id: data['id'] as String,
      amount: data['amount'] as int,
      delivered: data['delivered'] as int,
      done: data['done'] as bool,
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر إكمال الطلب. جرّب مجددًا.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run(() async {
    final bulk = _parseBulk(await _call('status'));
    if (!mounted) return;
    setState(() {
      _bulk = bulk;
      _loaded = true;
    });
  });

  int? _amount(String raw) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final normalized = raw.trim().replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
      final digit = match[0]!;
      final index = arabic.indexOf(digit);
      return (index < 0 ? persian.indexOf(digit) : index).toString();
    });
    return RegExp(r'^[0-9]+$').hasMatch(normalized)
        ? int.tryParse(normalized)
        : null;
  }

  Future<void> _confirm({required bool all}) => _run(() async {
    final amount = _amount((all ? _allAmount : _memberAmount).text);
    if (amount == null || amount < 1 || amount > 9007199254740991) {
      throw StateError('أدخل عددًا صحيحًا موجبًا للكونزات.');
    }
    final memberId = all ? null : _memberId.text.trim();
    final profile = memberId == null ? null : await FriendsService().findByMemberId(memberId);
    if (!mounted) return;
    final targetName = profile?['displayName'] as String? ?? 'عضو همس الخليج';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(all ? 'تأكيد الإهداء للجميع' : 'تأكيد إهداء العضو'),
        content: Text(all
            ? 'سيصل $amount كونز لكل حساب مسجّل. هل تؤكد الإرسال؟'
            : 'سيصل $amount كونز إلى $targetName (آيدي $memberId).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد الإهداء'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final gift = (
      id: FirebaseFirestore.instance.collection('ownerAudit').doc().id,
      amount: amount,
      memberId: memberId,
      uid: profile?['uid'] as String?,
    );
    setState(() => _pending = gift);
    await _send(gift);
  });

  Future<void> _send(_Gift gift) async {
    final result = await _call(gift.memberId == null ? 'all' : 'member', {
      'id': gift.id,
      'amount': gift.amount,
      if (gift.memberId != null) 'memberId': gift.memberId,
      if (gift.uid != null) 'targetUid': gift.uid,
    });
    if (!mounted) return;
    setState(() {
      _pending = null;
      if (gift.memberId == null) {
        _bulk = _parseBulk(result);
        _allAmount.clear();
      } else {
        _memberAmount.clear();
        _memberId.clear();
        _notice = 'تم إهداء العضو ${gift.amount} كونز.';
      }
    });
    if (gift.memberId == null) await _resume();
  }

  Future<void> _resume() async {
    var bulk = _bulk;
    while (mounted && bulk != null && !bulk.done) {
      final result = await _call('continue', {'id': bulk.id});
      bulk = _parseBulk(result);
      if (mounted) setState(() => _bulk = bulk);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bulk = _bulk;
    final pending = _pending;
    final canSend = _loaded && !_busy && pending == null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إهداء الكونزات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_notice != null) Text(_notice!),
            if ((!_loaded || _error != null) && !_busy)
              OutlinedButton(onPressed: _load, child: const Text('تحديث الحالة')),
            if (pending != null && !_busy)
              OutlinedButton(
                onPressed: () => _run(() => _send(pending)),
                child: const Text('إعادة محاولة الإهداء السابق'),
              ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.groups_outlined),
              title: Text('إهداء للجميع'),
            ),
            TextField(
              controller: _allAmount,
              enabled: canSend,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'عدد الكونزات لكل عضو'),
            ),
            FilledButton(
              onPressed: canSend && (bulk == null || bulk.done)
                  ? () => _confirm(all: true)
                  : null,
              child: const Text('إهداء للجميع'),
            ),
            if (bulk != null)
              ListTile(
                title: Text(bulk.done ? 'اكتمل الإهداء الجماعي' : 'إهداء جماعي قيد التنفيذ'),
                subtitle: Text('${bulk.amount} كونز لكل عضو · وصل إلى ${bulk.delivered} عضو'),
                trailing: bulk.done ? null : TextButton(
                  onPressed: !_busy ? () => _run(_resume) : null,
                  child: const Text('استكمال'),
                ),
              ),
            const Divider(),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.person_outline),
              title: Text('إهداء لشخص'),
            ),
            TextField(
              controller: _memberId,
              enabled: canSend,
              decoration: const InputDecoration(labelText: 'آيدي العضو'),
            ),
            TextField(
              controller: _memberAmount,
              enabled: canSend,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'عدد الكونزات'),
            ),
            FilledButton(
              onPressed: canSend ? () => _confirm(all: false) : null,
              child: const Text('إهداء لشخص'),
            ),
          ],
        ),
      ),
    );
  }
}
