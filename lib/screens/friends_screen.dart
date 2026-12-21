// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../services/friends_service.dart';
import '../widgets/friend_presence.dart';
import '../widgets/burgundy_theme.dart';
import 'public_profile_screen.dart';
import 'direct_chat_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({
    super.key,
    this.onJoinRoom,
    this.startAtAddFriend = false,
  });
  final bool startAtAddFriend;
  final JoinTrackedRoom? onJoinRoom;
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}
class _FriendsScreenState extends State<FriendsScreen>
    with SingleTickerProviderStateMixin {
  final FriendsService _service = FriendsService();
  final TextEditingController _idController = TextEditingController();
  static const _requestsTab = 1;
  late final TabController _tabs;
  Timer? _requestsTimer;
  Future<PendingFriendRequests>? _requests;
  bool _loadingRequests = false;
  final _requestProfiles = <String, Future<Map<String, dynamic>?>>{};
  final _responding = <String>{};
  final _friendProfiles = <String, Future<Map<String, dynamic>?>>{};
  late final _friends = _service.watchFriends();
  String _friendFilter = '';
  Future<Map<String, dynamic>>? _search;
  bool _working = false;
  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 3,
      initialIndex: widget.startAtAddFriend ? 2 : 0,
      vsync: this,
    )..addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _requestsTimer?.cancel();
    _tabs.dispose();
    _idController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabs.index != _requestsTab) {
      _requestsTimer?.cancel();
      _requestsTimer = null;
      return;
    }
    if (_requestsTimer != null) return;
    unawaited(_refreshRequests());
    _requestsTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_refreshRequests());
      }
    });
  }

  Future<void> _refreshRequests({bool afterResponse = false}) async {
    final previous = _requests;
    if (_loadingRequests && !afterResponse) {
      if (previous != null) await _waitForRequests(previous);
      return;
    }
    final next = _service.pendingRequests();
    setState(() {
      _requests = next;
      _loadingRequests = true;
    });
    await _waitForRequests(next);
    if (identical(_requests, next)) _loadingRequests = false;
  }

  Future<void> _waitForRequests(Future<PendingFriendRequests> requests) async {
    try {
      await requests;
    } catch (_) {
      // FutureBuilder shows the error and lets the user retry.
    }
  }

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
        unawaited(_refreshRequests(afterResponse: true));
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

  Future<void> _cancel(String id) async {
    if (_responding.contains(id)) return;
    setState(() => _responding.add(id));
    try {
      await _service.cancelRequest(id);
      if (mounted) await _refreshRequests(afterResponse: true);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر سحب الطلب.')),
      );
    } finally {
      if (mounted) setState(() => _responding.remove(id));
    }
  }

  void _openProfile(String uid) {
    Navigator.of(context).push(ThemedPageRoute<void>(page: 'PublicProfileScreen',
      builder: (_) => PublicProfileScreen(userId: uid, onJoinRoom: widget.onJoinRoom),
    ));
  }
  @override
  Widget build(BuildContext context) => Theme(
    data: BurgundyTheme.of(context),
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأصدقاء'),
          bottom: TabBar(
            controller: _tabs,
            tabs: const [
              Tab(text: 'أصدقائي'),
              Tab(text: 'الطلبات'),
              Tab(text: 'إضافة صديق'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [_friendsList(), _requestsList(), _searchPanel()],
        ),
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
        title: Text(data['displayName'] as String? ?? 'عضو همس الخليج'),
        subtitle: Text('ID: $memberId'),
        trailing: FilledButton(onPressed: _working || memberId.isEmpty ? null : () => _send(memberId), child: const Text('إضافة')),
      ));
    }),
  ]);
  Widget _friendsList() => Column(children: [
    Padding(
      padding: const EdgeInsets.all(12),
      child: TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'ابحث عن صديق بالاسم أو المعرّف',
        ),
        onChanged: (value) => setState(() => _friendFilter = value.trim().toLowerCase()),
      ),
    ),
    Expanded(child: StreamBuilder(
      stream: _friends,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الأصدقاء.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('لم تضف أصدقاء بعد.'));
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final friend = docs[index].id;
            return FutureBuilder(
              future: _friendProfiles.putIfAbsent(friend, () => _service.loadPublicProfile(friend)),
              builder: (context, profile) {
                final name = profile.data?['displayName'] as String? ?? 'عضو';
                final id = profile.data?['memberId'] as String?;
                final photo = profile.data?['photoUrl'] as String?;
                if (!name.toLowerCase().contains(_friendFilter) &&
                    !(id ?? '').toLowerCase().contains(_friendFilter)) return const SizedBox.shrink();
                return Card(child: ListTile(
                  onTap: () => _openProfile(friend),
                  leading: CircleAvatar(
                    backgroundImage: photo != null && photo.isNotEmpty ? NetworkImage(photo) : null,
                    child: photo == null || photo.isEmpty ? const Icon(Icons.person) : null,
                  ),
                  title: Text(name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (id != null) Text('ID: $id', textDirection: TextDirection.ltr),
                      FriendPresence(uid: friend),
                    ],
                  ),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'راسل $name',
                      icon: const Icon(Icons.chat_bubble_outline),
                      onPressed: () => Navigator.of(context).push<void>(ThemedPageRoute(page: 'DirectChatScreen',
                        builder: (_) => DirectChatScreen(peer: friend, name: name, onJoinRoom: widget.onJoinRoom),
                      )),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (_) async {
                        try {
                          await _service.removeFriend(friend);
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم حذف الصديق.')),
                          );
                        } catch (error) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(_message(error))),
                          );
                        }
                      },
                      itemBuilder: (_) => const [PopupMenuItem(value: 'remove', child: Text('حذف الصديق'))],
                    ),
                  ]),
                ));
              },
            );
          },
        );
      },
    )),
  ]);

  Widget _requestsList() => FutureBuilder<PendingFriendRequests>(
    future: _requests,
    builder: (context, snapshot) {
      final requests = snapshot.data;
      return RefreshIndicator(
        onRefresh: _refreshRequests,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          children: [
            if (requests != null) ...[
              _requestSection(requests.incoming, incoming: true),
              _requestSection(requests.outgoing, incoming: false),
            ] else if (snapshot.connectionState == ConnectionState.done)
              ListTile(
                title: const Text('تعذر تحميل طلبات الصداقة.'),
                trailing: TextButton(
                  onPressed: _refreshRequests,
                  child: const Text('إعادة المحاولة'),
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      );
    },
  );

  Widget _requestSection(List<PendingFriendRequest> requests, {required bool incoming}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(incoming ? 'طلبات واردة' : 'طلبات مرسلة',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        if (requests.isEmpty)
          ListTile(title: Text(incoming ? 'لا توجد طلبات واردة.' : 'لا توجد طلبات مرسلة.'))
        else
          for (final request in requests)
            _requestTile(request, incoming: incoming),
      ],
    );
  }

  Widget _requestTile(PendingFriendRequest request, {required bool incoming}) {
    final uid = request.uid;
    final busy = _responding.contains(request.id);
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
                onPressed: busy ? null : () => _respond(request.id, accept: true),
                icon: const Icon(Icons.check_circle, color: Colors.green),
              ),
              IconButton(
                tooltip: 'رفض',
                onPressed: busy ? null : () => _respond(request.id, accept: false),
                icon: const Icon(Icons.cancel, color: Colors.redAccent),
              ),
            ])
          : TextButton(
              onPressed: busy ? null : () => _cancel(request.id),
              child: const Text('سحب الطلب'),
            ),
    ));
  }
}
