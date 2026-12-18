import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class ProfilePostsScreen extends StatefulWidget {
  const ProfilePostsScreen({super.key, required this.uid});

  final String uid;

  @override
  State<ProfilePostsScreen> createState() => _ProfilePostsScreenState();
}

class _ProfilePostsScreenState extends State<ProfilePostsScreen> {
  late final bool _mine = FirebaseAuth.instance.currentUser?.uid == widget.uid;
  late final _posts = FirebaseFirestore.instance
      .collection('profilePosts')
      .doc(widget.uid)
      .collection('entries');
  static final _beginning = Timestamp.fromMillisecondsSinceEpoch(0);
  late final _feed =
      (_mine
              ? _posts.orderBy('createdAt', descending: true)
              : _posts
                    .where('publicAt', isGreaterThan: _beginning)
                    .orderBy('publicAt', descending: true))
          .limit(50)
          .snapshots();
  bool _saving = false;

  Future<void> _edit([
    QueryDocumentSnapshot<Map<String, dynamic>>? post,
  ]) async {
    var text = post?.data()['text'] as String? ?? '';
    var visible = post?.data()['public'] == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(post == null ? 'منشور جديد' : 'تعديل المنشور'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: text,
                maxLength: 2000,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'اكتب منشورك'),
                onChanged: (value) => refresh(() => text = value),
              ),
              SwitchListTile(
                title: const Text('إظهار في ملفي للأعضاء'),
                value: visible,
                onChanged: (value) => refresh(() => visible = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(post == null ? 'نشر' : 'حفظ'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    final published = post?.data()['publicAt'] as Timestamp?;
    final fields = <String, dynamic>{
      'text': text.trim(),
      'public': visible,
      'publicAt': visible ? published ?? FieldValue.serverTimestamp() : null,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    await _write(() async {
      if (post == null) {
        await _posts.add({
          ...fields,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await post.reference.update(fields);
      }
    });
  }

  Future<void> _delete(QueryDocumentSnapshot<Map<String, dynamic>> post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المنشور؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) await _write(post.reference.delete);
  }

  Future<void> _write(Future<void> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ التغيير. حاول مرة أخرى.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_mine ? 'منشوراتي' : 'المنشورات')),
    floatingActionButton: _mine
        ? FloatingActionButton.extended(
            onPressed: _saving ? null : () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('منشور جديد'),
          )
        : null,
    body: StreamBuilder(
      stream: _feed,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('تعذّر تحميل المنشورات.'));
        }
        final posts = snapshot.data?.docs;
        if (posts == null)
          return const Center(child: CircularProgressIndicator());
        if (posts.isEmpty) {
          return Center(
            child: Text(
              _mine ? 'ما عندك منشورات بعد.' : 'لا توجد منشورات ظاهرة.',
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            final data = post.data();
            final created = (data['createdAt'] as Timestamp?)?.toDate();
            return Card(
              child: ListTile(
                title: SelectableText(data['text'] as String),
                subtitle: Text(
                  [
                    if (created != null)
                      MaterialLocalizations.of(context)
                          .formatShortDate(created),
                    if (_mine) data['public'] == true ? 'ظاهر للأعضاء' : 'خاص',
                  ].join(' · '),
                ),
                trailing: _mine
                    ? PopupMenuButton<bool>(
                        enabled: !_saving,
                        onSelected: (edit) =>
                            edit ? _edit(post) : _delete(post),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: true, child: Text('تعديل')),
                          PopupMenuItem(value: false, child: Text('حذف')),
                        ],
                      )
                    : null,
              ),
            );
          },
        );
      },
    ),
  );
}
