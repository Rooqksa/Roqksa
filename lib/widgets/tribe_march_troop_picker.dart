// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';

class TribeMarchTroopPicker extends StatefulWidget {
  const TribeMarchTroopPicker({
    super.key,
    required this.targetName,
    required this.city,
  });

  final String targetName;
  final Stream<TribeCity?> city;

  @override
  State<TribeMarchTroopPicker> createState() => _TribeMarchTroopPickerState();
}

class _TribeMarchTroopPickerState extends State<TribeMarchTroopPicker> {
  final _counts = {
    for (final unit in ArmyUnit.values) unit: TextEditingController(),
  };

  static const _groups = {
    ArmyUnit.cavalry: 'الفرسان',
    ArmyUnit.infantry: 'المشاة',
    ArmyUnit.catapults: 'المجانيق ومعدات الحصار',
    ArmyUnit.archers: 'الرماة',
  };

  @override
  void dispose() {
    for (final controller in _counts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _quantity(ArmyUnit unit) {
    var value = _counts[unit]!.text.trim();
    if (value.isEmpty) return 0;
    for (var digit = 0; digit < 10; digit++) {
      value = value
          .replaceAll('٠١٢٣٤٥٦٧٨٩'[digit], '$digit')
          .replaceAll('۰۱۲۳۴۵۶۷۸۹'[digit], '$digit');
    }
    return RegExp(r'^[0-9]+$').hasMatch(value) ? int.tryParse(value) : null;
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: StreamBuilder<TribeCity?>(
          stream: widget.city,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const ListTile(title: Text('تعذّر تحميل جيش القلعة.'));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final city = snapshot.data;
            if (city == null || city.totalUnits == 0) {
              return const ListTile(title: Text('درّب وحدات في القلعة أولًا.'));
            }
            return _picker(context, city);
          },
        ),
      ),
    ),
  );

  Widget _picker(BuildContext context, TribeCity city) {
    final trained = ArmyUnit.values.where((unit) => city.unitCount(unit) > 0);
    final selected = <ArmyUnit, int>{};
    var valid = true;
    for (final unit in ArmyUnit.values) {
      final quantity = _quantity(unit);
      if (quantity == null || quantity > city.unitCount(unit)) {
        valid = false;
      } else if (quantity > 0) {
        selected[unit] = quantity;
      }
    }
    final total = selected.values.fold(0, (sum, count) => sum + count);
    final local = MaterialLocalizations.of(context);
    final canPay = city.stock.covers(
      const CityStock(food: 15, wood: 0, stone: 0),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              Text(
                'جهّز مسيرتك إلى ${widget.targetName}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                canPay
                    ? 'تكلفة الإرسال ١٥ قمحًا.'
                    : 'تحتاج إلى ١٥ قمحًا لإرسال المسيرة.',
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      for (final unit in trained) {
                        _counts[unit]!.text = city.unitCount(unit).toString();
                      }
                    }),
                    child: const Text('اختيار كل الجيش'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      for (final controller in _counts.values) {
                        controller.clear();
                      }
                    }),
                    child: const Text('مسح الاختيار'),
                  ),
                ],
              ),
              for (final group in _groups.entries)
                if (trained.any((unit) => unit.formationType == group.key)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 5),
                    child: Text(
                      group.value,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  for (final unit in trained.where(
                    (unit) => unit.formationType == group.key,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: _counts[unit],
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: unit.label,
                          hintText: '٠',
                          helperText:
                              'المتاح ${local.formatDecimal(city.unitCount(unit))}',
                          errorText:
                              (_quantity(unit) ?? -1) < 0 ||
                                  (_quantity(unit) ?? 0) > city.unitCount(unit)
                              ? 'أدخل عددًا من ٠ إلى ${local.formatDecimal(city.unitCount(unit))}.'
                              : null,
                          suffixIcon: TextButton(
                            onPressed: () => setState(() {
                              _counts[unit]!.text = city
                                  .unitCount(unit)
                                  .toString();
                            }),
                            child: const Text('الكل'),
                          ),
                        ),
                      ),
                    ),
                ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: valid && total > 0 && canPay
                  ? () => Navigator.pop(context, selected)
                  : null,
              icon: const Icon(Icons.flag_outlined),
              label: Text('إرسال المسيرة · ${local.formatDecimal(total)} وحدة'),
            ),
          ),
        ),
      ],
    );
  }
}
