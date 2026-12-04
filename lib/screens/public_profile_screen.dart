// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/profile_visit_service.dart';
import '../services/room_appearance_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/profile_identity.dart';
import '../widgets/profile_badges.dart';
import '../widgets/received_profile_gifts.dart';
import '../widgets/room_tracking_panel.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({
    super.key,
    required this.userId,
    this.roomName,
    this.fallbackName,
    this.fallbackPhoto,
    this.roomRole,
    this.onJoinRoom,
    this.onSendGift,
  });

  final String userId;
  final String? roomName;
  final String? fallbackName;
  final String? fallbackPhoto;
  final String? roomRole;
  final JoinTrackedRoom? onJoinRoom;
  final ValueChanged<BuildContext>? onSendGift;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _profile;
  final _appearances = const RoomAppearanceService();
  late final _visible = _appearances.visibility();
  late final _design = _appearances.watchProfileAppearance(widget.userId);
  bool _sending = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _profile = FirebaseFirestore.instance
        .collection('publicProfiles')
        .doc(widget.userId)
        .get();
    ProfileVisitService().recordVisit(widget.userId);
  }

  Future<void> _addFriend(String id) async {
    setState(() => _sending = true);
    try {
      await FriendsService().sendRequest(id);
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذر إرسال الطلب: $error')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Theme(
      data: BurgundyTheme.of(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('الملف الشخصي')),
        body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: _profile,
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            final name =
                data?['displayName'] as String? ??
                widget.fallbackName ??
                'عضو روقكسا';
            final photo = data?['photoUrl'] as String? ?? widget.fallbackPhoto;
            final id = data?['memberId'] as String?;
            final bio = (data?['bio'] as String?)?.trim() ?? '';
            final country = data?['hideCountry'] == true
                ? null
                : data?['country'] as String?;
            final viewer = FirebaseAuth.instance.currentUser;
            final uid = viewer?.uid;
            final vip = data?['vipLevel'];
            final level = data?['accountLevel'];
            return StreamBuilder<bool>(
              stream: _visible,
              builder: (context, visible) => StreamBuilder<int>(
                stream: _design,
                builder: (context, appearance) {
                  final design = visible.data == true
                      ? appearance.data ?? officialProfileAppearance
                      : officialProfileAppearance;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: switch (design) {
                          2 => const [Color(0xFF500D20), Color(0xFF20050F)],
                          3 => const [Color(0xFF230B15), Color(0xFF14080F)],
                          4 => const [Color(0xFF472537), Color(0xFF23101B)],
                          _ => const [Color(0xFF390A17), Color(0xFF19060D)],
                        },
                      ),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 110),
                      children: [
                        ProfileIdentity(
                          design: design,
                          name: name,
                          id: id,
                          photo: photo,
                          role: widget.roomRole,
                          vip: vip is int && vip > 0 ? vip : null,
                          level: level is int && level >= 0 ? level : null,
                        ),
                        if (snapshot.connectionState == ConnectionState.waiting)
                          const LinearProgressIndicator(),
                        if (snapshot.hasError)
                          const Padding(
                            padding: EdgeInsets.only(top: 10),
                            child: Text('تعذر تحميل بعض بيانات الملف.'),
                          ),
                        if (viewer != null) ...[
                          ProfileBadges(
                            key: ValueKey(('badges', widget.userId)),
                            uid: widget.userId,
                            showEmpty: true,
                            action: viewer.uid != widget.userId && data != null
                                ? OwnerBadgeButton(
                                    key: ValueKey(viewer.uid),
                                    viewer: viewer,
                                    recipientUid: widget.userId,
                                    recipientName: name,
                                  )
                                : null,
                          ),
                          ReceivedProfileGifts(
                            key: ValueKey(('gifts', widget.userId)),
                            uid: widget.userId,
                            gallery: true,
                            onSend:
                                viewer.uid != widget.userId &&
                                    widget.onSendGift != null
                                ? () => widget.onSendGift!(context)
                                : null,
                          ),
                        ],
                        if (widget.roomName case final String room)
                          Card(
                            margin: const EdgeInsets.only(top: 12),
                            child: ListTile(
                              leading: const Icon(
                                Icons.graphic_eq_rounded,
                                color: ProfileIdentity.gold,
                              ),
                              title: const Text('الروم الحالي'),
                              subtitle: Text(room),
                            ),
                          ),
                        if (uid != null && uid != widget.userId)
                          RoomTrackingPanel(
                            uid: uid,
                            peer: widget.userId,
                            peerName: name,
                            onJoinRoom: widget.onJoinRoom,
                            showLegacy: false,
                          ),
                        if (bio.isNotEmpty || (country?.isNotEmpty ?? false))
                          Card(
                            margin: const EdgeInsets.only(top: 12),
                            child: ListTile(
                              title: const Text('نبذة'),
                              subtitle: Text(
                                [
                                  if (bio.isNotEmpty) bio,
                                  if (country != null && country.isNotEmpty)
                                    country,
                                ].join('\n'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
        bottomNavigationBar:
            FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              future: _profile,
              builder: (context, snapshot) {
                final id = snapshot.data?.data()?['memberId'] as String?;
                if (id == null ||
                    FirebaseAuth.instance.currentUser?.uid == widget.userId) {
                  return const SizedBox.shrink();
                }
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: FilledButton.icon(
                      onPressed: _sending || _sent
                          ? null
                          : () => _addFriend(id),
                      icon: Icon(_sent ? Icons.check : Icons.person_add_alt_1),
                      label: Text(
                        _sent
                            ? 'تم إرسال الطلب'
                            : _sending
                            ? 'جارٍ الإرسال'
                            : 'إضافة صديق',
                      ),
                    ),
                  ),
                );
              },
            ),
      ),
    ),
  );
}
