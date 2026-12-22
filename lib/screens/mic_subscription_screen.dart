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
      appBar: AppBar(title: const Text('لوحة التحكم')),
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

  Widget _dashboard(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          _section(
            'الغرف والمايكات',
            Icons.graphic_eq,
            [
              _page(
                context,
                Icons.visibility_outlined,
                'الغرف العامة النشطة',
                const RoomObservationScreen(owner: true),
                subtitle: 'البحث عن غرفة ومراجعة الصوت والدردشة',
              ),
              ListTile(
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
              ),
              StreamBuilder<bool>(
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
              ),
              const RoomAppearanceControl(),
              const RoomReactionPackControl(),
              ListTile(
                leading: const Icon(Icons.graphic_eq),
                title: const Text('إدارة موجات الصوت'),
                subtitle: const Text('إظهار وإخفاء كل موجة وتحديد سعرها بالكونز'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VoiceWaveCatalogAdminScreen',
                    builder: (_) => const VoiceWaveCatalogAdminScreen(),
                  ),
                ),
              ),
            ],
          ),
          _section(
            'الهدايا والمتجر',
            Icons.redeem_outlined,
            [
              _page(
                context,
                Icons.favorite_border,
                'هدية إطار العلاقة CP ٣٣',
                const PrivateCpFrameAdminScreen(),
                subtitle: 'إهداء خاص يدوي للعضو الذي تختاره',
              ),
              ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: const Text('شارات وهدايا إنجاز'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => const SvgaPackAdminScreen(),
                )),
              ),
              ListTile(
                leading: const Icon(Icons.redeem_outlined),
                title: const Text('أسعار هدايا الرومات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'RoomGiftPricesScreen',builder: (_) => const RoomGiftPricesScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.monetization_on_outlined),
                title: const Text('إدارة متجر الكونزات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'CoinStoreAdminScreen',builder: (_) => const CoinStoreAdminScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.card_giftcard_outlined),
                title: const Text('إهداء الكونزات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'CoinGiftsScreen',builder: (_) => const CoinGiftsScreen()),
                ),
              ),
              _page(
                context,
                Icons.store_mall_directory_outlined,
                'إدارة وكلاء الشحن',
                const CoinAgencyAdminScreen(),
              ),
              _page(
                context,
                Icons.casino_outlined,
                'إدارة عجلة همس الخليج',
                const SpaceWheelAdminScreen(),
              ),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('طلبات شحن الكونزات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'CoinTopUpScreen',builder: (_) => const CoinTopUpScreen()),
                ),
              ),
            ],
          ),
          _section(
            'المستخدمون وVIP',
            Icons.workspace_premium_outlined,
            [
              ListTile(
                leading: const Icon(Icons.manage_accounts_outlined),
                title: const Text('طاقم الإدارة والصلاحيات'),
                subtitle: const Text('تعيين الرتب وتفويض VIP وسجل الإجراءات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'AdminPermissionsScreen',builder: (_) => const AdminPermissionsScreen()),
                ),
              ),
              _page(
                context,
                Icons.military_tech_outlined,
                'في آي بي رسمي',
                const OfficialVipAdminScreen(),
                subtitle: 'منح مستوى العضو ورفعه أو تنزيله',
              ),
              _page(
                context,
                Icons.auto_awesome_outlined,
                'استوديو أطقم VIP الملكية',
                const VipKitStudioScreen(),
                subtitle: 'تصميم ومعاينة أطقم المستويات من ١ إلى ١٩',
              ),
              ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: const Text('إدارة VIP'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipAdminScreen',builder: (_) => const VipAdminScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.color_lens_outlined),
                title: const Text('ألوان الأسماء'),
                subtitle: const Text('اختيار لون اسمك ومنح الألوان للأعضاء'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipAdminScreen',builder: (_) => const VipAdminScreen(nameColorsOnly: true)),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.color_lens_outlined),
                title: const Text('مظهر VIP في الروم'),
                subtitle: const Text('ألوان الإطار وموجة الصوت وفقاعة الدردشة لكل مستوى'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipRoomVisualsAdminScreen',builder: (_) => const VipRoomVisualsAdminScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('إطارات مستويات VIP'),
                subtitle: const Text('اختيار الإطار الذي يظهر تلقائيًا لكل مستوى'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipAvatarFramesAdminScreen',
                    builder: (_) => const VipAvatarFramesAdminScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('إدارة صور الحساب'),
                subtitle: const Text('الصور المتحركة وسعر الاشتراك'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'ProfilePhotoAdminScreen',builder: (_) => const ProfilePhotoAdminScreen()),
                ),
              ),
            ],
          ),
          _section(
            'البلاغات والإشراف',
            Icons.shield_outlined,
            [
              _page(
                context,
                Icons.flag_outlined,
                'مراجعة البلاغات',
                const SafetyReportsScreen(),
              ),
            ],
          ),
          _section(
            'إعدادات التطبيق والاشتراكات',
            Icons.settings_outlined,
            [
              StreamBuilder<bool>(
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
              ),
              const HomeCampaignBannerControl(),
              if (PageColorsScope.of(context)?.isOwner == true)
                _page(
                  context, Icons.chat_bubble_outline,
                  'إدارة إطارات الرسائل الذهبية',
                  const GoldChatFrameAdmin(),
                  subtitle: '٣٠ إطارًا · إظهار وإخفاء · متجر وVIP وإهداء',
                ),
              _page(
                context,
                Icons.construction_outlined,
                'إدارة اشتراك المنجم',
                const MineSubscriptionAdminScreen(),
                subtitle: 'تحديد المجاني ومراجعة طلبات الاشتراك',
              ),
              ListTile(
                leading: const Icon(Icons.tune_rounded),
                title: const Text('إدارة باقات الاشتراك'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'SubscriptionTiersAdminScreen',
                    builder: (_) => const SubscriptionTiersAdminScreen(),
                  ),
                ),
              ),
            ],
          ),
          _section(
            'القبائل والقلاع',
            Icons.castle_outlined,
            [
              const AllianceVisibilityControl(),
              ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: const Text('إدارة أسواق القلاع'),
                subtitle: const Text('شروط الإيجار ومنح الموارد للأسواق المستأجرة'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'TribeMarketAdminScreen',builder: (_) => const TribeMarketAdminScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('إدارة باقات القلعة'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(ThemedPageRoute(page: 'CastleMarketPacksScreen',
                  builder: (_) => const CastleMarketPacksScreen.admin(),
                )),
              ),
              ListTile(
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
              ),
              ListTile(
                leading: const Icon(Icons.castle_outlined),
                title: const Text('تحكم في القصر'),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'PalaceAdminScreen',builder: (_) => const PalaceAdminScreen(gifts: false)),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.card_giftcard),
                title: const Text('هدايا القصر'),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'PalaceAdminScreen',builder: (_) => const PalaceAdminScreen(gifts: true)),
                ),
              ),
            ],
          ),
          _section(
            'الألعاب',
            Icons.sports_esports_outlined,
            [
              ListTile(
                leading: const Icon(Icons.chair_alt_outlined),
                title: const Text('إدارة الكرسي الأخير'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'LastChairAdminScreen',builder: (_) => const LastChairAdminScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _section(String title, IconData icon, List<Widget> children) {
    return Card(
      child: ExpansionTile(
        key: PageStorageKey(title),
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        children: children,
      ),
    );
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
