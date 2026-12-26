// ignore_for_file: deprecated_member_use

import '../widgets/gold_chat_frames.dart';
import '../widgets/page_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/account_options_service.dart';
import '../vip_kit/vip_kit_studio_screen.dart';
import '../services/app_staff_service.dart';
import '../services/mic_style_service.dart';
import '../services/room_appearance_service.dart';
import '../widgets/room_reaction_picker.dart';
import '../widgets/home_campaign_banner.dart';
import 'space_wheel_admin_screen.dart';
import '../widgets/mic_seat_style.dart';
import '../widgets/profile_appearance_choices.dart';
import 'admin_permissions_screen.dart';
import 'mine_subscription_screen.dart';
import 'room_observation_screen.dart';
import 'safety_reports_screen.dart';
import 'create_room_dialog.dart';
import 'alliance_challenge_screen.dart';
import 'last_chair_admin_screen.dart';
import 'coin_store_screen.dart';
import 'coin_gifts_screen.dart';
import 'coin_agency_screen.dart';
import 'room_gift_prices_screen.dart';
import 'svga_pack_admin_screen.dart';
import 'coin_top_up_screen.dart';
import 'tribe_market_screen.dart';
import 'castle_market_packs_screen.dart';
import 'castle_skins_screen.dart';
import 'palace_screen.dart';
import 'vip_avatar_frames_admin_screen.dart';
import 'vip_screen.dart';
import 'official_vip_admin_screen.dart';
import 'private_cp_frame_admin_screen.dart';
import 'vip_room_visuals_admin_screen.dart';
import 'voice_wave_catalog_admin_screen.dart';
import 'profile_photo_admin_screen.dart';
import 'room_appearance_screen.dart';
import 'subscription_plans_screen.dart';
import 'subscription_tiers_admin_screen.dart';

class MicSubscriptionScreen extends StatefulWidget {
  const MicSubscriptionScreen({super.key, required this.uid});

  final String uid;

  @override
  State<MicSubscriptionScreen> createState() => _MicSubscriptionScreenState();
}

class _MicSubscriptionScreenState extends State<MicSubscriptionScreen> {
  final _service = const MicStyleService();
  late final _visibility = _service.visibility();
  late final _selection = _service.watch(widget.uid);
  bool _saving = false;

