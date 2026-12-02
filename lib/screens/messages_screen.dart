// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/direct_chat_service.dart';
import '../services/friends_service.dart';
import '../widgets/friend_presence.dart';
import 'direct_chat_screen.dart';
import 'friends_screen.dart';
import 'message_notices_screen.dart';

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key, this.onJoinRoom, this.onJoinInvitedRoom});

  final JoinTrackedRoom? onJoinRoom;
  final JoinTrackedRoom? onJoinInvitedRoom;

  @override
  Widget build(BuildContext context) {
    final user = Firebase.apps.isEmpty
        ? null
        : FirebaseAuth.instance.currentUser;
    if (user == null)
      return const Center(child: Text('سجّل الدخول لفتح رسائلك.'));
    return _Inbox(
      key: ValueKey(user.uid),
      uid: user.uid,
      onJoinRoom: onJoinRoom,
      onJoinInvitedRoom: onJoinInvitedRoom,
    );
  }
}

class _Inbox extends StatefulWidget {
  const _Inbox({
    super.key,
    required this.uid,
    this.onJoinRoom,
    this.onJoinInvitedRoom,
  });
  final String uid;
  final JoinTrackedRoom? onJoinRoom;
  final JoinTrackedRoom? onJoinInvitedRoom;

  @override
  State<_Inbox> createState() => _InboxState();
}

class _InboxState extends State<_Inbox> {
  final _friends = FriendsService();
  late final _friendsList = _friends.watchFriends();
  late final _conversations = DirectChatService().conversations(widget.uid);
  final _profiles = <String, Future<Map<String, dynamic>?>>{};

  static const _background = Color(0xFF151021);
  static const _surface = Color(0xFF211A34);
  static const _outline = Color(0xFF4A3E64);
  static const _accent = Color(0xFFA77AFF);
  static const _muted = Color(0xFFCEC2DF);
  String _query = '';
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: ColoredBox(
      color: _background,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'الرسائل',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'رسالة جديدة والأصدقاء',
                  color: const Color(0xFFE9BD68),
                  icon: const Icon(Icons.edit_square, size: 28),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          FriendsScreen(onJoinRoom: widget.onJoinRoom),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search, color: _muted),
                hintText: 'ابحث في الرسائل',
                hintStyle: const TextStyle(color: _muted),
                filled: true,
                fillColor: _surface,
                border: _searchBorder(_outline),
                enabledBorder: _searchBorder(_outline),
                focusedBorder: _searchBorder(_accent),
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: 8,
                children: [
                  _filter('الكل', false),
                  _filter('غير المقروءة', true),
                ],
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder(
              stream: _conversations,
              builder: (context, snapshot) {
                final docs =
                    (snapshot.data?.docs ?? const []).where((doc) {
                      final data = doc.data();
                      return data['lastMessageAt'] is Timestamp &&
                          (!_unreadOnly ||
                              DirectChatService.unreadFor(data, widget.uid) >
                                  0);
                    }).toList()..sort(
                      (a, b) => (b.data()['lastMessageAt'] as Timestamp)
                          .compareTo(a.data()['lastMessageAt'] as Timestamp),
                    );
                final showLinks = _query.isEmpty && !_unreadOnly;
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount:
                      (docs.isEmpty ? 1 : docs.length) + (showLinks ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (showLinks &&
                        index == (docs.isEmpty ? 1 : docs.length)) {
                      return Column(
                        children: [_friendShortcuts(), _noticeLinks()],
                      );
                    }
                    if (docs.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: snapshot.hasError
                              ? const Text('تعذر تحميل المحادثات.')
                              : !snapshot.hasData
                              ? const CircularProgressIndicator()
                              : Text(
                                  _unreadOnly
                                      ? 'لا توجد رسائل غير مقروءة.'
                                      : 'ابدأ محادثة من قائمة الأصدقاء.',
                                ),
                        ),
                      );
                    }
                    final data = docs[index].data();
                    final members = data['memberIds'] as List<dynamic>;
                    final peer =
                        members.firstWhere((uid) => uid != widget.uid)
                            as String;
                    final message = data['lastMessage'] as String? ?? '';
                    final unread = DirectChatService.unreadFor(
                      data,
                      widget.uid,
                    );
                    final time = (data['lastMessageAt'] as Timestamp).toDate();
                    return FutureBuilder(
                      future: _profile(peer),
                      builder: (context, profile) {
                        final name =
                            profile.data?['displayName'] as String? ?? 'صديق';
                        final photo = profile.data?['photoUrl'] as String?;
                        final memberId =
                            profile.data?['memberId'] as String? ?? '';
                        if (!name.toLowerCase().contains(_query) &&
                            !message.toLowerCase().contains(_query) &&
                            !memberId.toLowerCase().contains(_query)) {
                          return const SizedBox.shrink();
                        }
                        return _messageCard(
                          uid: peer,
                          name: name,
                          photo: photo,
                          subtitle: message,
                          time: _formatTime(time),
                          unread: unread,
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );

  OutlineInputBorder _searchBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );

  Widget _filter(String label, bool unreadOnly) {
    final selected = _unreadOnly == unreadOnly;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: _accent,
      backgroundColor: _surface,
      side: BorderSide(color: selected ? _accent : _outline),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        color: selected ? _background : _muted,
        fontWeight: FontWeight.w700,
      ),
      onSelected: (_) => setState(() => _unreadOnly = unreadOnly),
    );
  }

