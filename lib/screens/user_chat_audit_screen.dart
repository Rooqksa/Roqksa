// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

typedef _Record = Map<String, dynamic>;

class UserChatAuditScreen extends StatefulWidget {
  const UserChatAuditScreen({
    super.key,
    this.initialUserId,
    required this.buildBanControl,
  });

  final String? initialUserId;
  final Widget Function(String uid) buildBanControl;

  @override
  State<UserChatAuditScreen> createState() => _UserChatAuditScreenState();
}

class _UserChatAuditScreenState extends State<UserChatAuditScreen> {
  final _form = GlobalKey<FormState>();
  late final _memberId = TextEditingController(text: widget.initialUserId);
  final _reason = TextEditingController();
  late String _searchedId;
  late String _reviewReason;
  _Record? _subject;
  _Record? _conversation;
  _Record? _nextChats;
  _Record? _nextMessages;
  final _chats = <_Record>[];
  final _messages = <_Record>[];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _memberId.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        _error = error is StateError
            ? error.message
            : 'تعذّر إكمال الفحص. أعد المحاولة.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<_Record> _call(String action, _Record body) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || auth.currentUser?.uid != user?.uid) {
      throw StateError('سجّل الدخول بحساب المالك.');
    }
    final response = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/owner/message-audit/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({...body, 'reason': _reviewReason}),
        )
        .timeout(const Duration(seconds: 20));
    if (auth.currentUser?.uid != user?.uid) {
      throw StateError('تغيّر الحساب.');
    }
    final result = jsonDecode(response.body);
    if (response.statusCode != 200 || result is! _Record) {
      throw StateError(
        result is Map && result['error'] is String
            ? result['error'] as String
            : 'تعذّر تحميل نتائج الفحص.',
      );
    }
    return result;
  }

  Future<void> _search() async {
    if (_busy || _form.currentState?.validate() != true) return;
    FocusScope.of(context).unfocus();
    _searchedId = _memberId.text.trim();
    _reviewReason = _reason.text.trim();
    _subject = null;
    _conversation = null;
    _nextChats = null;
    _nextMessages = null;
    _chats.clear();
    _messages.clear();
    await _loadChats();
  }

  Future<void> _loadChats() => _run(() async {
    final result = await _call('conversations', {
      'memberId': _searchedId,
      'cursor': _nextChats,
      if (_subject != null) 'expectedUid': _subject!['uid'],
    });
    if (!mounted) return;
    _subject = result['subject'] as _Record;
    _chats.addAll((result['conversations'] as List).cast<_Record>());
    _nextChats = result['next'] as _Record?;
  });

  Future<void> _loadMessages(_Record conversation, {bool more = false}) =>
      _run(() async {
        final result = await _call('messages', {
          'uid': _subject!['uid'],
          'id': conversation['id'],
          'group': conversation['group'],
          if (more) 'cursor': _nextMessages,
        });
        if (!mounted) return;
        _conversation = conversation;
        if (!more) _messages.clear();
        _messages.addAll((result['messages'] as List).cast<_Record>());
        _nextMessages = result['next'] as _Record?;
      });

  String _person(_Record person) {
    final name = person['name'] as String? ?? 'عضو';
    final id = person['memberId'] as String? ?? '';
    return id.isEmpty ? name : '$name · ID $id';
  }

  String _people(_Record chat) =>
      (chat['people'] as List).cast<_Record>().map(_person).join('، ');

  String? _time(BuildContext context, Object? value) {
    final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
    if (date == null) return null;
    final labels = MaterialLocalizations.of(context);
    return '${labels.formatShortDate(date)} · ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }

  @override
  Widget build(BuildContext context) {
    final subject = _subject;
    final current = _conversation;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('فحص رسائل مستخدم')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Form(
                key: _form,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _memberId,
                      enabled: !_busy,
                      maxLength: 24,
                      decoration: const InputDecoration(
                        labelText: 'معرّف العضو',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'أدخل معرّف العضو.'
                          : null,
                    ),
                    TextFormField(
                      controller: _reason,
                      enabled: !_busy,
                      maxLength: 240,
                      decoration: const InputDecoration(labelText: 'سبب الفحص'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'اكتب سبب الفحص.'
                          : null,
                    ),
                    FilledButton.icon(
                      onPressed: _busy ? null : _search,
                      icon: const Icon(Icons.search),
                      label: const Text('فحص'),
                    ),
                  ],
                ),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (subject != null) ...[
                ListTile(
                  title: Text(_person(subject)),
                  subtitle: const Text('الحساب الذي يجري فحصه'),
                ),
                widget.buildBanControl(subject['uid'] as String),
                if (current == null) ...[
                  const Divider(),
                  const ListTile(title: Text('المحادثات والأطراف')),
                  if (_chats.isEmpty)
                    const ListTile(title: Text('لا توجد محادثات لهذا العضو.')),
                  for (final chat in _chats)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.forum_outlined),
                        title: Text(_people(chat)),
                        subtitle: switch (_time(
                          context,
                          chat['lastMessageAt'],
                        )) {
                          final date? => Text(date),
                          null => null,
                        },
                        onTap: _busy ? null : () => _loadMessages(chat),
                      ),
                    ),
                  if (_nextChats != null)
                    OutlinedButton(
                      onPressed: _busy ? null : _loadChats,
                      child: const Text('مزيد من المحادثات'),
                    ),
                ] else ...[
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _conversation = null;
                            _error = null;
                          }),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('الرجوع إلى المحادثات'),
                  ),
                  ListTile(
                    title: Text(_people(current)),
                    subtitle: const Text('سجل المحادثة'),
                  ),
                  if (_messages.isEmpty)
                    const ListTile(
                      title: Text('لا توجد رسائل في هذه المحادثة.'),
                    ),
                  for (final message in _messages)
                    _MessageCard(
                      message: message,
                      uid: subject['uid'] as String,
                      date: _time(context, message['time']),
                    ),
                  if (_nextMessages != null)
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _loadMessages(current, more: true),
                      child: const Text('مزيد من الرسائل'),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, required this.uid, this.date});

  final _Record message;
  final String uid;
  final String? date;

  @override
  Widget build(BuildContext context) {
    final sender = message['sender'] as _Record;
    final outgoing = sender['uid'] == uid;
    final name = sender['name'] as String;
    final id = sender['memberId'] as String;
    final text = message['text'] as String;
    return Card(
      child: ListTile(
        leading: Icon(outgoing ? Icons.arrow_upward : Icons.arrow_downward),
        title: Text(outgoing ? 'صادرة من $name' : 'واردة من $name'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (id.isNotEmpty || date != null)
              Text(
                [
                  if (id.isNotEmpty) 'ID $id',
                  if (date != null) date!,
                ].join(' · '),
              ),
            SelectableText(text.isEmpty ? 'مرفق في المحادثة' : text),
          ],
        ),
      ),
    );
  }
}