  Future<void> _save(int design, {int? rgb}) async {
    setState(() => _saving = true);
    try {
      await _service.save(widget.uid, design, rgb: rgb);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ شكل المايك. حاول مرة أخرى.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseColor(int? rgb) async {
    var color = Color(0xFF000000 | (rgb ?? 0x31E4D4));
    final result = await showDialog<Color>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final hsv = HSVColor.fromColor(color);
          return AlertDialog(
            title: const Text('لون المايك'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  backgroundColor: color,
                  child: const Icon(Icons.mic_rounded, color: Colors.white),
                ),
                Slider(
                  activeColor: color,
                  value: hsv.hue,
                  max: 360,
                  onChanged: (value) => setDialogState(
                    () => color = hsv.withHue(value).toColor(),
                  ),
                ),
                Slider(
                  activeColor: color,
                  value: hsv.saturation,
                  label: 'التشبّع',
                  onChanged: (value) => setDialogState(
                    () => color = hsv.withSaturation(value).toColor(),
                  ),
                ),
                Slider(
                  activeColor: color,
                  value: hsv.value,
                  label: 'السطوع',
                  onChanged: (value) => setDialogState(
                    () => color = hsv.withValue(value).toColor(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, color),
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
    if (mounted && result != null) {
      await _save(7, rgb: result.toARGB32() & 0xFFFFFF);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('مظهر المايكات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<bool>(
            stream: _visibility,
            builder: (context, visibility) {
              if (!visibility.hasData && !visibility.hasError) {
                return const Center(child: CircularProgressIndicator());
              }
              if (visibility.data != true) {
                return Center(
                  child: Text(
                    visibility.hasError
                        ? 'تعذّر تحميل أشكال المايك.'
                        : 'أشكال المايك غير متاحة حاليًا.',
                  ),
                );
              }
              return StreamBuilder<({int design, int? rgb})?>(
                stream: _selection,
                builder: (context, snapshot) {
                  final selected = snapshot.data;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'اختر تصميماً ليظهر حول صورتك عند جلوسك على المايك. الخيارات متاحة مجاناً حالياً.',
                      ),
                      const SizedBox(height: 16),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.05,
                        children: [
                          for (var i = 0; i < micSeatStyles.length; i++)
                            OutlinedButton(
                              onPressed: _saving ? null : () => _save(i + 1),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.all(8),
                                side: selected?.design == i + 1
                                    ? BorderSide(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        width: 2,
                                      )
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox.square(
                                    dimension: 52,
                                    child: MicSeatStyle(
                                      design: i + 1,
                                      child: const CircleAvatar(
                                        child: Icon(Icons.mic_rounded),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '${i + 1} · ${micSeatStyles[i].name}',
                                    textAlign: TextAlign.center,
                                  ),
                                  if (selected?.design == i + 1)
                                    const Icon(Icons.check_rounded, size: 16),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        leading: const Icon(Icons.palette_outlined),
                        title: const Text('لون مخصص'),
                        trailing: selected?.design == 7
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: _saving
                            ? null
                            : () => _chooseColor(selected?.rgb),
                      ),
                      ListTile(
                        leading: const Icon(Icons.restart_alt_rounded),
                        title: const Text('المظهر الافتراضي'),
                        onTap: _saving ? null : () => _save(0),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    ),
  );
}

class SubscriptionOptionsScreen extends StatefulWidget {
  const SubscriptionOptionsScreen({super.key, required this.uid});

  final String uid;

  @override
  State<SubscriptionOptionsScreen> createState() =>
      _SubscriptionOptionsScreenState();
}

class _SubscriptionOptionsScreenState extends State<SubscriptionOptionsScreen> {
  late final _micVisibility = const MicStyleService().visibility();
  late final _planVisibility = const RoomAppearanceService().visibility();

  Widget _option(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required WidgetBuilder builder,
  }) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: () => Navigator.of(context).push<void>(
        ThemedPageRoute(page: 'SubscriptionOptions:$title', builder: builder),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('الاشتراك')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<bool>(
            stream: _micVisibility,
            builder: (context, snapshot) => snapshot.data == true
                ? _option(
                    context,
                    title: 'مظهر المايكات',
                    subtitle: 'أشكال المايك ولونه',
                    icon: Icons.mic_outlined,
                    builder: (_) => MicSubscriptionScreen(uid: widget.uid),
                  )
                : const SizedBox.shrink(),
          ),
          _option(
            context,
            title: 'الملف الشخصي',
            subtitle: 'معاينة تصاميم الملف الشخصي واختيار المظهر',
            icon: Icons.account_circle_outlined,
            builder: (_) => Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                appBar: AppBar(title: const Text('الملف الشخصي')),
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [ProfileAppearanceChoices(uid: widget.uid)],
                ),
              ),
            ),
          ),
          StreamBuilder<bool>(
            stream: _planVisibility,
            builder: (context, snapshot) => snapshot.data == true
                ? _option(
                    context,
                    title: 'باقات الاشتراك',
                    subtitle: 'الباقات والمزايا والتفعيل',
                    icon: Icons.workspace_premium_outlined,
                    builder: (_) => SubscriptionPlansScreen(uid: widget.uid),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );
}

class SubscriptionControl extends StatefulWidget {
  const SubscriptionControl({super.key});

  @override
  State<SubscriptionControl> createState() => _SubscriptionControlState();
}

class _SubscriptionControlState extends State<SubscriptionControl> {
  late final _owner = FirebaseAuth.instance.currentUser?.getIdTokenResult();
  final _service = const MicStyleService();
  late final _visibility = _service.visibility();
  final _accountOptions = const AccountOptionsService();
  late final _accountOptionsVisibility = _accountOptions.visibility();
  bool _saving = false;
  bool _savingAccountOptions = false;

  Future<void> _setAccountOptionsVisible(bool value) async {
    setState(() => _savingAccountOptions = true);
    try {
      await _accountOptions.setVisible(value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ إعداد خيارات الحساب.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingAccountOptions = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFF101722),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101722),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.workspace_premium_rounded, color: Color(0xFFE8B965)),
          SizedBox(width: 8),
          Text('لوحة التحكم', style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
      ),
      body: FutureBuilder<IdTokenResult>(
        future: _owner,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data?.claims?['roqksaOwner'] != true) {
            return const Center(child: Text('هذه اللوحة مخصصة لمالك التطبيق.'));
          }
          return _dashboard(context);
        },
      ),
    ),
  );

  int _selected = 0;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _normalize(String value) => value.trim().toLowerCase()
      .replaceAll(RegExp('[إأآ]'), 'ا').replaceAll('ة', 'ه');

  Widget _dashboard(BuildContext context) {
    final groups = <(String, IconData, Color, List<(String, Widget)>)>[
      ('الأعضاء والإشراف', Icons.groups_rounded, const Color(0xFFE8B965), <(String, Widget)>[
        ('طاقم الإدارة والصلاحيات الأعضاء الرتب الحظر فحص الرسائل سجل الإجراءات الآيديات', ListTile(
                leading: const Icon(Icons.manage_accounts_outlined),
                title: const Text('طاقم الإدارة والصلاحيات'),
                subtitle: const Text('تعيين الرتب وتفويض VIP وسجل الإجراءات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'AdminPermissionsScreen',builder: (_) => const AdminPermissionsScreen()),
                ),
              )),
        ('مراجعة البلاغات', _page(
                context,
                Icons.flag_outlined,
                'مراجعة البلاغات',
                const SafetyReportsScreen(),
              )),
      ]),
      ('الشحن والكونزات', Icons.account_balance_wallet_rounded, const Color(0xFF53D5B0), <(String, Widget)>[
        ('طلبات شحن الكونزات', ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('طلبات شحن الكونزات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'CoinTopUpScreen',builder: (_) => const CoinTopUpScreen()),
                ),
              )),
        ('إدارة وكلاء الشحن وكالة', _page(
                context,
                Icons.store_mall_directory_outlined,
                'إدارة وكلاء الشحن',
                const CoinAgencyAdminScreen(),
              )),
        ('إدارة متجر الكونزات', ListTile(
                leading: const Icon(Icons.monetization_on_outlined),
                title: const Text('إدارة متجر الكونزات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'CoinStoreAdminScreen',builder: (_) => const CoinStoreAdminScreen()),
                ),
              )),
        ('إهداء الكونزات', ListTile(
                leading: const Icon(Icons.card_giftcard_outlined),
                title: const Text('إهداء الكونزات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'CoinGiftsScreen',builder: (_) => const CoinGiftsScreen()),
                ),
              )),
      ]),
      ('مركز VIP', Icons.diamond_rounded, const Color(0xFFBD9AFF), <(String, Widget)>[
        ('في آي بي رسمي رفع تنزيل VIP', _page(
                context,
                Icons.military_tech_outlined,
                'في آي بي رسمي',
                const OfficialVipAdminScreen(),
                subtitle: 'منح مستوى العضو ورفعه أو تنزيله',
              )),
        ('إدارة VIP', ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: const Text('إدارة VIP'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipAdminScreen',builder: (_) => const VipAdminScreen()),
                ),
              )),
        ('استوديو أطقم VIP الملكية', _page(
                context,
                Icons.auto_awesome_outlined,
                'استوديو أطقم VIP الملكية',
                const VipKitStudioScreen(),
                subtitle: 'تصميم ومعاينة أطقم المستويات من ١ إلى ١٩',
              )),
        ('إطارات مستويات VIP', ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('إطارات مستويات VIP'),
                subtitle: const Text('اختيار الإطار الذي يظهر تلقائيًا لكل مستوى'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipAvatarFramesAdminScreen',
                    builder: (_) => const VipAvatarFramesAdminScreen(),
                  ),
                ),
              )),
        ('مظهر VIP في الروم الموجة الفقاعة', ListTile(
                leading: const Icon(Icons.color_lens_outlined),
                title: const Text('مظهر VIP في الروم'),
                subtitle: const Text('ألوان الإطار وموجة الصوت وفقاعة الدردشة لكل مستوى'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipRoomVisualsAdminScreen',builder: (_) => const VipRoomVisualsAdminScreen()),
                ),
              )),
      ]),
      ('الغرف والمايكات', Icons.mic_rounded, const Color(0xFF5CCDF2), <(String, Widget)>[
        ('الغرف العامة النشطة مراقبة الرومات', _page(
                context,
                Icons.visibility_outlined,
                'الغرف العامة النشطة',
                const RoomObservationScreen(owner: true),
                subtitle: 'البحث عن غرفة ومراجعة الصوت والدردشة',
              )),
        ('إنشاء غرفة', ListTile(
                leading: const Icon(Icons.add_circle_outline),
                title: const Text('إنشاء غرفة'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () async {
                  final room = await showCreateRoomDialog(context);
                  if (room == null || !context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تم إنشاء غرفة ${room.name}.')),
                  );
                },
              )),
        ('مظهر الغرف الرومات', const RoomAppearanceControl()),
        ('اشتراك أشكال المايك', StreamBuilder<bool>(
                stream: _visibility,
                builder: (context, snapshot) => SwitchListTile(
                  title: const Text('إظهار اشتراك أشكال المايك'),
                  subtitle: const Text('في الحساب وأدوات الروم'),
                  value: snapshot.data ?? false,
                  onChanged: _saving || !snapshot.hasData
                      ? null
                      : (value) async {
                          setState(() => _saving = true);
                          try {
                            await _service.setVisible(value);
                          } catch (_) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('تعذر حفظ إعداد الاشتراك.'),
                                ),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _saving = false);
                          }
                        },
                ),
              )),
        ('إدارة موجات الصوت', ListTile(
                leading: const Icon(Icons.graphic_eq),
                title: const Text('إدارة موجات الصوت'),
                subtitle: const Text('إظهار وإخفاء كل موجة وتحديد سعرها بالكونز'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VoiceWaveCatalogAdminScreen',
                    builder: (_) => const VoiceWaveCatalogAdminScreen(),
                  ),
                ),
              )),
        ('تفاعلات الغرفة', const RoomReactionPackControl()),
      ]),
      ('الهدايا والشارات', Icons.card_giftcard_rounded, const Color(0xFFFF94AC), <(String, Widget)>[
        ('أسعار هدايا الرومات', ListTile(
                leading: const Icon(Icons.redeem_outlined),
                title: const Text('أسعار هدايا الرومات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'RoomGiftPricesScreen',builder: (_) => const RoomGiftPricesScreen()),
                ),
              )),
        ('شارات وهدايا إنجاز SVGA', ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: const Text('شارات وهدايا إنجاز'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => const SvgaPackAdminScreen(),
                )),
              )),
        ('هدية إطار العلاقة CP ٣٣', _page(
                context,
                Icons.favorite_border,
                'هدية إطار العلاقة CP ٣٣',
                const PrivateCpFrameAdminScreen(),
                subtitle: 'إهداء خاص يدوي للعضو الذي تختاره',
              )),
      ]),
      ('المظهر والهوية', Icons.palette_rounded, const Color(0xFFF2AE78), <(String, Widget)>[
        ('إدارة صور الحساب', ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('إدارة صور الحساب'),
                subtitle: const Text('الصور المتحركة وسعر الاشتراك'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'ProfilePhotoAdminScreen',builder: (_) => const ProfilePhotoAdminScreen()),
                ),
              )),
        ('ألوان الأسماء', ListTile(
                leading: const Icon(Icons.color_lens_outlined),
                title: const Text('ألوان الأسماء'),
                subtitle: const Text('اختيار لون اسمك ومنح الألوان للأعضاء'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipAdminScreen',builder: (_) => const VipAdminScreen(nameColorsOnly: true)),
                ),
              )),
        if (PageColorsScope.of(context)?.isOwner == true) ('إطارات الرسائل الذهبية', _page(
                  context, Icons.chat_bubble_outline,
                  'إدارة إطارات الرسائل الذهبية',
                  const GoldChatFrameAdmin(),
                  subtitle: '٣٠ إطارًا · إظهار وإخفاء · متجر وVIP وإهداء',
                )),
      ]),
      ('الاشتراكات', Icons.layers_rounded, const Color(0xFF8EB9FF), <(String, Widget)>[
        ('إدارة باقات الاشتراك', ListTile(
                leading: const Icon(Icons.tune_rounded),
                title: const Text('إدارة باقات الاشتراك'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'SubscriptionTiersAdminScreen',
                    builder: (_) => const SubscriptionTiersAdminScreen(),
                  ),
                ),
              )),
        ('إدارة اشتراك المنجم', _page(
                context,
                Icons.construction_outlined,
                'إدارة اشتراك المنجم',
                const MineSubscriptionAdminScreen(),
                subtitle: 'تحديد المجاني ومراجعة طلبات الاشتراك',
              )),
      ]),
      ('القبائل والقلاع', Icons.castle_rounded, const Color(0xFFE5C686), <(String, Widget)>[
        ('إظهار القبائل التحالف', const AllianceVisibilityControl()),
        ('إدارة أسواق القلاع', ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: const Text('إدارة أسواق القلاع'),
                subtitle: const Text('شروط الإيجار ومنح الموارد للأسواق المستأجرة'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'TribeMarketAdminScreen',builder: (_) => const TribeMarketAdminScreen()),
                ),
              )),
        ('إدارة باقات القلعة', ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('إدارة باقات القلعة'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(ThemedPageRoute(page: 'CastleMarketPacksScreen',
                  builder: (_) => const CastleMarketPacksScreen.admin(),
                )),
              )),
        ('إدارة زينات القلاع', ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: const Text('إدارة زينات القلاع'),
                subtitle: const Text('إظهار وإخفاء الزينات وتحديد أسعارها بالكونز'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'CastleSkinsScreen',
                    builder: (_) =>
                        const CastleSkinsScreen(mode: CastleSkinsMode.admin),
                  ),
                ),
              )),
        ('تحكم في القصر', ListTile(
                leading: const Icon(Icons.castle_outlined),
                title: const Text('تحكم في القصر'),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'PalaceAdminScreen',builder: (_) => const PalaceAdminScreen(gifts: false)),
                ),
              )),
        ('هدايا القصر', ListTile(
                leading: const Icon(Icons.card_giftcard),
                title: const Text('هدايا القصر'),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'PalaceAdminScreen',builder: (_) => const PalaceAdminScreen(gifts: true)),
                ),
              )),
      ]),
      ('الألعاب', Icons.sports_esports_rounded, const Color(0xFF6CDDDC), <(String, Widget)>[
        ('إدارة عجلة همس الخليج', _page(
                context,
                Icons.casino_outlined,
                'إدارة عجلة همس الخليج',
                const SpaceWheelAdminScreen(),
              )),
        ('إدارة الكرسي الأخير', ListTile(
                leading: const Icon(Icons.chair_alt_outlined),
                title: const Text('إدارة الكرسي الأخير'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'LastChairAdminScreen',builder: (_) => const LastChairAdminScreen()),
                ),
              )),
      ]),
      ('إعدادات التطبيق', Icons.settings_rounded, const Color(0xFFBAC7DA), <(String, Widget)>[
        ('إعلانات بانر الرئيسية الحملات', const HomeCampaignBannerControl()),
        ('إظهار المزيد من خيارات الحساب', StreamBuilder<bool>(
                stream: _accountOptionsVisibility,
                builder: (context, snapshot) => SwitchListTile(
                  title: const Text('إظهار المزيد من خيارات الحساب'),
                  subtitle: const Text('إظهار الزر في صفحة «حسابي» للجميع'),
                  secondary: const Icon(Icons.more_horiz),
                  value: snapshot.data ?? true,
                  onChanged: _savingAccountOptions || !snapshot.hasData
                      ? null
                      : _setAccountOptionsVisible,
                ),
              )),
      ]),
    ];
    final query = _normalize(_search.text);
    final results = <Widget>[];
    for (final group in groups) {
      if (query.isEmpty && group != groups[_selected]) continue;
      final matches = group.$4.where((item) => query.isEmpty ||
          _normalize('${group.$1} ${item.$1}').contains(query)).toList();
      if (matches.isEmpty) continue;
      results.add(Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Row(children: [
          Icon(group.$2, color: group.$3, size: 21),
          const SizedBox(width: 8),
          Expanded(child: Text(group.$1, style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17))),
          Text('${matches.length}', style: TextStyle(color: group.$3)),
        ]),
      ));
      results.add(Material(
        key: ValueKey(group.$1),
        color: const Color(0xFF1B2534),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: ListTileTheme(
          iconColor: group.$3, textColor: Colors.white,
          child: Column(children: [
            for (final item in matches) ...[
              if (item != matches.first) const Divider(height: 1, color: Colors.white12),
              KeyedSubtree(key: ValueKey(item.$1), child: item.$2),
            ],
          ]),
        ),
      ));
    }
    Widget tile(int index) {
      final group = groups[index];
      final active = _selected == index;
      final color = group.$3;
      return Material(
        color: active ? Color.alphaBlend(color.withAlpha(40), const Color(0xFF17202E))
            : const Color(0xFF192230),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: active ? color : color.withAlpha(60))),
        clipBehavior: Clip.antiAlias,
        child: Semantics(selected: active, button: true, child: InkWell(
          onTap: () => setState(() => _selected = index),
          child: Padding(padding: const EdgeInsets.all(8), child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(group.$2, size: index < 4 ? 28 : 23, color: color),
              const SizedBox(height: 5),
              FittedBox(fit: BoxFit.scaleDown, child: Text(group.$1,
                style: TextStyle(color: active ? color : Colors.white,
                  fontWeight: FontWeight.w700, fontSize: index < 4 ? 15 : 13))),
            ],
          )),
        )),
      );
    }
    Widget grid(int start, int end, int columns) => GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns, mainAxisExtent: start == 0 ? 88 : 76,
      mainAxisSpacing: 8, crossAxisSpacing: 8,
      ),
      shrinkWrap: true, primary: false, physics: const NeverScrollableScrollPhysics(),
      itemCount: end - start, itemBuilder: (_, i) => tile(start + i),
    );
    return Align(alignment: Alignment.topCenter, child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 650),
      child: SafeArea(child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          TextField(controller: _search, onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              filled: true, fillColor: const Color(0xFF1B2534),
              hintText: 'ابحث عن أداة أو إعداد', hintStyle: const TextStyle(color: Colors.white60),
              prefixIcon: const Icon(Icons.search, color: Colors.white70),
              suffixIcon: _search.text.isEmpty ? null : IconButton(
                tooltip: 'مسح البحث', icon: const Icon(Icons.close, color: Colors.white70),
                onPressed: () => setState(() => _search.clear())),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none),
            )),
          if (query.isEmpty) ...[
            const SizedBox(height: 14),
            grid(0, 4, 2),
            const SizedBox(height: 8),
            grid(4, groups.length, 3),
          ],
          ...results,
          if (results.isEmpty) const Padding(padding: EdgeInsets.all(24),
            child: Center(child: Text('لا توجد خيارات مطابقة', style: TextStyle(color: Colors.white70)))),
        ],
      )),
    ));
  }

  Widget _page(
    BuildContext context,
    IconData icon,
    String title,
    Widget screen, {
    String? subtitle,
  }) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: const Icon(Icons.chevron_left),
    onTap: () => Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'OwnerTools:$title', builder: (_) => screen),
    ),
  );
}

