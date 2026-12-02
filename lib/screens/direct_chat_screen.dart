// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/direct_chat_service.dart';
import '../services/room_tracking_service.dart';
import '../widgets/friend_presence.dart';
import 'public_profile_screen.dart';

typedef JoinTrackedRoom = Future<void> Function(String roomId);

class DirectChatScreen extends StatefulWidget {
  const DirectChatScreen({
    super.key,
    required this.peer,
    required this.name,
    this.onJoinRoom,
  });

  final String peer;
  final String name;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final _service = DirectChatService();
  final _draft = TextEditingController();
  final _focus = FocusNode();
  late final _uid = FirebaseAuth.instance.currentUser!.uid;
  final _tracking = RoomTrackingService();
  late final _settings = _tracking.profile(_uid).snapshots();
  bool _changingPrivacy = false;
  late Future<Stream<QuerySnapshot<Map<String, dynamic>>>> _messages = _open();
  late DocumentReference<Map<String, dynamic>> _chat;
  ChatDocument? _reply;
  bool _mention = false;
  bool _sending = false;
  bool _markingRead = false;
  int _readThrough = 0;

  Future<Stream<QuerySnapshot<Map<String, dynamic>>>> _open() async {
    _chat = await _service.open(_uid, widget.peer);
    return _chat.collection('messages').orderBy('createdAt', descending: true)
        .limit(100).snapshots();
  }

  @override
  void dispose() {
    _draft.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _markVisibleMessages(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    if (_markingRead || ModalRoute.isCurrentOf(context) != true) return;
    var latest = _readThrough;
    for (final doc in docs) {
      final data = doc.data();
      final sequence = data['sequence'];
      if (data['senderId'] == widget.peer && sequence is int && sequence > latest) latest = sequence;
    }
    if (latest == _readThrough) return;
    _markingRead = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
        await _service.markRead(_chat, _uid, latest);
        _readThrough = latest;
      } catch (_) {
        // A later snapshot can retry.
      } finally {
        if (mounted) {
          _markingRead = false;
          if (_readThrough == latest) setState(() {});
        }
      }
    });
  }

  Future<void> _send() async {
    final value = _draft.text.trim();
    if (value.isEmpty || value.length > 2000 || _sending) return;
    setState(() => _sending = true);
    try {
      await _service.send(_chat, _uid, value,
        mentionUid: _mention ? widget.peer : null, replyId: _reply?.id);
      if (!mounted) return;
      if (_draft.text.trim() == value) _draft.clear();
      setState(() {
        _reply = null;
        _mention = false;
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال الرسالة. تحقق من اتصالك ومن استمرار الصداقة.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _trackingAction(bool allow) async {
    if (_changingPrivacy) return;
    setState(() => _changingPrivacy = true);
    try {
      if (allow) {
        await _tracking.allowFriend(_uid, widget.peer);
      } else {
        await _tracking.setVisibility(_uid, false);
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(allow ? 'سمحت لهذا الصديق برؤية رومك العام.' : 'تم إخفاء تتبّع رومك.'),
      ));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحديث إعداد التتبع.')),
      );
    } finally {
      if (mounted) setState(() => _changingPrivacy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        actions: [
          StreamBuilder(
            stream: _settings,
            builder: (context, snapshot) {
              final enabled = snapshot.data?.data()?['roomTrackingAllowed'] == true;
              return PopupMenuButton<bool>(
                tooltip: 'إعدادات المحادثة',
                enabled: !_changingPrivacy && snapshot.hasData && !snapshot.hasError,
                onSelected: _trackingAction,
                itemBuilder: (_) => [
                  const PopupMenuItem(value: true, child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_outlined),
                    title: Text('السماح لهذا الصديق بالتتبّع'),
                  )),
                  PopupMenuItem(value: false, enabled: enabled, child: const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_off_outlined),
                    title: Text('إخفاء التتبّع'),
                    subtitle: Text('عن جميع الأصدقاء'),
                  )),
                ],
              );
            },
          ),
        ],
        title: TextButton(
          onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => PublicProfileScreen(userId: widget.peer),
          )),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              FriendPresence(uid: widget.peer),
            ],
          ),
        ),
      ),
      body: FutureBuilder(
        future: _messages,
        builder: (context, opening) {
          if (opening.hasError) {
            return Center(child: TextButton(
              onPressed: () => setState(() => _messages = _open()),
              child: const Text('تعذر فتح المحادثة. إعادة المحاولة'),
            ));
          }
          if (!opening.hasData) return const Center(child: CircularProgressIndicator());
          return Column(children: [
            _TrackingPanel(uid: _uid, peer: widget.peer, peerName: widget.name, onJoinRoom: widget.onJoinRoom),
            Expanded(child: StreamBuilder(
              stream: opening.data,
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الرسائل.'));
                final docs = snapshot.data?.docs;
                if (docs == null) return const Center(child: CircularProgressIndicator());
                if (docs.isEmpty) return const Center(child: Text('ابدأ المحادثة برسالة.'));
                _markVisibleMessages(docs);
                final byId = {for (final doc in docs) doc.id: doc.data()};
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data();
                    final mine = data['senderId'] == _uid;
                    final reply = byId[data['replyId']]?['text'] as String?;
                    return Align(
                      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                      child: GestureDetector(
                        onLongPress: _sending ? null : () {
                          setState(() => _reply = doc);
                          _focus.requestFocus();
                        },
                        child: Card(
                          color: mine ? Theme.of(context).colorScheme.primaryContainer : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (data['replyId'] != null)
                                  Text(reply ?? 'رسالة سابقة', maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall),
                                if (data['mentionUid'] != null)
                                  Text(mine ? '@${widget.name}' : '@أنت',
                                    style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                                Text(data['text'] as String? ?? ''),
                                if (data['createdAt'] case final Timestamp sent)
                                  Text(TimeOfDay.fromDateTime(sent.toDate()).format(context),
                                    style: Theme.of(context).textTheme.labelSmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            )),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  if (_reply != null)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.reply),
                      title: Text(_reply!.data()?['text'] as String? ?? 'رسالة سابقة',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(tooltip: 'إلغاء الرد', onPressed: _sending ? null :
                        () => setState(() => _reply = null), icon: const Icon(Icons.close)),
                    ),
                  Row(children: [
                    IconButton(
                      tooltip: 'إشارة إلى ${widget.name}',
                      isSelected: _mention,
                      selectedIcon: Icon(Icons.alternate_email, color: Theme.of(context).colorScheme.primary),
                      onPressed: _sending ? null : () {
                        setState(() => _mention = !_mention);
                        _focus.requestFocus();
                      },
                      icon: const Icon(Icons.alternate_email),
                    ),
                    Expanded(child: TextField(
                      controller: _draft,
                      focusNode: _focus,
                      maxLength: 2000,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة',
                        counterText: '',
                        prefixText: _mention ? '@${widget.name}  ' : null,
                        border: const OutlineInputBorder(),
                      ),
                    )),
                    IconButton(
                      tooltip: 'إرسال',
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send),
                    ),
                  ]),
                ]),
              ),
            ),
          ]);
        },
      ),
    ),
  );
}

