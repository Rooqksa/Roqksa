// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/alliance_challenge_service.dart';
import '../services/tribe_city_service.dart';
import '../services/tribe_world_service.dart';
import '../widgets/tribe_map_viewport.dart';
import '../widgets/tribe_march_formation.dart';
import '../widgets/tribe_march_path.dart';
import '../widgets/tribe_world_terrain.dart';
import 'alliance_challenge_screen.dart';
import 'tribe_city_sections.dart';
import 'tribe_screen.dart';

class TribeWorldScreen extends StatefulWidget {
  const TribeWorldScreen({
    super.key,
    required this.tribeId,
    required this.tribeName,
    required this.castle,
    required this.canCommand,
  });

  final String tribeId;
  final String tribeName;
  final int castle;
  final bool canCommand;

  @override
  State<TribeWorldScreen> createState() => _TribeWorldScreenState();
}

class _TribeWorldScreenState extends State<TribeWorldScreen> {
  final _service = const TribeWorldService();
  Timer? _allianceTimer;
  bool _alliancesVisible = false;
  bool _loadingAllianceVisibility = false;
  late final _city = const TribeCityService().watch(widget.tribeId);
  late final _castles = _service.castles();
  late final _home = _service.castle(widget.tribeId);
  late final Stream<TribeMarch?>? _march = widget.canCommand
      ? _service.march(widget.tribeId)
      : null;
  final _transform = TransformationController();
  final _clock = ValueNotifier(DateTime.now());
  late final Timer _ticker;
  late final _attacks = _service.worldAttacks();
  var _terrain = const TribeWorldTerrain(1260);
  int _siteCount = -1;
  List<Offset> _sites = const [];
  final _paths = <(Offset, Offset), TribeMarchPath?>{};
  double get _sceneSize => _terrain.size;

  TribeMarchPath? _route(String origin, String target) {
    final from = _locations[origin];
    final to = _locations[target];
    if (from == null || to == null) return null;
    return _paths.putIfAbsent((from, to), () => _terrain.marchPath(from, to));
  }

