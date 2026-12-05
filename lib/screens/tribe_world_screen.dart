// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/alliance_challenge_service.dart';
import '../services/tribe_city_service.dart';
import '../services/tribe_world_service.dart';
import '../widgets/tribe_map_viewport.dart';
import '../widgets/tribe_march_camera.dart';
import '../widgets/tribe_march_formation.dart';
import '../widgets/tribe_march_path.dart';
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

class _TribeWorldScreenState extends State<TribeWorldScreen>
    with SingleTickerProviderStateMixin {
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
  late final Ticker _cameraTicker;
  Map<String, TribeMarch> _routes = const {};
  String? _followingOrigin;
  Duration _lastCameraFrame = Duration.zero;
  bool _trackedMovingArmy = false;
  bool _reduceCameraMotion = false;
  double _followAngle = 0;
  double _followDepth = 1;
  double _followBearingOffset = 0;
  double _followTiltOffset = 0;
  double? _manualFollowScale;
  static const _terrainRepeat = 1260.0;
  static const _citySpacing = 340.0;
  late final _attacks = _service.worldAttacks();
  final _slots = <Offset>[Offset.zero];
  int _slotRadius = 0;
  double get _sceneSize => (_slotRadius * 2 + 2) * _citySpacing;

  void _ensureSlots(int count) {
    while (_slots.length < count) {
      final radius = ++_slotRadius;
      final ring =
          [
            for (var y = -radius; y <= radius; y++)
              for (var x = -radius; x <= radius; x++)
                if (x.abs() == radius || y.abs() == radius)
                  Offset(x.toDouble(), y.toDouble()),
          ]..sort((a, b) {
            final distance = a.distanceSquared.compareTo(b.distanceSquared);
            if (distance != 0) return distance;
            final row = a.dy.compareTo(b.dy);
            return row != 0 ? row : a.dx.compareTo(b.dx);
          });
      _slots.addAll(ring);
    }
  }

  Map<String, Offset> _locations = {};
  Size? _viewport;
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

  void _focusHome() {
    _stopFollowing();
    if (_selectedId != null) setState(() => _selectedId = null);
    _focus(
      _locations[widget.tribeId] ?? Offset(_sceneSize / 2, _sceneSize / 2),
    );
  }

  void _follow(String origin) {
    _cameraTicker.stop();
    _lastCameraFrame = Duration.zero;
    _trackedMovingArmy = false;
    _behindArmy();
    _manualFollowScale = null;
    _reduceCameraMotion = MediaQuery.disableAnimationsOf(context);
    setState(() => _followingOrigin = origin);
    _cameraTicker.start();
  }

  void _stopFollowing() {
    if (_followingOrigin == null) return;
    _cameraTicker.stop();
    final viewport = _viewport;
    if (viewport != null) {
      final center = _transform.toScene(viewport.center(Offset.zero));
      _focus(center, scale: _transform.value.getMaxScaleOnAxis());
    }
    _followAngle = 0;
    _followDepth = 1;
    setState(() => _followingOrigin = null);
  }

  void _behindArmy() {
    _followBearingOffset = 0;
    _followTiltOffset = 0;
  }

  double _defaultFollowScale(Size viewport) =>
      (viewport.shortestSide / 170).clamp(1.45, 2.6);

  void _adjustFollowCamera(({Offset orbitDelta, double zoomFactor}) gesture) {
    _followBearingOffset =
        (_followBearingOffset + gesture.orbitDelta.dx / 115) % (2 * math.pi);
    _followTiltOffset = (_followTiltOffset + gesture.orbitDelta.dy / 390).clamp(
      -.17,
      .35,
    );
    final viewport = _viewport;
    if (viewport != null && gesture.zoomFactor != 1) {
      _manualFollowScale =
          ((_manualFollowScale ?? _defaultFollowScale(viewport)) *
                  gesture.zoomFactor)
              .clamp(tribeMapMinScale, tribeMapMaxScale);
    }
  }

  void _advanceCamera(Duration frame) {
    final origin = _followingOrigin;
    final march = _routes[origin];
    final from = _locations[origin];
    final to = _locations[march?.target];
    final viewport = _viewport;
    final now = DateTime.now();
    final seconds = ((frame - _lastCameraFrame).inMicroseconds / 1000000).clamp(
      0.0,
      .05,
    );
    _lastCameraFrame = frame;
    if (march == null ||
        from == null ||
        to == null ||
        viewport == null ||
        (march.progressAt(now) == 1 && !_trackedMovingArmy)) {
      // Dispatch may succeed before its first snapshot reaches the map.
      if (_trackedMovingArmy || frame >= const Duration(seconds: 4)) {
        _stopFollowing();
      }
      return;
    }

    final progress = march.progressAt(now);
    _trackedMovingArmy = true;
    final route = TribeMarchPath(from, to);
    final center = route.pointAt(progress);
    if (progress == 1) {
      _stopFollowing();
      _focus(center);
      return;
    }

    final heading = route.directionAt(progress);
    final screenCenter = viewport.center(Offset.zero);
    final currentCenter = _transform.toScene(screenCenter);
    final currentScale = _transform.value.getMaxScaleOnAxis();
    final followScale = _manualFollowScale ?? _defaultFollowScale(viewport);
    final across = _reduceCameraMotion ? 1.0 : 1 - math.exp(-6 * seconds);
    final depth = .62 + _followTiltOffset;
    final angle = tribeMarchCameraAngle(heading) + _followBearingOffset;
    // Looking ahead in camera coordinates keeps the convoy in frame as the
    // player orbits it, even when facing the opposite way from its heading.
    final lead = viewport.height * .16 / (depth * followScale);
    final target = center + Offset(-math.sin(angle), -math.cos(angle)) * lead;
    _followAngle += tribeMarchAngleDelta(_followAngle, angle) * across;
    _followDepth += (depth - _followDepth) * across;
    _transform.value = tribeMarchCameraTransform(
      center: Offset.lerp(currentCenter, target, across)!,
      screenCenter: screenCenter,
      scale: currentScale + (followScale - currentScale) * across,
      angle: _followAngle,
      depth: _followDepth,
    );
  }

  void _select(WorldCastle castle, {bool focus = false}) {
    setState(() => _selectedId = castle.id);
    final target = _locations[castle.id];
    if (focus && target != null) {
      _stopFollowing();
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
    _cameraTicker = createTicker(_advanceCamera);
    _ticker = Timer.periodic(
      const Duration(milliseconds: 150),
      (_) => _clock.value = DateTime.now(),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    _allianceTimer?.cancel();
    _cameraTicker.dispose();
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
        if (mounted) _follow(widget.tribeId);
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
      _ensureSlots(castles.length);
      _locations = {
        for (var i = 0; i < castles.length; i++)
          castles[i].id:
              Offset(_sceneSize / 2, _sceneSize / 2) +
              Offset(
                _slots[i].dx * _citySpacing +
                    (_slots[i].dy.toInt().isOdd ? _citySpacing / 4 : 0),
                _slots[i].dy * _citySpacing,
              ),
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
      if (previousViewport != viewport || previousHome != origin) {
        _viewport = viewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _viewport != viewport || _followingOrigin != null) {
            return;
          }
          if (previousViewport == null) {
            _transform.value = tribeMapOverview(
              viewport: viewport,
              home: origin ?? Offset(_sceneSize / 2, _sceneSize / 2),
              neighbors: nearby
                  .where((castle) => castle.id != widget.tribeId)
                  .map((castle) => _locations[castle.id]!),
              topOverlay: topOverlay,
            );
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
      _routes = routes;

      return Stack(
        fit: StackFit.expand,
        children: [
          _WorldTerrain(transform: _transform, tileSize: _terrainRepeat),
          TribeMapViewport(
            transform: _transform,
            sceneSize: _sceneSize,
            onInteractionStart: _stopFollowing,
            onFollowGesture: _followingOrigin == null
                ? null
                : _adjustFollowCamera,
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
                              if (_locations[route.key] != null &&
                                  _locations[route.value.target] != null &&
                                  route.value.elapsed(now) <
                                      route.value.travelSeconds +
                                          TribeMarch.impactSeconds)
                                Positioned.fill(
                                  key: ValueKey(route.key),
                                  child: _MarchOverlay(
                                    from: _locations[route.key]!,
                                    to: _locations[route.value.target]!,
                                    march: route.value,
                                    now: now,
                                    camera: _followingOrigin == null
                                        ? null
                                        : _transform,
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
          Positioned(
            bottom: 66 + MediaQuery.paddingOf(context).bottom,
            left: 10,
            child: ValueListenableBuilder(
              valueListenable: _clock,
              builder: (context, now, _) =>
                  _cameraControl(castles, routes, now),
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
    if (_followingOrigin != null) {
      _adjustFollowCamera((orbitDelta: Offset.zero, zoomFactor: factor));
      return;
    }
    final point = _transform.toScene(viewport.center(Offset.zero));
    final scale = _transform.value.getMaxScaleOnAxis();
    _stopFollowing();
    _focus(
      point,
      scale: (scale * factor).clamp(tribeMapMinScale, tribeMapMaxScale),
    );
  }

  Widget _cameraControl(
    List<WorldCastle> castles,
    Map<String, TribeMarch> routes,
    DateTime now,
  ) {
    if (_followingOrigin != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton.tonalIcon(
            onPressed: _behindArmy,
            icon: const Icon(Icons.videocam_outlined),
            label: const Text('خلف الجيش'),
          ),
          const SizedBox(width: 4),
          DecoratedBox(
            decoration: _royalPanel,
            child: IconButton(
              tooltip: 'إيقاف المتابعة',
              onPressed: _stopFollowing,
              icon: const Icon(
                Icons.stop_circle_outlined,
                color: Color(0xFFFFE9B3),
              ),
            ),
          ),
        ],
      );
    }

    final moving = [
      for (final entry in routes.entries)
        if (_locations.containsKey(entry.key) &&
            _locations.containsKey(entry.value.target) &&
            entry.value.progressAt(now) < 1)
          entry.key,
    ];
    if (moving.isEmpty) return const SizedBox.shrink();
    final names = {for (final castle in castles) castle.id: castle.name};
    return MenuAnchor(
      menuChildren: [
        for (final id in moving)
          MenuItemButton(
            onPressed: () => _follow(id),
            child: Text(
              id == widget.tribeId
                  ? (routes[id]!.isAttack ? 'جيشك' : 'كشّاف قبيلتك')
                  : 'جيش ${names[id] ?? 'القبيلة'}',
            ),
          ),
      ],
      builder: (context, controller, _) => FilledButton.tonalIcon(
        onPressed: () {
          if (moving.length == 1) {
            _follow(moving.single);
          } else if (controller.isOpen) {
            controller.close();
          } else {
            controller.open();
          }
        },
        icon: const Icon(Icons.videocam_outlined),
        label: const Text('متابعة المسيرة'),
      ),
    );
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
      child: _followingOrigin == null
          ? marker
          : ValueListenableBuilder<Matrix4>(
              valueListenable: _transform,
              child: marker,
              builder: (_, camera, child) => Transform(
                origin: const Offset(53, 86),
                transform: tribeMarchBillboard(camera),
                child: child,
              ),
            ),
    );
  }
}

class _WorldTerrain extends StatefulWidget {
  const _WorldTerrain({required this.transform, required this.tileSize});

  final TransformationController transform;
  final double tileSize;

  @override
  State<_WorldTerrain> createState() => _WorldTerrainState();
}

class _WorldTerrainState extends State<_WorldTerrain> {
  static const _asset = AssetImage('assets/tribes/world-terrain.webp');

  ImageStream? _stream;
  ImageInfo? _image;
  late final ImageStreamListener _listener = ImageStreamListener(_onImage);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = _asset.resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  void _onImage(ImageInfo image, bool synchronousCall) {
    setState(() {
      final previous = _image;
      _image = image;
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
    });
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ColoredBox(
      color: const Color(0xFF3E492B),
      child: CustomPaint(
        painter: _TerrainPainter(
          widget.transform,
          widget.tileSize,
          _image?.image,
        ),
      ),
    ),
  );
}

class _TerrainPainter extends CustomPainter {
  _TerrainPainter(this.transform, this.tileSize, ui.Image? image)
    : _shader = image == null
          ? null
          : ui.ImageShader(
              image,
              TileMode.mirror,
              TileMode.mirror,
              Matrix4.diagonal3Values(
                tileSize / image.width,
                tileSize / image.height,
                1,
              ).storage,
            ),
      _image = image,
      super(repaint: transform);

  final TransformationController transform;
  final double tileSize;
  final ui.Image? _image;
  final ui.ImageShader? _shader;

  @override
  void paint(Canvas canvas, Size size) {
    final shader = _shader;
    if (shader == null) return;
    final viewport = Offset.zero & size;
    // Paint only the visible terrain. Mirroring matches the shared tile edges.
    final visible = MatrixUtils.transformRect(
      Matrix4.inverted(transform.value),
      viewport,
    );
    canvas.save();
    canvas.clipRect(viewport);
    canvas.transform(transform.value.storage);
    canvas.drawRect(
      visible.inflate(1),
      Paint()
        ..shader = shader
        ..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TerrainPainter oldDelegate) =>
      transform != oldDelegate.transform ||
      tileSize != oldDelegate.tileSize ||
      _image != oldDelegate._image;
}

class _MarchOverlay extends StatelessWidget {
  const _MarchOverlay({
    required this.from,
    required this.to,
    required this.march,
    required this.now,
    required this.camera,
  });

  final Offset from;
  final Offset to;
  final TribeMarch march;
  final DateTime now;
  final TransformationController? camera;

  @override
  Widget build(BuildContext context) {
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
    final route = TribeMarchPath(from, to);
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
            camera: camera,
            fallback: Stack(
              children: [
                if (!march.isAttack || (march.units['cavalry'] ?? 0) > 0)
                  _traveler(route, progress, 'world-horse', 44),
                if (march.isAttack && (march.units['catapults'] ?? 0) > 0)
                  _traveler(
                    route,
                    math.max(0, progress - .07),
                    'world-catapult',
                    42,
                  ),
                if (march.isAttack &&
                    ((march.units['infantry'] ?? 0) +
                            (march.units['archers'] ?? 0)) >
                        0)
                  _traveler(
                    route,
                    math.max(0, progress - .14),
                    'world-infantry',
                    34,
                  ),
              ],
            ),
          ),
        ),
        if (march.isAttack)
          Positioned(
            left: center.dx - 70,
            top: center.dy - 106,
            width: 140,
            child: _uprightAt(
              const Offset(70, 106),
              Center(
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
          ),
      ],
    );
  }

  Widget _uprightAt(Offset anchor, Widget child) {
    final view = camera;
    if (view == null) return child;
    return ValueListenableBuilder<Matrix4>(
      valueListenable: view,
      child: child,
      builder: (_, matrix, child) => Transform(
        transform: tribeMarchBillboard(matrix),
        origin: anchor,
        child: child,
      ),
    );
  }

  Widget _traveler(
    TribeMarchPath route,
    double progress,
    String sprite,
    double size,
  ) {
    final at = route.pointAt(progress);
    return Positioned(
      left: at.dx - size / 2,
      top: at.dy - size * .89,
      child: Transform.flip(
        flipX: route.directionAt(progress).dx < 0,
        child: Image.asset(
          'assets/tribes/$sprite.webp',
          width: size,
          height: size,
        ),
      ),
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
      route.from != oldDelegate.route.from ||
      route.to != oldDelegate.route.to ||
      color != oldDelegate.color;
}
