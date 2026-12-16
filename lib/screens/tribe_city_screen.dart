// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import '../services/vip_service.dart';
import '../widgets/castle_reference_map.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/tribe_city_map.dart';
import 'messages_screen.dart';
import 'tribe_city_sections.dart';
import 'tribe_world_screen.dart';
import 'tribe_screen.dart';

class TribeCityScreen extends StatefulWidget {
  const TribeCityScreen({
    super.key,
    required this.tribeId,
    required this.isLeader,
    required this.castle,
    required this.tribeName,
    this.secondary = false,
  });

  final String tribeId;
  final bool isLeader;
  final int castle;
  final String tribeName;
  final bool secondary;

  @override
  State<TribeCityScreen> createState() => _TribeCityScreenState();
}

enum _CityTab { map, buildings, army, construction }

class _TribeCityScreenState extends State<TribeCityScreen> {
  late final _service = TribeCityService(secondary: widget.secondary);
  late final _city = _service.watch(widget.tribeId);
  final _clock = ValueNotifier(DateTime.now());
  late final _profile = _watchProfile();

  Stream<Map<String, dynamic>?>? _watchProfile() {
    if (Firebase.apps.isEmpty) return null;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? null : const VipService().watchProfile(uid);
  }

  late final Timer _timer;
  TribeCity? _latestCity;
  bool _finishing = false;
  DateTime? _lastCompletionAttempt;
  bool _busy = false;
  _CityTab _tab = _CityTab.map;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      _clock.value = now;
      final job = _latestCity?.upgrade;
      final attempted = _lastCompletionAttempt;
      if (job != null &&
          job.remaining(now) == Duration.zero &&
          (attempted == null || now.difference(attempted).inSeconds >= 15)) {
        unawaited(_finishUpgrade());
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _clock.dispose();
    super.dispose();
  }

