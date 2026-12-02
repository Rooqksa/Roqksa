// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/direct_chat_service.dart';
import '../services/friends_service.dart';
import 'direct_chat_screen.dart';
import 'friends_screen.dart';

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key, this.onJoinRoom});

  final JoinTrackedRoom? onJoinRoom;

  @override
  Widget build(BuildContext context) {
    final user = Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;
    if (user == null) return const Center(child: Text('سجّل الدخول لفتح رسائلك.'));
    return _Inbox(key: ValueKey(user.uid), uid: user.uid, onJoinRoom: onJoinRoom);
  }
}

class _Inbox extends StatefulWidget {
  const _Inbox({super.key, required this.uid, this.onJoinRoom});
  final String uid;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<_Inbox> createState() => _InboxState();
}

class _InboxState extends State<_Inbox> {
  final _friends = FriendsService();
  late final _conversations = DirectChatService().conversations(widget.uid);
  final _profiles = <String, Future<Map<String, dynamic>?>>{};
  String _query = '';

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Column(children: [
      ListTile(
        title: Text('الرسائل', style: Theme.of(context).textTheme.headlineSmall),
        trailing: IconButton(
          tooltip: 'الأصدقاء وطلبات الصداقة',
          icon: const Icon(Icons.people_alt_outlined),
          onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => FriendsScreen(onJoinRoom: widget.onJoinRoom),
          )),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'ابحث في المحادثات',
          ),
          onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
        ),
      ),
      Expanded(child: StreamBuilder(
        stream: _conversations,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('تعذر تحميل المحادثات.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs.where((doc) => doc.data()['lastMessageAt'] is Timestamp).toList()
            ..sort((a, b) => (b.data()['lastMessageAt'] as Timestamp).compareTo(a.data()['lastMessageAt'] as Timestamp));
          if (docs.isEmpty) return const Center(child: Text('ابدأ محادثة من قائمة الأصدقاء.'));
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data();
              final members = data['memberIds'] as List<dynamic>;
              final peer = members.firstWhere((uid) => uid != widget.uid) as String;
              final message = data['lastMessage'] as String? ?? '';
              return FutureBuilder(
                future: _profiles.putIfAbsent(peer, () => _friends.loadPublicProfile(peer)),
                builder: (context, profile) {
                  final name = profile.data?['displayName'] as String? ?? 'صديق';
                  final photo = profile.data?['photoUrl'] as String?;
                  if (!name.toLowerCase().contains(_query) &&
                      !message.toLowerCase().contains(_query) &&
                      !(profile.data?['memberId'] as String? ?? '').contains(_query)) {
                    return const SizedBox.shrink();
                  }
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: photo != null && photo.isNotEmpty ? NetworkImage(photo) : null,
                      child: photo == null || photo.isEmpty ? const Icon(Icons.person) : null,
                    ),
                    title: Text(name),
                    subtitle: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                      builder: (_) => DirectChatScreen(peer: peer, name: name, onJoinRoom: widget.onJoinRoom),
                    )),
                  );
                },
              );
            },
          );
        },
      )),
    ]),
  );
}
