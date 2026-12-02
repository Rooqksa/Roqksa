// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import 'tribe_world_screen.dart';

class TribeCityScreen extends StatefulWidget {
  const TribeCityScreen({
    super.key,
    required this.tribeId,
    required this.isLeader,
    required this.castle,
    required this.tribeName,
  });

  final String tribeId;
  final bool isLeader;
  final int castle;
  final String tribeName;

  @override
  State<TribeCityScreen> createState() => _TribeCityScreenState();
}

enum _CityTab { map, buildings, army }

class _TribeCityScreenState extends State<TribeCityScreen> {
  final _service = const TribeCityService();
  late final _city = _service.watch(widget.tribeId);
  bool _busy = false;
  _CityTab _tab = _CityTab.map;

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
    child: StreamBuilder<TribeCity?>(
      stream: _city,
      builder: (context, snapshot) {
        final city = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(_castleNames[widget.castle - 1]),
            actions: [
              if (city != null)
                IconButton(
                  tooltip: 'خريطة العالم',
                  icon: const Icon(Icons.public_outlined),
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TribeWorldScreen(
                        tribeId: widget.tribeId,
                        tribeName: widget.tribeName,
                        castle: widget.castle,
                        canCommand: widget.isLeader,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          body: snapshot.hasError
              ? const Center(child: Text('تعذر تحميل مدينة القبيلة.'))
              : snapshot.connectionState == ConnectionState.waiting
              ? const Center(child: CircularProgressIndicator())
              : city == null
              ? _beforeFounding()
              : switch (_tab) {
                  _CityTab.map => _mapView(city),
                  _CityTab.buildings => _buildingsView(city),
                  _CityTab.army => _armyView(city),
                },
          bottomNavigationBar: city == null
              ? null
              : NavigationBar(
                  selectedIndex: _tab.index,
                  onDestinationSelected: (index) =>
                      setState(() => _tab = _CityTab.values[index]),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.map_outlined),
                      label: 'خريطة المدينة',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.cottage_outlined),
                      label: 'المباني',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.shield_outlined),
                      label: 'الجيش',
                    ),
                  ],
                ),
        );
      },
    ),
  );

  static const _castleNames = [
    'القلعة النجدية',
    'الحصن الجبلي',
    'القلعة الساحلية',
    'القلعة الملكية البنفسجية',
  ];

  Widget _beforeFounding() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: _CityMap(castle: widget.castle)),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: widget.isLeader
              ? FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(() => _service.found(widget.tribeId)),
                  child: Text(_busy ? 'جارٍ التأسيس…' : 'تأسيس المدينة'),
                )
              : const Text('لم يؤسس قائد القبيلة المدينة بعد.'),
        ),
      ),
    ],
  );

  Widget _mapView(TribeCity city) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(_stockLabel(city.stock), textAlign: TextAlign.center),
        ),
      ),
      Expanded(
        child: _CityMap(
          castle: widget.castle,
          city: city,
          onBuilding: (building) => _openBuilding(city, building),
        ),
      ),
      if (widget.isLeader)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: _HarvestButton(
            city: city,
            enabled: !_busy,
            onPressed: () => _perform(() => _service.harvest(widget.tribeId)),
          ),
        ),
    ],
  );

  Widget _buildingsView(TribeCity city) => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      _buildStock(city),
      for (final building in CityBuilding.values)
        _buildBuilding(city, building),
    ],
  );

  Widget _armyView(TribeCity city) => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      const _CityIllustration(
        'army-lineup',
        'المشاة والرماة والفرسان والمجانيق',
      ),
      const SizedBox(height: 12),
      Text(
        'مستوى الجيش ${city.level(CityBuilding.barracks)} · '
        '${city.totalUnits} من ${city.armyCapacity} وحدة',
      ),
      const SizedBox(height: 6),
      LinearProgressIndicator(value: city.totalUnits / city.armyCapacity),
      const SizedBox(height: 8),
      const Text('كل ترقية للثكنة تزيد سعة الجيش ١٠٠ وحدة.'),
      _buildBuilding(city, CityBuilding.barracks),
      for (final unit in ArmyUnit.values) _buildUnit(city, unit),
    ],
  );

  Future<void> _openBuilding(TribeCity city, CityBuilding building) async {
    final upgrade = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _buildBuilding(
              city,
              building,
              onUpgrade: () => Navigator.pop(sheet, true),
            ),
          ),
        ),
      ),
    );
    if (mounted && upgrade == true) await _upgrade(city, building);
  }

  Future<void> _upgrade(TribeCity city, CityBuilding building) => _confirm(
    'ترقية ${building.label}',
    building.upgradeCost(city.level(building)),
    () => _service.upgrade(
      widget.tribeId,
      building,
      fromLevel: city.level(building),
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

  Widget _buildBuilding(
    TribeCity city,
    CityBuilding building, {
    VoidCallback? onUpgrade,
  }) {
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
        building != CityBuilding.hall && city.level(CityBuilding.hall) <= level;
    return Card(
      child: ListTile(
        title: Text(title),
        subtitle: Text(
          'المستوى $level · $description'
          '${widget.isLeader && upgradeLocked ? '\nالترقية تتطلب قاعة المدينة بالمستوى ${level + 1}' : ''}',
        ),
        trailing: widget.isLeader
            ? OutlinedButton(
                onPressed: _busy || !city.canUpgrade(building)
                    ? null
                    : onUpgrade ?? () => _upgrade(city, building),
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

class _CityMap extends StatelessWidget {
  const _CityMap({required this.castle, this.city, this.onBuilding});

  final int castle;
  final TribeCity? city;
  final ValueChanged<CityBuilding>? onBuilding;

  static const _locations = [
    Offset(.50, .25),
    Offset(.19, .25),
    Offset(.80, .25),
    Offset(.19, .65),
    Offset(.20, .44),
    Offset(.50, .72),
    Offset(.79, .44),
    Offset(.81, .65),
  ];

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF20192D),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth > 680 ? 680.0 : bounds.maxWidth;
        final size = bounds.maxHeight < width ? bounds.maxHeight : width;
        return InteractiveViewer(
          minScale: 1,
          maxScale: 3,
          boundaryMargin: const EdgeInsets.all(30),
          child: Center(
            child: SizedBox.square(
              dimension: size,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/tribes/city-theme-$castle.webp',
                        fit: BoxFit.fill,
                        semanticLabel: 'خريطة القلعة',
                      ),
                    ),
                  ),
                  if (onBuilding != null)
                    for (final building in CityBuilding.values)
                      Align(
                        alignment: Alignment(
                          _locations[building.index].dx * 2 - 1,
                          _locations[building.index].dy * 2 - 1,
                        ),
                        child: Tooltip(
                          message:
                              '${building.label} · مستوى ${city!.level(building)}',
                          child: Material(
                            color: const Color(0xEF352741),
                            shape: const CircleBorder(
                              side: BorderSide(color: Color(0xFFFFD080)),
                            ),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => onBuilding!(building),
                              child: SizedBox.square(
                                dimension: 44,
                                child: Center(
                                  child: Text(
                                    '${building.index + 1}',
                                    style: const TextStyle(
                                      color: Color(0xFFFFD080),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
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