  Future<void> _finishUpgrade({bool manual = false}) async {
    if (_finishing) return;
    _finishing = true;
    _lastCompletionAttempt = DateTime.now();
    try {
      await _service.finishUpgrade(widget.tribeId);
    } catch (_) {
      if (manual && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر تثبيت البناء أو الترقية. حاول مرة أخرى.'),
          ),
        );
      }
    } finally {
      _finishing = false;
    }
  }

  void _openWorld() => _openKingdom();

  void _openKingdom({bool reports = false}) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => TribeWorldScreen(
        tribeId: widget.tribeId,
        tribeName: widget.tribeName,
        castle: widget.castle,
        canCommand: widget.isLeader,
        reportsOnly: reports,
      ),
    ),
  );

  void _openSection(CitySection section) {
    if (section == CitySection.tribe) {
      Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => TribeScreen(id: widget.tribeId)),
      );
      return;
    }
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TribeCitySectionScreen(
          tribeId: widget.tribeId,
          isLeader: widget.isLeader,
          section: section,
          secondary: widget.secondary,
          onOpenWorld: _openWorld,
        ),
      ),
    );
  }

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
        _latestCity = city;
        final showMap =
            city != null && !snapshot.hasError && _tab == _CityTab.map;
        return Scaffold(
          backgroundColor: showMap ? const Color(0xFF24231F) : null,
          appBar: showMap
              ? null
              : AppBar(
                  title: Text(
                    widget.tribeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    if (city != null)
                      IconButton(
                        tooltip: 'خريطة العالم',
                        icon: const Icon(Icons.public_outlined),
                        onPressed: _openWorld,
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
                  _CityTab.construction => _constructionView(city),
                },
          bottomNavigationBar: city == null || showMap
              ? null
              : NavigationBar(
                  height: 64,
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
                    NavigationDestination(
                      icon: Icon(Icons.construction_outlined),
                      label: 'مخطط البناء',
                    ),
                  ],
                ),
        );
      },
    ),
  );

  Widget _beforeFounding() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: TribeCityMap(castle: widget.castle, royalInterior: true)),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: widget.isLeader
              ? FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(() => _service.found(widget.tribeId)),
                  child: Text(
                    _busy
                        ? 'جارٍ التأسيس…'
                        : widget.secondary
                        ? 'بناء القلعة الثانية'
                        : 'تأسيس المدينة',
                  ),
                )
              : const Text('لم يؤسس قائد القبيلة المدينة بعد.'),
        ),
      ),
    ],
  );

  Widget _mapView(TribeCity city) => SafeArea(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _castleHeader(city),
        Expanded(
          child: CastleReferenceMap(
            city: city,
            clock: _clock,
            onBuilding: (building) {
              if (city.level(building) == 0 &&
                  widget.isLeader &&
                  city.level(CityBuilding.hall) >= building.minimumHall &&
                  city.upgrade?.building != building) {
                setState(() => _tab = _CityTab.construction);
              } else {
                unawaited(_openBuilding(building));
              }
            },
            onLandmark: (label) {
              if (label == 'سور القلعة') {
                _openKingdom(reports: true);
              } else {
                _showLandmark(label);
              }
            },
          ),
        ),
        _castleNavigation(),
      ],
    ),
  );

  void _showLandmark(String label) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListTile(
          title: Text(label),
          subtitle: const Text('هذا المبنى غير متاح للترقية حاليًا.'),
        ),
      ),
    );
  }

  Widget _castleHeader(TribeCity city) => StreamBuilder<Map<String, dynamic>?>(
    stream: _profile,
    builder: (context, snapshot) => _castleHeaderContent(city, snapshot.data),
  );

  Widget _castleHeaderContent(TribeCity city, Map<String, dynamic>? profile) {
    final picture = profile?['photoUrl'];
    final vip = VipService.levelOf(profile);
    return Material(
      color: const Color(0xFF232521),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFFAE8945), width: 2),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                Semantics(
                  label: 'العودة من قلعة ${widget.tribeName}',
                  button: true,
                  child: InkWell(
                    onTap: () => Navigator.maybePop(context),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFD5B56A)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: RoomMemberAvatar(
                          url: picture is String ? picture : null,
                          radius: 17,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                PopupMenuButton<String>(
                  tooltip: 'خيارات القلعة',
                  padding: EdgeInsets.zero,
                  onSelected: (choice) {
                    switch (choice) {
                      case 'buildings':
                        setState(() => _tab = _CityTab.buildings);
                      case 'army':
                        setState(() => _tab = _CityTab.army);
                      case 'construction':
                        setState(() => _tab = _CityTab.construction);
                      case 'market':
                        _openSection(CitySection.market);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'buildings',
                      child: Text('المباني والموارد'),
                    ),
                    PopupMenuItem(value: 'army', child: Text('الجيش')),
                    PopupMenuItem(
                      value: 'construction',
                      child: Text('مخطط البناء والتجوّل'),
                    ),
                    PopupMenuItem(value: 'market', child: Text('سوق القلعة')),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),

                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '⚔ ${_shortResource(city.totalUnits)}',
                          semanticsLabel: 'الجيش ${city.totalUnits}',
                          style: const TextStyle(
                            color: Color(0xFFFFE7B4),
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            height: 1.15,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (vip > 0) ...[
                          const SizedBox(height: 2),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFF692E27),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: const Color(0xFFB58C4A),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                'VIP $vip',
                                style: const TextStyle(
                                  color: Color(0xFFFFDA88),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                _resource('🌾', 'طعام', city.stock.food),
                _resource('🪵', 'خشب', city.stock.wood),
                _resource('🪨', 'حجر', city.stock.stone),
                _resource('⛓️', 'حديد', null),
                _resource('🪙', 'ذهب', null),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _shortResource(int amount) => amount < 10000
      ? amount.toString()
      : '${(amount / 1000).toStringAsFixed(0)}K';

  Widget _resource(String icon, String name, int? amount) => Expanded(
    child: Semantics(
      label: '$name ${amount ?? "غير متاح"}',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: TextDirection.rtl,
                children: [
                  Text(
                    icon,
                    style: const TextStyle(fontSize: 11, height: 1.15),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    name,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.15,
                      color: Color(0xFFE3CF9C),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            amount == null ? '—' : _shortResource(amount),
            style: const TextStyle(
              fontSize: 13,
              height: 1.1,
              color: Color(0xFFFFEDC6),
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _castleNavigation() => Material(
    color: const Color(0xFF232521),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFAE8945), width: 2)),
      ),
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          _castleNavItem(Icons.public, 'خريطة المملكة', _openWorld),
          _castleNavItem(
            Icons.backpack_outlined,
            'الحقيبة',
            () => _openSection(CitySection.inventory),
          ),
          _castleNavItem(
            Icons.shield_outlined,
            'التحالف',
            () => _openSection(CitySection.tribe),
          ),
          _castleNavItem(Icons.mail_outline_rounded, 'البريد', _openMail),
          _castleNavItem(
            Icons.description_outlined,
            'التقارير',
            () => _openKingdom(reports: true),
          ),
          _castleNavItem(
            Icons.assignment_outlined,
            'المهام',
            () => _openSection(CitySection.missions),
          ),
        ],
      ),
    ),
  );

  void _openMail() => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('البريد')),
        body: const MessagesScreen(),
      ),
    ),
  );

  Widget _castleNavItem(IconData icon, String label, VoidCallback onTap) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 57,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              border: Border(right: BorderSide(color: Color(0x557F704D))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 25, color: const Color(0xFFF4D08A)),
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Color(0xFFFFEBC4),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _constructionView(TribeCity city) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Material(
        color: const Color(0xFF350D1A),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                _stockLabel(city.stock),
                style: const TextStyle(color: Color(0xFFFFEAC5)),
              ),
              if (widget.isLeader)
                _HarvestButton(
                  city: city,
                  enabled: !_busy,
                  onPressed: () =>
                      _perform(() => _service.harvest(widget.tribeId)),
                  compact: true,
                ),
            ],
          ),
        ),
      ),
      Expanded(
        child: TribeCityMap(
          castle: widget.castle,
          city: city,
          royalInterior: true,
          onBuild: widget.isLeader
              ? (building, plot) => _upgrade(building, 0, plot: plot)
              : null,
          onBuilding: (building) => _openBuilding(building),
        ),
      ),
      if (city.upgrade case final CityUpgrade upgrade)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: _upgradeStatus(upgrade),
        ),
      Material(
        color: const Color(0xFF2D0914),
        child: Row(
          children: [
            for (final item in CitySection.values)
              Expanded(
                child: InkWell(
                  onTap: () => _openSection(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          color: const Color(0xFFECC780),
                          size: 21,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFFEAC5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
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
        '${city.totalUnits} وحدة',
      ),
      const SizedBox(height: 8),
      const Text('درّب حتى ٥٠٬٠٠٠ وحدة في الدفعة حسب القمح والموارد المتاحة.'),
      for (final building in const [
        CityBuilding.barracks,
        CityBuilding.stable,
        CityBuilding.archeryRange,
        CityBuilding.workshop,
        CityBuilding.eliteAcademy,
      ]) ...[
        _buildBuilding(city, building),
        for (final unit in ArmyUnit.values)
          if (unit.building == building) _buildUnit(city, unit),
      ],
    ],
  );

  Future<void> _openBuilding(CityBuilding building) async {
    final stream = _service.watch(widget.tribeId);
    final fromLevel = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: StreamBuilder<TribeCity?>(
            initialData: _latestCity,
            stream: stream,
            builder: (context, snapshot) {
              final city = snapshot.data;
              if (city == null) return const SizedBox.shrink();
              return SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildBuilding(
                      city,
                      building,
                      onUpgrade: () =>
                          Navigator.pop(sheet, city.level(building)),
                    ),
                    if (city.upgrade case final CityUpgrade upgrade)
                      if (upgrade.building == building) _upgradeStatus(upgrade),
                    for (final unit in ArmyUnit.values)
                      if (unit.building == building) _buildUnit(city, unit),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    if (mounted && fromLevel != null) await _upgrade(building, fromLevel);
  }

  Future<void> _upgrade(
    CityBuilding building,
    int fromLevel, {
    int? plot,
  }) => _confirm(
    fromLevel == 0
        ? 'بناء ${building.label}'
        : 'ترقية ${building.label} إلى ${_buildingRank(building, fromLevel + 1)}',
    building.upgradeCost(fromLevel),
    () => _service.upgrade(
      widget.tribeId,
      building,
      fromLevel: fromLevel,
      plot: plot,
    ),
    duration: building.upgradeDuration(fromLevel),
  );

  Widget _upgradeStatus(CityUpgrade upgrade) => ValueListenableBuilder(
    valueListenable: _clock,
    builder: (context, now, _) {
      final remaining = upgrade.remaining(now);
      return Card(
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.construction_outlined),
          title: Text(
            '${upgrade.building.label} · إلى ${_buildingRank(upgrade.building, upgrade.nextLevel)}',
          ),
          subtitle: Text(
            remaining == Duration.zero
                ? 'اكتمل وقت البناء'
                : 'الوقت المتبقي ${_durationLabel(remaining)}',
          ),
          trailing: remaining == Duration.zero
              ? TextButton(
                  onPressed: () => _finishUpgrade(manual: true),
                  child: const Text('تثبيت المستوى'),
                )
              : null,
        ),
      );
    },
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
    final description = switch (building) {
      CityBuilding.hall => 'تفتح مستويات المباني',
      CityBuilding.barracks => 'تدرّب حملة الدروع والسيوف والرماح',
      CityBuilding.warehouse => 'يزيد سعة تخزين الموارد',
      CityBuilding.farm => 'تنتج الغذاء',
      CityBuilding.lumberyard => 'تنتج الخشب',
      CityBuilding.quarry => 'ينتج الحجر',
      CityBuilding.stable => 'يدرّب الفرسان من المستوى ٢',
      CityBuilding.workshop => 'تجهّز المجانيق ومدقات الأسوار',
      CityBuilding.academy => 'مبنى الأكاديمية داخل القلعة',
      CityBuilding.market => 'تبادل موارد القبيلة',
      CityBuilding.watchtower => 'برج مراقبة داخل القلعة',
      CityBuilding.archeryRange => 'يدرّب رماة السهام والنشاب',
      CityBuilding.eliteAcademy =>
        'تفتح عند مستوى القلعة ٢٠ وتدرّب وحدات النخبة والملكية',
    };
    final atFinalRank =
        building == CityBuilding.hall && level >= CastleRank.finalLevel;
    final upgradeLocked =
        building != CityBuilding.hall && city.level(CityBuilding.hall) <= level;
    return Card(
      color: const Color(0xFF30231C),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF9E7845)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              building.label,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFFFFDEA0),
              ),
            ),
            Text(description),
            if (onUpgrade != null && building != CityBuilding.hall)
              Image.asset(
                building.artwork,
                height: 110,
                excludeFromSemantics: true,
              ),
            if (building == CityBuilding.market && level > 0)
              TextButton(
                onPressed: () {
                  if (onUpgrade != null) Navigator.pop(context);
                  _openSection(CitySection.market);
                },
                child: const Text('فتح السوق'),
              ),
            if (building == CityBuilding.warehouse && onUpgrade != null)
              Text('السعة لكل مورد: ${city.storageCapacity}'),
            if (level == 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  city.level(CityBuilding.hall) < building.minimumHall
                      ? 'يفتح عند مستوى القلعة ${building.minimumHall}.'
                      : 'اختر أرضًا فارغة من خريطة القلعة للبناء.',
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(label: Text(_buildingRank(building, level))),
                if (!atFinalRank)
                  Chip(
                    label: Text(
                      'التالي: ${_buildingRank(building, level + 1)}',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (atFinalRank)
              const Text('وصلت القلعة إلى رتبة ملك.')
            else ...[
              Text(_stockLabel(building.upgradeCost(level))),
              Text('المدة ${_durationLabel(building.upgradeDuration(level))}'),
            ],
            if (widget.isLeader && upgradeLocked)
              Text('الترقية تتطلب قاعة المدينة بالمستوى ${level + 1}'),
            if (widget.isLeader && level > 0 && !atFinalRank) ...[
              const SizedBox(height: 8),
              FilledButton(
                style: _cityGoldButton,
                onPressed: _busy || !city.canUpgrade(building)
                    ? null
                    : onUpgrade ?? () => _upgrade(building, level),
                child: Text('ترقية إلى ${_buildingRank(building, level + 1)}'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _buildingRank(CityBuilding building, int level) =>
      building == CityBuilding.hall
      ? CastleRank.label(level)
      : 'المستوى $level';

  Widget _buildUnit(TribeCity city, ArmyUnit unit) {
    final locked = city.level(unit.building) < unit.requiredLevel;
    final maximum = city.maxTraining(unit);
    return Card(
      child: ListTile(
        title: Text('${unit.label} · ${city.unitCount(unit)}'),
        subtitle: Text(
          locked
              ? '${unit.role}\nيتطلب ${unit.building.label} بالمستوى ${unit.requiredLevel}'
              : '${unit.role}\nالمتاح للتدريب $maximum · تكلفة ١٠ وحدات\n'
                    '${_stockLabel(unit.cost)}',
        ),
        trailing: widget.isLeader
            ? OutlinedButton(
                onPressed: _busy || maximum == 0
                    ? null
                    : () => _chooseTraining(unit, maximum),
                child: const Text('تدريب'),
              )
            : null,
      ),
    );
  }

  Future<void> _chooseTraining(ArmyUnit unit, int maximum) async {
    final quantity = await showDialog<int>(
      context: context,
      builder: (_) => _TrainingDialog(unit: unit, maximum: maximum),
    );
    if (mounted && quantity != null) {
      await _perform(() => _service.train(widget.tribeId, unit, quantity));
    }
  }

  Future<void> _confirm(
    String title,
    CityStock cost,
    Future<void> Function() action, {
    required Duration duration,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Text(
            '${_stockLabel(cost)}\nالمدة ${_durationLabel(duration)}',
          ),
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
      '${stock.food} قمح · ${stock.wood} خشب · ${stock.stone} حجر';
}

final _cityGoldButton = FilledButton.styleFrom(
  backgroundColor: const Color(0xFFFFD28A),
  foregroundColor: const Color(0xFF392719),
);

String _durationLabel(Duration duration) {
  final seconds = (duration.inMilliseconds / 1000).ceil();
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return minutes == 0
      ? '$rest ثانية'
      : '$minutes د ${rest.toString().padLeft(2, '0')} ث';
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

class _TrainingDialog extends StatefulWidget {
  const _TrainingDialog({required this.unit, required this.maximum});

  final ArmyUnit unit;
  final int maximum;

  @override
  State<_TrainingDialog> createState() => _TrainingDialogState();
}

class _TrainingDialogState extends State<_TrainingDialog> {
  late final _amount = TextEditingController(
    text: (widget.maximum < 2000 ? widget.maximum : 2000).toString(),
  );

  int? get _quantity {
    final text = _amount.text.trim().replaceAllMapped(
      RegExp('[٠-٩۰-۹]'),
      (match) => ((match[0]!.codeUnitAt(0) - 0x660) % 16).toString(),
    );
    final count = int.tryParse(text);
    return count != null && count > 0 && count <= widget.maximum ? count : null;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quantity = _quantity;
    final cost = quantity == null ? null : widget.unit.trainingCost(quantity);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: const Color(0xFF30231C),
        title: Text('تدريب ${widget.unit.label}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'عدد الوحدات',
                  helperText: 'المتاح ${widget.maximum}',
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (widget.maximum > 1)
                Slider(
                  min: 1,
                  max: widget.maximum.toDouble(),
                  value: (quantity ?? 1).toDouble(),
                  activeColor: const Color(0xFFFFD28A),
                  onChanged: (value) =>
                      setState(() => _amount.text = value.round().toString()),
                ),
              Wrap(
                spacing: 6,
                children: [
                  for (final count in [2000, 10000, 25000])
                    if (count < widget.maximum)
                      OutlinedButton(
                        onPressed: () =>
                            setState(() => _amount.text = count.toString()),
                        child: Text('$count'),
                      ),
                  TextButton(
                    onPressed: () => setState(
                      () => _amount.text = widget.maximum.toString(),
                    ),
                    child: const Text('أقصى عدد'),
                  ),
                ],
              ),
              if (cost != null)
                Text('قمح ${cost.food} · خشب ${cost.wood} · حجر ${cost.stone}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: _cityGoldButton,
            onPressed: quantity == null
                ? null
                : () => Navigator.pop(context, quantity),
            child: Text(quantity == null ? 'بدء التدريب' : 'درّب $quantity'),
          ),
        ],
      ),
    );
  }
}

class _HarvestButton extends StatefulWidget {
  const _HarvestButton({
    required this.city,
    required this.enabled,
    required this.onPressed,
    this.compact = false,
  });

  final TribeCity city;
  final bool enabled;
  final VoidCallback onPressed;
  final bool compact;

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
            : widget.compact
            ? 'حصاد'
            : 'جمع الغذاء والخشب والحجر',
      ),
    );
  }
}
