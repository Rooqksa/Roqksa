// ignore_for_file: deprecated_member_use

import 'dart:async';
import '../widgets/hidden_guest_game.dart';
import '../widgets/improv_stage.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/friends_service.dart';
import '../services/app_safety_service.dart';
import '../services/vip_service.dart';
import 'public_profile_screen.dart';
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
    child: FutureBuilder<IdTokenResult>(
      future: _owner,
      builder: (context, snapshot) {
        if(snapshot.connectionState==ConnectionState.waiting) {
          return const Scaffold(body:Center(child:CircularProgressIndicator()));
        }
        if(snapshot.data?.claims?['roqksaOwner']!=true) {
          return Scaffold(appBar:AppBar(),body:const Center(child:Text('هذه اللوحة مخصصة لمالك التطبيق.')));
        }
        return Scaffold(

      backgroundColor: const Color(0xFF101722),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101722),foregroundColor:Colors.white,
        centerTitle:true,
        leading:PopupMenuButton<int>(icon:const Icon(Icons.menu),tooltip:'القائمة',
          onSelected:(i){_go(0);setState(()=>_selected=i);},
          itemBuilder:(_)=>[for(final e in const ['الأعضاء والإشراف','الشحن والكونزات','مركز VIP','الغرف والمايكات','الهدايا والشارات','المظهر والهوية','الاشتراكات','القبائل والقلاع','الألعاب','إعدادات التطبيق'].asMap().entries)
            PopupMenuItem(value:e.key,child:Text(e.value))]),
        title:const FittedBox(child:Column(children:[
          Row(mainAxisSize:MainAxisSize.min,children:[
            Icon(Icons.workspace_premium_rounded,color:_gold,size:18),
            Text(' لوحة تحكم المالك',style:TextStyle(fontWeight:FontWeight.bold,fontSize:16))]),
          Text('همس الخليج • المالك',style:TextStyle(fontSize:11,color:Colors.white60)),
        ])),
        actions:[
          IconButton(tooltip:'بحث',onPressed:(){if(_scroll.hasClients)_scroll.jumpTo(0);_focus.requestFocus();},icon:const Icon(Icons.search)),
          IconButton(tooltip:'البلاغات',onPressed:()=>_go(3),icon:Badge(isLabelVisible:(_data?['reports']??0)>0,child:const Icon(Icons.notifications_none))),
          BackButton(onPressed:()=>Navigator.maybePop(context)),
        ],
      ),
      bottomNavigationBar:BottomNavigationBar(currentIndex:_nav,onTap:_go,
        type:BottomNavigationBarType.fixed,backgroundColor:_card,selectedItemColor:_purple,
        unselectedItemColor:Colors.white60,selectedFontSize:11,unselectedFontSize:11,
        items:const [
          BottomNavigationBarItem(icon:Icon(Icons.home_outlined),label:'الرئيسية'),
          BottomNavigationBarItem(icon:Icon(Icons.people_outline),label:'الأعضاء'),
          BottomNavigationBarItem(icon:Icon(Icons.mic_none),label:'الغرف'),
          BottomNavigationBarItem(icon:Icon(Icons.notifications_none),label:'البلاغات'),
        ]),
      body: _dashboard(context),
        );
      },
    ),
  );

  int _selected = -1;
  int _nav = 0;
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _search = TextEditingController();
  static const _purple = Color(0xFFBC80FF);
  static const _cyan = Color(0xFF39D9F5);
  static const _gold = Color(0xFFFFC451);
  static const _green = Color(0xFF55DEAF);
  static const _card = Color(0xFF1C2633);
  Map<String,dynamic>? _data;
  bool _loading = false, _error = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _owner.then((token) {
      if (!mounted || token?.claims?['roqksaOwner'] != true) return;
      _refresh();
      _timer = Timer.periodic(const Duration(seconds: 90), (_) {
        if (ModalRoute.of(context)?.isCurrent == true && _nav == 0) _refresh();
      });
    });
  }

  Future<void> _refresh({int? offset}) async {
    if (_loading || !mounted) return;
    setState(() => _loading = true);
    try {
      final user = FirebaseAuth.instance.currentUser!;
      final token = await user.getIdToken();
      final res = await http.post(Uri.https('roqksa-agora.j222j2222.workers.dev','/owner/dashboard'),
        headers: {'Authorization':'Bearer $token','Content-Type':'application/json'},
        body: jsonEncode({'offset':offset ?? _data?['offset'] ?? 0})).timeout(const Duration(seconds:25));
      if (res.statusCode != 200 || user.uid != FirebaseAuth.instance.currentUser?.uid) throw StateError('تعذّر التحديث');
      _data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String,dynamic>;
      _error = false;
    } catch (_) {
      _error = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _open(Widget page) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => page));

  void _go(int index) {
    if (index == 2) { _open(const RoomObservationScreen(owner:true)); return; }
    if (index == 3) { _open(const SafetyReportsScreen()); return; }
    setState(() { _nav=index; _selected=-1; _search.clear(); });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (index == 1) _refresh(offset:0);
  }

  Future<void> _ban(String uid) async {
    final reason = await showDialog<String>(context:context,builder:(ctx) {
      String value = '';
      return AlertDialog(title:const Text('حظر الحساب؟'),
        content:TextField(maxLength:160,onChanged:(v)=>value=v.trim(),
          decoration:const InputDecoration(labelText:'سبب الحظر')),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),
          FilledButton(onPressed:(){if(value.isNotEmpty) Navigator.pop(ctx,value);},child:const Text('تأكيد الحظر')),
        ]);
    });
    if(reason==null || !mounted) return;
    try {
      await const AppSafetyService().banAccount(uid, reason);
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حظر الحساب')));
    } catch (_) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذّر حظر الحساب')));
    }
  }

  String _money(num value) => '${(value/100).toStringAsFixed(2)} ر.س';
  String _number(Object? v) => (v?.toString() ?? '—').replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),(m)=>'${m[1]},');

  Widget _box(Widget child, [Color? tint]) => Container(
    margin:const EdgeInsets.only(bottom:8),
    padding:const EdgeInsets.all(10),
    decoration:BoxDecoration(
      color:Color.alphaBlend((tint??Colors.transparent).withAlpha(tint==null?0:18),_card),
      border:Border.all(color:tint?.withAlpha(185)??Colors.white12),
      borderRadius:BorderRadius.circular(11),
      boxShadow: [if(tint!=null) BoxShadow(color:tint.withAlpha(30),blurRadius:10)]),
    child:child);

  Widget _stat(String label,String value,String note,Color color,IconData icon,int action) =>
    Expanded(child:InkWell(onTap:(){
      if(action==1||action==2){_go(action);return;}
      if(action==4){_open(const AdminPermissionsScreen());return;}
      _open(const CoinTopUpScreen());
    },child:_box(Row(children:[
      Container(padding:const EdgeInsets.all(6),decoration:BoxDecoration(
        color:color.withAlpha(25),borderRadius:BorderRadius.circular(9)),
        child:Icon(icon,size:20,color:color)),
      const SizedBox(width:7),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(label,style:const TextStyle(fontSize:11,color:Colors.white70)),
        FittedBox(child:Text(value,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:Colors.white))),
        Text(note,style:TextStyle(color:color,fontSize:10)),
      ])),
    ]),color)));

  Widget _chart(Map<String,dynamic> d) {
    final a=(d['revenue'] as List).cast<num>();
    final b=(d['agency'] as List).cast<num>();
    final start=DateTime.fromMillisecondsSinceEpoch(d['start'] as int,isUtc:true).add(const Duration(hours:3));
    final peakA=a.reduce((x,y)=>x>y?x:y), peakB=b.reduce((x,y)=>x>y?x:y);
    return _box(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Text('تقرير الشحن والتحويلات الأسبوعي',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
      const SizedBox(height:6),
      Text('● الشحن المعتمد  ${_money(a.reduce((x,y)=>x+y))}',style:const TextStyle(color:_cyan,fontSize:12)),
      Text('● تحويل الوكلاء  ${_number(b.reduce((x,y)=>x+y))} كونز',style:const TextStyle(color:_purple,fontSize:12)),
      const SizedBox(height:8),
      SizedBox(height:82,child:CustomPaint(painter:_WeeklyChart(a,b))),
      Directionality(textDirection:TextDirection.ltr,child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,
        children:[for(int i=0;i<7;i++) Tooltip(message:'${_money(a[i])} • ${_number(b[i])} كونز',
          child:Text('${start.add(Duration(days:i)).day}/${start.add(Duration(days:i)).month}',style:const TextStyle(color:Colors.white60,fontSize:10)))])),
      const Divider(color:Colors.white12),
      Text('أعلى قيمة لكل منحنى  ·  ${_money(peakA)}  /  ${_number(peakB)} كونز',style:const TextStyle(color:Colors.white70,fontSize:11)),
    ]));
  }

  Widget _member(Map<String,dynamic> p) {
    final photo=p['photo'] as String, id=p['memberId'] as String;
    final uid=p['uid'] as String,room=p['room'] as String;
    Widget action(String label, Color color, VoidCallback tap) => TextButton(
      style:TextButton.styleFrom(foregroundColor:color,backgroundColor:color.withAlpha(22),
        padding:const EdgeInsets.symmetric(horizontal:9),minimumSize:const Size(40,33),
        textStyle:const TextStyle(fontSize:11,fontWeight:FontWeight.bold)),
      onPressed:tap,child:Text(label));
    return _box(Column(children:[
      Row(children:[
        CircleAvatar(radius:19,backgroundColor:Colors.white12,
          foregroundImage:photo.startsWith('https://')?NetworkImage(photo):null,
          child:const Icon(Icons.person_outline,color:Colors.white)),
        const SizedBox(width:8),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(p['name'] as String,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold,color:Colors.white)),
          Text(id,style:const TextStyle(fontSize:11,color:Colors.white60)),
        ])),
        Text('VIP ${VipService.levelOf(p)}',style:const TextStyle(color:_gold,fontSize:11)),
        const SizedBox(width:12),
        Text('${_number(p['coins'])} ◉',style:const TextStyle(color:_gold,fontWeight:FontWeight.bold)),
      ]),
      Wrap(spacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[
        Text(room.isEmpty?'● متصل':'● $room',style:const TextStyle(color:_green,fontSize:11)),
        if(id.isNotEmpty) action('إهداء كونز',_cyan,()=>_open(CoinGiftsScreen(initialMemberId:id))),
        if(uid!=FirebaseAuth.instance.currentUser?.uid) action('حظر',Colors.redAccent,()=>_ban(uid)),
        if(room.isNotEmpty) action('عرض الغرفة',_purple,()=>_open(RoomObservationScreen(owner:true,initialRoom:p['roomId'] as String))),
      ]),
    ]));
  }

  Future<void> _lookup(String value) async {
    try {
      final profile=await FriendsService().findByMemberId(value.trim());
      if(mounted) _open(PublicProfileScreen(userId:profile['uid'] as String));
    } catch (_) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر العثور على العضو بهذا الآيدي')));
    }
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
        ('مايك الحقيقة كشف التوتر الصوتي التحقيق',const ImprovControl(key:ValueKey('truth-mic'),truth:true)),
        ('مسرحية المرتجلين تمثيل أداء صوتي سيناريو',const ImprovControl()),
        ('لعبة الشخصية المخفية الضيف المجهول صدى روبوت تمويه', const HiddenGuestControl()),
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
      if (query.isEmpty && group != groups[_nav==1?0:(_selected<0?0:_selected)]) continue;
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
    final d=_data;
    final members=(d?['members'] as List? ?? []).cast<Map<String,dynamic>>();
    final offset=d?['offset'] as int? ?? 0;
    final online=d?['online'] as int? ?? 0;
    final matches=members.where((p)=>['name','memberId','room'].any((k)=>_normalize(p[k] as String).contains(query))).toList();
    final home=_nav==0 && query.isEmpty;
    return Align(alignment:Alignment.topCenter,child:ConstrainedBox(
      constraints:const BoxConstraints(maxWidth:650),
      child:RefreshIndicator(onRefresh:()=>_refresh(offset:0),child:ListView(
        controller:_scroll,physics:const AlwaysScrollableScrollPhysics(),
        padding:const EdgeInsets.fromLTRB(12,5,12,24),
        keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,
        children:[
          TextField(controller:_search,focusNode:_focus,onChanged:(_)=>setState((){}),
            onSubmitted:(v){if(v.trim().isNotEmpty) _lookup(v);},
            style:const TextStyle(color:Colors.white,fontSize:13),
            decoration:InputDecoration(filled:true,fillColor:_card,isDense:true,
              hintText:'البحث عن ID، مستخدم، غرفة أو أداة',hintStyle:const TextStyle(color:Colors.white60),
              prefixIcon:const Icon(Icons.search,color:Colors.white60),
              suffixIcon:query.isEmpty?null:IconButton(icon:const Icon(Icons.close),onPressed:()=>setState(_search.clear)),
              border:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:BorderSide.none))),
          if(_loading) const LinearProgressIndicator(minHeight:2),
          if(_error) TextButton(onPressed:()=>_refresh(),child:Text(d==null?'تعذّر تحميل الإحصائيات • إعادة المحاولة':'تعذّر التحديث • عرض آخر بيانات متاحة')),
          if(query.isNotEmpty) Wrap(children:[
            TextButton(onPressed:()=>_lookup(_search.text),child:const Text('بحث بالآيدي')),
            TextButton(onPressed:()=>_open(RoomObservationScreen(owner:true,initialRoom:_search.text)),child:const Text('بحث في الغرف')),
          ]),
          if(home)...[
            const SizedBox(height:14),
            Row(children:[
              _stat('المتصلون الآن',_number(d?['online']),'آخر ٤ دقائق',_cyan,Icons.people_outline,1),
              const SizedBox(width:9),
              _stat('إيراد الشحن اليوم',d==null?'—':_money((d['revenue'] as List).last as num),'الطلبات المدفوعة',_gold,Icons.attach_money,0),
            ]),
            Row(children:[
              _stat('الغرف النشطة',_number(d?['rooms']),'غرفة',_purple,Icons.videocam_outlined,2),
              const SizedBox(width:9),
              _stat('أعضاء جدد',_number(d?['registered']),'تسجيل اليوم',_green,Icons.group_add_outlined,4),
            ]),
            SizedBox(height:76,child:ListView.separated(scrollDirection:Axis.horizontal,
              itemCount:groups.length,separatorBuilder:(_,i)=>const SizedBox(width:6),
              itemBuilder:(_,i){
                final g=groups[i];
                return SizedBox(width:75,child:InkWell(onTap:()=>setState(()=>_selected=_selected==i?-1:i),
                  child:_box(Column(mainAxisAlignment:MainAxisAlignment.center,children:[
                    Icon(g.$2,color:_selected==i?g.$3:Colors.white70,size:20),
                    const SizedBox(height:4),
                    FittedBox(child:Text(g.$1,style:const TextStyle(color:Colors.white,fontSize:11))),
                  ]),_selected==i?g.$3:null)));
              })),
          ],
          if(query.isNotEmpty || (home && _selected>=0)) ...results,
          if(home && d!=null) _chart(d),
          if(d!=null)...[
            Row(children:[
              const Icon(Icons.people_outline,color:_purple,size:20),
              const SizedBox(width:6),
              Expanded(child:Text('المتصلون والغرف النشطة (${_number(online)})',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:13))),
              if(_nav==0) TextButton(onPressed:()=>_go(1),child:const Text('عرض الكل',style:TextStyle(color:_purple))),
            ]),
            for(final p in matches.take(home?3:5)) _member(p),
            if(matches.isEmpty && query.isEmpty && offset==0)
              const Center(child:Text('لا يوجد متصلون الآن',style:TextStyle(color:Colors.white60))),
            if(!home && (online>5 || offset>0)) Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
              TextButton(onPressed:offset>0?()=>_refresh(offset:offset-5):null,child:const Text('السابق')),
              Text('${offset~/5+1}',style:const TextStyle(color:Colors.white)),
              TextButton(onPressed:offset+5<online?()=>_refresh(offset:offset+5):null,child:const Text('التالي')),
            ]),
            if(home) InkWell(onTap:()=>_go(3),child:_box(Row(children:[
              const Icon(Icons.warning_amber_rounded,color:_gold),
              const SizedBox(width:8),
              Expanded(child:Text('البلاغات المفتوحة: ${d['reports']} قيد المعالجة',style:const TextStyle(color:_gold))),
              const Icon(Icons.chevron_left,color:Colors.white54),
            ]))),
          ],
          if(_nav==1 && query.isEmpty) ...results,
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

class _WeeklyChart extends CustomPainter {
  const _WeeklyChart(this.revenue,this.agency);
  final List<num> revenue,agency;
  @override
  void paint(Canvas canvas,Size size) {
    final grid=Paint()..color=Colors.white12;
    for(int i=0;i<4;i++){
      final y=size.height*i/3;
      canvas.drawLine(Offset(0,y),Offset(size.width,y),grid);
    }
    void line(List<num> values,Color color) {
      final high=values.reduce((a,b)=>a>b?a:b);
      if(high<=0) return;
      final path=Path();
      for(int i=0;i<7;i++){
        final x=size.width*i/6;
        final y=size.height-2-(size.height-6)*(values[i]/high);
        if(i==0){path.moveTo(x,y);}else{path.lineTo(x,y);}
        canvas.drawCircle(Offset(x,y),2.6,Paint()..color=color);
      }
      canvas.drawPath(path,Paint()..style=PaintingStyle.stroke..strokeWidth=2..color=color);
      path.lineTo(size.width,size.height);
      path.lineTo(0,size.height);
      path.close();
      canvas.drawPath(path,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
        colors:[color.withAlpha(65),color.withAlpha(0)]).createShader(Offset.zero & size));
    }
    line(revenue,const Color(0xFF39D9F5));
    line(agency,const Color(0xFFBC80FF));
  }
  @override
  bool shouldRepaint(_WeeklyChart old) => old.revenue!=revenue || old.agency!=agency;
}