class _TrackingPanel extends StatefulWidget {
  const _TrackingPanel({required this.uid, required this.peer, required this.peerName, this.onJoinRoom});
  final String uid;
  final String peer;
  final String peerName;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<_TrackingPanel> createState() => _TrackingPanelState();
}

class _TrackingPanelState extends State<_TrackingPanel> {
  final _service = RoomTrackingService();
  late final _ownerSettings = _service.profile(widget.uid).snapshots(includeMetadataChanges: true);
  late final _peerSettings = _service.profile(widget.peer).snapshots(includeMetadataChanges: true);
  late final _incoming = _service.grant(widget.uid, widget.peer);
  late final _outgoing = _service.grant(widget.peer, widget.uid);
  late final _incomingStream = _incoming.snapshots(includeMetadataChanges: true);
  late final _outgoingStream = _outgoing.snapshots(includeMetadataChanges: true);
  bool _busy = false;

  Future<void> _change(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحديث إعداد التتبّع.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _watch(Stream<ChatDocument> stream, Widget Function(Map<String, dynamic>?) builder) =>
      StreamBuilder<ChatDocument>(
        stream: stream,
        builder: (context, snapshot) => snapshot.hasData && snapshot.data?.metadata.isFromCache == false
          ? builder(snapshot.data!.data()) : const SizedBox.shrink(),
      );

  @override
  Widget build(BuildContext context) => _watch(_ownerSettings, (owner) =>
    _watch(_peerSettings, (peer) => _watch(_outgoingStream, (outgoing) =>
      _watch(_incomingStream, (incoming) {
        final enabled = owner?['roomTrackingAllowed'] == true;
        final ownVersion = _service.version(owner);
        final peerVersion = _service.version(peer);
        final outgoingStatus = outgoing?['version'] == peerVersion ? (outgoing?['status']) : null;
        final incomingStatus = incoming?['version'] == ownVersion ? (incoming?['status']) : null;
        final following = peer?['roomTrackingAllowed'] == true && outgoingStatus == 'approved';
        return Column(children: [
          if (following) _TrackedRoom(peer: widget.peer, peerName: widget.peerName, onJoinRoom: widget.onJoinRoom),
          Wrap(spacing: 4, children: [
            if (peer?['roomTrackingAllowed'] == true)
              TextButton.icon(
                onPressed: _busy ? null : () => _change(() => outgoingStatus != null
                  ? _outgoing.delete()
                  : _outgoing.set({'status': 'pending', 'version': peerVersion})),
                icon: const Icon(Icons.radar),
                label: Text(switch (outgoingStatus) {
                  'approved' => 'إيقاف التتبّع',
                  'pending' => 'إلغاء طلب التتبّع',
                  _ => 'طلب تتبّع الروم',
                }),
              ),
          ]),
          if (enabled && incomingStatus == 'pending')
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('صديقك يطلب تتبّع رومك'),
              TextButton(onPressed: _busy ? null : () => _change(() => _incoming.update({
                'status': 'approved',
              })), child: const Text('سماح')),
              TextButton(onPressed: _busy ? null : () => _change(_incoming.delete),
                child: const Text('رفض')),
            ]),
          if (enabled && incomingStatus == 'approved')
            TextButton(onPressed: _busy ? null : () => _change(_incoming.delete),
              child: const Text('سحب إذن هذا الصديق')),
        ]);
      }))));

}

