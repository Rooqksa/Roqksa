// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/direct_chat_service.dart';
import '../services/friends_service.dart';
import '../services/room_appearance_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/roqksa_palette.dart';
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
    final user =
        Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;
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

enum _InboxDesign {
  official(7, 'رسمي', false),
  free(1, 'مجاني', true),
  premium(5, 'اشتراك شهري', true);

  const _InboxDesign(this.number, this.label, this.cards);

  final int number;
  final String label;
  final bool cards;
}

class _InboxState extends State<_Inbox> {
  final _friends = FriendsService();
  late final _friendsList = _friends.watchFriends();
  late final _conversations = DirectChatService().conversations(widget.uid);
  final _profiles = <String, Future<Map<String, dynamic>?>>{};

  RoqksaPalette get _palette => RoqksaPalette.of(context);
  Color get _accent => _palette.accent;
  Color get _muted => _palette.muted;
  Color get _ink => _palette.ink;

  final _appearance = const RoomAppearanceService();
  late final _visibility = _appearance.visibility();
  late final _subscription = _appearance.watch(widget.uid);
  late final _preference = FirebaseFirestore.instance.doc(
    'users/${widget.uid}/settings/inbox',
  );
  late final _preferences = _preference.snapshots();
  String _query = '';
  bool _unreadOnly = false;
  bool _savingDesign = false;

  Future<void> _pickDesign(
    _InboxDesign current,
    bool premiumAvailable,
    bool subscribed,
  ) async {
    final choice = await showModalBottomSheet<_InboxDesign>(
      context: context,
      backgroundColor: _palette.panel,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: _palette.line),
      ),
      builder: (sheetContext) => Theme(
        data: BurgundyTheme.of(sheetContext),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'تغيير الشكل',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  for (final design in _InboxDesign.values)
                    if (design != _InboxDesign.premium || premiumAvailable)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _palette.panel,
                          foregroundColor: _accent,
                          child: Text(_arabicDigits('${design.number}')),
                        ),
                        title: Text(design.label),
                        subtitle: design == _InboxDesign.premium && !subscribed
                            ? const Text(
                                'يتطلب اشتراك الأشكال الشهري المفعّل من المالك',
                              )
                            : null,
                        trailing: design == current
                            ? const Icon(Icons.check_circle_outline)
                            : design == _InboxDesign.premium && !subscribed
                                ? const Icon(Icons.lock_outline)
                                : null,
                        enabled: design != _InboxDesign.premium || subscribed,
                        onTap: () => Navigator.of(sheetContext).pop(design),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;

