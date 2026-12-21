// ignore_for_file: deprecated_member_use
import '../widgets/page_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'profile_visitors_screen.dart';
import 'profile_posts_screen.dart';
import 'public_profile_screen.dart';
import 'mine_subscription_screen.dart';
import 'direct_chat_screen.dart';
import 'friends_screen.dart';
import 'coin_store_screen.dart';
import 'mall_screen.dart';
import 'my_decorations_screen.dart';
import 'profile_photo_screen.dart';
import 'official_vip_screen.dart';
import '../services/vip_service.dart';
import '../services/vip_level_perks.dart';
import '../services/account_options_service.dart';
import '../widgets/vip_color.dart';
import 'mic_subscription_screen.dart';
import '../services/friends_service.dart';
import '../services/tribe_service.dart';
import '../widgets/account_card.dart';
import '../widgets/roqksa_palette.dart';
import '../widgets/received_profile_gifts.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/profile_badges.dart';
import '../widgets/profile_tribe_banner.dart';
import '../widgets/premium_id_catalog.dart';
import '../widgets/member_name.dart';
import '../services/remembered_accounts.dart';
import 'account_settings_screen.dart';
import 'tribe_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.onJoinRoom});
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {

  String displayName = 'عضو همس الخليج';
  String bio = 'أهلاً بكم في عالمي الصوتي ❤️';
  String country = 'السعودية';
  int? age;
  String? gender;
  bool hideCountry = false;
  String memberId = '';
  bool _loadingMemberId = true;
  String? _photoUrl;
  late final _vipPlans = _currentUser == null ? null : const VipLevelPerks().watchAll();
  late final _vipProfile = switch (_currentUser?.uid) {
    final String uid => const VipService().watchProfile(uid),
    _ => null,
  };
  late final _moreOptionsVisibility = Firebase.apps.isEmpty
      ? null
      : const AccountOptionsService().visibility();
  Tribe? _tribe;
  static final _memberIdPattern = RegExp(r'^[0-9]{8}$');

  User? get _currentUser {
    try {
      return FirebaseAuth.instance.currentUser;
    } on FirebaseException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _currentUser;
    if (user == null) {
      setState(() => _loadingMemberId = false);
      return;
    }
    _loadTribe(user);
    var needsMemberIdSync = true;
    try {
      final firestore = FirebaseFirestore.instance;
      final documents = await Future.wait([
        firestore.collection('users').doc(user.uid).get(),
        firestore.collection('publicProfiles').doc(user.uid).get(),
      ]);
      final privateData = documents[0].data() ?? {};
      final publicData = documents[1].data() ?? {};
      if (!mounted || _currentUser?.uid != user.uid) return;
      final publicId = publicData['memberId'];
      final privateId = privateData['memberId'];
      setState(() {
        displayName = (privateData['displayName'] ?? publicData['displayName'] ?? displayName) as String;
        bio = (privateData['bio'] ?? publicData['bio'] ?? bio) as String;
        country = (publicData['country'] ?? privateData['country'] ?? country) as String;
        hideCountry = (publicData['hideCountry'] ?? privateData['hideCountry'] ?? false) as bool;
        if (publicId is String && _memberIdPattern.hasMatch(publicId)) {
          memberId = publicId;
          needsMemberIdSync = publicId != privateId;
        } else if (privateId is String && _memberIdPattern.hasMatch(privateId)) {
          memberId = privateId;
        }
        final photo = publicData['photoUrl'] ?? privateData['photoUrl'] ?? user.photoURL;
        _photoUrl = photo is String ? photo : null;
        age = privateData['age'] as int?;
        gender = privateData['gender'] as String?;
      });
    } catch (_) {}
    if (!mounted || _currentUser?.uid != user.uid) return;
    if (!needsMemberIdSync) {
      setState(() => _loadingMemberId = false);
      return;
    }
    await _ensureMemberId(user);
  }

  Future<void> _loadTribe(User user) async {
    try {
      final tribe = await const TribeService().forMember(user.uid);
      if (mounted && _currentUser?.uid == user.uid) {
        setState(() => _tribe = tribe);
      }
    } catch (_) {
      // The account remains available if tribe lookup fails.
    }
  }

  Future<void> _ensureMemberId(User user) async {
    setState(() => _loadingMemberId = true);
    try {
      final allocated = await FriendsService().ensureMemberId();
      if (mounted && _currentUser?.uid == user.uid) {
        setState(() => memberId = allocated);
      }
    } catch (_) {
      // Keep retry available when the Worker or network is unavailable.
    } finally {
      if (mounted) setState(() => _loadingMemberId = false);
    }
  }

  Future<void> _editProfile() async {
    final account = _currentUser;
    final result = await showDialog<_ProfileEditResult>(
      context: context,
      builder: (dialogContext) => Theme(
        data: BurgundyTheme.of(dialogContext, palette: RoqksaPalette.of(context)),
        child: _ProfileEditDialog(
          initialName: displayName,
          initialBio: bio,
          initialCountry: country,
          initialHideCountry: hideCountry,
          initialAge: age,
          initialGender: gender,
          onEditPhoto: account == null ? null : () => Navigator.of(dialogContext).push<void>(
            ThemedPageRoute(page: 'ProfilePhotoScreen',
              builder: (_) => ProfilePhotoScreen(uid: account.uid, photoUrl: _photoUrl),
            ),
          ),
        ),
      ),
    );

    if (result == null || !mounted) return;
    final user = _currentUser;
    if (user == null) return;
    try {
      final batch = FirebaseFirestore.instance.batch();
      final now = FieldValue.serverTimestamp();
      batch.set(FirebaseFirestore.instance.collection('users').doc(user.uid), {
        'uid': user.uid, 'displayName': result.name, 'bio': result.bio,
        'country': result.country, 'hideCountry': result.hideCountry,
        'age': result.age, 'gender': result.gender, 'updatedAt': now,
      }, SetOptions(merge: true));
      batch.set(FirebaseFirestore.instance.collection('publicProfiles').doc(user.uid), {
        'uid': user.uid, 'displayName': result.name, 'bio': result.bio,
        'country': result.hideCountry ? null : result.country, 'hideCountry': result.hideCountry,
        'updatedAt': now,
      }, SetOptions(merge: true));
      await batch.commit();
      if (!mounted) return;
      setState(() {
        displayName = result.name; bio = result.bio; country = result.country;
        hideCountry = result.hideCountry; age = result.age; gender = result.gender;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ بيانات الحساب.')));
    } on FirebaseException catch (error) {
      if (mounted) _showInfo('تعذر الحفظ', 'راجع صلاحيات قاعدة البيانات: ${error.code}');
    }
  }

  Future<void> _openSettings() async {
    final user = _currentUser;
    if (user == null) {
      _showInfo('الإعدادات', 'سجّل الدخول أولاً لتعديل إعدادات الخصوصية.');
      return;
    }
    await Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'AccountSettingsScreen',
        builder: (_) => AccountSettingsScreen(
          current: RememberedAccount.fromUser(
            user,
            name: displayName,
            photoUrl: _photoUrl,
            memberId: memberId.isEmpty ? null : memberId,
          ),
        ),
      ),
    );
  }

  void _showInfo(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Theme(
        data: BurgundyTheme.of(dialogContext, palette: RoqksaPalette.of(context)),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('حسناً'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCoinStore() {
    if (_currentUser == null) {
      _showInfo('متجر الكونزات', 'سجّل الدخول لعرض الباقات.');
      return;
    }
    Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'CoinStoreScreen',builder: (_) => const CoinStoreScreen()),
    );
  }

  void _openVisitors() {
    if (_currentUser == null) {
      _showInfo('الزوار', 'سجّل الدخول لعرض زوار ملفك.');
      return;
    }
    Navigator.of(context).push(
      ThemedPageRoute(page: 'ProfileVisitorsScreen',
        builder: (_) => ProfileVisitorsScreen(onJoinRoom: widget.onJoinRoom),
      ),
    );
  }

  void _openMall() {
    final user = _currentUser;
    if (user == null) {
      _showInfo('المركز التجاري', 'سجّل الدخول لفتح المركز التجاري.');
      return;
    }
    Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'MallScreen',
        builder: (_) => MallScreen(uid: user.uid, memberId: memberId),
      ),
    );
  }

  void _openVip() {
    final user = _currentUser;
    if (user == null) {
      _showInfo('VIP همس الخليج', 'سجّل الدخول لعرض مستوى VIP.');
      return;
    }
    Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'OfficialVipScreen',builder: (_) => OfficialVipScreen(uid: user.uid)),
    );
  }

  void _openDecorations() {
    final user = _currentUser;
    if (user == null) {
      _showInfo('الزينة', 'سجّل الدخول لعرض زينة حسابك.');
      return;
    }
    Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'MyDecorationsScreen',
        builder: (_) => MyDecorationsScreen(uid: user.uid, memberId: memberId),
      ),
    );
  }

  Future<void> _copyInvite() async {
    await Clipboard.setData(
      const ClipboardData(text: 'https://rooqksa.github.io/Roqksa/'),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ رابط همس الخليج لدعوة الأصدقاء.')),
    );
  }

  Future<void> _copyMemberId() async {
    await Clipboard.setData(ClipboardData(text: memberId));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ معرّفك الرقمي.')),
    );
  }

  void _openOtherAccountOptions() {
    const options = <(IconData, String, String)>[
      (
        Icons.workspace_premium_outlined,
        'المستوى',
        'تفاصيل مستوى العضوية ستظهر هنا.'
      ),
      (Icons.emoji_events_outlined, 'مستوى اللعبة', 'مستوى اللعبة ومكافآته.'),
      (Icons.diamond_outlined, 'التأثير', 'مؤشر التأثير والتفاعل.'),
      (Icons.stars_outlined, 'شارة ولقب', 'الألقاب والشارات المتاحة.'),
      (Icons.favorite_border, 'مكان السي بي', 'إعدادات مكانك المفضل.'),
      (Icons.shield_outlined, 'الأيدي المميزة', 'الأرقام المميزة.'),
      (Icons.masks_outlined, 'شخص غامض', 'خيارات الظهور والشخصيات.'),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RoqksaPalette.of(context).panel,
      builder: (sheet) => Theme(
        data: BurgundyTheme.of(sheet, palette: RoqksaPalette.of(context)),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: RoqksaPalette.of(context).accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final (icon, title, description) in options) ...[
                    ListTile(
                      leading: Icon(icon),
                      title: Text(title),
                      onTap: () {
                        Navigator.pop(sheet);
                        _showInfo(title, description);
                      },
                    ),
                    const Divider(height: 1),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _currentUser;
    final tribe = _tribe;
    final palette = RoqksaPalette.of(context);
    final entries = <(IconData, String, VoidCallback)>[
      if (user != null)
        (Icons.badge_outlined, 'عرض ملفي التعريفي', () {
          Navigator.of(context).push<void>(ThemedPageRoute(page: 'PublicProfileScreen',
            builder: (_) => PublicProfileScreen(
              userId: user.uid,
              fallbackName: user.displayName,
              fallbackPhoto: user.photoURL,
              onJoinRoom: widget.onJoinRoom,
            ),
          ));
        }),
      (Icons.article_outlined, 'منشوراتي', () {
        if (user == null) {
          _showInfo('منشوراتي', 'سجّل الدخول لعرض منشوراتك.');
          return;
        }
        Navigator.of(context).push<void>(ThemedPageRoute(page: 'ProfilePostsScreen',
          builder: (_) => ProfilePostsScreen(uid: user.uid),
        ));
      }),
      (
        Icons.local_offer_outlined,
        'مركز العروض',
        _openCoinStore
      ),
      (
        Icons.shopping_bag_outlined,
        'المركز التجاري',
        _openMall
      ),
      (Icons.construction_outlined, 'اشتراك المنجم', () {
        if (user == null) {
          _showInfo('اشتراك المنجم', 'سجّل الدخول لعرض باقات المنجم.');
          return;
        }
        Navigator.of(context).push<void>(ThemedPageRoute(page: 'MineSubscriptionScreen',
          builder: (_) => MineSubscriptionScreen(uid: user.uid),
        ));
      }),
      (Icons.person_add_alt_1_outlined, 'ادعُ الأصدقاء', _copyInvite),
      (Icons.auto_awesome_outlined, 'الزينة', _openDecorations),
      (Icons.monetization_on_outlined, 'متجر الكونزات', _openCoinStore),
      (
        Icons.help_outline,
        'المساعدة',
        () => _showInfo(
              'المساعدة',
              'لتحديث بياناتك اختر «تعديل الملف». لإدارة السماح بتتبّع الغرف افتح «الإعدادات والخصوصية».',
            )
      ),
      (Icons.settings_outlined, 'الإعدادات', _openSettings),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: palette.background,
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const _AccountMasthead(),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 2, 10, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StreamBuilder<Map<String, dynamic>?>(
                          stream: _vipProfile,
                          builder: (context, snapshot) {
                            final profile = snapshot.data;
                            final vip = VipService.levelOf(profile);
                            final nameAppearance = MemberName.appearanceOf(profile);
                            if (vip == 0) {
                              return _accountCard(context, user, vip, nameAppearance: nameAppearance);
                            }
                            return StreamBuilder<Map<int, VipPerkPlan>>(
                              stream: _vipPlans,
                              builder: (context, plans) {
                                final plan = plans.data?[vip];
                                final active = plan?.active == true ? plan : null;
                                final rankRgb = active?.style(VipPerk.rankBadge);
                                final idRgb = active?.style(VipPerk.specialId);
                                return VipColor(
                                  level: vip,
                                  builder: (color) => _accountCard(
                                    context, user, vip,
                                    frameLevel: active == null
                                        ? VipService.equippedFrameLevelOf(profile) : null,
                                    frameDesign: active?.style(VipPerk.royalFrame),
                                    vipBadgeColor: active == null
                                        ? color : rankRgb == null ? null : Color(0xFF000000 | rankRgb),
                                    vipIdColor: idRgb == null ? null : Color(0xFF000000 | idRgb),
                                    nameAppearance: nameAppearance,
                                  ),
                                );
                              },
                            );
                          },
                        ),
                        if (user != null) ...[
                          if (tribe == null)
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: OwnerBadgeButton(key: ValueKey(user.uid), viewer: user),
                            )
                          else
                            ProfileTribeBanner(
                              name: tribe.name,
                              trailing: OwnerBadgeButton(key: ValueKey(user.uid), viewer: user),
                              onTap: () => Navigator.of(context).push<void>(
                                ThemedPageRoute(page: 'TribeScreen',builder: (_) => TribeScreen(id: tribe.id, onJoinRoom: widget.onJoinRoom)),
                              ),
                            ),
                          ProfileBadges(key: ValueKey(user.uid), uid: user.uid),
                        ],
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                            child: _AccountAction(
                              icon: Icons.card_giftcard_outlined,
                              label: 'الهدايا المستلمة',
                              onTap: () {
                                if (user == null) {
                                  _showInfo('الهدايا المستلمة', 'سجّل الدخول لعرض هدايا حسابك.');
                                } else {
                                  openReceivedProfileGifts(context, user.uid);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _AccountAction(
                              icon: Icons.groups_outlined,
                              label: 'الزوار',
                              onTap: _openVisitors,
                            ),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        _AccountAction(
                          icon: Icons.account_balance_wallet_outlined,
                          label: 'محفظتي',
                          prominent: true,
                          onTap: () {
                            if (user == null) {
                              _showInfo('محفظتي', 'سجّل الدخول لعرض رصيدك وطلبات الشحن.');
                              return;
                            }
                            Navigator.of(context).push<void>(
                              ThemedPageRoute(page: 'CoinStoreScreen',builder: (_) => CoinStoreScreen(walletUid: user.uid)),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        for (final (icon, label, tap) in entries)
                          _AccountAction(
                              icon: icon,
                              label: label,
                              onTap: tap,
                              listRow: true),
                        const SizedBox(height: 8),
                        _AccountAction(
                          icon: Icons.people_alt_outlined,
                          label: 'الأصدقاء',
                          onTap: () => Navigator.of(context).push(
                            ThemedPageRoute(page: 'FriendsScreen',
                                builder: (_) => FriendsScreen(
                                    onJoinRoom: widget.onJoinRoom)),
                          ),
                          listRow: true,
                        ),
                        if (user != null)
                          SubscriptionMenu(
                              key: ValueKey(user.uid), uid: user.uid),
                        StreamBuilder<bool>(
                          stream: _moreOptionsVisibility,
                          builder: (context, snapshot) => snapshot.data == false
                              ? const SizedBox.shrink()
                              : _AccountAction(
                                  icon: Icons.more_horiz,
                                  label: 'المزيد من خيارات الحساب',
                                  onTap: _openOtherAccountOptions,
                                  listRow: true,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _accountCard(BuildContext context, User? user, int vip,
      {int? frameLevel, int? frameDesign, Color? vipBadgeColor, Color? vipIdColor, Object? nameAppearance}) {
    final palette = RoqksaPalette.of(context);
    final Widget regularId;
    if (memberId.isNotEmpty) {
      regularId = Semantics(
        button: true,
        label: 'نسخ معرّفك الرقمي',
        child: InkWell(
          onTap: _copyMemberId,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              'الرقم التعريفي: $memberId',
              style: TextStyle(color: palette.ink, fontSize: 12),
            ),
          ),
        ),
      );
    } else if (_loadingMemberId) {
      regularId = Text('جارٍ تحميل المعرّف…', style: TextStyle(color: palette.ink));
    } else if (user != null) {
      regularId = TextButton(
        onPressed: () => _ensureMemberId(user),
        child: Text('إعادة تحميل المعرّف', style: TextStyle(color: palette.accent)),
      );
    } else {
      regularId = const SizedBox.shrink();
    }
    return AccountCard(
      photo: _photoUrl,
      photoUid: user?.uid,
      showPrivateCpGift: user != null,
      vipFrameLevel: frameLevel,
      vipFrameDesign: frameDesign,
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        MemberName(
          displayName,
          appearance: nameAppearance,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: palette.ink,
              fontSize: 29,
              fontWeight: FontWeight.w800,
              height: 1.18),
        ),
        const SizedBox(height: 4),
        if (user != null)
          PremiumIdLabel(key: ValueKey(user.uid), uid: user.uid, fallback: regularId, vipColor: vipIdColor)
        else
          regularId,
        const SizedBox(height: 8),
        if (vipBadgeColor != null)
          InkWell(
            onTap: _openVip,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: VipRankBadge(level: vip, color: vipBadgeColor),
            ),
          )
        else
          _AccountBadge(
            icon: Icons.workspace_premium_outlined,
            label: 'VIP',
            onTap: _openVip,
          ),
        if (bio.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(bio,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: palette.muted, fontSize: 12)),
        ],
        if (!hideCountry && country.isNotEmpty)
          Text(country,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: palette.muted, fontSize: 11)),
        const SizedBox(height: 9),
        Tooltip(
          message: 'تعديل الملف الشخصي',
          child: OutlinedButton.icon(
            onPressed: _editProfile,
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.ink,
              backgroundColor: palette.field,
              side:
                  BorderSide(color: palette.accent),
              padding:
                  const EdgeInsets.symmetric(horizontal: 9),
            ),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('تعديل الملف',
                style: TextStyle(fontSize: 13)),
          ),
        ),
        ],
      ),
    );
  }
}

class _AccountMasthead extends StatelessWidget {
  const _AccountMasthead();

  @override
  Widget build(BuildContext context) {
    final palette = RoqksaPalette.of(context);
    return ColoredBox(
      color: palette.chrome,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Text(
          'حسابي',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.ink, fontSize: 25, fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _AccountBadge extends StatelessWidget {
  const _AccountBadge(
      {required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = RoqksaPalette.of(context);
    return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: palette.field,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: palette.accent),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: palette.accent, size: 17),
            const SizedBox(width: 5),
            Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: palette.ink,
                        fontWeight: FontWeight.w700))),
          ]),
        ),
      );
  }
}

