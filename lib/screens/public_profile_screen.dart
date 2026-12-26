// ignore_for_file: deprecated_member_use

import '../widgets/roqksa_palette.dart';
import '../widgets/neon_three.dart' as neon;
import '../widgets/page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/profile_visit_service.dart';
import '../services/room_appearance_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/profile_badges.dart';
import '../widgets/profile_identity.dart';
import '../widgets/profile_supporters.dart';
import '../widgets/pearl_profile_details.dart';
import '../widgets/member_name.dart';
import '../widgets/received_profile_gifts.dart';
import '../widgets/room_tracking_panel.dart';
import '../widgets/room_tribe_badge.dart';
import '../widgets/royal_public_profile.dart';
import '../services/vip_service.dart';
import '../services/vip_level_perks.dart';
import '../widgets/vip_color.dart';
import 'coin_agency_screen.dart';
import 'direct_chat_screen.dart';
import 'profile_posts_screen.dart';
import 'safety_reports_screen.dart';
import 'tribe_screen.dart';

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
  late final _vipPlans = FirebaseAuth.instance.currentUser == null
      ? null
      : const VipLevelPerks().watchAll();
  late final _visible = _appearances.visibility();
  late final _design = _appearances.watchProfileAppearance(widget.userId);
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _friendship;
  bool _sending = false;
  bool _sent = false;
  bool _details = false;
  int _tab = 0;
  late final _latest = FirebaseFirestore.instance.collection('profilePosts')
      .doc(widget.userId).collection('entries')
      .where('publicAt', isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(0))
      .orderBy('publicAt', descending: true).limit(1).snapshots();
  late final _token = FirebaseAuth.instance.currentUser?.getIdTokenResult();

  @override
  void initState() {
    super.initState();
    _profile = FirebaseFirestore.instance
        .collection('publicProfiles')
        .doc(widget.userId)
        .snapshots();
    final viewer = FirebaseAuth.instance.currentUser?.uid;
    if (viewer != null && viewer != widget.userId) {
      _friendship = FirebaseFirestore.instance
          .collection('friendships')
          .doc(viewer)
          .collection('friends')
          .doc(widget.userId)
          .snapshots();
    }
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
            backgroundColor: _details ? null : neon.night,
            appBar: AppBar(
              backgroundColor: _details ? RoqksaPalette.of(context).chrome : neon.night,
              foregroundColor: _details ? RoqksaPalette.of(context).ink : Colors.white,
              toolbarHeight: 44,
              centerTitle: true,
              actions: [
                IconButton(
                  tooltip: _details ? 'الملف التعريفي' : 'تفاصيل العضو',
                  icon: Icon(_details ? Icons.person_outline : Icons.more_horiz),
                  onPressed: () => setState(() => _details = !_details),
                ),
                if (FirebaseAuth.instance.currentUser != null)
                  IconButton(
                    tooltip: 'المنشورات',
                    icon: const Icon(Icons.article_outlined),
                    onPressed: () => Navigator.of(context).push<void>(
                      ThemedPageRoute(
                        page: 'ProfilePostsScreen',
                        builder: (_) => ProfilePostsScreen(uid: widget.userId),
                      ),
                    ),
                  ),
                FutureBuilder<IdTokenResult>(
                  future: _token,
                  builder: (context, snapshot) {
                    if (snapshot.data?.claims?['roqksaOwner'] != true) {
                      return const SizedBox.shrink();
                    }
                    return IconButton(
                      tooltip: 'وكالة شحن العضو',
                      icon: const Icon(Icons.account_balance_wallet_outlined),
                      onPressed: () => Navigator.of(context).push<void>(
                        ThemedPageRoute(
                          page: 'CoinAgencyAdminScreen',
                          builder: (_) => CoinAgencyAdminScreen(
                            initialUid: widget.userId,
                            initialName: widget.fallbackName,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (FirebaseAuth.instance.currentUser case final User viewer
                    when viewer.uid != widget.userId)
                  IconButton(
                    tooltip: 'الإبلاغ عن الحساب',
                    icon: const Icon(Icons.flag_outlined),
                    onPressed: () => openSafetyReport(
                      context,
                      targetId: widget.userId,
                      targetKind: 'member',
                      targetName: widget.fallbackName ?? 'بلاغ عن حساب',
                    ),
                  ),
              ],
              title: const Text(
                'الملف التعريفي',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
            body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _profile,
              builder: (context, snapshot) {
                final data = snapshot.data?.data();
                final name = data?['displayName'] as String? ??
                    widget.fallbackName ??
                    'عضو همس الخليج';
                final photo =
                    data?['photoUrl'] as String? ?? widget.fallbackPhoto;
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
                      Widget identity([Color? vipColor, VipPerkPlan? plan]) {
                        final active = plan?.active == true ? plan : null;
                        final rankRgb = active?.style(VipPerk.rankBadge);
                        final idRgb = active?.style(VipPerk.specialId);
                        return ProfileIdentity(
                          design: design,
                          name: name,
                          nameColor: MemberName.appearanceOf(data),
                          id: id,
                          photo: photo,
                          photoUid: widget.userId,
                          role: widget.roomRole,
                          vip: vip == 0 || (active != null && rankRgb == null)
                              ? null
                              : vip,
                          level: level is int && level >= 0 ? level : null,
                          vipBadgeColor: rankRgb == null
                              ? vipColor
                              : Color(0xFF000000 | rankRgb),
                          vipFrameLevel: active == null
                              ? VipService.equippedFrameLevelOf(data)
                              : null,
                          vipFrameDesign: active?.style(VipPerk.royalFrame),
                          vipIdColor:
                              idRgb == null ? null : Color(0xFF000000 | idRgb),
                          royalCover: reference,
                          neonProfile: !_details,
                          country: country,
                          tribe: reference && viewer != null
                              ? RoomTribeBadge(
                                  key: ValueKey(widget.userId),
                                  uid: widget.userId,
                                  onOpenTribe: (id) =>
                                      Navigator.of(context).push<void>(
                                    ThemedPageRoute(
                                      page: 'TribeScreen',
                                      builder: (_) => TribeScreen(
                                        id: id,
                                        onJoinRoom: widget.onJoinRoom,
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        );
                      }

                      Widget badges() => ProfileBadges(
                            key: ValueKey(('badges', widget.userId)),
                            uid: widget.userId,
                            showEmpty: true,
                            reference: false,
                            compact: false,
                            action: viewer != null &&
                                    viewer.uid != widget.userId &&
                                    data != null
                                ? OwnerBadgeButton(
                                    key: ValueKey(viewer.uid),
                                    viewer: viewer,
                                    recipientUid: widget.userId,
                                    recipientName: name,
                                    reference: false,
                                  )
                                : null,
                          );
                      Widget gifts() => ReceivedProfileGifts(
                            key: ValueKey(('gifts', widget.userId)),
                            uid: widget.userId,
                            gallery: true,
                            pearl: reference,
                          );

                      Widget identityWithPerks() => vip == 0
                          ? identity()
                          : StreamBuilder<Map<int, VipPerkPlan>>(
                              stream: _vipPlans,
                              builder: (context, plans) {
                                final plan = plans.data?[vip];
                                return reference
                                    ? identity(null, plan)
                                    : VipColor(
                                        level: vip,
                                        builder: (color) =>
                                            identity(color, plan),
                                      );
                              },
                            );

                      Widget? tracking() => uid == null || uid == widget.userId
                          ? null
                          : RoomTrackingPanel(
                              uid: uid,
                              peer: widget.userId,
                              peerName: name,
                              onJoinRoom: widget.onJoinRoom,
                              showLegacy: false,
                            );

                      if (!_details) {
                        const white = TextStyle(color: Colors.white, fontSize: 15);
                        void posts() => Navigator.of(context).push<void>(ThemedPageRoute(
                          page: 'ProfilePostsScreen',
                          builder: (_) => ProfilePostsScreen(uid: widget.userId),
                        ));
                        return Center(child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                            children: [
                              identityWithPerks(),
                              if (snapshot.hasError) const Text('تعذّر تحميل بعض البيانات',style:white),
                              if (data?['staffTitle'] case final String title when title.isNotEmpty)
                                Center(child: Text(title,style:white)),
                              const SizedBox(height: 10),
                              neon.NeonStats(widget.userId, uid, key: ValueKey((widget.userId,uid))),
                              const SizedBox(height: 14),
                              if (viewer != null) neon.NeonPanel(badges()),
                              Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
                                const Text('غرفتي',style:TextStyle(color:Colors.white,fontSize:19,fontWeight:FontWeight.bold)),
                                TextButton(onPressed:()=>setState(()=>_details=true),
                                  child:const Text('المزيد ‹',style:white)),
                              ]),
                              neon.NeonPanel(SizedBox(height:54,child:Row(children:[
                                const Icon(Icons.graphic_eq_rounded,color:neon.cyan,size:32),
                                const Spacer(),
                                if(widget.roomName case final room?)
                                  Flexible(flex:3,child:TextButton(onPressed:()=>Navigator.maybePop(context),
                                    child:Text(room,style:white,overflow:TextOverflow.ellipsis))),
                              ])),wave:true),
                              if(tracking() case final panel?) panel,
                              const SizedBox(height:10),
                              Row(children:[
                                for(final item in const ['اللحظات','المجد','الداعمون','حولي'].asMap().entries)
                                  Expanded(child:InkWell(
                                    onTap:()=>setState(()=>_tab=item.key),
                                    child:Container(padding:const EdgeInsets.symmetric(vertical:12),
                                      decoration:BoxDecoration(border:Border(bottom:BorderSide(
                                        color:_tab==item.key?neon.cyan:Colors.white12,width:2))),
                                      child:FittedBox(fit:BoxFit.scaleDown,child:Text(item.value,
                                        style:white.copyWith(color:_tab==item.key?Colors.white:Colors.white60)))),
                                  )),
                              ]),
                              const SizedBox(height:12),
                              if(_tab==0 && viewer!=null)
                                StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
                                  stream:_latest,builder:(context,feed){
                                    final post=feed.data?.docs.firstOrNull?.data();
                                    final date=(post?['publicAt'] as Timestamp?)?.toDate().toLocal();
                                    return InkWell(onTap:posts,child:Padding(
                                      padding:const EdgeInsets.all(8),child:Column(
                                        crossAxisAlignment:CrossAxisAlignment.start,children:[
                                          if(date!=null) Text(date.toString().substring(0,16),
                                            style:const TextStyle(color:Colors.white60,fontSize:12)),
                                          Text(post?['text'] as String? ?? (feed.hasError?'تعذّر عرض المنشورات':
                                            feed.hasData?'لا توجد منشورات عامة بعد':'…'),style:white,maxLines:4,
                                            overflow:TextOverflow.ellipsis),
                                          const Text('عرض المنشورات',style:TextStyle(color:neon.cyan)),
                                        ])));
                                  }),
                              if(_tab==1 && viewer!=null) gifts(),
                              if(_tab==2 && viewer!=null) ProfileSupporters(uid:widget.userId),
                              if(_tab==3) Text(bio.isEmpty?'لا توجد نبذة بعد.':bio,style:white),
                            ],
                          ),
                        ));
                      }
                      if (reference) {
                        return ColoredBox(
                          color: RoqksaPalette.of(context).background,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 430),
                              child: ListView(
                                padding: const EdgeInsets.only(bottom: 20),
                                children: [
                                  identityWithPerks(),
                                  if (snapshot.connectionState ==
                                      ConnectionState.waiting)
                                    const LinearProgressIndicator(),
                                  if (snapshot.hasError)
                                    const Text(
                                      'تعذّر تحميل بعض بيانات الملف.',
                                      textAlign: TextAlign.center,
                                    ),
                                  if (data?['staffTitle']
                                      case final String title
                                      when title.isNotEmpty)
                                    Center(
                                      child: Chip(
                                        avatar: const Icon(
                                          Icons.verified_user_outlined,
                                          size: 16,
                                        ),
                                        label: Text(title),
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: PearlProfileDetails(
                                      supporters: viewer == null ? null : ProfileSupporters(uid: widget.userId),
                                      level: level is int && level >= 0
                                          ? level
                                          : null,
                                      about: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.graphic_eq_rounded,
                                              color: RoqksaPalette.of(context)
                                                  .accent,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                [
                                                  bio.isEmpty
                                                      ? 'لا توجد نبذة بعد.'
                                                      : bio,
                                                  if (country != null &&
                                                      country.isNotEmpty)
                                                    country,
                                                ].join('\n'),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      posts: TextButton(
                                        onPressed: viewer == null
                                            ? null
                                            : () => Navigator.of(context)
                                                    .push<void>(
                                                  ThemedPageRoute(
                                                    page: 'ProfilePostsScreen',
                                                    builder: (_) =>
                                                        ProfilePostsScreen(
                                                      uid: widget.userId,
                                                    ),
                                                  ),
                                                ),
                                        child: const Text('عرض المنشورات'),
                                      ),
                                      relationship: StreamBuilder<
                                          DocumentSnapshot<
                                              Map<String, dynamic>>>(
                                        stream: _friendship,
                                        builder: (context, relationship) =>
                                            Text(
                                          relationship.data
                                                      ?.data()?['status'] ==
                                                  'accepted'
                                              ? 'صديق'
                                              : _sent
                                                  ? 'طلب مرسل'
                                                  : 'لا توجد علاقة معك',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                      achievements: viewer == null
                                          ? const SizedBox.shrink()
                                          : ProfileBadges(
                                              uid: widget.userId,
                                              pearlRail: true,
                                            ),
                                      onOpenAchievements: viewer == null
                                          ? null
                                          : () => showModalBottomSheet<void>(
                                                context: context,
                                                isScrollControlled: true,
                                                builder: (sheet) => SafeArea(
                                                  child: ConstrainedBox(
                                                    constraints: BoxConstraints(
                                                      maxHeight:
                                                          MediaQuery.sizeOf(
                                                                      sheet)
                                                                  .height *
                                                              .72,
                                                    ),
                                                    child:
                                                        SingleChildScrollView(
                                                      padding:
                                                          const EdgeInsets.all(
                                                        12,
                                                      ),
                                                      child: badges(),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                      room: widget.roomName,
                                      onOpenRoom: widget.roomName == null
                                          ? null
                                          : () => Navigator.maybePop(context),
                                      roomTools: tracking(),
                                      gifts: viewer != null
                                          ? gifts()
                                          : const SizedBox.shrink(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      return DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [
                              RoqksaPalette.of(context).background,
                              RoqksaPalette.of(context).chrome,
                            ],
                          ),
                        ),
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(12, 8, 12, 18),
                          children: [
                            identityWithPerks(),
                            if (data?['staffTitle'] case final String title
                                when title.isNotEmpty)
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Chip(
                                  avatar: const Icon(
                                    Icons.verified_user_outlined,
                                    size: 16,
                                  ),
                                  label: Text(title),
                                ),
                              ),
                            if (snapshot.connectionState ==
                                ConnectionState.waiting)
                              const LinearProgressIndicator(),
                            if (snapshot.hasError)
                              const Padding(
                                padding: EdgeInsets.only(top: 10),
                                child: Text('تعذر تحميل بعض بيانات الملف.'),
                              ),
                            if (tracking() case final panel?) panel,
                            if (viewer != null) ...[
                              badges(),
                              Card(child: ListTile(
                                title: const Text('الداعمون'),
                                leading: const Icon(Icons.group_outlined),
                                subtitle: ProfileSupporters(uid: widget.userId),
                              )),
                              gifts(),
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
                            if (bio.isNotEmpty ||
                                (country?.isNotEmpty ?? false))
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
                final viewer = FirebaseAuth.instance.currentUser?.uid;
                if (viewer == null || viewer == widget.userId) {
                  return const SizedBox.shrink();
                }
                final data = snapshot.data?.data();
                final id = data?['memberId'] as String?;
                final name = data?['displayName'] as String? ??
                    widget.fallbackName ??
                    'عضو همس الخليج';
                final gift = widget.onSendGift;
                return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: _friendship,
                  builder: (context, friendship) {
                    final isFriend =
                        friendship.data?.data()?['status'] == 'accepted';
                    if (!isFriend && id == null && gift == null) {
                      return const SizedBox.shrink();
                    }
                    final contact = TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: RoqksaPalette.of(context).accent,
                        disabledForegroundColor:
                            RoqksaPalette.of(context).muted,
                        textStyle: const TextStyle(fontWeight: FontWeight.w800),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: isFriend
                          ? () => Navigator.of(context).push<void>(
                                ThemedPageRoute(
                                  page: 'DirectChatScreen',
                                  builder: (_) => DirectChatScreen(
                                    peer: widget.userId,
                                    name: name,
                                    onJoinRoom: widget.onJoinRoom,
                                  ),
                                ),
                              )
                          : id == null ||
                                  _sending ||
                                  _sent ||
                                  friendship.connectionState ==
                                      ConnectionState.waiting
                              ? null
                              : () => _addFriend(id),
                      icon: Icon(
                        isFriend
                            ? Icons.chat_bubble_outline_rounded
                            : _sent
                                ? Icons.check
                                : Icons.person_add_alt_1,
                        size: 18,
                      ),
                      label: Text(
                        isFriend
                            ? 'دردشة'
                            : _sent
                                ? 'تم إرسال الطلب'
                                : _sending
                                    ? 'جارٍ الإرسال'
                                    : 'إضافة صديق',
                      ),
                    );
                    if (!_details) {
                      return SafeArea(top:false,child:Padding(
                        padding:const EdgeInsets.fromLTRB(14,8,14,8),
                        child:Row(children:[
                          Expanded(child:neon.NeonPanel(contact)),
                          if(gift!=null) ...[
                            const SizedBox(width:10),
                            neon.NeonPanel(IconButton(tooltip:'إهداء',onPressed:()=>gift(context),
                              icon:const Icon(Icons.card_giftcard,color:neon.cyan))),
                          ],
                        ])));
                    }
                    return RoyalProfileActions(
                      contact: contact,
                      onGift: gift == null ? null : () => gift(context),
                    );
                  },
                );
              },
            ),
          ),
        ),
      );
}
