// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../widgets/friend_presence.dart';
import 'direct_chat_screen.dart';
import 'public_profile_screen.dart';
import 'room_tracking_notices_screen.dart';

enum MessageNoticeKind {
  rooms('إشعارات الغرف', Icons.meeting_room_outlined),
  tracking('طلبات التتبّع', Icons.visibility_outlined),
  friends('طلبات الصداقة', Icons.person_add_alt_1_outlined),
  system('إشعارات النظام', Icons.notifications_outlined);

  const MessageNoticeKind(this.title, this.icon);
  final String title;
  final IconData icon;

  String get colorsPage => switch (this) {
        rooms => 'RoomInvites',
        tracking => 'RoomTrackingNoticesScreen',
        friends => 'FriendRequests',
        system => 'SystemNotices',
      };
}

class MessageNoticesScreen extends StatelessWidget {
  const MessageNoticesScreen({
    super.key,
    required this.kind,
    this.onJoinRoom,
  });

  final MessageNoticeKind kind;
  final JoinTrackedRoom? onJoinRoom;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (kind == MessageNoticeKind.tracking && uid != null) {
      return RoomTrackingNoticesScreen(uid: uid);
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(kind.title)),
        body: kind == MessageNoticeKind.friends
            ? const _FriendHistory()
            : kind == MessageNoticeKind.tracking
                ? const Center(child: Text('سجّل الدخول لعرض طلبات التتبّع.'))
                : _NoticeFeed(kind: kind, onJoinRoom: onJoinRoom),
      ),
    );
  }
}

class _FriendHistory extends StatefulWidget {
  const _FriendHistory();

  @override
  State<_FriendHistory> createState() => _FriendHistoryState();
}

class _FriendHistoryState extends State<_FriendHistory> {
  final _service = FriendsService();
  final _profiles = <String, Future<Map<String, dynamic>?>>{};
  final _busy = <String>{};
  late var _requests = _service.requestHistory();

  Future<void> _refresh() async {
    final future = _service.requestHistory();
    setState(() => _requests = future);
    try {
      await future;
    } catch (_) {
      // FutureBuilder displays the loading error.
    }
  }

  Future<void> _change(FriendRequestEvent event, {bool? accept}) async {
    if (!_busy.add(event.id)) return;
    setState(() {});
    try {
      if (accept == null) {
        await _service.cancelRequest(event.id);
      } else {
        await _service.respond(event.id, accept: accept);
      }
      if (mounted) await _refresh();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديث الطلب. أعد المحاولة.')),
        );
    } finally {
      if (mounted) setState(() => _busy.remove(event.id));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _requests,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return Center(
                child: TextButton(
              onPressed: _refresh,
              child: const Text('تعذر تحميل الطلبات. إعادة المحاولة'),
            ));
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final requests = snapshot.data!.toList()
            ..sort((a, b) {
              final first =
                  (a.updatedAt ?? a.createdAt)?.millisecondsSinceEpoch ?? 0;
              final second =
                  (b.updatedAt ?? b.createdAt)?.millisecondsSinceEpoch ?? 0;
              return second.compareTo(first);
            });
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              separatorBuilder: (_, index) =>
                  const Divider(height: 1, indent: 66, endIndent: 16),
              itemCount: requests.isEmpty ? 1 : requests.length,
              itemBuilder: (context, index) => requests.isEmpty
                  ? const ListTile(title: Text('لا توجد طلبات صداقة حتى الآن.'))
                  : _requestTile(requests[index]),
            ),
          );
        },
      );

  Widget _requestTile(FriendRequestEvent event) => FutureBuilder(
        future: _profiles.putIfAbsent(
            event.uid, () => _service.loadPublicProfile(event.uid)),
        builder: (context, snapshot) {
          final name = snapshot.data?['displayName'] as String? ?? 'عضو';
          final photo = snapshot.data?['photoUrl'] as String?;
          final outgoingAccepted =
              !event.incoming && event.status == 'accepted';
          final title = event.incoming
              ? 'أرسل لك $name طلب صداقة'
              : outgoingAccepted
                  ? 'قبل $name طلب صداقتك'
                  : 'أرسلت إلى $name طلب صداقة';
          final date = event.incoming || event.status == 'pending'
              ? event.createdAt ?? event.updatedAt
              : event.updatedAt ?? event.createdAt;
          final enabled = !_busy.contains(event.id);
          return ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
            leading: CircleAvatar(
              foregroundImage: photo != null && photo.isNotEmpty
                  ? NetworkImage(photo)
                  : null,
              child: const Icon(Icons.person_outline),
            ),
            onTap: () => Navigator.of(context).push<void>(ThemedPageRoute(
              page: 'PublicProfileScreen',
              builder: (_) => PublicProfileScreen(userId: event.uid),
            )),
            title: Text(title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (date != null)
                  Text(formatElapsed(DateTime.now().difference(date))),
                if (event.status == 'pending')
                  if (event.incoming)
                    Wrap(spacing: 6, children: [
                      TextButton(
                          onPressed: enabled
                              ? () => _change(event, accept: true)
                              : null,
                          child: const Text('قبول')),
                      TextButton(
                          onPressed: enabled
                              ? () => _change(event, accept: false)
                              : null,
                          child: const Text('رفض')),
                    ])
                  else
                    TextButton(
                        onPressed: enabled ? () => _change(event) : null,
                        child: const Text('سحب الطلب'))
                else if (!outgoingAccepted)
                  Text(event.status == 'accepted'
                      ? 'تم قبول الطلب'
                      : 'تم رفض الطلب'),
              ],
            ),
          );
        },
      );
}