class SubscriptionMenu extends StatefulWidget {
  const SubscriptionMenu({super.key, required this.uid});

  final String uid;

  @override
  State<SubscriptionMenu> createState() => _SubscriptionMenuState();
}

class _SubscriptionMenuState extends State<SubscriptionMenu> {
  late final _owner = FirebaseAuth.instance.currentUser?.getIdTokenResult();
  late final _staff = const AppStaffService().watchRole(widget.uid);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: const Icon(Icons.workspace_premium_outlined),
        title: const Text('الاشتراك'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.of(context).push(
          ThemedPageRoute(page: 'SubscriptionOptionsScreen',
            builder: (_) => SubscriptionOptionsScreen(uid: widget.uid),
          ),
        ),
      ),
      AgencyAccountEntry(key: ValueKey(widget.uid), uid: widget.uid),
      FutureBuilder<IdTokenResult>(
        future: _owner,
        builder: (context, snapshot) =>
            snapshot.data?.claims?['roqksaOwner'] == true
            ? ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('لوحة التحكم'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(
                  ThemedPageRoute(page: 'SubscriptionControl',
                    builder: (_) => const SubscriptionControl(),
                  ),
                ),
              )
            : StreamBuilder<AppStaffRole?>(
                stream: _staff,
                builder: (context, role) => role.data?.active == true
                    ? ListTile(
                        leading: const Icon(Icons.manage_accounts_outlined),
                        title: const Text('أدوات الإدارة'),
                        subtitle: Text(role.data!.title),
                        trailing: const Icon(Icons.chevron_left),
                        onTap: () => Navigator.of(context).push<void>(
                          ThemedPageRoute(page: 'AdminPermissionsScreen',builder: (_) => const AdminPermissionsScreen()),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
      ),
    ],
  );
}
