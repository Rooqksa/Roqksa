// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/room_appearance_service.dart';
import '../services/subscription_tier.dart';

class SubscriptionTierPicker extends StatefulWidget {
  const SubscriptionTierPicker({super.key, required this.uid});

  final String uid;

  @override
  State<SubscriptionTierPicker> createState() => _SubscriptionTierPickerState();
}

class _SubscriptionTierPickerState extends State<SubscriptionTierPicker> {
  static const _service = RoomAppearanceService();
  late final _tiers = _service.watchTiers();
  late final _subscription = _service.watch(widget.uid);
  late final _visibility = _service.visibility();
  String? _selectedId;
  bool _saving = false;

  Future<void> _activate(SubscriptionTier tier) async {
    setState(() => _saving = true);
    try {
      await _service.activate(widget.uid, tierId: tier.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تفعيل الباقة لمدة ٣٠ يومًا.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر تفعيل الباقة. تحقق من حالتها وحاول مجددًا.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: _visibility,
    builder: (context, visibility) {
      if (visibility.hasError) {
        return const Text('تعذّر تحميل إعدادات الاشتراك.');
      }
      if (visibility.data == false) return const SizedBox.shrink();
      if (!visibility.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      return StreamBuilder<List<SubscriptionTier>>(
        stream: _tiers,
        builder: (context, catalog) => StreamBuilder<RoomAppearanceSubscription>(
          stream: _subscription,
          builder: (context, subscription) {
            if (catalog.hasError || subscription.hasError) {
              return const Text('تعذّر تحميل باقات الاشتراك.');
            }
            final tiers = catalog.data;
            final state = subscription.data;
            if (tiers == null || state == null) {
              return const Center(child: CircularProgressIndicator());
            }

            final activeId = state.active ? state.tierId : null;
            final selected = tiers.firstWhere(
              (tier) => tier.id == (_selectedId ?? activeId),
              orElse: () => tiers.first,
            );
            final isActive = activeId == selected.id;
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            final accent = switch (selected.id) {
              'basic' => const Color(0xFF69D9BB),
              'standard' => const Color(0xFFA4B9FF),
              _ => const Color(0xFFF1C675),
            };
            const onAccent = Color(0xFF231826);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    for (final tier in tiers)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            label: SizedBox(
                              width: double.infinity,
                              child: Text(
                                tier.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            selected: selected.id == tier.id,
                            showCheckmark: false,
                            selectedColor: accent,
                            labelStyle: selected.id == tier.id
                                ? const TextStyle(
                                    color: onAccent,
                                    fontWeight: FontWeight.w700,
                                  )
                                : null,
                            onSelected: _saving
                                ? null
                                : (_) => setState(() => _selectedId = tier.id),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Card(
                  color: Color.alphaBlend(
                    accent.withValues(alpha: .12),
                    colors.surfaceContainerHigh,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: accent.withValues(alpha: .40)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.workspace_premium_outlined,
                            color: theme.brightness == Brightness.dark
                                ? accent
                                : colors.primary,
                          ),
                          title: Text(selected.name),
                          subtitle: Text(
                            selected.isFree
                                ? 'مجاني · ٣٠ يومًا'
                                : 'اشتراك · ٣٠ يومًا',
                          ),
                        ),
                        const Text(
                          'يشمل تصاميم الملف الشخصي وأشكال الغرف وتصميم الرسائل المميّز.',
                        ),
                        const SizedBox(height: 10),
                        if (state.active)
                          Text(
                            isActive
                                ? 'مفعّل حتى ${MaterialLocalizations.of(context).formatFullDate(state.expiresAt!)}'
                                : 'لديك اشتراك نشط حتى ${MaterialLocalizations.of(context).formatFullDate(state.expiresAt!)}',
                          )
                        else if (selected.isFree)
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: onAccent,
                            ),
                            onPressed: _saving
                                ? null
                                : () => _activate(selected),
                            child: Text(
                              _saving ? 'جارٍ التفعيل…' : 'فعّل مجانًا',
                            ),
                          )
                        else
                          const Text('يُفعّل الاشتراك عن طريق المالك.'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],
            );
          },
        ),
      );
    },
  );
}
