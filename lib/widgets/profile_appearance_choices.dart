// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/room_appearance_service.dart';

const _profilePreviews = {
  6: '٦ · الرسمي',
  2: '٢ · الملكي',
  3: '٣ · العصري',
  4: '٤ · الهادئ',
};

class ProfileAppearanceChoices extends StatefulWidget {
  const ProfileAppearanceChoices({super.key, required this.uid});

  final String uid;

  @override
  State<ProfileAppearanceChoices> createState() =>
      _ProfileAppearanceChoicesState();
}

class _ProfileAppearanceChoicesState extends State<ProfileAppearanceChoices> {
  final _service = const RoomAppearanceService();
  late final _visibility = _service.visibility();
  late final _plan = _service.watch(widget.uid);
  late final _current = _service.watchProfileAppearance(widget.uid);
  bool _saving = false;

  Future<void> _choose(int design) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _service.chooseProfileAppearance(widget.uid, design);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذر حفظ تصميم الملف.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _preview(int design) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: InteractiveViewer(
            child: Image.asset(
              'assets/profile/style-$design.webp',
              semanticLabel: _profilePreviews[design],
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: _visibility,
    builder: (context, visibility) => StreamBuilder<RoomAppearanceSubscription>(
      stream: _plan,
      builder: (context, plan) => StreamBuilder<int>(
        stream: _current,
        builder: (context, selection) {
          final active = visibility.data == true && plan.data?.active == true;
          final current = active
              ? selection.data ?? officialProfileAppearance
              : officialProfileAppearance;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تصاميم الملف الشخصي',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                active ? 'اختر تصميم ملفك، أو اضغط على الصورة لتكبيرها.' : 'التصميم ٦ للجميع. التصاميم ٢ و٣ و٤ ضمن اشتراك الأشكال الشهري.',
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: .64,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final entry in _profilePreviews.entries)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _preview(entry.key),
                              child: Image.asset(
                                'assets/profile/style-${entry.key}.webp',
                                fit: BoxFit.contain,
                                semanticLabel: 'معاينة ${entry.value}',
                              ),
                            ),
                          ),
                          Text(entry.value, textAlign: TextAlign.center),
                          TextButton.icon(
                            onPressed:
                                _saving ||
                                    current == entry.key ||
                                    (!active &&
                                        entry.key != officialProfileAppearance)
                                ? null
                                : () => _choose(entry.key),
                            icon: Icon(
                              current == entry.key
                                  ? Icons.check_rounded
                                  : active
                                  ? Icons.palette_outlined
                                  : Icons.lock_outline,
                              size: 16,
                            ),
                            label: Text(
                              current == entry.key
                                  ? 'مفعّل'
                                  : active
                                  ? 'اختيار'
                                  : 'اشتراك',
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    ),
  );
}
