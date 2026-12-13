// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/profile_visit_service.dart';
import '../services/room_appearance_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/profile_badges.dart';
import '../widgets/profile_identity.dart';
import '../widgets/member_name.dart';
import '../widgets/profile_reference_panel.dart';
import '../widgets/received_profile_gifts.dart';
import '../widgets/room_tracking_panel.dart';
import '../services/vip_service.dart';
import '../widgets/vip_color.dart';
import 'safety_reports_screen.dart';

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
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _profile;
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
        .snapshots();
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
        appBar: AppBar(
          centerTitle: true,
          actions: [
            if (FirebaseAuth.instance.currentUser case final User viewer when viewer.uid != widget.userId)
              IconButton(
                tooltip: 'الإبلاغ عن الحساب', icon: const Icon(Icons.flag_outlined),
                onPressed: () => openSafetyReport(context,
                  targetId: widget.userId, targetKind: 'member',
                  targetName: widget.fallbackName ?? 'بلاغ عن حساب',
                ),
              ),
          ],
          title: const Text(
            'الملف الشخصي',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 23),
          ),
        ),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _profile,
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            final name =
                data?['displayName'] as String? ??
                widget.fallbackName ??
                'عضو همس الخليج';
            final photo = data?['photoUrl'] as String? ?? widget.fallbackPhoto;
            final id = data?['memberId'] as String?;
            final bio = (data?['bio'] as String?)?.trim() ?? '';
            final country = data?['hideCountry'] == true
                ? null
                : data?['country'] as String?;
            final viewer = FirebaseAuth.instance.currentUser;
            final uid = viewer?.uid;
            final vip = VipService.levelOf(data);
            final level = data?['accountLevel'];
            return StreamBuilder<bool>(
              stream: _visible,
              builder: (context, visible) => StreamBuilder<int>(
                stream: _design,
                builder: (context, appearance) {
                  final design = visible.data == true
                      ? appearance.data ?? officialProfileAppearance
                      : officialProfileAppearance;
                  final reference = design == officialProfileAppearance;
                  Widget identity([Color? vipColor]) => ProfileIdentity(
                    design: design,
                    name: name,
                    nameColor: MemberName.appearanceOf(data),
                    id: id,
                    photo: photo,
                    photoUid: widget.userId,
                    role: widget.roomRole,
                    vip: vip == 0 ? null : vip,
                    level: level is int && level >= 0 ? level : null,
                    vipBadgeColor: vipColor,
                    vipFrameLevel: VipService.equippedFrameLevelOf(data),
                  );

                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: switch (design) {
                          2 => const [Color(0xFF500D20), Color(0xFF20050F)],
                          3 => const [Color(0xFF230B15), Color(0xFF14080F)],
                          4 => const [Color(0xFF472537), Color(0xFF23101B)],
                          _ => const [
                            Color(0xFF480B1A),
                            Color(0xFF23060E),
                            Color(0xFF180409),
                          ],
                        },
                      ),
                    ),
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        reference ? 7 : 12,
                        8,
                        reference ? 7 : 12,
                        110,
                      ),
                      children: [
                        if (vip > 0)
                          VipColor(
                            level: vip,
                            builder: identity,
                          )
                        else
                          identity(),
                        if (data?['staffTitle'] case final String title when title.isNotEmpty)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Chip(
                              avatar: const Icon(Icons.verified_user_outlined, size: 16),
                              label: Text(title),
                            ),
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
                            reference: reference,
                            action: viewer.uid != widget.userId && data != null
                                ? OwnerBadgeButton(
                                    key: ValueKey(viewer.uid),
                                    viewer: viewer,
                                    recipientUid: widget.userId,
                                    recipientName: name,
                                    reference: reference,
                                  )
                                : null,
                          ),
                          ReceivedProfileGifts(
                            key: ValueKey(('gifts', widget.userId)),
                            uid: widget.userId,
                            gallery: true,
                            reference: reference,
                            onSend:
                                viewer.uid != widget.userId &&
                                    widget.onSendGift != null
                                ? () => widget.onSendGift!(context)
                                : null,
                          ),
                        ],
                        if (widget.roomName case final String room)
                          if (reference)
                            ProfileReferencePanel(
                              child: ListTile(
                                leading: const Icon(
                                  Icons.graphic_eq_rounded,
                                  color: ProfileReferencePanel.gold,
                                ),
                                title: const Text(
                                  'الروم الحالي',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                                subtitle: Text(room),
                              ),
                            )
                          else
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
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _profile,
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
