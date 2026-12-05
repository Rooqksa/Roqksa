// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'profile_visitors_screen.dart';
import 'direct_chat_screen.dart';
import 'friends_screen.dart';
import 'coin_store_screen.dart';
import 'vip_screen.dart';
import '../services/vip_service.dart';
import '../widgets/vip_color.dart';
import 'mic_subscription_screen.dart';
import '../services/friends_service.dart';
import '../services/tribe_service.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/received_profile_gifts.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/profile_badges.dart';
import '../widgets/member_name.dart';
import '../widgets/member_name_color_picker.dart';
import '../widgets/room_tracking_preferences.dart';
import 'tribe_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.onJoinRoom});
  final JoinTrackedRoom? onJoinRoom;
  static const background = BurgundyTheme.background;
  static const accent = BurgundyTheme.rose;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {

  String displayName = 'عضو Roqksa';
  String bio = 'أهلاً بكم في عالمي الصوتي ❤️';
  String country = 'السعودية';
  int? age;
  String? gender;
  bool hideCountry = false;
  String memberId = '';
  bool _loadingMemberId = true;
  String? _photoUrl;
  String _nameColor = '';
  bool _editingNameColor = false;
  late final _vipProfile = switch (_currentUser?.uid) {
    final String uid => const VipService().watchProfile(uid),
    _ => null,
  };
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
        final color = publicData['nameColor'];
        _nameColor = color is String ? color : '';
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
    final result = await showDialog<_ProfileEditResult>(
      context: context,
      builder: (dialogContext) => Theme(
        data: BurgundyTheme.of(dialogContext),
        child: _ProfileEditDialog(
          initialName: displayName,
          initialBio: bio,
          initialCountry: country,
          initialHideCountry: hideCountry,
          initialAge: age,
          initialGender: gender,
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

  Future<void> _editNameColor() async {
    final user = _currentUser;
    if (user == null || _editingNameColor) return;
    setState(() => _editingNameColor = true);
    try {
      final token = await user.getIdTokenResult();
      if (!mounted || _currentUser?.uid != user.uid) return;
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => MemberNameColorPicker(
          name: displayName,
          initialColor: _nameColor,
          isOwner: token.claims?['roqksaOwner'] == true,
        ),
      );
      if (choice == null || choice == _nameColor || !mounted ||
          _currentUser?.uid != user.uid) {
        return;
      }

      await FirebaseFirestore.instance.collection('publicProfiles')
          .doc(user.uid).update({'nameColor': choice});
      if (mounted && _currentUser?.uid == user.uid) {
        setState(() => _nameColor = choice);
      }
    } catch (_) {
      if (mounted) _showInfo('لون الاسم', 'تعذّر حفظ لون الاسم. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _editingNameColor = false);
    }
  }

  Future<void> _openSettings() async {
    final user = _currentUser;
    if (user == null) {
      _showInfo('الإعدادات', 'سجّل الدخول أولاً لتعديل إعدادات الخصوصية.');
      return;
    }
    await showRoomTrackingPreferences(context, user.uid);
  }

  void _showInfo(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Theme(
        data: BurgundyTheme.of(dialogContext),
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
      MaterialPageRoute(builder: (_) => const CoinStoreScreen()),
    );
  }

  void _openVisitors() {
    if (_currentUser == null) {
      _showInfo('الزوار', 'سجّل الدخول لعرض زوار ملفك.');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileVisitorsScreen()),
    );
  }

  void _openVip() {
    final user = _currentUser;
    if (user == null) {
      _showInfo('الزينة', 'سجّل الدخول لعرض زينة حسابك.');
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => VipDecorationsScreen(uid: user.uid)),
    );
  }

  Future<void> _copyInvite() async {
    await Clipboard.setData(
      const ClipboardData(text: 'https://rooqksa.github.io/Roqksa/'),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ رابط روقكسا لدعوة الأصدقاء.')),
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
      backgroundColor: BurgundyTheme.panel,
      shape: BurgundyTheme.sheetShape,
      builder: (sheet) => Theme(
        data: BurgundyTheme.of(sheet),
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
                      color: BurgundyTheme.rose,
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
    final entries = <(IconData, String, VoidCallback)>[
      (
        Icons.article_outlined,
        'منشوراتي',
        () => _showInfo(
            'منشوراتي', 'ستظهر منشوراتك هنا بعد تفعيل خدمة المنشورات.')
      ),
      (
        Icons.local_offer_outlined,
        'مركز العروض',
        _openCoinStore
      ),
      (Icons.auto_awesome_outlined, 'الزينة', _openVip),
      (Icons.monetization_on_outlined, 'متجر الكونزات', _openCoinStore),
      (
        Icons.shopping_bag_outlined,
        'المركز التجاري',
        () => _showInfo(
            'المركز التجاري', 'سيظهر متجر الهدايا والعناصر هنا عند تفعيله.')
      ),
      (
        Icons.construction_outlined,
        'استثمار المنجم',
        () => _showInfo('استثمار المنجم', 'هذه الخدمة غير متاحة حالياً.')
      ),
      (Icons.person_add_alt_1_outlined, 'ادعُ الأصدقاء', _copyInvite),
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
        color: ProfileScreen.background,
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
                            return VipService.wearsFrame(profile)
                                ? VipColor(
                                    level: vip,
                                    builder: (color) =>
                                        _accountCard(user, tribe, vip, frameColor: color),
                                  )
                                : _accountCard(user, tribe, vip);
                          },
                        ),
                        if (user != null) ...[
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: OwnerBadgeButton(key: ValueKey(user.uid), viewer: user),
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
                          onTap: () => _showInfo(
                            'محفظتي',
                            'خدمة الرصيد والعمليات غير متاحة حالياً.',
                          ),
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
                            MaterialPageRoute(
                                builder: (_) => FriendsScreen(
                                    onJoinRoom: widget.onJoinRoom)),
                          ),
                          listRow: true,
                        ),
                        if (user != null)
                          SubscriptionMenu(
                              key: ValueKey(user.uid), uid: user.uid),
                        _AccountAction(
                          icon: Icons.more_horiz,
                          label: 'المزيد من خيارات الحساب',
                          onTap: _openOtherAccountOptions,
                          listRow: true,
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

  Widget _accountCard(User? user, Tribe? tribe, int vip, {Color? frameColor}) {
    final photo = _photoUrl;
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: const Color(0xFF390D17),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF601D29), Color(0xFF290710)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: frameColor ?? BurgundyTheme.line,
            width: frameColor == null ? 1 : 3,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final portraitWidth = constraints.maxWidth * .45;
            return Stack(
              children: [
                PositionedDirectional(
                  start: 1,
                  top: 1,
                  bottom: 1,
                  width: portraitWidth,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (RoomMemberAvatar.hasPhoto(photo))
                        Image.network(
                          photo!,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorBuilder: (_, __, ___) =>
                              const _AccountPortraitFallback(),
                        )
                      else
                        const _AccountPortraitFallback(),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                          colors: [Color(0xFF350C15), Color(0x00350C15)],
                          stops: [0, .80],
                        )),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    portraitWidth - 4,
                    16,
                    14,
                    16,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MemberName(
                          displayName,
                          appearance: _nameColor,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: BurgundyTheme.ink,
                              fontSize: 29,
                              fontWeight: FontWeight.w800,
                              height: 1.18),
                        ),
                        const SizedBox(height: 4),
                        if (memberId.isNotEmpty)
                          Semantics(
                            button: true,
                            label: 'نسخ معرّفك الرقمي',
                            child: InkWell(
                              onTap: _copyMemberId,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 5),
                                child: Text('الرقم التعريفي: $memberId',
                                    style: const TextStyle(
                                        color: BurgundyTheme.ink,
                                        fontSize: 12)),
                              ),
                            ),
                          )
                        else if (_loadingMemberId)
                          const Text('جارٍ تحميل المعرّف…',
                              style: TextStyle(color: BurgundyTheme.ink))
                        else if (user != null)
                          TextButton(
                            onPressed: () => _ensureMemberId(user),
                            child: const Text('إعادة تحميل المعرّف',
                                style: TextStyle(color: BurgundyTheme.rose)),
                          ),
                        const SizedBox(height: 8),
                        _AccountBadge(
                          icon: Icons.workspace_premium_outlined,
                          label: vip == 0 ? 'VIP' : 'VIP $vip',
                          onTap: _openVip,
                        ),
                        if (tribe != null) ...[
                          const SizedBox(height: 6),
                          _AccountBadge(
                            icon: Icons.shield_outlined,
                            label: tribe.name,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => TribeScreen(id: tribe.id)),
                            ),
                          ),
                        ],
                        if (bio.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(bio,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: BurgundyTheme.rose, fontSize: 12)),
                        ],
                        if (!hideCountry && country.isNotEmpty)
                          Text(country,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: BurgundyTheme.rose, fontSize: 11)),
                        const SizedBox(height: 9),
                        Tooltip(
                          message: 'تعديل الملف الشخصي',
                          child: OutlinedButton.icon(
                            onPressed: _editProfile,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: BurgundyTheme.ink,
                              backgroundColor: const Color(0xFF57222A),
                              side:
                                  const BorderSide(color: BurgundyTheme.rose),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 9),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('تعديل الملف',
                                style: TextStyle(fontSize: 13)),
                          ),
                        ),
                        if (user != null)
                          TextButton.icon(
                            onPressed: _editingNameColor ? null : _editNameColor,
                            icon: const Icon(Icons.palette_outlined, size: 16),
                            label: const Text('لون الاسم'),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AccountMasthead extends StatelessWidget {
  const _AccountMasthead();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4B101C), ProfileScreen.background],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/profile/burgundy-satin.webp',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x07310610), ProfileScreen.background],
              ))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.graphic_eq_rounded,
                          color: BurgundyTheme.rose, size: 28),
                      SizedBox(width: 5),
                      Text('روقكسا',
                          style: TextStyle(
                            color: BurgundyTheme.rose,
                            fontSize: 31,
                            fontWeight: FontWeight.w900,
                          )),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                        child: Divider(
                            color: BurgundyTheme.rose.withValues(alpha: .60))),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Text('حسابي',
                          style: TextStyle(
                            color: BurgundyTheme.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 25,
                          )),
                    ),
                    Expanded(
                        child: Divider(
                            color: BurgundyTheme.rose.withValues(alpha: .60))),
                  ]),
                ],
              ),
            ),
          ],
        ),
      );
}

