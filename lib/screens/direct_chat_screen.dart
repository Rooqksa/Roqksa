// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import '../widgets/official_rank_art.dart';

import '../services/direct_chat_service.dart';
import '../services/room_tracking_service.dart';
import '../widgets/friend_presence.dart';
import '../widgets/member_name.dart';
import '../widgets/vip_color.dart';
import '../services/vip_service.dart';
import '../widgets/vip_chat_style.dart';
import '../services/vip_level_perks.dart';
import '../widgets/room_tracking_panel.dart';
import '../widgets/room_tracking_preferences.dart';
import 'public_profile_screen.dart';
import 'chat_video_screen.dart';

export '../widgets/room_tracking_panel.dart' show JoinTrackedRoom;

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
  late final _vipPlans = const VipLevelPerks().watchAll();
  late final _vipPalette = const VipService().watchColors();
  late final _myProfile = const VipService().watchProfile(_uid);
  late final _peerVipProfile = _peerProfile.map((doc) => doc.data());
  late final _peerProfile = FirebaseFirestore.instance
      .collection('publicProfiles').doc(widget.peer).snapshots();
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

  Future<void> _videoOptions() async {
    final pick = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.video_library_outlined),
          title: const Text('إرسال فيديو'),
          subtitle: const Text('اختيار مقطع من الجهاز'),
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (!mounted || pick != true || _sending) return;
    setState(() => _sending = true);
    try {
      final file = await openFile(acceptedTypeGroups: [
        XTypeGroup(
          label: 'فيديو',
          extensions: DirectChatService.videoTypes.keys.toList(),
          mimeTypes: DirectChatService.videoTypes.values.toList(),
          uniformTypeIdentifiers: const ['public.movie'],
        ),
      ]);
      if (file == null || !mounted) return;
      final type = DirectChatService.videoTypes[file.name.split('.').last.toLowerCase()];
      final length = await file.length();
      if (type == null || length <= 0 || length > DirectChatService.maxVideoBytes) {
        throw const FormatException('اختر فيديو MP4 أو MOV بحجم ٦ ميغابايت أو أقل.');
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final confirmed = await Navigator.of(context).push<bool>(ThemedPageRoute(page: 'ChatVideoScreen',
        builder: (_) => ChatVideoScreen(load: () async => bytes, type: type, preview: true),
      ));
      if (!mounted || confirmed != true) return;
      await _service.sendVideo(_chat, _uid, type, bytes,
        mentionUid: _mention ? widget.peer : null, replyId: _reply?.id);
      if (mounted) {
        setState(() {
          _reply = null;
          _mention = false;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          error is FormatException ? error.message : 'تعذّر إرسال الفيديو. حاول مرة أخرى.',
        )));
      }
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
        await _tracking.setMode(_uid, RoomTrackingMode.off);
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
              return PopupMenuButton<String>(
                tooltip: 'إعدادات المحادثة',
                enabled: !_changingPrivacy && snapshot.hasData && !snapshot.hasError,
                onSelected: (action) async {
                  if (action == 'privacy') {
                    await showRoomTrackingPreferences(context, _uid);
                  } else {
                    await _trackingAction(action == 'friend');
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'privacy', child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.tune),
                    title: Text('خصوصية تتبّع الغرف'),
                  )),
                  const PopupMenuItem(value: 'friend', child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_outlined),
                    title: Text('السماح لهذا الصديق بالتتبّع'),
                  )),
                  PopupMenuItem(value: 'off', enabled: enabled, child: const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_off_outlined),
                    title: Text('إخفاء التتبّع'),
                    subtitle: Text('عن جميع الأعضاء'),
                  )),
                ],
              );
            },
          ),
        ],
        title: TextButton(
          onPressed: () => Navigator.of(context).push<void>(ThemedPageRoute(page: 'PublicProfileScreen',
            builder: (_) => PublicProfileScreen(userId: widget.peer, onJoinRoom: widget.onJoinRoom),
          )),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _peerProfile,
                builder: (context, snapshot) {
                  final profile = snapshot.data?.data();
                  final vip = VipService.levelOf(profile);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: vip > 0 ? RankName(vip, widget.name) : MemberName(
                          widget.name,
                          appearance: MemberName.appearanceOf(profile),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (vip > 0)
                        StreamBuilder<Map<int, VipPerkPlan>>(
                          stream: _vipPlans,
                          builder: (context, plans) {
                            final plan = plans.data?[vip];
                            final rgb = plan?.style(VipPerk.rankBadge);
                            if (plan?.active == true && rgb == null) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsetsDirectional.only(start: 6),
                              child: VipColor(
                                level: vip,
                                builder: (color) => VipRankBadge(
                                  level: vip,
                                  color: rgb == null ? color : Color(0xFF000000 | rgb),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  );
                },
              ),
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
            RoomTrackingPanel(uid: _uid, peer: widget.peer, peerName: widget.name, onJoinRoom: widget.onJoinRoom),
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
                    final videoType = (data['video'] as Map?)?['type'];
                    final reply = byId[data['replyId']]?['text'] as String?;
                    return Align(
                      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                      child: GestureDetector(
                        onLongPress: _sending ? null : () {
                          setState(() => _reply = doc);
                          _focus.requestFocus();
                        },
                        child: _VipMessageCard(
                          plans: _vipPlans,
                          palette: _vipPalette,
                          profile: mine ? _myProfile : _peerVipProfile,
                          mine: mine,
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
                                if (videoType is String)
                                  TextButton.icon(
                                    onPressed: () => Navigator.of(context).push<void>(ThemedPageRoute(page: 'ChatVideoScreen',
                                      builder: (_) => ChatVideoScreen(load: () => _service.loadVideo(doc), type: videoType),
                                    )),
                                    icon: const Icon(Icons.play_circle_outline),
                                    label: const Text('تشغيل الفيديو'),
                                  )
                                else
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
                  if (_sending) const LinearProgressIndicator(),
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
                      tooltip: 'خيارات الإرسال',
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: _sending ? null : _videoOptions,
                    ),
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


class _VipMessageCard extends StatelessWidget {
  const _VipMessageCard({
    required this.plans,
    required this.palette,
    required this.profile,
    required this.mine,
    required this.child,
  });

  final Stream<Map<int, VipPerkPlan>> plans;
  final Stream<List<int>> palette;
  final Stream<Map<String, dynamic>?> profile;
  final bool mine;
  final Widget child;

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>?>(
    stream: profile,
    builder: (context, member) => StreamBuilder<Map<int, VipPerkPlan>>(
      stream: plans,
      builder: (context, settings) {
        final rgb = VipPerkPlan.automaticStyle(settings.data ?? const {}, member.data, VipPerk.chatBubble);
        final rank = VipService.levelOf(member.data);
        final plan = settings.data?[rank];
        final bubbleLevel = rank > 0 && (plan?.active != true || plan!.enabled.contains(VipPerk.chatBubble))
            ? (VipService.bubbleCatalogLevel(rgb)??rank) : null;
        if (bubbleLevel != null) {
          return StreamBuilder<List<int>>(
            stream: palette,
            builder: (context, snapshot) => Padding(
              padding: const EdgeInsets.all(4),
              child: VipChatBubble.catalog(
                level: bubbleLevel,
                palette: snapshot.data ?? VipService.defaultColors,
                messageContent: child,
              ),
            ),
          );
        }
        final colors = Theme.of(context).colorScheme;
        final tint = rgb == null ? null : Color(0xFF000000 | rgb);
        return Card(
          color: tint == null
              ? mine ? colors.primaryContainer : null
              : Color.alphaBlend(tint.withValues(alpha: .25), colors.surface),
          shape: tint == null ? null : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: tint.withValues(alpha: .62)),
          ),
          child: child,
        );
      },
    ),
  );
}