  Future<Map<String, dynamic>?> _profile(String uid) =>
      _profiles.putIfAbsent(uid, () => _friends.loadPublicProfile(uid));

  String _arabicDigits(String value) => value.replaceAllMapped(
    RegExp('[0-9]'),
    (match) => '٠١٢٣٤٥٦٧٨٩'[int.parse(match[0]!)],
  );

  String _formatTime(DateTime timestamp) {
    final time = TimeOfDay.fromDateTime(timestamp);
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minutes = time.minute.toString().padLeft(2, '0');
    return '${_arabicDigits('$hour:$minutes')} ${time.period == DayPeriod.am ? 'ص' : 'م'}';
  }

  Widget _messageCard({
    required String uid,
    required String name,
    required String? photo,
    required String subtitle,
    String? time,
    int unread = 0,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: _surface,
      borderRadius: BorderRadius.circular(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => DirectChatScreen(
              peer: uid,
              name: name,
              onJoinRoom: widget.onJoinRoom,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: _outline,
                    foregroundImage: photo != null && photo.isNotEmpty
                        ? NetworkImage(photo)
                        : null,
                    child: const Icon(Icons.person_outline, color: _muted),
                  ),
                  PositionedDirectional(
                    start: 2,
                    bottom: 1,
                    child: FriendPresence(uid: uid, showText: false),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (time != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      time,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                    if (unread > 0) ...[
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 22,
                          minHeight: 22,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: const ShapeDecoration(
                          color: Color(0xFF8452DE),
                          shape: StadiumBorder(),
                        ),
                        child: Text(
                          _arabicDigits(unread > 99 ? '99+' : '$unread'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                )
              else
                const Icon(Icons.chat_bubble_outline, size: 20, color: _accent),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _noticeLinks() => Card(
    color: _surface,
    margin: const EdgeInsets.only(top: 10, bottom: 8),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final kind in MessageNoticeKind.values) ...[
          if (kind != MessageNoticeKind.rooms)
            const Divider(height: 1, indent: 62, endIndent: 16),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: _outline,
              foregroundColor: _accent,
              child: Icon(kind.icon),
            ),
            title: Text(
              kind.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => MessageNoticesScreen(
                  kind: kind,
                  onJoinRoom: widget.onJoinInvitedRoom,
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _friendShortcuts() => StreamBuilder(
    stream: _friendsList,
    builder: (context, snapshot) {
      final friends = snapshot.data?.docs.take(12).toList();
      if (snapshot.hasError || friends == null || friends.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Text(
              'الأصدقاء',
              style: TextStyle(color: _muted, fontWeight: FontWeight.w700),
            ),
          ),
          for (final friend in friends)
            FutureBuilder(
              future: _profile(friend.id),
              builder: (context, profile) => _messageCard(
                uid: friend.id,
                name: profile.data?['displayName'] as String? ?? 'صديق',
                photo: profile.data?['photoUrl'] as String?,
                subtitle: 'ابدأ محادثة',
              ),
            ),
        ],
      );
    },
  );
}