class _NoticeFeed extends StatefulWidget {
  const _NoticeFeed({required this.kind, this.onJoinRoom});

  final MessageNoticeKind kind;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<_NoticeFeed> createState() => _NoticeFeedState();
}

class _NoticeFeedState extends State<_NoticeFeed> {
  late final _accountCreated =
      FirebaseAuth.instance.currentUser?.metadata.creationTime;
  late final _notices = _watch();
  bool get _rooms => widget.kind == MessageNoticeKind.rooms;

  Stream<QuerySnapshot<Map<String, dynamic>>> _watch() {
    final db = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    final collection = _rooms
        ? db.collection('users').doc(uid).collection('roomNotices')
        : db.collection('systemNotices');
    return collection
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
  }

  Future<void> _join(String roomId) async {
    try {
      await widget.onJoinRoom?.call(roomId);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('هذه الدعوة لم تعد متاحة.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _notices,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(child: Text('تعذر تحميل الإشعارات.'));
          final docs = snapshot.data?.docs;
          if (docs == null)
            return const Center(child: CircularProgressIndicator());
          final accountCreated = _rooms ? null : _accountCreated;
          if (docs.isEmpty && accountCreated == null)
            return Center(
                child: Text(
              _rooms
                  ? 'لا توجد دعوات غرف حتى الآن.'
                  : 'لا توجد إشعارات نظام حتى الآن.',
            ));
          return ListView(children: [
            for (final doc in docs)
              _noticeTile(
                title: _rooms
                    ? doc.data()['sharedBy'] != null
                        ? 'شارك معك صديق روم ${doc.data()['roomName']}'
                        : 'دعوة لدخول ${doc.data()['roomName']}'
                    : doc.data()['title'] as String? ?? 'إشعار من روّقكسا',
                body: _rooms ? null : doc.data()['body'] as String?,
                date: (doc.data()['createdAt'] as Timestamp?)?.toDate(),
                onTap: _rooms && widget.onJoinRoom != null
                    ? () => _join(doc.id)
                    : null,
              ),
            if (accountCreated != null)
              _noticeTile(
                  title: 'تم إنشاء حسابك في روّقكسا', date: accountCreated),
          ]);
        },
      );

  Widget _noticeTile(
          {required String title,
          String? body,
          DateTime? date,
          VoidCallback? onTap}) =>
      ListTile(
        leading: CircleAvatar(child: Icon(widget.kind.icon)),
        title: Text(title),
        subtitle:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (body != null && body.isNotEmpty) Text(body),
          if (date != null)
            Text(formatElapsed(DateTime.now().difference(date))),
        ]),
        trailing: onTap == null ? null : const Icon(Icons.chevron_left),
        onTap: onTap,
      );
}