class _AccountPortraitFallback extends StatelessWidget {
  const _AccountPortraitFallback();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient:
              RadialGradient(colors: [Color(0xFF934D55), Color(0xFF46131C)]),
        ),
        child: Center(
            child: Icon(Icons.person_outline,
                size: 88, color: BurgundyTheme.rose)),
      );
}

class _AccountBadge extends StatelessWidget {
  const _AccountBadge(
      {required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF451B1B),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: BurgundyTheme.rose),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: BurgundyTheme.rose, size: 17),
            const SizedBox(width: 5),
            Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: BurgundyTheme.ink,
                        fontWeight: FontWeight.w700))),
          ]),
        ),
      );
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
    final radius = listRow ? BorderRadius.zero : BorderRadius.circular(13);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: listRow ? null : const Color(0xFF3E1019),
          gradient: prominent
              ? const LinearGradient(
                  colors: [
                    Color(0xFF61272C),
                    Color(0xFF9A5555),
                    Color(0xFF793B42)
                  ],
                )
              : null,
          border: listRow
              ? const Border(bottom: BorderSide(color: Color(0xFF5D2932)))
              : Border.all(color: BurgundyTheme.line),
        ),
        child: ListTile(
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: radius),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          minLeadingWidth: 24,
          horizontalTitleGap: 8,
          leading: Icon(icon, color: BurgundyTheme.rose, size: 24),
          title: Text(label,
              style: const TextStyle(
                color: BurgundyTheme.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              )),
          trailing: const Icon(Icons.chevron_left,
              color: BurgundyTheme.rose, size: 20),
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
  });

  final String initialName, initialBio, initialCountry;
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
                dropdownColor: BurgundyTheme.panel,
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
                dropdownColor: BurgundyTheme.panel,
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
