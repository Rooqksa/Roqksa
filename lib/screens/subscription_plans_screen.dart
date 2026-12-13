// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/room_appearance_service.dart';
import '../services/subscription_tier.dart';

class SubscriptionPlansScreen extends StatefulWidget {
  const SubscriptionPlansScreen({super.key, required this.uid});

  final String uid;

  @override
  State<SubscriptionPlansScreen> createState() =>
      _SubscriptionPlansScreenState();
}

class _SubscriptionPlansScreenState extends State<SubscriptionPlansScreen> {
  static const _service = RoomAppearanceService();

  static const _accents = {
    'basic': Color(0xFF75DBB5),
    'standard': Color(0xFFA8BDFF),
    'strong': Color(0xFFF5C972),
  };
  static const _ink = Color(0xFF18131C);
  static const _night = Color(0xFF14101A);
  static const _muted = Color(0xFFD4C9D7);
  static const _benefits = [
    (icon: Icons.account_circle_outlined, label: 'تصاميم الملف الشخصي'),
    (icon: Icons.weekend_outlined, label: 'أشكال الغرف'),
    (icon: Icons.chat_bubble_outline, label: 'تصميم الرسائل المميّز'),
    (icon: Icons.emoji_emotions_outlined, label: 'حزم رموز الروم'),
  ];

  late final _tiers = _service.watchTiers();
  late final _subscription = _service.watch(widget.uid);
  late final _visibility = _service.visibility();
  String? _selectedId;
  bool _saving = false;

  Future<void> _activate(SubscriptionTier tier) async {
    if (!tier.isFree) {
      await showDialog<void>(
        context: context,
        builder: (context) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('اشتراك ${tier.name}'),
            content: const Text(
              'اطلب التفعيل من مالك همس الخليج باستخدام معرّفك الرقمي. تبدأ مدة الباقة البالغة ٣٠ يومًا عند التفعيل.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('تم'),
              ),
            ],
          ),
        ),
      );
      return;
    }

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

  Widget _panel({required Color accent, required Widget child}) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Color.alphaBlend(accent.withValues(alpha: .08), _night),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: accent.withValues(alpha: .22)),
    ),
    child: child,
  );

  Widget _planPage(
    List<SubscriptionTier> tiers,
    RoomAppearanceSubscription state,
  ) {
    final activeId = state.active ? state.tierId : null;
    final selected = tiers.firstWhere(
      (tier) => tier.id == (_selectedId ?? activeId),
      orElse: () => tiers.first,
    );
    final accent = _accents[selected.id]!;
    final expiration = state.expiresAt;
    final date = state.active && expiration != null
        ? MaterialLocalizations.of(context).formatFullDate(expiration)
        : null;
    final activeSelection = activeId == selected.id;
    final status = activeSelection
        ? 'مفعّلة'
        : state.active
        ? 'لديك اشتراك نشط'
        : 'غير مفعّلة';

    return Column(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(.75, -.85),
                radius: 1.12,
                colors: [
                  Color.alphaBlend(accent.withValues(alpha: .20), _night),
                  _night,
                ],
              ),
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                            labelStyle: TextStyle(
                              color: selected.id == tier.id
                                  ? _ink
                                  : Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                            backgroundColor: const Color(0xFF2D2635),
                            selectedColor: accent,
                            side: BorderSide(
                              color: accent.withValues(alpha: .22),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            showCheckmark: false,
                            selected: selected.id == tier.id,
                            onSelected: _saving
                                ? null
                                : (_) => setState(() => _selectedId = tier.id),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                _panel(
                  accent: accent,
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/profile/gift-crown.webp',
                        width: 78,
                        height: 66,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selected.name,
                              style: TextStyle(
                                color: accent,
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(status, style: const TextStyle(color: _muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _panel(
                  accent: accent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('مدة الباقة', style: _sectionHeading),
                      const SizedBox(height: 10),
                      Text(
                        '٣٠ يومًا',
                        style: TextStyle(
                          color: accent,
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        date == null
                            ? 'تبدأ المدة عند التفعيل'
                            : 'اشتراكك الحالي ساري حتى $date',
                        style: const TextStyle(color: _muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _panel(
                  accent: accent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('مزايا الباقة', style: _sectionHeading),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) => Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (final benefit in _benefits)
                              SizedBox(
                                width: (constraints.maxWidth - 12) / 2,
                                child: Row(
                                  children: [
                                    Icon(benefit.icon, color: accent, size: 22),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        benefit.label,
                                        style: const TextStyle(color: _muted),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: _ink,
                minimumSize: const Size.fromHeight(52),
                disabledBackgroundColor: const Color(0xFF302636),
                disabledForegroundColor: _muted,
              ),
              onPressed: _saving || state.active
                  ? null
                  : () => _activate(selected),
              child: Text(
                _saving
                    ? 'جارٍ التفعيل…'
                    : activeSelection
                    ? 'الباقة مفعّلة'
                    : state.active
                    ? 'اشتراكك الحالي ساري'
                    : selected.isFree
                    ? 'فعّل مجانًا'
                    : 'طريقة الاشتراك',
              ),
            ),
          ),
        ),
      ],
    );
  }

  static const _sectionHeading = TextStyle(
    color: Colors.white,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: _night,
      appBar: AppBar(
        title: const Text('باقات الاشتراك'),
        backgroundColor: _night,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<bool>(
        stream: _visibility,
        builder: (context, visibility) {
          if (visibility.hasError || visibility.data == false) {
            return const Center(
              child: Text(
                'باقات الاشتراك غير متاحة حاليًا.',
                style: TextStyle(color: _muted),
              ),
            );
          }
          if (!visibility.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return StreamBuilder<List<SubscriptionTier>>(
            stream: _tiers,
            builder: (context, catalog) =>
                StreamBuilder<RoomAppearanceSubscription>(
                  stream: _subscription,
                  builder: (context, subscription) {
                    if (catalog.hasError || subscription.hasError) {
                      return const Center(
                        child: Text(
                          'تعذّر تحميل باقات الاشتراك.',
                          style: TextStyle(color: _muted),
                        ),
                      );
                    }
                    final tiers = catalog.data;
                    final state = subscription.data;
                    if (tiers == null || state == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return _planPage(tiers, state);
                  },
                ),
          );
        },
      ),
    ),
  );
}
