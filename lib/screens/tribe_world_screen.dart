// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../services/alliance_challenge_service.dart';
import '../services/castle_skin_service.dart';
import '../services/castle_market_pack_service.dart';
import '../services/tribe_city_service.dart';
import '../services/tribe_market_service.dart';
import '../services/tribe_world_service.dart';
import '../widgets/tribe_map_viewport.dart';
import '../widgets/tribe_castle_theme.dart';
import '../widgets/castle_detail_card.dart';
import '../widgets/najdi_castle_ui.dart';
import '../widgets/tribe_map_navigation.dart';
import '../widgets/castle_battle_effect.dart';
import '../widgets/castle_battle_report.dart';
import '../widgets/palace_world_marker.dart';
import '../widgets/tribe_market_map_marker.dart';
import '../widgets/tribe_march_formation.dart';
import '../widgets/tribe_march_troop_picker.dart';
import '../widgets/tribe_march_path.dart';
import '../widgets/tribe_world_terrain.dart';
import '../widgets/tribe_world_terrain_layer.dart';
import 'alliance_challenge_screen.dart';
import 'castle_skins_screen.dart';
import 'convoy_actions.dart';
import 'royal_convoy_map.dart';
import 'castle_market_packs_screen.dart';
import 'tribe_city_sections.dart';
import 'tribe_city_screen.dart';
import 'tribe_screen.dart';
import 'tribe_market_screen.dart';

class TribeWorldScreen extends StatefulWidget {
  const TribeWorldScreen({
    super.key,
    required this.tribeId,
    required this.tribeName,
    required this.castle,
    required this.canCommand,
    this.reportsOnly = false,
    this.trackRoyalConvoy = false,
  });

  final String tribeId;
  final String tribeName;
  final int castle;
  final bool canCommand;
  final bool reportsOnly;
  final bool trackRoyalConvoy;

  @override
  State<TribeWorldScreen> createState() => _TribeWorldScreenState();
}