class _AccountAction extends StatelessWidget {
  const _AccountAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.listRow = false,
    this.prominent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool listRow;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final palette = RoqksaPalette.of(context);
    final radius = listRow ? BorderRadius.zero : BorderRadius.circular(13);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: palette.panel,
          gradient: prominent
              ? LinearGradient(colors: [palette.field, palette.selected, palette.panel])
              : null,
          border: listRow
              ? Border(bottom: BorderSide(color: palette.line))
              : Border.all(color: palette.line),
        ),
        child: ListTile(
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: radius),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          minLeadingWidth: 24,
          horizontalTitleGap: 8,
          leading: Icon(icon, color: palette.accent, size: 24),
          title: Text(label,
              style: TextStyle(
                color: palette.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              )),
          trailing: Icon(Icons.chevron_left,
              color: palette.accent, size: 20),
        ),
      ),
    );
  }
}

class _ProfileEditResult {
  const _ProfileEditResult({
    required this.name,
    required this.bio,
    required this.country,
    required this.hideCountry,
    required this.age,
    required this.gender,
  });

  final String name;
  final String bio;
  final String country;
  final bool hideCountry;
  final int? age;
  final String? gender;
}

class _ProfileEditDialog extends StatefulWidget {
  const _ProfileEditDialog({
    required this.initialName,
    required this.initialBio,
    required this.initialCountry,
    required this.initialHideCountry,
    required this.initialAge,
    required this.initialGender,
    this.onEditPhoto,
  });

