// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/room_appearance_service.dart';
import '../services/subscription_tier.dart';

class SubscriptionTiersAdminScreen extends StatefulWidget {
  const SubscriptionTiersAdminScreen({super.key});

  @override
  State<SubscriptionTiersAdminScreen> createState() =>
      _SubscriptionTiersAdminScreenState();
}

class _SubscriptionTiersAdminScreenState
    extends State<SubscriptionTiersAdminScreen> {
  static const _service = RoomAppearanceService();
  late final _tiers = _service.watchTiers();
  final _form = GlobalKey<FormState>();
  final _names = <String, TextEditingController>{};
  final _free = <String, bool>{};
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in _names.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await _service.saveTiers([
        for (final tier in SubscriptionTier.defaults)
          SubscriptionTier(
            id: tier.id,
            name: _names[tier.id]!.text.trim(),
            isFree: _free[tier.id]!,
          ),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم حفظ باقات الاشتراك.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ باقات الاشتراك.')),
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
      appBar: AppBar(title: const Text('إدارة باقات الاشتراك')),
      body: StreamBuilder<List<SubscriptionTier>>(
        stream: _tiers,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذّر تحميل باقات الاشتراك.'));
          }
          final tiers = snapshot.data;
          if (tiers == null) {
            return const Center(child: CircularProgressIndicator());
          }
          for (final tier in tiers) {
            _names.putIfAbsent(
              tier.id,
              () => TextEditingController(text: tier.name),
            );
            _free.putIfAbsent(tier.id, () => tier.isFree);
          }
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final tier in tiers)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _names[tier.id],
                            enabled: !_saving,
                            maxLength: 30,
                            decoration: const InputDecoration(
                              labelText: 'اسم الباقة',
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'اكتب اسم الباقة.'
                                : null,
                          ),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(value: true, label: Text('مجاني')),
                              ButtonSegment(
                                value: false,
                                label: Text('اشتراك'),
                              ),
                            ],
                            selected: {_free[tier.id]!},
                            onSelectionChanged: _saving
                                ? null
                                : (values) => setState(
                                    () => _free[tier.id] = values.single,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('حفظ الباقات'),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