class _TribeWorldScreenState extends State<TribeWorldScreen>
    with SingleTickerProviderStateMixin {
  final _service = const TribeWorldService();
  late final _royal = RoyalConvoyMap(widget.tribeId);
  final _markets = const TribeMarketService().markets();
  final _marketTerms = const TribeMarketService().terms();
  Timer? _allianceTimer;
  bool _alliancesVisible = false;
  bool _loadingAllianceVisibility = false;
  late final _city = const TribeCityService().watch(widget.tribeId);
  late final _secondCity = const TribeCityService(secondary: true).watch(widget.tribeId);
  late final _castles = _service.castles();
  late final _home = _service.castle(widget.tribeId);
  late final Stream<TribeMarch?>? _march = widget.canCommand
      ? _service.march(widget.tribeId)
      : null;
  final _transform = TransformationController();
  late final AnimationController _zoomAnimation =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 240),
      )..addListener(() {
        if (_zoomTween case final tween?) {
          _transform.value = tween.transform(
            Curves.easeOutCubic.transform(_zoomAnimation.value),
          );
        }
      });
  Matrix4Tween? _zoomTween;
  final _clock = ValueNotifier(DateTime.now());
  final _marchFrames = ValueNotifier(DateTime.now());
  late final Timer _ticker;
  late final _attacks = _service.worldAttacks();
  final _fires = ValueNotifier<Map<String, CastleFire>>(const {});
  StreamSubscription<Map<String, CastleFire>>? _fireSubscription;
  final _extinguishing = ValueNotifier(false);
  DateTime? _autoCollectedAt;
  var _terrain = const TribeWorldTerrain(1260);
  int _siteCount = -1;
  static const _packs = CastleMarketPackService();
  List<String>? _relocationTiles;
  bool _choosingRelocation = false;
  List<Offset> _sites = const [];
  final _paths = <(Offset, Offset), TribeMarchPath?>{};
  double get _sceneSize => _terrain.size;

  Rect get _palaceArea => _terrain.palaceArea;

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
  bool _atOverview = true;
  String? _selectedId;
  String? _hoveredCastle;
  static const _castleImageSize = 140.0;

  void _focus(Offset point, {double? scale, bool animate = false}) {
    final viewport = _viewport;
    if (viewport == null) return;
    final matrix = tribeMapCamera(
      viewport: viewport,
      sceneSize: _sceneSize,
      worldPoint: point,
      screenPoint: viewport.center(Offset.zero),
      scale: scale ?? _transform.value.getMaxScaleOnAxis(),
    );
    _zoomAnimation.stop();
    if (animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        matrix != _transform.value) {
      _zoomTween = Matrix4Tween(begin: _transform.value, end: matrix);
      _zoomAnimation.forward(from: 0);
    } else {
      _zoomTween = null;
      _transform.value = matrix;
    }
  }

  void _showExplorationView() {
    final viewport = _viewport;
    if (viewport == null) return;
    _atOverview = true;
    _focus(
      Offset(_sceneSize * .46, _sceneSize / 2),
      scale: tribeMapExplorationScale(viewport, _sceneSize),
    );
  }

  Future<void> _openWorldOverview() async {
    final point = await showDialog<Offset>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('خريطة العالم'),
        content: SizedBox(
          width: 420,
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (context, bounds) => GestureDetector(
                onTapUp: (details) => Navigator.pop(
                  context,
                  details.localPosition * (_sceneSize / bounds.maxWidth),
                ),
                child: Image(
                  image: TribeWorldTerrainLayer.asset,
                  fit: BoxFit.fill,
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
    if (!mounted || point == null) return;
    _atOverview = false;
    _focus(point);
  }

  void _goToCoordinates(Offset coordinates) {
    _atOverview = false;
    _focus(
      tribeMapGridPoint(Size.square(_sceneSize), coordinates),
      scale: _transform.value.getMaxScaleOnAxis(),
      animate: true,
    );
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
      final targetScale =
          (_viewport?.shortestSide ?? 0) * .60 / (_castleImageSize * 1.38);
      _focus(
        target,
        scale: math.max(_transform.value.getMaxScaleOnAxis(), targetScale),
      );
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

  Future<void> _loadRelocationTiles() async {
    List<String> tiles;
    try {
      final data = await rootBundle.loadString('assets/tribes/castle-relocation-tiles.json');
      tiles = List<String>.from(jsonDecode(data) as List);
    } catch (_) {
      tiles = const [];
    }
    if (!mounted) return;
    setState(() => _relocationTiles = tiles);
  }

  Future<void> _selectRelocation(WorldCastle home, String tile) async {
    if (_working) return;
    final inventory = _packs.inventory(widget.tribeId, false);
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => StreamBuilder<List<CastleMarketPack>>(
        stream: inventory,
        builder: (context, snapshot) {
          final total = snapshot.data?.fold<int>(
            0, (sum, pack) => sum + pack.quantity('exactTp'),
          );
          final remaining = total == null ? null : math.max(0, total - home.relocationSpent);
          return AlertDialog(
            title: Text('نقل القلعة إلى الأرض ${tile.replaceAll('-', '، ')}'),
            content: Text(
              snapshot.hasError ? 'تعذّر تحميل بطاقات النقل.' :
              remaining == null ? 'جارٍ التحقق من المخزون…' :
              remaining > 0 ? 'لديك $remaining بطاقة. تُستخدم بطاقة نقل محدد واحدة.' :
              'تحتاج بطاقة نقل محدد. تقدر تختار باقة تحتوي عليها من سوق القلعة.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء')),
              if (remaining == 0)
                FilledButton(
                  onPressed: () => Navigator.of(dialog).push<void>(MaterialPageRoute(
                    builder: (_) => CastleMarketPacksScreen.market(
                      tribeId: widget.tribeId,
                      secondary: false,
                      canBuy: widget.canCommand,
                      transferOnly: true,
                    ),
                  )),
                  child: const Text('فتح سوق القلعة'),
                ),
              if (remaining != null && remaining > 0)
                FilledButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  child: const Text('نقل إلى هذه الأرض'),
                ),
            ],
          );
        },
      ),
    );
    if (!mounted || approved != true) return;
    await _perform(() async {
      await _packs.relocate(widget.tribeId, tile, home.relocationTile ?? '');
      if (!mounted) return;
      setState(() => _choosingRelocation = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نقل القلعة باستخدام بطاقة نقل محدد.')),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    if (!widget.reportsOnly) {
      _royal.start(follow: widget.trackRoyalConvoy);
      if (widget.trackRoyalConvoy) {
        _royal.addListener(_focusRoyalFromNotice);
      }
    }

    if (widget.reportsOnly) {
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _clock.value = DateTime.now(),
      );
      return;
    }
    _fireSubscription = _service.castleFires().listen(
      (fires) => _fires.value = fires,
      onError: (Object error, StackTrace stackTrace) {
        // Keep the map and its last fire snapshot available on stream failure.
        debugPrint('Castle fire stream: $error');
      },
    );
    _loadAllianceVisibility();
    unawaited(_loadRelocationTiles());
    _allianceTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadAllianceVisibility(),
    );
    _ticker = Timer.periodic(
      const Duration(milliseconds: 55),
      (timer) {
        final now = DateTime.now();
        _marchFrames.value = now;
        if (timer.tick % 3 == 0) _clock.value = now;
      },
    );
  }

  @override
  void dispose() {
    _royal.dispose();
    _ticker.cancel();
    unawaited(_fireSubscription?.cancel());
    _fires.dispose();
    _extinguishing.dispose();
    _allianceTimer?.cancel();
    _clock.dispose();
    _marchFrames.dispose();
    _zoomAnimation.dispose();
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

  Future<void> _extinguish(String castleId, CastleFire fire) async {
    if (_working || _extinguishing.value || !fire.activeAt(DateTime.now())) {
      return;
    }
    _extinguishing.value = true;
    try {
      await _service.extinguish(castleId, fire);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : 'تعذّر إطفاء الحريق. حاول مرة أخرى.',
          ),
        ),
      );
    } finally {
      if (mounted) _extinguishing.value = false;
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
    final army = const TribeCityService().watch(widget.tribeId);
    final troops = await showModalBottomSheet<Map<ArmyUnit, int>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => TribeMarchTroopPicker(
        targetName: target.name,
        city: army,
      ),
    );
    if (!mounted || troops == null) return;
    await _perform(() => _service.dispatch(
      widget.tribeId,
      target.id,
      MarchMode.attack,
      troops: troops,
    ));
  }

  Widget _reportsDialog() => CastleReportDialog(
    title: 'التقارير',
    child: _march == null
        ? const Text('تقارير المسيرات متاحة لقائد القبيلة.')
        : StreamBuilder<TribeMarch?>(
            stream: _march,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('تعذّر تحميل التقارير.');
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final mission = snapshot.data;
              if (mission == null) {
                return const Text('لا توجد مسيرات لعرض تقاريرها.');
              }
              return StreamBuilder<List<WorldCastle>>(
                stream: _castles,
                builder: (context, snapshot) {
                  final castles = snapshot.data ?? const <WorldCastle>[];
                  if (mission.isAttack && mission.resolved) {
                    return _battleReport(mission, castles);
                  }
                  return _missionBar(mission, castles);
                },
              );
            },
          ),
  );

  @override
  Widget build(BuildContext context) => widget.reportsOnly ? _reportsDialog() : Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: _worldBody(),
    ),
  );

  Widget _worldBody() => StreamBuilder<WorldCastle?>(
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
        castles.addAll([
          for (final castle in participants.values)
            if (castle.secondCastle case final second?) second,
        ]);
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
                      StreamBuilder<List<TribeMarket>>(
                        stream: _markets,
                        builder: (_, markets) =>
                            StreamBuilder<TribeMarketTerms>(
                              stream: _marketTerms,
                              builder: (_, terms) => _map(
                                castles,
                                march.data,
                                attacks.data ?? const {},
                                markets.data ?? const [],
                                markets.hasData
                                    ? terms.data?.maxMarkets ?? 0
                                    : 0,
                                home.data,
                              ),
                            ),
                      ),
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
                _missionBar(mission, castles, onMap: true),
            ],
          ),
        );
      },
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
                child: Text(entry.secondary ? '${entry.name} · الثانية' : entry.name, overflow: TextOverflow.ellipsis),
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
        !castle.secondary &&
        castle.tribeId != widget.tribeId &&
        (march?.canReplace(now) ?? true);
    final home = castle.tribeId == widget.tribeId;
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CastleDetailCard(
                name: castle.name,
                artwork: _mapArtwork(castle),
                level: castle.hallLevel,
                secondary: castle.secondary,
                onClose: () => setState(() => _selectedId = null),
                primaryLabel: home ? 'دخول القلعة' : null,
                onPrimary: home ? () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TribeCityScreen(
                      tribeId: castle.tribeId,
                      tribeName: castle.name,
                      isLeader: widget.canCommand,
                      castle: castle.style,
                      secondary: castle.secondary,
                    ),
                  ),
                ) : null,
              ),
              if (home && !castle.secondary && widget.canCommand)
                ValueListenableBuilder(
                  valueListenable: _fires,
                  builder: (_, fires, child) {
                    final fire = fires[castle.id];
                    if (fire == null || !fire.activeAt(now)) {
                      return const SizedBox.shrink();
                    }
                    return ValueListenableBuilder(
                      valueListenable: _extinguishing,
                      builder: (_, pending, child) => FilledButton.icon(
                        onPressed: pending || _working
                            ? null
                            : () => _extinguish(castle.id, fire),
                        icon: const Icon(Icons.water_drop_outlined),
                        label: const Text('إطفاء الحريق'),
                      ),
                    );
                  },
                ),
              if (home && !castle.secondary)
                OutlinedButton.icon(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CastleSkinsScreen(
                        mode: CastleSkinsMode.inventory,
                        tribeId: castle.id,
                        canEquip: widget.canCommand,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: const Text('زينة'),
                )
              else if (!home)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TribeScreen(id: castle.tribeId),
                        ),
                      ),
                      icon: const Icon(Icons.castle_outlined),
                      label: const Text('زيارة القبيلة'),
                    ),
                    if (!castle.secondary && _alliancesVisible && widget.canCommand)
                      OutlinedButton.icon(
                        onPressed: () => _openAlliance(castle),
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('تحدي الحلفاء'),
                      ),
                    if (!castle.secondary && widget.canCommand) ...[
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

  Widget _missionBar(
    TribeMarch mission,
    List<WorldCastle> castles, {
    bool onMap = false,
  }) =>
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
          if (mission.isAttack && canCollect &&
              left <= -TribeMarch.impactSeconds &&
              _autoCollectedAt != mission.sentAt) {
            _autoCollectedAt = mission.sentAt;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_working) {
                _perform(() => _service.collect(widget.tribeId, mission));
              }
            });
          }
          final String status;
          if (mission.recalled) {
            status = 'استُدعي الجيش إلى القلعة';
          } else if (mission.shielded) {
            status = 'أوقف درع الحماية الهجوم';
          } else if (mission.resolved) {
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
              color: onMap ? const Color(0xFF1E170F) : Theme.of(context).colorScheme.surfaceContainer,
              shape: onMap
                  ? const Border(top: BorderSide(color: Color(0xFFC4983F)))
                  : null,
              child: ListTile(
                title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: onMap ? _royalText : null),
                subtitle: Text(status,
                  style: onMap ? const TextStyle(color: Color(0xFFD5C49E)) : null),
                trailing: report != null || mission.resolved
                    ? TextButton(
                        style: onMap
                            ? TextButton.styleFrom(foregroundColor: const Color(0xFFE6BE63))
                            : null,
                        onPressed: () => _showReport(mission, castles),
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

  CastleBattleReport _battleReport(
    TribeMarch mission,
    List<WorldCastle> castles,
  ) {
    final target = castles.where((castle) => castle.id == mission.target).firstOrNull;
    return CastleBattleReport(
      mission: mission,
      attacker: widget.tribeName,
      defender: target?.name ?? 'القلعة المستهدفة',
      targetTile: target?.relocationTile,
    );
  }

  void _showReport(TribeMarch mission, List<WorldCastle> castles) {
    if (mission.isAttack) {
      showDialog<void>(
        context: context,
        barrierColor: const Color(0xC20A0704),
        builder: (_) => CastleReportDialog(child: _battleReport(mission, castles)),
      );
      return;
    }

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
                  'تقرير الاستطلاع',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/tribes/world-scout.webp',
                    height: 190,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),
                if (report?['blocked'] == true)
                  const Text('منعت حماية الاستطلاع وصول التقرير.')
                else if (stock != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(label: Text(report?['concealed'] == true
                          ? 'التمويه يخفي عدد القوات'
                          : 'الجيش ${report!['units']}')),
                      Chip(label: Text('الغذاء ${stock['food']}')),
                      Chip(label: Text('الخشب ${stock['wood']}')),
                      Chip(label: Text('الحجر ${stock['stone']}')),
                    ],
                  )
                else
                  const Text('لا يتوفر تقرير الاستطلاع.'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fireEffects(
    Map<String, CastleFire> fires,
    DateTime now,
    Size viewport,
  ) {
    if (fires.isEmpty) return const SizedBox.expand();
    final visible = Rect.fromPoints(
      _transform.toScene(Offset.zero),
      _transform.toScene(viewport.bottomRight(Offset.zero)),
    ).inflate(CastleBattleEffect.height);
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        for (final entry in fires.entries)
          if (entry.value.activeAt(now))
            if (_locations[entry.key] case final Offset at when visible.contains(at))
              Positioned(
                key: ValueKey(entry.key),
                left: at.dx - CastleBattleEffect.anchor.dx,
                top: at.dy - CastleBattleEffect.anchor.dy,
                child: CastleBattleEffect(
                  frames: _marchFrames,
                  startedAt: entry.value.visibleAt,
                ),
              ),
      ],
    );
  }

  Widget _map(
    List<WorldCastle> castles,
    TribeMarch? march,
    Map<String, TribeMarch> attacks,
    List<TribeMarket> markets,
    int marketCapacity,
    WorldCastle? registeredHome,
  ) => LayoutBuilder(
    builder: (context, bounds) {
      final viewport = Size(bounds.maxWidth, bounds.maxHeight);
      if (viewport.isEmpty) return const SizedBox.shrink();
      final tiles = _relocationTiles;
      if (tiles == null) return const Center(child: CircularProgressIndicator());
      final previousHome = _locations[widget.tribeId];
      final previousSceneSize = _sceneSize;
      if (_siteCount != castles.length) {
        final layout = TribeWorldTerrain.castleLayout(castles.length, tiles);
        _siteCount = castles.length;
        _terrain = layout.terrain;
        _sites = layout.sites;
        _paths.clear();
      }
      final previousLocations = _locations;
      _locations = {
        for (var i = 0; i < castles.length; i++)
          castles[i].id: tiles.contains(castles[i].relocationTile)
              ? _terrain.relocationPoint(castles[i].relocationTile!)
              : _sites[i],
      };
      if (_locations.entries.any((entry) => previousLocations[entry.key] != entry.value)) {
        _paths.clear();
      }
      final occupied = castles.map((castle) => castle.relocationTile).toSet();
      final canRelocate = widget.canCommand && registeredHome != null && tiles.isNotEmpty;
      final destinations = tiles.where((tile) => !occupied.contains(tile));
      final previousViewport = _viewport;
      final origin = _locations[widget.tribeId];
      final home = castles
          .where((castle) => castle.id == widget.tribeId)
          .firstOrNull;
      final showingSecondCity =
          _selectedId != null && _selectedId == home?.secondCastle?.id;
      final nearby = [...castles]
        ..sort((a, b) {
          final center = origin ?? Offset.zero;
          final distanceA = (_locations[a.id]! - center).distanceSquared;
          final distanceB = (_locations[b.id]! - center).distanceSquared;
          final distance = distanceA.compareTo(distanceB);
          return distance != 0 ? distance : a.id.compareTo(b.id);
        });
      final marketPlots = _terrain.marketPlots(
        marketCapacity,
        [..._locations.values, ...tiles.map(_terrain.relocationPoint)],
        reserved: _palaceArea.inflate(46),
      );
      if (previousViewport != viewport ||
          previousHome != origin ||
          previousSceneSize != _sceneSize) {
        _viewport = viewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _viewport != viewport) {
            return;
          }
          if (previousViewport == null || _atOverview) {
            _showExplorationView();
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
      if (march?.recalled == true) routes.remove(widget.tribeId);
      final paths = {
        for (final route in routes.entries)
          if (_route(route.key, route.value.target) case final path?)
            route.key: path,
      };

      return Stack(
        fit: StackFit.expand,
        children: [
          TribeWorldTerrainLayer(transform: _transform, sceneSize: _sceneSize),
          TribeMapViewport(
            transform: _transform,
            sceneSize: _sceneSize,
            onInteraction: () {
              _atOverview = false;
              _zoomAnimation.stop();
              _zoomTween = null;
            },
            child: SizedBox.square(
              dimension: _sceneSize,
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: _palaceArea.center,
                      width: _palaceArea.width * .88,
                      height: _palaceArea.width * .88,
                    ),
                    child: PalaceWorldMarker(
                      canCommand: widget.canCommand,
                      clock: _clock,
                    ),
                  ),
                  if (marketPlots.isNotEmpty)
                    Positioned.fill(
                      child: ValueListenableBuilder<DateTime>(
                        valueListenable: _clock,
                        builder: (_, now, child) {
                          final leased = markets
                              .where((market) => market.activeAt(now))
                              .length;
                          final available = math.max(
                            0,
                            marketCapacity - leased,
                          );
                          return Stack(
                            children: [
                              for (final plot in marketPlots.take(available))
                                _vacantMarket(plot, home),
                            ],
                          );
                        },
                      ),
                    ),
                  if (canRelocate)
                    for (final tile in destinations)
                      Positioned.fromRect(
                        rect: Rect.fromCenter(
                          center: _terrain.relocationPoint(tile),
                          width: _sceneSize / 14,
                          height: _sceneSize / 14,
                        ),
                        child: Semantics(
                          label: 'أرض فارغة ${tile.replaceAll('-', '، ')}',
                          button: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _selectRelocation(registeredHome, tile),
                            child: _choosingRelocation
                                ? DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: const Color(0x551ACADE),
                                      border: Border.all(color: const Color(0xFF70E7F0), width: 2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.add_location_alt_outlined, color: Color(0xFFC5FBFF)),
                                  )
                                : const SizedBox.expand(),
                          ),
                        ),
                      ),
                  for (final castle in castles)
                    if (castle.id != _selectedId)
                      _marker(castle, _locations[castle.id]!),
                  if (castles
                          .where((castle) => castle.id == _selectedId)
                          .firstOrNull
                      case final selected?)
                    _marker(selected, _locations[selected.id]!),
                  _roadConvoy(),
                  Positioned.fill(child: _royal.scene(_sceneSize, origin ?? _palaceArea.center)),
                  for (final market in markets)
                    if (castles
                            .where((castle) => castle.id == market.id)
                            .firstOrNull
                        case final WorldCastle castle)
                      _marketMarker(castle, market),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ValueListenableBuilder(
                        valueListenable: _clock,
                        builder: (_, now, child) {
                          return Stack(
                            fit: StackFit.expand,
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: ValueListenableBuilder(
                                  valueListenable: _fires,
                                  builder: (_, fires, child) => _fireEffects(
                                    fires,
                                    now,
                                    viewport,
                                  ),
                                ),
                              ),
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
                                      frames: _marchFrames,
                                      transform: _transform,
                                      viewport: viewport,
                                      defensiveFire: castles.any((castle) =>
                                          castle.id == route.value.target &&
                                          (castle.hallLevel ?? 1) >= 3),
                                    ),
                                  ),
                            ],
                          );
                        },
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
                  StreamBuilder<TribeCity?>(
                    key: ValueKey(showingSecondCity),
                    stream: showingSecondCity ? _secondCity : _city,
                    builder: (context, snapshot) => CastleResourceBar(city: snapshot.data),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      _mapButton(
                        'رجوع',
                        Icons.arrow_forward,
                        () => Navigator.maybePop(context),
                      ),
                      Expanded(
                        child: Center(
                          child: TribeCoordinateControls(
                            onGo: _goToCoordinates,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _royalControls(),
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
                ],
              ),
            ),
          ),
          Positioned(
            left: MediaQuery.paddingOf(context).left + 10,
            top: MediaQuery.paddingOf(context).top + 122,
            width: 78,
            child: _worldStoreButton(castles, markets),
          ),
          Positioned(
            right: MediaQuery.paddingOf(context).right + 12,
            bottom: 14 + MediaQuery.paddingOf(context).bottom,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(
                  0.0,
                  viewport.height - MediaQuery.paddingOf(context).vertical - 96,
                ),
              ),
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  textDirection: TextDirection.ltr,
                  children: [
                    if (canRelocate)
                      _mapButton(
                        _choosingRelocation ? 'إخفاء الأراضي المتاحة' : 'نقل القلعة',
                        _choosingRelocation ? Icons.close : Icons.add_location_alt_outlined,
                        () => setState(() => _choosingRelocation = !_choosingRelocation),
                      ),
                    _mapButton(
                      'الخريطة كاملة',
                      Icons.fit_screen_outlined,
                      _openWorldOverview,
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
            ),
          ),
          Positioned(
            bottom: 10 + MediaQuery.paddingOf(context).bottom,
            left: 0,
            right: 0,
            child: Center(
              child: DecoratedBox(
                decoration: _royalPanel,
                child: TribeCastleCompass(
                  transform: _transform,
                  viewport: viewport,
                  castle: origin,
                  onPressed: origin == null ? null : _focusHome,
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

  void _openCitySection(CitySection section) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (sectionContext) => TribeCitySectionScreen(
        tribeId: widget.tribeId,
        isLeader: widget.canCommand,
        section: section,
        onOpenWorld: () => Navigator.pop(sectionContext),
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

  Widget _vacantMarket(Offset point, WorldCastle? home) => Positioned(
    left: point.dx - 35,
    top: point.dy - 48,
    width: 70,
    child: Semantics(
      button: true,
      label: 'سوق متاح للإيجار',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (home != null && widget.canCommand) {
            _openMarket(home);
            return;
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.canCommand
                    ? 'أظهر قلعتك على خريطة العالم أولًا حتى تستأجر السوق.'
                    : 'استئجار السوق متاح لقائد القلعة.',
              ),
            ),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              TribeMarketService.artwork,
              height: 48,
              excludeFromSemantics: true,
            ),
            DecoratedBox(
              decoration: _royalPanel,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'استأجر شهر',
                  style: TextStyle(
                    color: Color(0xFFFFE9B3),
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  void _openMarket(WorldCastle castle) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TribeMarketScreen(
          castle: castle,
          buyerTribe: widget.tribeId,
          canRent: widget.canCommand && castle.id == widget.tribeId,
        ),
      ),
    );
  }

  Widget _worldStoreButton(List<WorldCastle> castles, List<TribeMarket> markets) =>
      Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => _openWorldStore(castles, markets),
          customBorder: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          child: const SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Icon(Icons.storefront_rounded, size: 40, color: Color(0xFFFFE59E),
                    shadows: [Shadow(color: Colors.black87, blurRadius: 8)]),
                  Text('المتجر', style: TextStyle(
                    color: Color(0xFFFFF4D2), fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
                  )),
                ],
              ),
            ),
          ),
        ),
      );

  void _openWorldStore(List<WorldCastle> castles, List<TribeMarket> markets) {
    final active = {
      for (final market in markets)
        if (market.activeAt(DateTime.now())) market.id,
    };
    final available = castles.where((castle) =>
      active.contains(castle.id) ||
      (widget.canCommand && castle.id == widget.tribeId),
    ).toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF1D160E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        side: BorderSide(color: Color(0xFFD9AD4C), width: 1.4),
      ),
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          top: false,
          child: DefaultTabController(
            length: 2,
            child: SizedBox(
              height: 285,
              child: Column(
                children: [
                  const TabBar(
                    indicatorColor: Color(0xFFE6BE63),
                    labelColor: Color(0xFFFFE8A3),
                    unselectedLabelColor: Color(0xFFE5D4AC),
                    tabs: [
                      Tab(text: 'سوق موارد'),
                      Tab(text: 'المتجر والعروض'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            if (available.isEmpty)
                              const ListTile(title: Text('ما فيه أسواق مفتوحة حاليًا.', style: _royalText)),
                            for (final castle in available)
                              ListTile(
                                leading: Image.asset(TribeMarketService.artwork, width: 44),
                                title: Text(active.contains(castle.id)
                                    ? 'سوق ${castle.name}'
                                    : 'استأجر سوقًا بجانب قلعتك', style: _royalText),
                                trailing: const Icon(Icons.chevron_left, color: Color(0xFFFFE8A3)),
                                onTap: () {
                                  Navigator.pop(sheet);
                                  _openMarket(castle);
                                },
                              ),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            ListTile(
                              leading: _art('market', size: 44),
                              title: const Text('متجر القلعة والعروض', style: _royalText),
                              trailing: const Icon(Icons.chevron_left, color: Color(0xFFFFE8A3)),
                              onTap: () {
                                Navigator.pop(sheet);
                                _openCitySection(CitySection.market);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _focusRoyalFromNotice() {
    if (!_royal.active || _royal.raid?['position'] is! Map) return;
    _royal.removeListener(_focusRoyalFromNotice);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusRoyal();
    });
  }

  void _focusRoyal() {
    final target = _royal.raid?['position'];
    if (!_royal.active || target is! Map) return;
    final position = RoyalConvoyMap.point(target, _sceneSize);
    _royal.rememberGuide(_locations[widget.tribeId] ?? _palaceArea.center);
    if (!_royal.tracking) _royal.follow();
    _focus(position, scale: _transform.value.getMaxScaleOnAxis());
  }

  Widget _royalControls() => ListenableBuilder(
    listenable: _royal,
    builder: (_, child) {
      final raid = _royal.raid;
      final myself = _royal.me;
      final alive = myself != null && (myself['hp'] as num) > 0 && myself['held'] != true;
      final end = raid?[_royal.protected ? 'unlockAt' : 'endsAt'] as int? ?? 0;
      final time = _royal.now == 0 ? 0 : math.max(0, ((end - _royal.now) / 1000).ceil());
      final countdown = '${time ~/ 60}:${(time % 60).toString().padLeft(2, '0')}';
      final respawn = math.max(0, (((myself?['respawnAt'] as int? ?? 0) - _royal.now) / 1000).ceil());
      final selected = _royal.riders.where((p) => p['id'] == _royal.target).firstOrNull;
      final hold = raid?['hold'] as Map?;
      final holdSeconds = raid?['holdSeconds'] as int? ?? 15;
      final captureTime = hold == null ? 0 :
        math.max(0, holdSeconds - ((_royal.now - (hold['since'] as int)) ~/ 1000));
      return Wrap(
        spacing: 5,
        runSpacing: 3,
        alignment: WrapAlignment.center,
        children: [
          if (_royal.active)
            FilledButton.tonalIcon(
              icon: const Icon(Icons.notifications_active_outlined, size: 17),
              onPressed: _focusRoyal,
              label: Text('قافلة ${raid!['name']} · ${_royal.protected ? 'الهجوم بعد' : 'تنتهي بعد'} $countdown'),
            ),
          if (!_royal.riding)
            FilledButton.tonalIcon(
              icon: const Icon(Icons.directions_run, size: 17),
              onPressed: _royal.connecting ? null : () => _royal.mount(_locations[widget.tribeId], _sceneSize),
              label: const Text('امتطِ الحصان'),
            ),
          if (_royal.riding && alive) ...[
            IconButton.filledTonal(
              onPressed: _royal.toggleChoosing,
              icon: Icon(_royal.choosing ? Icons.touch_app : Icons.pan_tool_outlined),
              tooltip: _royal.choosing ? 'النقر يحرّك الفارس' : 'اختر وجهة الفارس بالنقر',
            ),
            if (_royal.home case final home?)
              IconButton.filledTonal(
                onPressed: () {
                  final point = RoyalConvoyMap.point(home, _sceneSize);
                  _focus(point, scale: _transform.value.getMaxScaleOnAxis());
                  _royal.move(point, _sceneSize);
                },
                tooltip: _royal.escort ? 'قد الأسير إلى القلعة' : 'العودة لنقطة الانطلاق',
                icon: const Icon(Icons.fort_outlined),
              ),
            if (!_royal.protected && selected != null) ...[
              FilledButton.tonal(onPressed: () => _royal.action('strike'), child: const Text('سيف')),
              FilledButton.tonal(onPressed: () => _royal.action('arrow'), child: const Text('سهم')),
              if (!_royal.open)
                FilledButton.tonal(onPressed: () => _royal.action('capture'), child: const Text('أسر')),
            ],
            if (_royal.open)
              IconButton.filledTonal(
                onPressed: () => _royal.voice(context),
                tooltip: _royal.microphone ? 'كتم المايك' : 'تشغيل مايك القافلة',
                icon: Icon(_royal.microphone ? Icons.mic : Icons.mic_off),
              ),
            if (_royal.active && myself?['leader'] == true)
              for (final ally in _royal.riders.where((p) => p['leader'] == true && p['tribe'] != widget.tribeId))
                ActionChip(label: Text('دعم ${ally['name']}'),
                  onPressed: () => _royal.support(ally['tribe'] as String, accept: false)),
            for (final offer in _royal.offers)
              ActionChip(label: const Text('قبول دعم تحالف'),
                onPressed: () => _royal.support(offer, accept: true)),
          ],
          if (myself?['held'] == true) const Chip(label: Text('ملكك أسير')),
          if (respawn > 0) Chip(label: Text('عودتك بعد $respawn ث')),
          if (_royal.open && hold != null) Chip(label: Text('السيطرة بعد $captureTime ث')),
          if (raid?['phase'] == 'won' && _royal.now < (raid!['endsAt'] as int) + 20000)
            const Chip(label: Text('استولى تحالف على القافلة')),
          if (raid?['phase'] == 'expired' && _royal.now < (raid!['endsAt'] as int) + 20000)
            const Chip(label: Text('اختفت القافلة')),
          if (_royal.error case final error?) Chip(label: Text(error)),
        ],
      );
    },
  );

  Widget _roadConvoy() {
    final size = _sceneSize / 17;
    return ValueListenableBuilder<DateTime>(
      valueListenable: _marchFrames,
      builder: (_, now, child) {
        final phase = now.millisecondsSinceEpoch % 120000 / 120000;
        final turn = phase <= .5 ? phase * 2 : (1 - phase) * 2;
        return Positioned(
          left: _palaceArea.center.dx - _palaceArea.width * .95 +
              turn * _palaceArea.width * 1.9 - size / 2,
          top: _palaceArea.bottom + _palaceArea.height * .52,
          width: size,
          height: size,
          child: child!,
        );
      },
      child: Tooltip(
        message: 'قافلة الطريق',
        child: InkWell(
          onTap: () => openConvoyActions(context, tribeId: widget.tribeId),
          child: Column(
            children: [
              Expanded(child: Image.asset(
                'assets/tribes/convoy-wagon.webp',
                fit: BoxFit.contain,
              )),
              const FittedBox(child: Text(
                'قافلة الطريق',
                style: TextStyle(
                  color: Color(0xFFFFE8A3),
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                ),
              )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _marketMarker(WorldCastle castle, TribeMarket market) {
    final castlePoint = _locations[castle.id]!;
    const offsets = [
      Offset(87, 0),
      Offset(-87, 0),
      Offset(65, 53),
      Offset(-65, 53),
      Offset(65, -46),
      Offset(-65, -46),
      Offset(0, 67),
      Offset(0, -95),
    ];
    final groundPoint = offsets
        .map((offset) => castlePoint + offset)
        .where(
          (point) =>
              !_palaceArea.inflate(35).contains(point) &&
              _terrain.canPlaceMarket(point) &&
              _locations.values.every((site) => (site - point).distance > 54),
        )
        .firstOrNull;
    return TribeMarketMapMarker(
      castlePoint: castlePoint,
      groundPoint: groundPoint,
      castleName: castle.name,
      market: market,
      clock: _clock,
      onOpen: () => _openMarket(castle),
    );
  }

  String _mapArtwork(WorldCastle castle) {
    final equipped = CastleSkin.resolve(castle.style, null, castle.equippedSkin);
    if (equipped != null) return CastleSkin.sprite(equipped);
    return TribeCastleTheme.forCastle(castle.style).worldArt;
  }

  Widget _marker(WorldCastle castle, Offset at) {
    const footprint = _castleImageSize;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    final home = castle.tribeId == widget.tribeId;
    final active = castle.id == _selectedId;
    final highlighted = active || _hoveredCastle == castle.id;
    const accent = Color(0xFFFFCF62);
    final newNajdiArt = castle.style == 1 && castle.equippedSkin == null;
    final level = math.max(1, castle.hallLevel ?? 1);
    final skin = CastleSkin.resolve(castle.style, level, castle.equippedSkin);
    final marker = Semantics(
      button: true,
      selected: active,
      label: home ? 'قلعتك، ${castle.name}' : castle.name,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hoveredCastle = castle.id),
        onExit: (_) {
          if (_hoveredCastle == castle.id) {
            setState(() => _hoveredCastle = null);
          }
        },
        child: GestureDetector(
          onTap: () => _select(castle, focus: true),
          behavior: HitTestBehavior.opaque,
          child: Column(
            children: [
              SizedBox.square(
                dimension: footprint,
                child: AnimatedScale(
                  scale: highlighted ? 1.38 : 1.25,
                  duration: duration,
                  alignment: Alignment.bottomCenter,
                  curve: Curves.easeOut,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Container(
                        width: 108,
                        height: 28,
                        decoration: const BoxDecoration(
                          gradient: RadialGradient(
                            colors: [Color(0xD9000000), Color(0x0023170D)],
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        duration: duration,
                        opacity: highlighted ? 1 : 0,
                        child: Container(
                          width: footprint * .90,
                          height: footprint * .34,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(color: accent, width: 1.8),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: .45),
                                blurRadius: 15,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!newNajdiArt && skin == null && level >= 3)
                        for (final side in level >= 6 ? [-1.0, 1.0] : [1.0])
                          Align(
                            alignment: Alignment(side, .84),
                            child: Image.asset(
                              'assets/tribes/royal-watchtower.webp',
                              width: 27,
                              height: 33,
                              excludeFromSemantics: true,
                            ),
                          ),
                      if (!newNajdiArt && skin == null && level >= 10)
                        Positioned(
                          bottom: 7,
                          left: 12,
                          right: 12,
                          child: Divider(color: accent, thickness: 2),
                        ),
                      ColorFiltered(
                        colorFilter: const ColorFilter.matrix([
                          1.08,
                          0,
                          0,
                          0,
                          -10,
                          0,
                          1.08,
                          0,
                          0,
                          -10,
                          0,
                          0,
                          1.08,
                          0,
                          -10,
                          0,
                          0,
                          0,
                          1,
                          0,
                        ]),
                        child: Image.asset(
                          _mapArtwork(castle),
                          width: footprint - (newNajdiArt ? 3 : 10),
                          height: footprint - (newNajdiArt ? 3 : 12),
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          errorBuilder: (_, error, stack) =>
                              Icon(Icons.castle, color: accent, size: 64),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CastleNameplate(
                name: castle.name,
                level: level,
                secondary: castle.secondary,
                showName: false,
              ),
            ],
          ),
        ),
      ),
    );
    return Positioned(
      key: ValueKey(castle.id),
      left: at.dx - footprint / 2,
      top: at.dy - footprint,
      width: footprint,
      child: marker,
    );
  }
}

class _MarchOverlay extends StatelessWidget {
  const _MarchOverlay({
    required this.route,
    required this.terrain,
    required this.march,
    required this.now,
    required this.frames,
    required this.transform,
    required this.viewport,
    required this.defensiveFire,
  });

  final TribeMarchPath route;
  final TribeWorldTerrain terrain;
  final TribeMarch march;
  final DateTime now;
  final ValueNotifier<DateTime> frames;
  final TransformationController transform;
  final Size viewport;
  final bool defensiveFire;

  @override
  Widget build(BuildContext context) {
    final to = route.to;
    final ageMs = now.difference(march.sentAt).inMilliseconds;
    final finishMs = march.travelSeconds * 1000;
    if (ageMs >= finishMs) {
      if (!march.isAttack ||
          ageMs >= finishMs + TribeMarch.impactSeconds * 1000)
        return const SizedBox.shrink();
      final visible = Rect.fromPoints(
        transform.toScene(Offset.zero),
        transform.toScene(viewport.bottomRight(Offset.zero)),
      ).inflate(CastleBattleEffect.width);
      if (!visible.contains(to)) return const SizedBox.shrink();
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: to.dx - CastleBattleEffect.anchor.dx,
            top: to.dy - CastleBattleEffect.anchor.dy,
            child: CastleBattleEffect(
              frames: frames,
              startedAt: march.sentAt.add(Duration(seconds: march.travelSeconds)),
              attackDirection: route.directionAt(1),
              defensiveFire: defensiveFire,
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
            frames: frames,
            transform: transform,
            viewport: viewport,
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