  final String initialName, initialBio, initialCountry;
  final VoidCallback? onEditPhoto;
  final bool initialHideCountry;
  final int? initialAge;
  final String? initialGender;

  @override
  State<_ProfileEditDialog> createState() => _ProfileEditDialogState();
}

class _ProfileEditDialogState extends State<_ProfileEditDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  late final TextEditingController _ageController;
  late String _country;
  late bool _hideCountry;
  String? _gender;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _bioController = TextEditingController(text: widget.initialBio);
    _ageController = TextEditingController(text: widget.initialAge?.toString() ?? '');
    _country = widget.initialCountry;
    _hideCountry = widget.initialHideCountry;
    _gender = widget.initialGender;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        scrollable: true,
        title: const Text('تعديل الملف الشخصي'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onEditPhoto != null)
                OutlinedButton.icon(
                  onPressed: widget.onEditPhoto,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('تغيير صورة الحساب'),
                ),
              TextFormField(
                controller: _nameController,
                maxLength: 24,
                decoration: const InputDecoration(labelText: 'الاسم الظاهر'),
                validator: (value) {
                  final name = value?.trim() ?? '';
                  if (name.length < 2) {
                    return 'الاسم يجب أن يكون حرفين على الأقل';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _bioController,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'النبذة الشخصية'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _country,
                dropdownColor: Theme.of(context).colorScheme.surface,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'البلد'),
                items: const ['السعودية','الإمارات','الكويت','قطر','البحرين','عُمان','مصر','العراق','الأردن','لبنان','المغرب','الجزائر','تونس','اليمن','السودان','فلسطين','سوريا','تركيا','أخرى']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) { if (v != null) setState(() => _country = v); },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إخفاء البلد عن الآخرين'),
                value: _hideCountry,
                onChanged: (v) => setState(() => _hideCountry = v),
              ),
              TextFormField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'العمر'),
                validator: (v) {
                  final raw = v?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  final n = int.tryParse(raw);
                  if (n == null || n < 13 || n > 120) return 'أدخل عمراً صحيحاً من 13 إلى 120';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _gender,
                dropdownColor: Theme.of(context).colorScheme.surface,
                decoration: const InputDecoration(labelText: 'الجنس'),
                items: const [
                  DropdownMenuItem(value: 'ذكر', child: Text('ذكر')),
                  DropdownMenuItem(value: 'أنثى', child: Text('أنثى')),
                ],
                onChanged: (v) => setState(() => _gender = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                Navigator.pop(
                  context,
                  _ProfileEditResult(
                    name: _nameController.text.trim(),
                    bio: _bioController.text.trim(),
                    country: _country,
                    hideCountry: _hideCountry,
                    age: int.tryParse(_ageController.text.trim()),
                    gender: _gender,
                  ),
                );
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}
