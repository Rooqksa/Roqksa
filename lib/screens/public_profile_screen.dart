// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/friends_service.dart';
import '../services/profile_visit_service.dart';
import '../widgets/room_member_avatar.dart';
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
  });

  final String userId;
  final String? roomName;
  final String? fallbackName;
  final String? fallbackPhoto;
  final String? roomRole;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _profile;
  bool _sending = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _profile = FirebaseFirestore.instance.collection('publicProfiles').doc(widget.userId).get();
    ProfileVisitService().recordVisit(widget.userId);
  }

  Future<void> _addFriend(String id) async {
    setState(() => _sending = true);
    try {
      await FriendsService().sendRequest(id);
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إرسال الطلب: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _profile,
        builder: (context, snapshot) {
          final data = snapshot.data?.data();
          final name = data?['displayName'] as String? ?? widget.fallbackName ?? 'عضو روقكسا';
          final photo = data?['photoUrl'] as String? ?? widget.fallbackPhoto;
          final id = data?['memberId'] as String?;
          final bio = (data?['bio'] as String?)?.trim() ?? '';
          final country = data?['hideCountry'] == true ? null : data?['country'] as String?;
          final viewer = FirebaseAuth.instance.currentUser;
          final uid = viewer?.uid;
          final vip = data?['vipLevel'];
          return CustomScrollView(slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 242,
              title: const Text('الملف الشخصي'),
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(fit: StackFit.expand, children: [
                  const DecoratedBox(decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [Color(0xFF28515E), Color(0xFF26304F), Color(0xFF131A2A)],
                    ),
                  )),
                  if (RoomMemberAvatar.hasPhoto(photo))
                    Image.network(photo!, fit: BoxFit.cover, errorBuilder: (_, __, ___) =>
                      const SizedBox.shrink()),
                  const DecoratedBox(decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xB00B1925), Colors.transparent, Color(0xE60B1925)],
                    ),
                  )),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              sliver: SliverList.list(children: [
                Row(children: [
                  RoomMemberAvatar(url: photo, radius: 34),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                    if (id != null)
                      TextButton.icon(
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: Text('ID: $id', textDirection: TextDirection.ltr),
                        onPressed: () => Clipboard.setData(ClipboardData(text: id)),
                      ),
                    if (widget.roomRole case final String role)
                      Text(role, style: const TextStyle(color: Color(0xFF7BE6D8))),
                  ])),
                ]),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator(),
                if (snapshot.hasError)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text('تعذر تحميل بعض بيانات الملف.'),
                  ),
                if (vip is int && vip > 0)
                  Align(alignment: AlignmentDirectional.centerStart, child: Chip(label: Text('VIP $vip'))),
                if (viewer != null) ...[
                  if (viewer.uid != widget.userId && data != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OwnerBadgeButton(
                        key: ValueKey(viewer.uid),
                        viewer: viewer,
                        recipientUid: widget.userId,
                        recipientName: name,
                      ),
                    ),
                  ProfileBadges(key: ValueKey(widget.userId), uid: widget.userId),
                ],
                const SizedBox(height: 12),
                const Text('نبذة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(bio)),
                if (country != null && country.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text(country)),
                if (uid != null && uid != widget.userId)
                  RoomTrackingPanel(uid: uid, peer: widget.userId,
                    peerName: name, onJoinRoom: widget.onJoinRoom, showLegacy: false),
                if (widget.roomName case final String room)
                  Card(child: ListTile(
                    leading: const Icon(Icons.graphic_eq_rounded),
                    title: Text(room),
                    subtitle: const Text('الروم الحالي'),
                  )),
                if (uid != null)
                  ReceivedProfileGifts(key: ValueKey(widget.userId), uid: widget.userId),
              ]),
            ),
          ]);
        },
      ),
      bottomNavigationBar: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _profile,
        builder: (context, snapshot) {
          final id = snapshot.data?.data()?['memberId'] as String?;
          if (id == null || FirebaseAuth.instance.currentUser?.uid == widget.userId) {
            return const SizedBox.shrink();
          }
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: FilledButton.icon(
                onPressed: _sending || _sent ? null : () => _addFriend(id),
                icon: Icon(_sent ? Icons.check : Icons.person_add_alt_1),
                label: Text(_sent ? 'تم إرسال الطلب' : _sending ? 'جارٍ الإرسال' : 'إضافة صديق'),
              ),
            ),
          );
        },
      ),
    ),
  );
}
