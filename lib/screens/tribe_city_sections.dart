// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import '../services/tribe_world_service.dart';
import '../widgets/castle_store_pack.dart';
import '../widgets/king_caravans_launch_stub.dart'
    if (dart.library.js_interop) '../widgets/king_caravans_launch_web.dart';
import 'castle_skins_screen.dart';
import 'castle_bag_screen.dart';
import 'castle_market_packs_screen.dart';

enum CitySection {
  market('المتجر', Icons.storefront_outlined),
  missions('المهام', Icons.task_alt),
  tribe('القبيلة', Icons.groups_outlined),
  rankings('الترتيب', Icons.emoji_events_outlined),
  events('الفعاليات', Icons.event_outlined),
  inventory('الحقيبة', Icons.inventory_2_outlined);

  const CitySection(this.label, this.icon);

  final String label;
  final IconData icon;
}

class TribeCitySectionScreen extends StatefulWidget {
  const TribeCitySectionScreen({
    super.key,
    required this.tribeId,
    required this.isLeader,
    required this.section,
    required this.onOpenWorld,
    this.secondary = false,
  });

  final String tribeId;
  final bool isLeader;
  final CitySection section;
  final VoidCallback onOpenWorld;
  final bool secondary;

  @override
  State<TribeCitySectionScreen> createState() => _TribeCitySectionScreenState();
}

