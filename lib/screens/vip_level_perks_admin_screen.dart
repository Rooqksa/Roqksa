// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/vip_charging_service.dart';
import '../services/vip_level_perks.dart';
import '../widgets/burgundy_theme.dart';

class VipLevelPerksAdminScreen extends StatefulWidget {
  const VipLevelPerksAdminScreen({super.key});

  @override
  State<VipLevelPerksAdminScreen> createState() =>
      _VipLevelPerksAdminScreenState();
}

class _VipLevelPerksAdminScreenState extends State<VipLevelPerksAdminScreen> {
  static const _service = VipLevelPerks();
  final _drafts = <int, Set<VipPerk>>{};
  final _streams = <int, Stream<Set<VipPerk>>>{};
  int _level = 1;
  bool _saving = false;

  Future<void> _save() async {
    final level = _level;
    final draft = _drafts[level];
    if (_saving || draft == null) return;
    setState(() => _saving = true);
    try {
      await _service.save(level, draft);
      if (!mounted) return;
      setState(() => _drafts.remove(level));
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تم حفظ مزايا VIP $level.')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ المزايا. حاول مرة أخرى.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Theme(
      data: BurgundyTheme.of(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('مزايا مستويات VIP')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<int>(
              initialValue: _level,
              decoration: const InputDecoration(labelText: 'مستوى VIP'),
              items: [
                for (
                  var level = 1;
                  level <= VipChargingConfig.levelCount;
                  level++
                )
                  DropdownMenuItem(value: level, child: Text('VIP $level')),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) setState(() => _level = value);
                    },
            ),
            const SizedBox(height: 12),
            const Text(
              'اختياراتك تظهر للأعضاء عند معاينة هذا المستوى. إعدادات كل ميزة وصلاحياتها تُدار من مكانها في التطبيق.',
            ),
            const SizedBox(height: 12),
            StreamBuilder<Set<VipPerk>>(
              key: ValueKey(_level),
              stream: _streams.putIfAbsent(
                _level,
                () => _service.watch(_level),
              ),
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return const Text('تعذّر تحميل مزايا المستوى.');
                final saved = snapshot.data;
                if (saved == null) return const LinearProgressIndicator();
                final selected = _drafts[_level] ?? saved;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final perk in VipPerk.values)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(perk.label),
                        value: selected.contains(perk),
                        onChanged: _saving
                            ? null
                            : (checked) => setState(() {
                                final updated = {...selected};
                                if (checked == true) {
                                  updated.add(perk);
                                } else {
                                  updated.remove(perk);
                                }
                                _drafts[_level] = updated;
                              }),
                      ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _saving || !_drafts.containsKey(_level)
                          ? null
                          : _save,
                      child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ المزايا'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
