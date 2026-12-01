// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/friends_service.dart';
import 'public_profile_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}
class _FriendsScreenState extends State<FriendsScreen> {
  final FriendsService _service = FriendsService();
  final TextEditingController _idController = TextEditingController();
  late final _incoming = _service.watchIncoming();
  late final _outgoing = _service.watchOutgoing();
  final _requestProfiles = <String, Future<Map<String, dynamic>?>>{};
  final _responding = <String>{};
  Future<Map<String, dynamic>>? _search;
  bool _working = false;
  @override
  void dispose() { _idController.dispose(); super.dispose(); }
  void _searchMember() {
    FocusScope.of(context).unfocus();
    setState(() => _search = _service.findByMemberId(_idController.text));
  }
  Future<void> _send(String memberId) async {
    setState(() => _working = true);
    try {
      final status = await _service.sendRequest(memberId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'accepted' ? 'هذا العضو صديقك بالفعل.' : 'تم إرسال طلب الصداقة.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(error))));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }
  String _message(Object error) {
    final text = error.toString();
    if (text.contains('not-found')) return 'لم يتم العثور على هذا المعرّف.';
    return text.replaceFirst('Exception: ', '');
  }
  Future<void> _respond(String id, {required bool accept}) async {
    if (_responding.contains(id)) return;
    setState(() => _responding.add(id));
    try {
      await _service.respond(id, accept: accept);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(accept ? 'تم قبول طلب الصداقة.' : 'تم رفض طلب الصداقة.'),
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديث الطلب. أعد المحاولة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _responding.remove(id));
    }
  }

  void _openProfile(String uid) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PublicProfileScreen(userId: uid),
    ));
  }
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: const Text('الأصدقاء'), bottom: const TabBar(tabs: [Tab(text: 'أصدقائي'), Tab(text: 'الطلبات'), Tab(text: 'إضافة صديق')])),
        body: TabBarView(children: [_friendsList(), _requestsList(), _searchPanel()]),
      ),
    ),
  );
  Widget _searchPanel() => ListView(padding: const EdgeInsets.all(18), children: [
    const Text('ابحث عن صديق بالأيدي الأصلي أو المميز', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    TextField(controller: _idController, keyboardType: TextInputType.text, maxLength: 24, autocorrect: false, enableSuggestions: false,
      decoration: const InputDecoration(labelText: 'الأيدي: 777 أو KING أو الملك', prefixIcon: Icon(Icons.numbers), border: OutlineInputBorder()),
      onSubmitted: (_) => _searchMember()),
    FilledButton.icon(onPressed: _working ? null : _searchMember, icon: const Icon(Icons.search), label: const Text('بحث')),
    if (_search != null) FutureBuilder<Map<String, dynamic>>(future: _search, builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
      if (snapshot.hasError) return Padding(padding: const EdgeInsets.all(16), child: Text(_message(snapshot.error!), textAlign: TextAlign.center));
      final data = snapshot.data!;
      final memberId = data['memberId'] as String? ?? '';
      final photo = data['photoUrl'] as String?;
      final uid = data['uid'] as String?;
      return Card(child: ListTile(
        onTap: uid == null ? null : () => _openProfile(uid),
        leading: CircleAvatar(backgroundImage: photo != null && photo.isNotEmpty ? NetworkImage(photo) : null, child: photo == null || photo.isEmpty ? const Icon(Icons.person) : null),
        title: Text(data['displayName'] as String? ?? 'عضو Roqksa'),
        subtitle: Text('ID: $memberId'),
        trailing: FilledButton(onPressed: _working || memberId.isEmpty ? null : () => _send(memberId), child: const Text('إضافة')),
      ));
    }),
  ]);
  Widget _friendsList() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: _service.watchFriends(), builder: (context, snapshot) {
    if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الأصدقاء.'));
    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
    final docs = snapshot.data!.docs;
    if (docs.isEmpty) return const Center(child: Text('لم تضف أصدقاء بعد. ابحث بالأيدي الأصلي أو المميز.'));
    return ListView.builder(padding: const EdgeInsets.all(12), itemCount: docs.length, itemBuilder: (context, index) {
      final friendUid = docs[index].id;
      return FutureBuilder<Map<String, dynamic>?>(future: _service.loadPublicProfile(friendUid), builder: (context, profile) {
        final data = profile.data;
        return Card(child: ListTile(
          onTap: () => _openProfile(friendUid),
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(data?['displayName'] as String? ?? 'عضو'),
          subtitle: Text('ID: ${data?['memberId'] ?? '—'}'),
          trailing: PopupMenuButton<String>(
            onSelected: (value) async {
              if (value != 'remove') return;
              try {
                await _service.removeFriend(friendUid);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف الصديق.')));
              } catch (error) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(error))));
              }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'remove', child: Text('حذف الصديق'))],
          ),
        ));
      });
    });
  });
  Widget _requestsList() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _incoming,
    builder: (context, incoming) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _outgoing,
      builder: (context, outgoing) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _requestSection(incoming, incoming: true),
          _requestSection(outgoing, incoming: false),
        ],
      ),
    ),
  );

  Widget _requestSection(
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot,
    {required bool incoming}
  ) {
    final docs = (snapshot.data?.docs ?? []).where((doc) {
      final data = doc.data();
      final uid = data[incoming ? 'senderUid' : 'recipientUid'];
      return data['status'] == 'pending' && uid is String && uid.isNotEmpty;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(incoming ? 'طلبات واردة' : 'طلبات مرسلة',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        if (snapshot.hasError)
          const ListTile(title: Text('تعذر تحميل هذه الطلبات.'))
        else if (!snapshot.hasData && snapshot.connectionState != ConnectionState.done)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (docs.isEmpty)
          ListTile(title: Text(incoming ? 'لا توجد طلبات واردة.' : 'لا توجد طلبات مرسلة.'))
        else
          for (final doc in docs)
            _requestTile(doc, incoming: incoming),
      ],
    );
  }

  Widget _requestTile(QueryDocumentSnapshot<Map<String, dynamic>> doc, {required bool incoming}) {
    final uid = doc.data()[incoming ? 'senderUid' : 'recipientUid'] as String;
    final busy = _responding.contains(doc.id);
    return Card(child: ListTile(
      onTap: () => _openProfile(uid),
      title: FutureBuilder<Map<String, dynamic>?>(
        future: _requestProfiles.putIfAbsent(uid, () => _service.loadPublicProfile(uid)),
        builder: (context, snapshot) => Text(snapshot.data?['displayName'] as String? ?? 'عضو'),
      ),
      subtitle: Text(incoming ? 'يريد إضافتك صديقاً' : 'بانتظار الرد'),
      trailing: incoming
          ? Wrap(spacing: 4, children: [
              IconButton(
                tooltip: 'قبول',
                onPressed: busy ? null : () => _respond(doc.id, accept: true),
                icon: const Icon(Icons.check_circle, color: Colors.green),
              ),
              IconButton(
                tooltip: 'رفض',
                onPressed: busy ? null : () => _respond(doc.id, accept: false),
                icon: const Icon(Icons.cancel, color: Colors.redAccent),
              ),
            ])
          : const Icon(Icons.hourglass_top),
    ));
  }
}
