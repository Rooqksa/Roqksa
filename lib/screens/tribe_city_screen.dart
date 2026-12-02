// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';

class TribeCityScreen extends StatefulWidget {
  const TribeCityScreen({
    super.key,
    required this.tribeId,
    required this.isLeader,
  });

  final String tribeId;
  final bool isLeader;

  @override
  State<TribeCityScreen> createState() => _TribeCityScreenState();
}

class _TribeCityScreenState extends State<TribeCityScreen> {
  final _service = const TribeCityService();
  late final _city = _service.watch(widget.tribeId);
  bool _busy = false;

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر تنفيذ العملية. حدّث الصفحة وحاول مرة أخرى.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('المدينة داخل القلعة')),
      body: StreamBuilder<TribeCity?>(
        stream: _city,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذر تحميل مدينة القبيلة.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final city = snapshot.data;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const _CityIllustration(
                    'city-plan',
                    'المدينة والمباني داخل القلعة',
                  ),
                  const SizedBox(height: 14),
                  if (city == null)
                    if (widget.isLeader)
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _perform(
                                () => _service.found(widget.tribeId),
                              ),
                        child: Text(_busy ? 'جارٍ التأسيس…' : 'تأسيس المدينة'),
                      )
                    else
                      const Text('لم يؤسس قائد القبيلة المدينة بعد.')
                  else ...[
                    _buildStock(city),
                    const SizedBox(height: 14),
                    Text(
                      'مباني المدينة',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    for (final building in CityBuilding.values)
                      _buildBuilding(city, building),
                    const SizedBox(height: 16),
                    Text(
                      'الجيش',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const _CityIllustration(
                      'army-lineup',
                      'المشاة والرماة والفرسان والمجانيق',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'مستوى الجيش ${city.level(CityBuilding.barracks)} · '
                      '${city.totalUnits} من ${city.armyCapacity} وحدة',
                    ),
                    const SizedBox(height: 5),
                    LinearProgressIndicator(
                      value: city.totalUnits / city.armyCapacity,
                    ),
                    const SizedBox(height: 8),
                    const Text('ترقية الثكنة ترفع سعة الجيش إلى ٣٠٠ وحدة.'),
                    for (final unit in ArmyUnit.values) _buildUnit(city, unit),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _buildStock(TribeCity city) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('المخزون', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(_stockLabel(city.stock)),
          Text('السعة لكل مورد: ${city.storageCapacity}'),
          if (widget.isLeader) ...[
            const SizedBox(height: 10),
            _HarvestButton(
              city: city,
              enabled: !_busy,
              onPressed: () => _perform(() => _service.harvest(widget.tribeId)),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _buildBuilding(TribeCity city, CityBuilding building) {
    final level = city.level(building);
    final title = '${building.index + 1}. ${building.label}';
    final description = switch (building) {
      CityBuilding.hall => 'تفتح مستويات المباني',
      CityBuilding.barracks => 'تدرّب المشاة والرماة وتوسّع الجيش',
      CityBuilding.warehouse => 'يزيد سعة تخزين الموارد',
      CityBuilding.farm => 'تنتج الغذاء',
      CityBuilding.lumberyard => 'تنتج الخشب',
      CityBuilding.quarry => 'ينتج الحجر',
      CityBuilding.stable => 'يدرّب الفرسان من المستوى ٢',
      CityBuilding.workshop => 'تجهّز المجانيق من المستوى ٢',
    };
    final upgradeLocked =
        building != CityBuilding.hall &&
        level < TribeCity.maxLevel &&
        city.level(CityBuilding.hall) <= level;
    return Card(
      child: ListTile(
        title: Text(title),
        subtitle: Text(
          'المستوى $level · $description'
          '${widget.isLeader && upgradeLocked ? '\nالترقية تتطلب قاعة المدينة بالمستوى ${level + 1}' : ''}',
        ),
        trailing: widget.isLeader && level < TribeCity.maxLevel
            ? OutlinedButton(
                onPressed: _busy || !city.canUpgrade(building)
                    ? null
                    : () => _confirm(
                        'ترقية ${building.label}',
                        building.upgradeCost(level),
                        () => _service.upgrade(widget.tribeId, building),
                      ),
                child: const Text('ترقية'),
              )
            : null,
      ),
    );
  }

  Widget _buildUnit(TribeCity city, ArmyUnit unit) {
    final locked = city.level(unit.building) < unit.requiredLevel;
    return Card(
      child: ListTile(
        title: Text(
          '${unit.index + 1}. ${unit.label} · ${city.unitCount(unit)}',
        ),
        subtitle: Text(
          locked
              ? 'يتطلب ${unit.building.label} بالمستوى ${unit.requiredLevel}'
              : _stockLabel(unit.cost),
        ),
        trailing: widget.isLeader
            ? OutlinedButton(
                onPressed: _busy || !city.canTrain(unit)
                    ? null
                    : () => _confirm(
                        'تدريب ${TribeCity.trainingBatch} · ${unit.label}',
                        unit.cost,
                        () => _service.train(widget.tribeId, unit),
                      ),
                child: Text('تدريب ${TribeCity.trainingBatch}'),
              )
            : null,
      ),
    );
  }

  Future<void> _confirm(
    String title,
    CityStock cost,
    Future<void> Function() action,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Text(_stockLabel(cost)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) await _perform(action);
  }

  String _stockLabel(CityStock stock) =>
      '${stock.food} غذاء · ${stock.wood} خشب · ${stock.stone} حجر';
}

class _CityIllustration extends StatelessWidget {
  const _CityIllustration(this.asset, this.label);

  final String asset;
  final String label;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Image.asset(
      'assets/tribes/$asset.webp',
      fit: BoxFit.fitWidth,
      semanticLabel: label,
    ),
  );
}

class _HarvestButton extends StatefulWidget {
  const _HarvestButton({
    required this.city,
    required this.enabled,
    required this.onPressed,
  });

  final TribeCity city;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_HarvestButton> createState() => _HarvestButtonState();
}

class _HarvestButtonState extends State<_HarvestButton> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wait = widget.city.harvestWait(DateTime.now());
    final remaining = (wait.inMilliseconds / 1000).ceil();
    final stock = widget.city.stock;
    final capacity = widget.city.storageCapacity;
    final full =
        stock.food >= capacity &&
        stock.wood >= capacity &&
        stock.stone >= capacity;
    return FilledButton.icon(
      onPressed: widget.enabled && !full && wait == Duration.zero
          ? widget.onPressed
          : null,
      icon: const Icon(Icons.inventory_2_outlined),
      label: Text(
        full
            ? 'المخزون ممتلئ'
            : remaining > 0
            ? 'الحصاد بعد $remaining ثانية'
            : 'جمع الغذاء والخشب والحجر',
      ),
    );
  }
}