  bool _hasRoute(WorldCastle target) {
    if (_route(widget.tribeId, target.id) != null) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ما فيه طريق بري أو معبر لهذه القلعة.')),
    );
    return false;
  }

  Map<String, Offset> _locations = {};
  Size? _viewport;
  Matrix4? _overview;
  bool _atOverview = true;
  String? _selectedId;

  void _focus(Offset point, {double scale = 1}) {
    final viewport = _viewport;
    if (viewport == null) return;
    _transform.value = tribeMapTransform(
      worldPoint: point,
      screenPoint: viewport.center(Offset.zero),
      scale: scale,
    );
  }

  void _showWorldOverview() {
    final overview = _overview;
    if (overview == null) return;
    _atOverview = true;
    _transform.value = overview.clone();
  }

  void _focusHome() {
    _atOverview = false;
    if (_selectedId != null) setState(() => _selectedId = null);
    _focus(
      _locations[widget.tribeId] ?? Offset(_sceneSize / 2, _sceneSize / 2),
    );
  }

  void _select(WorldCastle castle, {bool focus = false}) {
    setState(() => _selectedId = castle.id);
    final target = _locations[castle.id];
    if (focus && target != null) {
      _atOverview = false;
      _focus(target);
    }
  }

  bool _working = false;

  Future<void> _loadAllianceVisibility() async {
    if (_loadingAllianceVisibility) return;
    _loadingAllianceVisibility = true;
    try {
      final data = await const AllianceChallengeService().call('visibility');
      final visible = data['enabled'] == true;
      if (mounted && visible != _alliancesVisible) {
        setState(() => _alliancesVisible = visible);
      }
    } catch (_) {
      if (mounted && _alliancesVisible) {
        setState(() => _alliancesVisible = false);
      }
    } finally {
      _loadingAllianceVisibility = false;
    }
  }

  void _openAlliance([WorldCastle? target]) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AllianceChallengeScreen(
          targetId: target?.id,
          targetName: target?.name,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadAllianceVisibility();
    _allianceTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadAllianceVisibility(),
    );
    _ticker = Timer.periodic(
      const Duration(milliseconds: 150),
      (_) => _clock.value = DateTime.now(),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    _allianceTimer?.cancel();
    _clock.dispose();
    _transform.dispose();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : 'تعذر تنفيذ العملية. تحقّق من الاتصال ومهلة الحملة.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _scout(WorldCastle target) async {
    if (!_hasRoute(target)) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('استطلاع قلعة ${target.name}؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إرسال الكشّاف'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    await _perform(
      () => _service.dispatch(widget.tribeId, target.id, MarchMode.scout),
    );
  }

  Future<void> _attack(WorldCastle target) async {
    if (!_hasRoute(target)) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('مهاجمة قلعة ${target.name}؟'),
          content: const Text(
            'ينطلق جيشك المدرّب إلى القلعة. تكلفة الإرسال ١٥ غذاء.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إرسال الجيش'),
            ),
          ],
        ),
      ),
    );
    if (mounted && accepted == true) {
      await _perform(() async {
        await _service.dispatch(widget.tribeId, target.id, MarchMode.attack);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: StreamBuilder<WorldCastle?>(
        stream: _home,
        builder: (context, home) => StreamBuilder<List<WorldCastle>>(
          stream: _castles,
          builder: (context, world) {
            if (home.hasError || world.hasError) {
              return const Center(child: Text('تعذر تحميل قلاع القبائل.'));
            }
            if (home.connectionState == ConnectionState.waiting ||
                !world.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final participants = {
              for (final castle in world.data!) castle.id: castle,
              if (home.data case final WorldCastle castle) castle.id: castle,
            };
            final castles = participants.values.toList()
              ..sort((a, b) => a.id.compareTo(b.id));
            if (home.data == null &&
                !participants.containsKey(widget.tribeId)) {
              castles.add(
                WorldCastle(
                  id: widget.tribeId,
                  name: widget.tribeName,
                  style: widget.castle,
                ),
              );
            }
            final selected = castles
                .where((entry) => entry.id == _selectedId)
                .firstOrNull;
            return StreamBuilder<TribeMarch?>(
              stream: _march,
              builder: (context, march) => Column(
                children: [
                  if (widget.canCommand && home.data?.name != widget.tribeName)
                    ListTile(
                      title: Text(
                        home.data == null
                            ? 'أظهر قلعتك على خريطة العالم'
                            : 'حدّث اسم قلعتك على الخريطة',
                      ),
                      subtitle: const Text(
                        'تستطيع القلاع المشاركة استطلاع قلعتك ومهاجمتها.',
                      ),
                      trailing: FilledButton(
                        onPressed: _working
                            ? null
                            : () => _perform(
                                () => _service.register(
                                  widget.tribeId,
                                  widget.tribeName,
                                  widget.castle,
                                ),
                              ),
                        child: Text(home.data == null ? 'انضمام' : 'تحديث'),
                      ),
                    ),
                  if (march.hasError)
                    const ListTile(title: Text('تعذر تحميل الحملة الحالية.')),
                  Expanded(
                    child: StreamBuilder<Map<String, TribeMarch>>(
                      stream: _attacks,
                      builder: (context, attacks) => Stack(
                        fit: StackFit.expand,
                        children: [
                          _map(castles, march.data, attacks.data ?? const {}),
                          if (attacks.hasError)
                            const Positioned(
                              bottom: 8,
                              left: 8,
                              child: IgnorePointer(
                                child: Chip(
                                  padding: EdgeInsets.zero,
                                  label: Text('تعذر تحميل الهجمات المشتركة'),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (selected != null)
                    ValueListenableBuilder(
                      valueListenable: _clock,
                      builder: (_, now, child) => _actions(
                        selected,
                        march: march.data,
                        canUse:
                            home.data != null &&
                            !march.hasError &&
                            march.connectionState != ConnectionState.waiting,
                        now: now,
                      ),
                    ),
                  if (march.data case final TribeMarch mission)
                    _missionBar(mission, castles),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _selector(List<WorldCastle> castles, {required VoidCallback onPick}) =>
      SizedBox(
        height: 56,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: castles.length,
          separatorBuilder: (_, index) => const SizedBox(width: 8),
          itemBuilder: (_, index) {
            final entry = castles[index];
            return ChoiceChip(
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(entry.name, overflow: TextOverflow.ellipsis),
              ),
              selected: entry.id == _selectedId,
              onSelected: (_) {
                onPick();
                _select(entry, focus: true);
              },
            );
          },
        ),
      );

  Widget _actions(
    WorldCastle castle, {
    required TribeMarch? march,
    required bool canUse,
    required DateTime now,
  }) {
    final eligible =
        !_working &&
        canUse &&
        widget.canCommand &&
        castle.id != widget.tribeId &&
        (march?.canReplace(now) ?? true);
    final home = castle.id == widget.tribeId;
    return Material(
      color: const Color(0xFF073322),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        side: BorderSide(color: Color(0xFFC89D4D)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                dense: true,
                title: Text(
                  home ? 'قلعتك · ${castle.name}' : 'قلعة ${castle.name}',
                  style: _royalText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: 'إغلاق تفاصيل القلعة',
                  onPressed: () => setState(() => _selectedId = null),
                  icon: const Icon(Icons.close, color: Color(0xFFFFE9B3)),
                ),
              ),
              if (!home)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TribeScreen(id: castle.id),
                        ),
                      ),
                      icon: const Icon(Icons.castle_outlined),
                      label: const Text('زيارة القبيلة'),
                    ),
                    if (_alliancesVisible && widget.canCommand)
                      OutlinedButton.icon(
                        onPressed: () => _openAlliance(castle),
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('تحدي الحلفاء'),
                      ),
                    if (widget.canCommand) ...[
                      OutlinedButton.icon(
                        onPressed: eligible ? () => _scout(castle) : null,
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('استطلاع'),
                      ),
                      FilledButton.icon(
                        onPressed: eligible ? () => _attack(castle) : null,
                        icon: const Icon(Icons.shield_outlined),
                        label: const Text('هجوم'),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _missionBar(TribeMarch mission, List<WorldCastle> castles) =>
      ValueListenableBuilder(
        valueListenable: _clock,
        builder: (context, now, _) {
          final left = mission.travelSeconds - mission.elapsed(now);
          final report = mission.report;
          final canCollect =
              !_working &&
              left <= 0 &&
              !mission.resolved &&
              (mission.isAttack || mission.elapsed(now) < 600);
          final String status;
          if (mission.resolved) {
            status = mission.isAttack
                ? (mission.victory == true
                      ? 'انتصار جيشك'
                      : 'صدّ المدافعون الهجوم')
                : 'تقرير الاستطلاع جاهز';
          } else if (left > 0) {
            status = 'الوصول خلال $left ثانية';
          } else {
            status = mission.isAttack
                ? 'وصل جيشك إلى القلعة'
                : mission.elapsed(now) < 600
                ? 'وصل الكشّاف'
                : 'انتهت مهلة تقرير الاستطلاع';
          }
          final name =
              castles.where((c) => c.id == mission.target).firstOrNull?.name ??
              'القلعة المستهدفة';
          return SafeArea(
            top: false,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: ListTile(
                title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(status),
                trailing: report != null || mission.resolved
                    ? TextButton(
                        onPressed: () => _showReport(mission),
                        child: const Text('التقرير'),
                      )
                    : FilledButton.tonal(
                        onPressed: canCollect
                            ? () => _perform(
                                () => _service.collect(widget.tribeId, mission),
                              )
                            : null,
                        child: const Text('عرض النتيجة'),
                      ),
              ),
            ),
          );
        },
      );

  void _showReport(TribeMarch mission) {
    final report = mission.report;
    final stock = report?['stock'] as Map?;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  mission.isAttack ? 'نتيجة الهجوم' : 'تقرير الاستطلاع',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/tribes/world-${mission.isAttack ? 'attack' : 'scout'}.webp',
                    height: 190,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),
                if (stock != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(label: Text('الجيش ${report!['units']}')),
                      Chip(label: Text('الغذاء ${stock['food']}')),
                      Chip(label: Text('الخشب ${stock['wood']}')),
                      Chip(label: Text('الحجر ${stock['stone']}')),
                    ],
                  )
                else
                  Text(
                    mission.victory == true
                        ? 'انتصر جيشك.'
                        : 'صدّ المدافعون الهجوم.',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _map(
    List<WorldCastle> castles,
    TribeMarch? march,
    Map<String, TribeMarch> attacks,
  ) => LayoutBuilder(
    builder: (context, bounds) {
      final viewport = Size(bounds.maxWidth, bounds.maxHeight);
      if (viewport.isEmpty) return const SizedBox.shrink();
      final previousHome = _locations[widget.tribeId];
      final previousSceneSize = _sceneSize;
      if (_siteCount != castles.length) {
        _siteCount = castles.length;
        _terrain = TribeWorldTerrain(
          math.max(1260.0, math.sqrt(_siteCount) * 550),
        );
        _sites = _terrain.castleSites(_siteCount);
        _paths.clear();
      }
      _locations = {
        for (var i = 0; i < castles.length; i++) castles[i].id: _sites[i],
      };
      final previousViewport = _viewport;
      final origin = _locations[widget.tribeId];
      final nearby = [...castles]
        ..sort((a, b) {
          final center = origin ?? Offset.zero;
          final distanceA = (_locations[a.id]! - center).distanceSquared;
          final distanceB = (_locations[b.id]! - center).distanceSquared;
          final distance = distanceA.compareTo(distanceB);
          return distance != 0 ? distance : a.id.compareTo(b.id);
        });
      final topOverlay = MediaQuery.paddingOf(context).top + 118;
      _overview = tribeMapOverview(
        viewport: viewport,
        sceneSize: _sceneSize,
        topOverlay: topOverlay,
      );
      final minimumScale = _overview!.getMaxScaleOnAxis();
      if (previousViewport != viewport ||
          previousHome != origin ||
          previousSceneSize != _sceneSize) {
        _viewport = viewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _viewport != viewport) {
            return;
          }
          if (previousViewport == null || _atOverview) {
            _showWorldOverview();
            return;
          }
          final point = _transform.toScene(
            previousViewport.center(Offset.zero),
          );
          _focus(
            point + (origin ?? Offset.zero) - (previousHome ?? Offset.zero),
            scale: _transform.value.getMaxScaleOnAxis(),
          );
        });
      }
      final routes = {...attacks, if (march != null) widget.tribeId: march};
      final paths = {
        for (final route in routes.entries)
          if (_route(route.key, route.value.target) case final path?)
            route.key: path,
      };

      return Stack(
        fit: StackFit.expand,
        children: [
          _WorldTerrain(transform: _transform, terrain: _terrain),
          TribeMapViewport(
            transform: _transform,
            sceneSize: _sceneSize,
            minScale: minimumScale,
            onInteraction: () => _atOverview = false,
            child: SizedBox.square(
              dimension: _sceneSize,
              child: Stack(
                children: [
                  for (final castle in castles)
                    _marker(castle, _locations[castle.id]!),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ValueListenableBuilder(
                        valueListenable: _clock,
                        builder: (_, now, child) => Stack(
                          children: [
                            for (final route in routes.entries)
                              if (paths.containsKey(route.key) &&
                                  route.value.elapsed(now) <
                                      route.value.travelSeconds +
                                          TribeMarch.impactSeconds)
                                Positioned.fill(
                                  key: ValueKey(route.key),
                                  child: _MarchOverlay(
                                    route: paths[route.key]!,
                                    terrain: _terrain,
                                    march: route.value,
                                    now: now,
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
          ),
          Positioned(
            top: 0,
            left: 10,
            right: 10,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Row(
                    children: [
                      _mapButton(
                        'رجوع',
                        Icons.arrow_forward,
                        () => Navigator.maybePop(context),
                      ),
                      Expanded(
                        child: Center(
                          child: DecoratedBox(
                            decoration: _royalPanel,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 9,
                              ),
                              child: Text('خريطة العالم', style: _royalText),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_alliancesVisible)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: OutlinedButton.icon(
                        onPressed: _openAlliance,
                        icon: const Icon(
                          Icons.flag_outlined,
                          color: Color(0xFFFFE9B3),
                        ),
                        label: const Text('تحدي الحلفاء', style: _royalText),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFF073322),
                          side: const BorderSide(color: Color(0xFFC89D4D)),
                        ),
                      ),
                    ),
                  StreamBuilder<TribeCity?>(
                    stream: _city,
                    builder: (context, snapshot) =>
                        _resources(snapshot.data?.stock),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: MediaQuery.paddingOf(context).left + 10,
            top: MediaQuery.paddingOf(context).top + 122,
            bottom: 12,
            width: 78,
            child: Align(
              alignment: Alignment.topLeft,
              child: SingleChildScrollView(
                child: Material(
                  color: const Color(0xFF073322),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFC89D4D)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _shortcut(CitySection.market, 'market'),
                      _shortcut(CitySection.missions, 'missions'),
                      _shortcut(CitySection.events, 'events'),
                      _shortcut(CitySection.inventory, 'inventory'),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: MediaQuery.paddingOf(context).right + 10,
            bottom: 10 + MediaQuery.paddingOf(context).bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _mapButton('تكبير', Icons.add, () => _zoom(1.25)),
                _mapButton('تصغير', Icons.remove, () => _zoom(0.8)),
                _mapButton(
                  'الخريطة كاملة',
                  Icons.fit_screen_outlined,
                  _showWorldOverview,
                ),
                if (nearby.length > 1)
                  _mapButton('قلاع القبائل', Icons.castle_outlined, () {
                    showModalBottomSheet<void>(
                      context: context,
                      builder: (context) => SafeArea(
                        child: _selector(
                          nearby,
                          onPick: () => Navigator.pop(context),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
          Positioned(
            bottom: 10 + MediaQuery.paddingOf(context).bottom,
            left: 0,
            right: 0,
            child: Center(
              child: DecoratedBox(
                decoration: _royalPanel,
                child: IconButton(
                  tooltip: 'العودة لقلعتي',
                  onPressed: _focusHome,
                  icon: Image.asset(
                    'assets/tribes/world-castle-${widget.castle}.webp',
                    width: 30,
                    height: 30,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  static final _royalPanel = BoxDecoration(
    color: const Color(0xFF073322),
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0xFFC89D4D)),
  );

  static const _royalText = TextStyle(
    color: Color(0xFFFFE9B3),
    fontWeight: FontWeight.w700,
  );

  Widget _art(String name, {required double size}) => Image.asset(
    'assets/tribes/world-hud-$name.webp',
    width: size,
    height: size,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );

  Widget _resources(CityStock? stock) => DecoratedBox(
    decoration: _royalPanel,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: Row(
        children: [
          _resource('قمح', 'wheat', stock?.food),
          _resource('خشب', 'wood', stock?.wood),
          _resource('حجر', 'stone', stock?.stone),
        ],
      ),
    ),
  );

  Widget _resource(String label, String art, int? amount) => Expanded(
    child: Row(
      children: [
        _art(art, size: 37),
        Expanded(
          child: Column(
            children: [
              Text(label, style: _royalText, maxLines: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(amount?.toString() ?? '—', style: _royalText),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _shortcut(CitySection section, String art) => InkWell(
    onTap: () => Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (sectionContext) => TribeCitySectionScreen(
          tribeId: widget.tribeId,
          isLeader: widget.canCommand,
          section: section,
          onOpenWorld: () => Navigator.pop(sectionContext),
        ),
      ),
    ),
    child: SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
        child: Column(
          children: [
            _art(art, size: 49),
            Text(section.label, style: _royalText, maxLines: 1),
          ],
        ),
      ),
    ),
  );

  Widget _mapButton(String label, IconData icon, VoidCallback onPressed) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: DecoratedBox(
          decoration: _royalPanel,
          child: IconButton(
            tooltip: label,
            icon: Icon(icon, color: _royalText.color),
            onPressed: onPressed,
          ),
        ),
      );

  void _zoom(double factor) {
    final viewport = _viewport;
    if (viewport == null) return;
    final point = _transform.toScene(viewport.center(Offset.zero));
    final scale = _transform.value.getMaxScaleOnAxis() * factor;
    if (scale <= (_overview?.getMaxScaleOnAxis() ?? tribeMapMinScale)) {
      _showWorldOverview();
      return;
    }
    _atOverview = false;
    _focus(point, scale: math.min(scale, tribeMapMaxScale));
  }

  Widget _marker(WorldCastle castle, Offset at) {
    final home = castle.id == widget.tribeId;
    final active = castle.id == _selectedId;
    final accent = home ? const Color(0xFF88E5BC) : const Color(0xFFFFD98D);
    final marker = Semantics(
      button: true,
      selected: active,
      label: home ? 'قلعتك، ${castle.name}' : castle.name,
      child: GestureDetector(
        onTap: () => _select(castle),
        behavior: HitTestBehavior.opaque,
        child: Column(
          children: [
            SizedBox(
              width: 104,
              height: 87,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: 85,
                    height: 21,
                    decoration: const BoxDecoration(
                      gradient: RadialGradient(
                        colors: [Color(0xA623170D), Color(0x0023170D)],
                      ),
                    ),
                  ),
                  if (home || active)
                    Container(
                      width: 79,
                      height: 28,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(color: accent, width: 2),
                        color: accent.withOpacity(.22),
                      ),
                    ),
                  Image.asset(
                    'assets/tribes/world-castle-${castle.style}.webp',
                    width: 103,
                    height: 86,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (_, error, stack) =>
                        Icon(Icons.castle, color: accent, size: 64),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xED18241A),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: accent.withOpacity(home || active ? 1 : .55),
                ),
              ),
              child: Text(
                castle.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Positioned(
      left: at.dx - 53,
      top: at.dy - 86,
      width: 106,
      child: marker,
    );
  }
}

class _WorldTerrain extends StatefulWidget {
  const _WorldTerrain({required this.transform, required this.terrain});

  final TransformationController transform;
  final TribeWorldTerrain terrain;

  @override
  State<_WorldTerrain> createState() => _WorldTerrainState();
}

class _WorldTerrainState extends State<_WorldTerrain> {
  static const _map = AssetImage('assets/tribes/world-terrain.webp');
  static const _steppe = AssetImage('assets/tribes/world-steppe.webp');

  final _streams = <AssetImage, ImageStream>{};
  final _images = <AssetImage, ImageInfo>{};
  late final _listeners = {
    for (final asset in [_map, _steppe])
      asset: ImageStreamListener((image, _) => _onImage(asset, image)),
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final configuration = createLocalImageConfiguration(context);
    for (final entry in _listeners.entries) {
      final stream = entry.key.resolve(configuration);
      final previous = _streams[entry.key];
      if (previous?.key == stream.key) continue;
      previous?.removeListener(entry.value);
      _streams[entry.key] = stream..addListener(entry.value);
    }
  }

  void _onImage(AssetImage asset, ImageInfo image) {
    setState(() {
      final previous = _images[asset];
      _images[asset] = image;
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
    });
  }

  @override
  void dispose() {
    for (final entry in _listeners.entries) {
      _streams[entry.key]?.removeListener(entry.value);
      _images[entry.key]?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ColoredBox(
      color: const Color(0xFF243F42),
      child: CustomPaint(
        painter: _TerrainPainter(
          widget.transform,
          widget.terrain,
          _images[_map]?.image,
          _images[_steppe]?.image,
        ),
      ),
    ),
  );
}

class _TerrainPainter extends CustomPainter {
  _TerrainPainter(this.transform, this.terrain, this.image, this.steppe)
    : _relief = _buildRelief(terrain),
      _edgeMasks = _buildEdgeMasks(terrain.size),
      super(repaint: transform);

  final TransformationController transform;
  final TribeWorldTerrain terrain;
  final ui.Image? image;
  final ui.Image? steppe;
  final List<({Rect ridge, Paint light, Paint shadow})> _relief;
  final List<({Rect edge, Paint mask})> _edgeMasks;
  late final Paint? _backdrop = _buildBackdrop();

  Paint? _buildBackdrop() {
    final texture = steppe ?? image;
    if (texture == null) return null;
    // Only the unmarked steppe texture is mirrored to join repeating edges.
    final tileMode = steppe == null ? TileMode.repeated : TileMode.mirror;
    final tileSize = terrain.size * .8;
    return Paint()
      ..shader = ui.ImageShader(
        texture,
        tileMode,
        tileMode,
        Matrix4.diagonal3Values(
          tileSize / texture.width,
          tileSize / texture.height,
          1,
        ).storage,
      )
      ..filterQuality = FilterQuality.low;
  }

  static const _blendWidth = .065;

  static List<({Rect edge, Paint mask})> _buildEdgeMasks(double size) {
    final fade = size * _blendWidth;
    return [
      for (final (edge, from, to) in [
        (
          Rect.fromLTWH(0, 0, fade, size),
          Alignment.centerLeft,
          Alignment.centerRight,
        ),
        (
          Rect.fromLTWH(size - fade, 0, fade, size),
          Alignment.centerRight,
          Alignment.centerLeft,
        ),
        (
          Rect.fromLTWH(0, 0, size, fade),
          Alignment.topCenter,
          Alignment.bottomCenter,
        ),
        (
          Rect.fromLTWH(0, size - fade, size, fade),
          Alignment.bottomCenter,
          Alignment.topCenter,
        ),
      ])
        (
          edge: edge,
          mask: Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = LinearGradient(
              begin: from,
              end: to,
              colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
            ).createShader(edge),
        ),
    ];
  }

  static List<({Rect ridge, Paint light, Paint shadow})> _buildRelief(
    TribeWorldTerrain terrain,
  ) => [
    for (final ridge in terrain.ridges)
      (
        ridge: ridge,
        light: Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.28, -.42),
            colors: [Color(0x25FCDB9B), Color(0x00FCDB9B)],
          ).createShader(ridge),
        shadow: Paint()
          ..shader = const RadialGradient(
            center: Alignment(.3, .38),
            colors: [Color(0x47271B33), Color(0x00271B33)],
          ).createShader(ridge),
      ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final backdrop = _backdrop;
    if (backdrop == null) return;
    final viewport = Offset.zero & size;
    final matrix = transform.value;
    final visible = MatrixUtils.transformRect(
      Matrix4.inverted(matrix),
      viewport,
    );
    final ground = Rect.fromLTWH(0, 0, terrain.size, terrain.size);
    final interior = ground.deflate(terrain.size * _blendWidth);
    final texture = image;
    final needsBackdrop =
        texture == null ||
        !interior.contains(visible.topLeft) ||
        !interior.contains(visible.bottomRight);

    canvas.save();
    canvas.clipRect(viewport);
    canvas.transform(matrix.storage);
    if (needsBackdrop) {
      canvas.drawRect(
        visible.inflate(1 / matrix.getMaxScaleOnAxis()),
        backdrop,
      );
    }
    if (texture != null && visible.overlaps(ground)) {
      final visibleGround = ground.intersect(visible);
      canvas.save();
      canvas.clipRect(ground);
      if (needsBackdrop) canvas.saveLayer(visibleGround, Paint());
      canvas.drawImageRect(
        texture,
        Rect.fromLTWH(
          0,
          0,
          texture.width.toDouble(),
          texture.height.toDouble(),
        ),
        ground,
        Paint()..filterQuality = FilterQuality.medium,
      );
      for (final entry in _relief) {
        canvas.drawOval(entry.ridge, entry.shadow);
        canvas.drawOval(entry.ridge, entry.light);
      }
      if (needsBackdrop) {
        for (final entry in _edgeMasks) {
          if (visibleGround.overlaps(entry.edge)) {
            canvas.drawRect(entry.edge, entry.mask);
          }
        }
        canvas.restore();
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TerrainPainter oldDelegate) =>
      transform != oldDelegate.transform ||
      terrain.size != oldDelegate.terrain.size ||
      image != oldDelegate.image ||
      steppe != oldDelegate.steppe;
}

class _MarchOverlay extends StatelessWidget {
  const _MarchOverlay({
    required this.route,
    required this.terrain,
    required this.march,
    required this.now,
  });

  final TribeMarchPath route;
  final TribeWorldTerrain terrain;
  final TribeMarch march;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final to = route.to;
    final ageMs = now.difference(march.sentAt).inMilliseconds;
    final finishMs = march.travelSeconds * 1000;
    if (ageMs >= finishMs) {
      if (!march.isAttack ||
          ageMs >= finishMs + TribeMarch.impactSeconds * 1000)
        return const SizedBox.shrink();
      final size = 24 + 5 * math.sin(ageMs / 170);
      return Stack(
        children: [
          for (final shift in [-16.0, 12.0])
            Positioned(
              left: to.dx + shift - size / 2,
              top: to.dy - size - 19,
              child: Icon(
                Icons.local_fire_department_rounded,
                color: Colors.deepOrangeAccent,
                size: size,
                shadows: const [Shadow(color: Colors.amber, blurRadius: 16)],
              ),
            ),
        ],
      );
    }
    final progress = march.progressAt(now);
    final color = march.isAttack
        ? const Color(0xFFF2C680)
        : const Color(0xFF97D8BD);
    final center = route.pointAt(progress);
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _RoutePainter(route, color)),
        ),
        Positioned.fill(
          child: TribeMarchFormation(
            route: route,
            march: march,
            now: now,
            terrain: terrain,
          ),
        ),
        if (march.isAttack)
          Positioned(
            left: center.dx - 70,
            top: center.dy - 62,
            width: 140,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xE6282119),
                  border: Border.all(color: const Color(0xFFAD8953)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Text(
                    '${MaterialLocalizations.of(context).formatDecimal(march.totalUnits)} وحدة',
                    maxLines: 1,
                    style: const TextStyle(
                      color: Color(0xFFFFE6B3),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.route, this.color);

  final TribeMarchPath route;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (route.distance == 0) return;
    final segments = math.max(1, (route.distance / 11).ceil());
    final outline = Paint()
      ..color = const Color(0xB83E2A18)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final dash = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < segments; i++) {
      final start = route.pointAt(i / segments);
      final end = route.pointAt((i + .60) / segments);
      canvas.drawLine(start, end, outline);
      canvas.drawLine(start, end, dash);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) =>
      route != oldDelegate.route || color != oldDelegate.color;
}