class _TribeCitySectionScreenState extends State<TribeCitySectionScreen> {
  late final _cityService = TribeCityService(secondary: widget.secondary);
  final _worldService = const TribeWorldService();
  late final _city = _cityService.watch(widget.tribeId);
  late final _castles = _worldService.castles();
  late final _attacks = _worldService.worldAttacks();
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.section == CitySection.rankings) unawaited(_syncOwnRank());
    if (widget.section == CitySection.events) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _syncOwnRank() async {
    try {
      await _worldService.syncRanking(widget.tribeId);
    } catch (_) {
      // Cached and already-published rankings remain available.
    }
  }

  Future<void> _trade(CityTrade offer) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _cityService.trade(widget.tribeId, offer);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تم التبادل · ${offer.label}')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر التبادل. تحقق من الموارد وسعة المخزون.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.section == CitySection.inventory) {
      return CastleBagScreen(tribeId: widget.tribeId, secondary: widget.secondary);
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.section.label),
          actions: [
            if (widget.section == CitySection.events ||
                widget.section == CitySection.rankings)
              IconButton(
                tooltip: 'خريطة العالم',
                onPressed: widget.onOpenWorld,
                icon: const Icon(Icons.public_outlined),
              ),
          ],
        ),
        body: switch (widget.section) {
          CitySection.market || CitySection.missions => StreamBuilder<TribeCity?>(
            stream: _city,
            builder: (context, snapshot) {
              if (snapshot.hasError) return _message('تعذر تحميل المدينة.');
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final city = snapshot.data;
              if (city == null) return _message('أسّس المدينة أولًا.');
              return widget.section == CitySection.market ? _market(city) : _missions(city);
            },
          ),
          CitySection.inventory => const SizedBox.shrink(),
          CitySection.rankings => _worldData(_rankings),
          CitySection.events => Column(
            children: [
              if (kIsWeb)
                ListTile(
                  leading: const Icon(Icons.fort_outlined),
                  title: const Text('قوافل المملكة'),
                  subtitle: const Text('تجربة محلية للعب بالملك'),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: openKingCaravans,
                ),
              Expanded(child: _worldData(_events)),
            ],
          ),
          // The city opens the existing tribe page directly.
          CitySection.tribe => const SizedBox.shrink(),
        },
      ),
    );
  }

  Widget _worldData(Widget Function(List<WorldCastle>) content) =>
      StreamBuilder<List<WorldCastle>>(
        stream: _castles,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _message('تعذر تحميل بيانات العالم.');
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return content(snapshot.data!);
        },
      );

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );

  Widget _market(TribeCity city) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Card(
        child: ListTile(
          leading: const Icon(Icons.auto_awesome_outlined),
          title: const Text('زينات القلاع'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) =>
                  const CastleSkinsScreen(mode: CastleSkinsMode.store),
            ),
          ),
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.inventory_2_outlined),
          title: const Text('باقات سوق القلعة'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => CastleMarketPacksScreen.market(
              tribeId: widget.tribeId,
              secondary: widget.secondary,
              canBuy: widget.isLeader,
            ),
          )),
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.shopping_bag_outlined),
          title: const Text('متجر الأغراض'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => CastleBagScreen(
              tribeId: widget.tribeId,
              secondary: widget.secondary,
              initialShop: true,
            ),
          )),
        ),
      ),
      const CastleStorePack(),
      const SizedBox(height: 12),
      Text(
        'المخزون · ${city.stock.food} غذاء · ${city.stock.wood} خشب · ${city.stock.stone} حجر',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 8),
      for (final offer in CityTrade.values)
        Card(
          child: ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: Text(offer.label),
            subtitle: Text(offer.description),
            trailing: widget.isLeader
                ? FilledButton.tonal(
                    onPressed: !_busy && city.canTrade(offer)
                        ? () => _trade(offer)
                        : null,
                    child: const Text('تبادل'),
                  )
                : null,
          ),
        ),
    ],
  );

  Widget _missions(TribeCity city) {
    final goals = [
      (
        label: 'رقِّ قاعة المدينة إلى المستوى ٢',
        current: city.level(CityBuilding.hall),
        target: 2,
      ),
      (
        label: 'رقِّ الثكنة إلى المستوى ٣',
        current: city.level(CityBuilding.barracks),
        target: 3,
      ),
      (
        label: 'رقِّ المخزون إلى المستوى ٣',
        current: city.level(CityBuilding.warehouse),
        target: 3,
      ),
      (label: 'درّب ١٠٠ وحدة', current: city.totalUnits, target: 100),
      (label: 'كوّن جيشًا من ٥٠٠ وحدة', current: city.totalUnits, target: 500),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final goal in goals)
          Card(
            child: ListTile(
              leading: Icon(
                goal.current >= goal.target
                    ? Icons.check_circle_outline
                    : Icons.flag_outlined,
              ),
              title: Text(goal.label),
              subtitle: Text(
                goal.current >= goal.target
                    ? 'مكتملة'
                    : '${goal.current} من ${goal.target}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _rankings(List<WorldCastle> castles) {
    final ranked = castles.where((city) => city.hallLevel != null).toList()
      ..sort((a, b) {
        final levelComparison = b.hallLevel!.compareTo(a.hallLevel!);
        return levelComparison != 0 ? levelComparison : a.id.compareTo(b.id);
      });
    if (ranked.isEmpty) {
      return _message(
        'يظهر ترتيب المدن المسجلة في خريطة العالم بعد نشر مستوى القاعة.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('ترتيب المدن حسب مستوى قاعة المدينة'),
        ),
        for (var i = 0; i < ranked.length; i++)
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(ranked[i].name),
              subtitle: Text(CastleRank.label(ranked[i].hallLevel!)),
              trailing: ranked[i].id == widget.tribeId
                  ? const Text('مدينتك')
                  : null,
            ),
          ),
      ],
    );
  }

  Widget _events(
    List<WorldCastle> castles,
  ) => StreamBuilder<Map<String, TribeMarch>>(
    stream: _attacks,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _message('تعذر تحميل فعاليات العالم.');
      if (!snapshot.hasData)
        return const Center(child: CircularProgressIndicator());
      final now = DateTime.now();
      final names = {for (final castle in castles) castle.id: castle.name};
      final active =
          snapshot.data!.entries
              .where(
                (entry) =>
                    entry.value.elapsed(now) <
                    entry.value.travelSeconds + TribeMarch.impactSeconds,
              )
              .toList()
            ..sort((a, b) => b.value.sentAt.compareTo(a.value.sentAt));
      if (active.isEmpty)
        return _message('لا توجد حملات أو حصارات جارية الآن.');
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final entry in active)
            Card(
              child: ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: Text(
                  '${names[entry.key] ?? 'جيش قبيلة'} ← ${names[entry.value.target] ?? 'القلعة المستهدفة'}',
                ),
                subtitle: Text(
                  entry.value.progressAt(now) >= 1
                      ? 'وصل الجيش إلى القلعة'
                      : '${entry.value.totalUnits} وحدة · الوصول خلال ${entry.value.travelSeconds - entry.value.elapsed(now)} ثانية',
                ),
              ),
            ),
        ],
      );
    },
  );
}
