import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// Keep compatibility with the Flutter SDK versions used by mobile builds.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class VipSupportScreen extends StatefulWidget {
  const VipSupportScreen({super.key, this.owner = false});

  final bool owner;

  @override
  State<VipSupportScreen> createState() => _VipSupportScreenState();
}

class _VipSupportScreenState extends State<VipSupportScreen> {
  final _message = TextEditingController();
  late final _uid = FirebaseAuth.instance.currentUser!.uid;
  final _requests = FirebaseFirestore.instance.collection('vipSupportRequests');
  late final _feed =
      (widget.owner
              ? _requests.where('state', isEqualTo: 'open')
              : _requests.where('uid', isEqualTo: _uid))
          .snapshots();
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final body = _message.text.trim();
    if (_busy || body.isEmpty) return;
    await _run(() async {
      await _requests.add({
        'uid': _uid,
        'body': body,
        'state': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) _message.clear();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذّر حفظ طلب الدعم.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('دعم VIP')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!widget.owner) ...[
          TextField(
            controller: _message,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'اكتب طلبك'),
          ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: const Text('إرسال الطلب'),
          ),
          const Divider(),
        ],
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _feed,
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('تعذّر تحميل الطلبات.');
            final docs = snapshot.data?.docs.toList();
            if (docs == null) return const LinearProgressIndicator();
            docs.sort((a, b) {
              final first = a.data()['createdAt'] as Timestamp?;
              final second = b.data()['createdAt'] as Timestamp?;
              return (second?.millisecondsSinceEpoch ?? 0).compareTo(
                first?.millisecondsSinceEpoch ?? 0,
              );
            });
            if (docs.isEmpty) return const Text('ما فيه طلبات دعم.');
            return Column(
              children: [
                for (final doc in docs)
                  ListTile(
                    title: Text(doc.data()['body'] as String),
                    subtitle: Text(
                      widget.owner
                          ? doc.data()['uid'] as String
                          : doc.data()['state'] == 'closed'
                          ? 'مغلق'
                          : 'قيد المراجعة',
                    ),
                    trailing: widget.owner
                        ? TextButton(
                            onPressed: _busy
                                ? null
                                : () => _run(
                                    () => doc.reference.update({
                                      'state': 'closed',
                                      'closedAt': FieldValue.serverTimestamp(),
                                    }),
                                  ),
                            child: const Text('إغلاق'),
                          )
                        : null,
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
