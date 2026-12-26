// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import '../widgets/vip_pencil.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/friends_service.dart';
import '../services/vip_service.dart';
import '../services/vip_charging_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/member_name.dart';
import '../widgets/member_name_color_picker.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/vip_avatar_frame.dart';
import '../widgets/vip_color.dart';
import '../widgets/vip_chat_style.dart';
import 'vip_charging_admin_screen.dart';
import '../services/coin_store_service.dart';

const _vip = VipService();

class VipDecorationsScreen extends StatefulWidget {
  const VipDecorationsScreen({super.key, required this.uid});

  final String uid;

  @override
  State<VipDecorationsScreen> createState() => _VipDecorationsScreenState();
}

class _VipDecorationsScreenState extends State<VipDecorationsScreen> {
  late final _profile = _vip.watchProfile(widget.uid);
  late final _palette = _vip.watchColors();
  late final _config = const VipChargingService().watchConfig();
  late final _total = const VipChargingService().watchTotal(widget.uid);
  late final _purchaseMode = const CoinPurchaseSettings().watch();
  bool _saving = false;

  Future<void> _equip(bool equipped) async {
    setState(() => _saving = true);
    try {
      await _vip.setFrame(widget.uid, equipped);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تغيير إطار VIP.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _chargingProgress(int level) => StreamBuilder<VipChargingConfig?>(
    stream: _config,
    builder: (context, snapshot) {
      final config = snapshot.data;
      if (config == null) return const SizedBox.shrink();
      return StreamBuilder<int>(
        stream: _total,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('تعذّر تحميل تقدّم الشحن.');
          final total = snapshot.data;
          if (total == null) return const LinearProgressIndicator();
          final atTop = level >= VipChargingConfig.levelCount;
          final previous = level == 0 ? 0 : config.thresholds[level - 1];
          final next = atTop ? previous : config.thresholds[level];
          final remaining = atTop || total >= next ? 0 : next - total;
          final progress = atTop ? 1.0
              : ((total - previous) / (next - previous)).clamp(0.0, 1.0).toDouble();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
level>=VipChargingConfig.levelCount?const VipLabel('reached','وصلت إلى',suffix:' VIP 17'):VipLabel('towards','التقدّم نحو',suffix:' VIP ${level+1}'),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: progress, minHeight: 7),
                  const SizedBox(height: 8),
VipLabel('approved','إجمالي الشحن المعتمد',suffix:': $total كونز'),
if(!atTop)VipLabel('left','المتبقي للمستوى التالي',suffix:': $remaining كونز'),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) => VipPencils(child:_VipPage(
    title: 'الزينة',
    child: StreamBuilder<Map<String, dynamic>?>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('تعذّر تحميل الزينة.'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final profile = snapshot.data;
        final level = VipService.frameLevelOf(profile);
        final earned = VipService.chargedLevelOf(profile);
        final equipped = VipService.equippedFrameLevelOf(profile) != null;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            StreamBuilder<CoinPurchaseMode>(
              stream: _purchaseMode,
              builder: (context, mode) => switch (mode.data) {
                CoinPurchaseMode.paid => _chargingProgress(earned),
                CoinPurchaseMode.free => const ListTile(
title:VipLabel('freeNotice','تقدّم VIP متوقف مؤقتًا'),
subtitle:VipLabel('freeDetail','يُحتسب التقدّم عند تفعيل الشحن المدفوع.'),
                ),
                null => const SizedBox.shrink(),
              },
            ),
            if (level == 0)
              const Padding(
                padding: EdgeInsets.all(20),
child:VipLabel('frameInfo','يتاح الإطار عند الحصول على مستوى VIP 1.'),
              )
            else
              VipColor(
                level: level,
                builder: (color) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        VipAvatarFrame(
                          level: level,
                          size: 106,
                          portrait: RoomMemberAvatar(
                            url: profile?['photoUrl'] as String?,
                            radius: 38,
                          ),
                        ),
                        const SizedBox(height: 12),
                        VipRankBadge(level: level, color: color),
                        const SizedBox(height: 8),
VipLabel(equipped?'equipped':'available',equipped?'إطار VIP مركّب':'إطار VIP متاح'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _saving ? null : () => _equip(!equipped),
child:VipLabel(equipped?'remove':'equip',equipped?'إزالة الإطار':'تركيب الإطار'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ExpansionTile(
title:const VipLabel('allBadges','جميع شارات VIP'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                  child: StreamBuilder<List<int>>(
                    stream: _palette,
                    initialData: VipService.defaultColors,
                    builder: (context, snapshot) {
                      final palette = snapshot.data ?? VipService.defaultColors;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 9,
                        children: [
                          for (final (index, rgb) in palette.indexed)
Column(mainAxisSize:MainAxisSize.min,children:[
                            VipRankBadge(
                              level: index + 1,
                              color: Color(0xFF000000 | rgb),
                            ),
if(VipCopy.owner(context))VipPen('l${index+1}_rankBadge','شعار VIP ${index+1}'),
if(VipCopy.of(context)?.labels['l${index+1}_rankBadge'] case final custom?)Text(custom),
]),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
));
}

class VipAdminScreen extends StatefulWidget {
  const VipAdminScreen({super.key, this.nameColorsOnly = false});

  final bool nameColorsOnly;

  @override
  State<VipAdminScreen> createState() => _VipAdminScreenState();
}

class _VipAdminScreenState extends State<VipAdminScreen> {
  final _memberId = TextEditingController();
  Map<String, dynamic>? _member;
  int _level = 0;
  late final _palette = _vip.watchColors();
  bool _busy = false;

  @override
  void dispose() {
    _memberId.dispose();
    super.dispose();
  }

  void _notice(String text) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text)),
  );

  Future<void> _lookup() async {
    if (_busy) return;
    final input = _memberId.text.trim().replaceAllMapped(
      RegExp('[٠-٩۰-۹]'),
      (match) {
        final code = match[0]!.codeUnitAt(0);
        return (code >= 0x06F0 ? code - 0x06F0 : code - 0x0660).toString();
      },
    );
    if (!RegExp(r'^[0-9]{8}$').hasMatch(input)) {
      _notice('أدخل المعرّف الرقمي للعضو من ٨ أرقام.');
      return;
    }
    setState(() {
      _busy = true;
      _member = null;
    });
    try {
      final member = await FriendsService().findByMemberId(input);
      if (!mounted) return;
      if (member['uid'] is! String || (member['uid'] as String).isEmpty) {
        _notice('تعذّر التحقق من حساب العضو.');
        return;
      }
      setState(() {
        _member = member;
        _level = VipService.manualLevelOf(member);
      });
    } catch (_) {
      if (mounted) _notice('تعذّر العثور على العضو. راجع المعرّف والاتصال.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() operation, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await operation();
      if (mounted) _notice(success);
    } catch (_) {
      if (mounted) _notice('تعذّر الحفظ. راجع صلاحية المالك والاتصال.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseOwnNameEffect() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _busy) return;
    setState(() => _busy = true);
    Map<String, dynamic>? member;
    try {
      member = await FriendsService().loadPublicProfile(user.uid);
    } catch (_) {
      if (mounted) _notice('تعذّر تحميل ملفك. حاول مرة أخرى.');
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) return;
    if (member == null) {
      _notice('تعذّر العثور على ملفك.');
      return;
    }
    await _chooseNameEffect(member);
  }

  Future<void> _chooseNameEffect(Map<String, dynamic> member) async {
    final uid = member['uid'] as String;
    final editor = FirebaseAuth.instance.currentUser?.uid;
    if (editor == null) return;
    final appearance = MemberName.appearanceOf(member);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => MemberNameColorPicker(
        name: member['displayName'] as String? ?? 'عضو همس الخليج',
        initialColor: appearance is String ? appearance : '',
        isOwner: uid == editor,
      ),
    );
    if (!mounted || result == null || FirebaseAuth.instance.currentUser?.uid != editor) return;
    await _run(() async {
      await _vip.setNameEffect(uid, result);
      if (mounted && _member?['uid'] == uid) {
        setState(() => _member = {...member, 'ownerNameEffect': result});
      }
    }, result.isEmpty ? 'تمت إزالة اللون المعيّن.' : 'تم تعيين لون الاسم.');
  }

  Future<void> _chooseColor(int level, Color initial) async {
    var hsv = HSVColor.fromColor(initial);
    final result = await showDialog<Color>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final color = hsv.toColor();
          return AlertDialog(
            title: Text('لون VIP $level'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VipChatAvatarFrame(
                    level: level,
                    color: color,
                    child: const RoomMemberAvatar(radius: 25),
                  ),
                  const SizedBox(height: 8),
                  VipRankBadge(level: level, color: color),
                  const SizedBox(height: 8),
                  VipChatBubble(level: level, color: color, text: 'معاينة فقاعة الدردشة'),
                  const Text('درجة اللون'),
                  Slider(
                    activeColor: color,
                    value: hsv.hue,
                    max: 360,
                    onChanged: (value) => update(() => hsv = hsv.withHue(value)),
                  ),
                  const Text('التشبّع'),
                  Slider(
                    activeColor: color,
                    value: hsv.saturation,
                    onChanged: (value) => update(() => hsv = hsv.withSaturation(value)),
                  ),
                  const Text('السطوع'),
                  Slider(
                    activeColor: color,
                    value: hsv.value,
                    onChanged: (value) => update(() => hsv = hsv.withValue(value)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(context, color), child: const Text('حفظ اللون')),
            ],
          );
        },
      ),
    );
    if (mounted && result != null) {
      await _run(() => _vip.setColor(level, result.toARGB32() & 0xFFFFFF), 'تم حفظ لون الشارة والإطار وفقاعة الدردشة.');
    }
  }

  @override
  Widget build(BuildContext context) => _VipPage(
    title: widget.nameColorsOnly ? 'ألوان الأسماء' : 'إدارة VIP',
    child: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (widget.nameColorsOnly)
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('لون اسمي'),
            trailing: const Icon(Icons.chevron_left),
            onTap: _busy ? null : _chooseOwnNameEffect,
          )
        else
          ListTile(
            leading: const Icon(Icons.show_chart_rounded),
            title: const Text('ترقية VIP بالشحن'),
            subtitle: const Text('تحديد حدود الشحن وألوان الأسماء لكل مستوى'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push<void>(
              ThemedPageRoute(page: 'VipChargingAdminScreen',builder: (_) => const VipChargingAdminScreen()),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.nameColorsOnly ? 'لون اسم عضو' : 'مستوى VIP للعضو',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                TextField(
                  controller: _memberId,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [LengthLimitingTextInputFormatter(8)],
                  textDirection: TextDirection.ltr,
                  onChanged: (_) {
                    if (_member != null) setState(() => _member = null);
                  },
                  onSubmitted: (_) => _lookup(),
                  decoration: const InputDecoration(labelText: 'المعرّف الرقمي للعضو'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _busy ? null : _lookup, child: const Text('بحث')),
                if (_member case final member?) ...[
                  const SizedBox(height: 8),
                  MemberName(
                    member['displayName'] as String? ?? 'عضو همس الخليج',
                    appearance: MemberName.appearanceOf(member),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (!widget.nameColorsOnly) ...[
                    DropdownButtonFormField<int>(
                      key: ValueKey(member['uid']),
                      initialValue: _level,
                      decoration: const InputDecoration(labelText: 'مستوى VIP'),
                      items: [
                        const DropdownMenuItem(value: 0, child: Text('إلغاء VIP')),
                        for (var level = 1; level <= VipService.earnedLevelCount; level++)
                          DropdownMenuItem(value: level, child: Text('VIP $level')),
                      ],
                      onChanged: _busy ? null : (value) => setState(() => _level = value!),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => _vip.setLevel(member['uid'] as String, _level),
                              _level == 0 ? 'تم إلغاء VIP.' : 'تم تفعيل مستوى VIP.',
                            ),
                      child: const Text('حفظ المستوى'),
                    ),
                  ] else
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _chooseNameEffect(member),
                      icon: const Icon(Icons.palette_outlined),
                      label: const Text('تعيين لون الاسم'),
                    ),
                ],
              ],
            ),
          ),
        ),
        if (!widget.nameColorsOnly)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('ألوان الشارات والإطارات وفقاعات الدردشة',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const Text('اضغط شارة المستوى لتغيير لونها.'),
                  const SizedBox(height: 8),
                  StreamBuilder<List<int>>(
                    stream: _palette,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text('تعذّر تحميل ألوان VIP.');
                      }
                      final palette = snapshot.data;
                      if (palette == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final (index, rgb) in palette.indexed)
                            ActionChip(
                              tooltip: 'تغيير لون VIP ${index + 1}',
                              label: VipRankBadge(
                                level: index + 1,
                                color: Color(0xFF000000 | rgb),
                              ),
                              onPressed: _busy ? null : () => _chooseColor(
                                index + 1, Color(0xFF000000 | rgb),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _VipPage extends StatelessWidget {
  const _VipPage({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: BurgundyTheme.of(context),
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
appBar:AppBar(title:title=='الزينة'?VipLabel('decor',title,fit:true):Text(title)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: child,
          ),
        ),
      ),
    ),
  );
}