class _TrackedRoom extends StatefulWidget {
  const _TrackedRoom({required this.peer, required this.peerName, this.onJoinRoom});
  final String peer;
  final String peerName;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<_TrackedRoom> createState() => _TrackedRoomState();
}

class _TrackedRoomState extends State<_TrackedRoom> {
  late Stream<ChatDocument> _location = RoomTrackingService().location(widget.peer).snapshots(includeMetadataChanges: true);
  late final Timer _expiry;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    _expiry = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _expiry.cancel();
    super.dispose();
  }

  Future<void> _join(String roomId) async {
    setState(() => _joining = true);
    try {
      final live = await RoomTrackingService().location(widget.peer).get(const GetOptions(source: Source.server));
      if (live.data()?['roomId'] != roomId || !mounted) return;
      await widget.onJoinRoom?.call(roomId);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الغرفة غير متاحة الآن.')),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<ChatDocument>(
    stream: _location,
    builder: (context, snapshot) {
      final data = snapshot.data?.metadata.isFromCache == false ? snapshot.data?.data() : null;
      final updated = data?['updatedAt'] as Timestamp?;
      final room = data?['roomId'] as String?;
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() => _location = RoomTrackingService().location(widget.peer).snapshots(includeMetadataChanges: true)),
          child: const Text('تحديث حالة الروم'),
        );
      }
      if (room == null || updated == null ||
          DateTime.now().difference(updated.toDate()).inSeconds >= 100) {
        return const SizedBox.shrink();
      }
      return _RoomActivityBanner(
        key: ValueKey(room),
        roomId: room,
        peerName: widget.peerName,
        onTap: _joining || widget.onJoinRoom == null ? null : () => _join(room),
      );
    },
  );
}

class _RoomActivityBanner extends StatefulWidget {
  const _RoomActivityBanner({
    super.key, required this.roomId, required this.peerName, this.onTap,
  });

  final String roomId;
  final String peerName;
  final VoidCallback? onTap;

  @override
  State<_RoomActivityBanner> createState() => _RoomActivityBannerState();
}

class _RoomActivityBannerState extends State<_RoomActivityBanner> {
  late final _room = FirebaseFirestore.instance.collection('rooms')
      .doc(widget.roomId).snapshots(includeMetadataChanges: true);

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _room,
    builder: (context, snapshot) {
      final data = snapshot.data?.metadata.isFromCache == false ? snapshot.data?.data() : null;
      final title = data?['title'];
      if (data?['visibility'] != 'public' || data?['active'] != true || title is! String) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Material(
          color: const Color(0xFF124540),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.graphic_eq_rounded, color: Color(0xFF72E8D8)),
            title: Text('${widget.peerName} يدردش في $title', maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: widget.onTap == null ? null : const Icon(Icons.chevron_left),
            onTap: widget.onTap,
          ),
        ),
      );
    },
  );
}
