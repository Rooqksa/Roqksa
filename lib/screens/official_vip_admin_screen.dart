// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/vip_service.dart';
import '../widgets/burgundy_theme.dart';
import 'vip_level_perks_admin_screen.dart';
import 'vip_entrance_clips_admin_screen.dart';
import '../vip_kit/vip_kit_studio_screen.dart';
import 'vip_support_screen.dart';
import 'svga_pack_admin_screen.dart';

class OfficialVipAdminScreen extends StatefulWidget {
  const OfficialVipAdminScreen({super.key});

  @override
  State<OfficialVipAdminScreen> createState() => _OfficialVipAdminScreenState();
}

class _OfficialVipAdminScreenState extends State<OfficialVipAdminScreen> {
  static const _vip = VipService();
  final _memberId = TextEditingController();
  Stream<Map<String, dynamic>?>? _member;
  String? _uid;
  int? _selection;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _memberId.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final value = _memberId.text.trim().replaceAllMapped(RegExp('[٠-٩۰-۹]'), (
      match,
    ) {
      final digit = match[0]!.codeUnitAt(0);
      return (digit >= 0x06f0 ? digit - 0x06f0 : digit - 0x0660).toString();
    });
    if (_busy || value.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _uid = null;
      _member = null;
      _selection = null;
    });
    try {
      final profile = await FriendsService().findByMemberId(value);
      if (!mounted) return;
      final uid = profile['uid'] as String;
      setState(() {
        _uid = uid;
        _member = _vip.watchProfile(uid);
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر العثور على العضو.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(int level) => switch (level) {
        -1 => 'العودة للمستوى التلقائي',
        0 => 'إلغاء VIP',
        18 => 'VIP 18 · الذهبي الناري',
        19 => 'VIP 19 · الثلجي',
        _ => 'VIP $level',
      };

  Future<void> _save(String name, int level) async {
    final uid = _uid;
    if (_busy || uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد تعديل المستوى'),
        content: Text('$name · ${_label(level)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _uid != uid || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _vip.setOfficialLevel(uid, level == -1 ? null : level);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم حفظ المستوى.')));
      setState(() => _selection = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر حفظ مستوى العضو.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Theme(
          data: BurgundyTheme.of(context),
          child: Scaffold(
            appBar: AppBar(title: const Text('في آي بي رسمي')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ListTile(
                  leading: const Icon(Icons.auto_awesome),
                  title: const Text('أطقم VIP 18 و19'),
                  subtitle: const Text('الذهبي الناري والثلجي'),
                  onTap: () =>
                      Navigator.of(context).push<void>(ThemedPageRoute(page: 'VipKitStudioScreen',
                    builder: (_) => const VipKitStudioScreen(),
                  )),
                ),
                ListTile(
                  leading: const Icon(Icons.video_library_outlined),
                  title: const Text('رفع دخوليات VIP'),
                  subtitle: const Text('SVGA للمستويات ١ إلى ١٩'),
                  onTap: () =>
                      Navigator.of(context).push<void>(ThemedPageRoute(page: 'VipEntranceClipsAdminScreen',
                    builder: (_) => const VipEntranceClipsAdminScreen(),
                  )),
                ),
                ListTile(
                  leading: const Icon(Icons.directions_car),
                  title: const Text('دخولية السيارة النارية'),
                  subtitle: const Text('استيراد الأصل واختيار المستوى'),
                  onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                    builder: (_) => const SvgaPackAdminScreen(),
                  )),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.checklist),
                  title: const Text('مزايا مستويات VIP'),
                  subtitle: const Text('تحديد مكان ونمط كل ميزة من ١ إلى ١٩'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _busy
                      ? null
                      : () => Navigator.of(context).push<void>(
                            ThemedPageRoute(page: 'VipLevelPerksAdminScreen',
                              builder: (_) => const VipLevelPerksAdminScreen(),
                            ),
                          ),
                ),
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: const Text('طلبات دعم VIP'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.of(context).push<void>(
                    ThemedPageRoute(page: 'VipSupportScreen',
                        builder: (_) => const VipSupportScreen(owner: true)),
                  ),
                ),
                const Divider(),
                TextField(
                  controller: _memberId,
                  enabled: !_busy,
                  maxLength: 24,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _lookup(),
                  onChanged: (_) {
                    if (_member != null || _error != null) {
                      setState(() {
                        _member = null;
                        _uid = null;
                        _selection = null;
                        _error = null;
                      });
                    }
                  },
                  decoration: const InputDecoration(labelText: 'آيدي العضو'),
                ),
                FilledButton.icon(
                  onPressed: _busy ? null : _lookup,
                  icon: const Icon(Icons.search),
                  label: const Text('بحث'),
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_error case final error?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(error),
                  ),
                if (_member case final stream?)
                  StreamBuilder<Map<String, dynamic>?>(
                    key: ValueKey(_uid),
                    stream: stream,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const LinearProgressIndicator();
                      }
                      final profile = snapshot.data;
                      if (profile == null || snapshot.hasError)
                        return const Text('تعذّر عرض بيانات العضو.');
                      final name =
                          profile['displayName'] as String? ?? 'عضو همس الخليج';
                      final effective = VipService.levelOf(profile);
                      final official = VipService.officialLevelOf(profile);
                      final selected = _selection ?? effective;
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                'المستوى الحالي · ${effective == 0 ? 'بدون VIP' : 'VIP $effective'}',
                              ),
                              Text(
                                official == null
                                    ? 'تحديد تلقائي'
                                    : 'تحديد من المالك',
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<int>(
                                key: ValueKey((selected, _uid)),
                                initialValue: selected,
                                decoration: const InputDecoration(
                                  labelText: 'المستوى الجديد',
                                ),
                                items: [
                                  for (var level = -1;
                                      level <= VipService.defaultColors.length;
                                      level++)
                                    DropdownMenuItem(
                                      value: level,
                                      child: Text(_label(level)),
                                    ),
                                ],
                                onChanged: _busy
                                    ? null
                                    : (level) =>
                                        setState(() => _selection = level),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _busy || _selection == null
                                    ? null
                                    : () => _save(name, selected),
                                child: const Text('حفظ المستوى'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      );
}