    setState(() => _savingDesign = true);
    try {
      await _preference.set({'design': choice.number});
    } on FirebaseException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ الشكل. حاول مرة أخرى.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingDesign = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _preferences,
        builder: (context, preference) => StreamBuilder<bool>(
          stream: _visibility,
          builder: (context, visibility) =>
              StreamBuilder<RoomAppearanceSubscription>(
            stream: _subscription,
            builder: (context, subscription) {
              final premiumAvailable =
                  visibility.data == true && !visibility.hasError;
              final subscribed = premiumAvailable &&
                  !subscription.hasError &&
                  (subscription.data?.active ?? false);
              final design = switch (preference.data?.data()?['design']) {
                1 => _InboxDesign.free,
                5 when subscribed => _InboxDesign.premium,
                _ => _InboxDesign.official,
              };
              return _buildInbox(context, design, premiumAvailable, subscribed);
            },
          ),
        ),
      );

  Widget _buildInbox(
    BuildContext context,
    _InboxDesign design,
    bool premiumAvailable,
    bool subscribed,
  ) =>
      Directionality(
        textDirection: TextDirection.rtl,
        child: Theme(
          data: BurgundyTheme.of(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _palette.background,
              image: design == _InboxDesign.free &&
                      RoqksaPalette.of(context) == RoqksaPalette.burgundy
                  ? const DecorationImage(
                      image: AssetImage('assets/profile/burgundy-satin.webp'),
                      alignment: Alignment.topCenter,
                      fit: BoxFit.cover,
                      opacity: 0.38,
                    )
                  : null,
              gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.1,
                colors: [_palette.background, _palette.chrome],
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'الرسائل',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent,
                          side: BorderSide(color: _palette.line),
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.person_add_alt_1_outlined,
                            size: 19),
                        label: const Text('إضافة شخص'),
                        onPressed: () => Navigator.of(context).push<void>(
                          ThemedPageRoute(
                            page: 'FriendsScreen',
                            builder: (_) => FriendsScreen(
                              onJoinRoom: widget.onJoinRoom,
                              startAtAddFriend: true,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    style: TextStyle(color: _ink),
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.search, color: _muted),
                      hintText: 'ابحث في الرسائل',
                      hintStyle: TextStyle(color: _muted),
                      filled: true,
                      fillColor: _palette.panel,
                      border: _searchBorder(_palette.line),
                      enabledBorder: _searchBorder(_palette.line),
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
                        TextButton.icon(
                          icon: const Icon(Icons.palette_outlined, size: 18),
                          label: const Text('تغيير الشكل'),
                          onPressed: _savingDesign
                              ? null
                              : () => _pickDesign(
                                    design,
                                    premiumAvailable,
                                    subscribed,
                                  ),
                        ),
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
                      }).toList()
                            ..sort(
                              (a, b) => (b.data()['lastMessageAt'] as Timestamp)
                                  .compareTo(
                                      a.data()['lastMessageAt'] as Timestamp),
                            );
                      final showLinks = _query.isEmpty && !_unreadOnly;
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: (docs.isEmpty ? 1 : docs.length) +
                            (showLinks ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (showLinks &&
                              index == (docs.isEmpty ? 1 : docs.length)) {
                            return Column(
                              children: [
                                _friendShortcuts(design),
                                _noticeLinks(),
                              ],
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
                          final peer = members.firstWhere(
                            (uid) => uid != widget.uid,
                          ) as String;
                          final message = data['lastMessage'] as String? ?? '';
                          final unread = DirectChatService.unreadFor(
                            data,
                            widget.uid,
                          );
                          final time =
                              (data['lastMessageAt'] as Timestamp).toDate();
                          return FutureBuilder(
                            future: _profile(peer),
                            builder: (context, profile) {
                              final name =
                                  profile.data?['displayName'] as String? ??
                                      'صديق';
                              final photo =
                                  profile.data?['photoUrl'] as String?;
                              final memberId =
                                  profile.data?['memberId'] as String? ?? '';
                              if (!name.toLowerCase().contains(_query) &&
                                  !message.toLowerCase().contains(_query) &&
                                  !memberId.toLowerCase().contains(_query)) {
                                return const SizedBox.shrink();
                              }
                              return _messageCard(
                                design: design,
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
      backgroundColor: _palette.panel,
      side: BorderSide(color: selected ? _accent : _palette.line),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        color: selected ? _palette.background : _muted,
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
    required _InboxDesign design,
    required String uid,
    required String name,
    required String? photo,
    required String subtitle,
    String? time,
    int unread = 0,
  }) =>
      Padding(
        padding: EdgeInsets.only(bottom: design.cards ? 8 : 0),
        child: Material(
          color: design.cards ? _palette.panel : Colors.transparent,
          shape: design.cards
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(19),
                  side: BorderSide(color: _palette.line),
                )
              : Border(bottom: BorderSide(color: _palette.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push<void>(
              ThemedPageRoute(
                page: 'DirectChatScreen',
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
                        backgroundColor: _palette.line,
                        foregroundImage: photo != null && photo.isNotEmpty
                            ? NetworkImage(photo)
                            : null,
                        child: Icon(Icons.person_outline, color: _ink),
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
                          style: TextStyle(
                            color: _ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _muted, fontSize: 13),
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
                          style: TextStyle(color: _muted, fontSize: 12),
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
                            decoration: ShapeDecoration(
                              color: _accent,
                              shape: StadiumBorder(),
                            ),
                            child: Text(
                              _arabicDigits(unread > 99 ? '99+' : '$unread'),
                              style: TextStyle(
                                color: _palette.background,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    )
                  else
                    Icon(Icons.chat_bubble_outline, size: 20, color: _accent),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _noticeLinks() => Card(
        color: _palette.panel,
        margin: const EdgeInsets.only(top: 10, bottom: 8),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final kind in MessageNoticeKind.values) ...[
              if (kind != MessageNoticeKind.rooms)
                const Divider(height: 1, indent: 62, endIndent: 16),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: _palette.selected,
                  foregroundColor: _accent,
                  child: Icon(kind.icon),
                ),
                title: Text(
                  kind.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: Icon(Icons.chevron_left, color: _accent),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(
                    page: kind.colorsPage,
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

  Widget _friendShortcuts(_InboxDesign design) => StreamBuilder(
        stream: _friendsList,
        builder: (context, snapshot) {
          final friends = snapshot.data?.docs.take(12).toList();
          if (snapshot.hasError || friends == null || friends.isEmpty) {
            return const SizedBox.shrink();
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                child: Text(
                  'الأصدقاء',
                  style: TextStyle(color: _muted, fontWeight: FontWeight.w700),
                ),
              ),
              for (final friend in friends)
                FutureBuilder(
                  future: _profile(friend.id),
                  builder: (context, profile) => _messageCard(
                    design: design,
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
