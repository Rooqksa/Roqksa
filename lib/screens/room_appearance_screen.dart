// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/room_appearance_service.dart';
import '../services/subscription_tier.dart';
import '../widgets/room_appearance.dart';

class RoomAppearanceScreen extends StatefulWidget {
  const RoomAppearanceScreen({super.key, required this.uid});

  final String uid;

  @override
  State<RoomAppearanceScreen> createState() => _RoomAppearanceScreenState();
}

class _RoomAppearanceScreenState extends State<RoomAppearanceScreen> {
  final _service = const RoomAppearanceService();
  late final _visibility = _service.visibility();
  late final _subscription = _service.watch(widget.uid);
  bool _saving = false;

  Future<void> _choose(int design) async {
    setState(() => _saving = true);
    try {
      await _service.choose(widget.uid, design);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر حفظ الشكل. تحقق من اشتراكك وحاول مجددًا.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تغيير شكل الروم')),
      body: StreamBuilder<bool>(
        stream: _visibility,
        builder: (context, visibility) {
          if (visibility.hasError || visibility.data == false) {
            return const Center(
              child: Text('اشتراك أشكال الروم غير متاح حاليًا.'),
            );
          }
          if (!visibility.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return StreamBuilder<RoomAppearanceSubscription>(
            stream: _subscription,
            builder: (context, snapshot) {
              final state = snapshot.data;
              final active = state?.active ?? false;
              final current = active ? state!.design : officialRoomAppearance;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    active
                        ? 'الاشتراك الشهري فعال حتى ${MaterialLocalizations.of(context).formatFullDate(state!.expiresAt!)}'
                        : 'التصميم ٤ رسمي للجميع. الأشكال الأخرى تتطلب اشتراكًا شهريًا يفعّله المالك.',
                  ),
                  const SizedBox(height: 8),
                  for (
                    var index = 0;
                    index < RoomAppearance.designs.length;
                    index++
                  )
                    ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          RoomAppearance.backdrop(index + 1),
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: Text(
                        '${index + 1} · ${RoomAppearance.designs[index].name}',
                      ),
                      trailing: current == index + 1
                          ? const Icon(Icons.check_circle_outline)
                          : active
                          ? null
                          : const Icon(Icons.lock_outline),
                      enabled: active && !_saving && index + 1 != current,
                      onTap: () => _choose(index + 1),
                    ),
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

class RoomAppearanceControl extends StatefulWidget {
  const RoomAppearanceControl({super.key});

  @override
  State<RoomAppearanceControl> createState() => _RoomAppearanceControlState();
}

class _RoomAppearanceControlState extends State<RoomAppearanceControl> {
  final _service = const RoomAppearanceService();
  late final _visibility = _service.visibility();
  bool _saving = false;

  Future<void> _save(Future<void> Function() action, {String? success}) async {
    setState(() => _saving = true);
    try {
      await action();
      if (success != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(success)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديث اشتراك أشكال الروم.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _activateMember() async {
    String input = '';
    String? tierId;
    final tiers = _service.watchTiers();
    final selection = await showDialog<({String memberId, String? tierId})>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('تفعيل اشتراك لمدة ٣٠ يومًا'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              keyboardType: TextInputType.number,
              onChanged: (value) => input = value.trim(),
              decoration: const InputDecoration(labelText: 'معرّف العضو الرقمي'),
            ),
            StreamBuilder<List<SubscriptionTier>>(
              stream: tiers,
              builder: (context, snapshot) => DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: '',
                decoration: const InputDecoration(labelText: 'الباقة'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('اشتراك الأشكال العام'),
                  ),
                  for (final tier in snapshot.data ?? SubscriptionTier.defaults)
                    DropdownMenuItem(
                      value: tier.id,
                      child: Text(tier.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => tierId = value == '' ? null : value,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (input.isNotEmpty) {
                Navigator.pop(dialog, (memberId: input, tierId: tierId));
              }
            },
            child: const Text('تفعيل'),
          ),
        ],
      ),
    );
    if (!mounted || selection == null) return;
    await _save(() async {
      final profile = await FriendsService().findByMemberId(selection.memberId);
      await _service.activate(profile['uid'] as String, tierId: selection.tierId);
    }, success: 'تم تفعيل الاشتراك لمدة ٣٠ يومًا من اليوم.');
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      StreamBuilder<bool>(
        stream: _visibility,
        builder: (context, snapshot) => SwitchListTile(
          title: const Text('إظهار اشتراك أشكال الروم'),
          subtitle: const Text('يُطبّق التصميم ٤ على الجميع عند الإخفاء.'),
          value: snapshot.data ?? false,
          onChanged: _saving || !snapshot.hasData
              ? null
              : (value) => _save(() => _service.setVisible(value)),
        ),
      ),
      ListTile(
        title: const Text('تفعيل اشتراك أشكال الروم لعضو'),
        subtitle: const Text('٣٠ يومًا من تاريخ التفعيل'),
        leading: const Icon(Icons.person_add_alt_1_outlined),
        onTap: _saving ? null : _activateMember,
      ),
    ],
  );
}
