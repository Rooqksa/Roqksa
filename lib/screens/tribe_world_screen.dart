// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/tribe_world_service.dart';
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
  late final _castles = _service.castles();
  late final _home = _service.castle(widget.tribeId);
  late final Stream<TribeMarch?>? _march = widget.canCommand
      ? _service.march(widget.tribeId)
      : null;
  final _transform = TransformationController();
  final _clock = ValueNotifier(DateTime.now());
  late final Timer _ticker;
  WorldCastle? _selected;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(milliseconds: 150),
      (_) => _clock.value = DateTime.now(),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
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
      await _perform(
        () => _service.dispatch(widget.tribeId, target.id, MarchMode.attack),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('خريطة العالم'),
        actions: [
          IconButton(
            tooltip: 'إعادة ضبط الخريطة',
            icon: const Icon(Icons.center_focus_strong_outlined),
            onPressed: () => _transform.value = Matrix4.identity(),
          ),
        ],
      ),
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
            final castles = {
              for (final castle in world.data!) castle.id: castle,
              if (home.data case final WorldCastle castle) castle.id: castle,
            }.values.toList();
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
                  Expanded(child: _map(castles, march.data)),
                  if (castles.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('تظهر القلاع هنا بعد انضمام قادة القبائل.'),
                    )
                  else
                    _selector(castles),
                  if (_selected case final WorldCastle castle)
                    if (castles.any((entry) => entry.id == castle.id))
                      ValueListenableBuilder(
                        valueListenable: _clock,
                        builder: (_, now, child) => _actions(
                          castle,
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

  Widget _selector(List<WorldCastle> castles) => SizedBox(
    height: 56,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: castles.length,
      separatorBuilder: (_, index) => const SizedBox(width: 8),
      itemBuilder: (_, index) {
        final entry = castles[index];
        return ChoiceChip(
          label: Text(entry.name, overflow: TextOverflow.ellipsis),
          selected: entry.id == _selected?.id,
          onSelected: (_) => setState(() => _selected = entry),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          OutlinedButton.icon(
            onPressed: castle.id == widget.tribeId
                ? null
                : () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TribeScreen(id: castle.id),
                    ),
                  ),
            icon: const Icon(Icons.castle_outlined),
            label: const Text('زيارة القبيلة'),
          ),
          if (widget.canCommand && castle.id != widget.tribeId) ...[
            OutlinedButton.icon(
              onPressed: eligible
                  ? () => _perform(
                      () => _service.dispatch(
                        widget.tribeId,
                        castle.id,
                        MarchMode.scout,
                      ),
                    )
                  : null,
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

  Widget _map(List<WorldCastle> castles, TribeMarch? march) => LayoutBuilder(
    builder: (context, bounds) {
      final size = math.min(bounds.maxWidth, bounds.maxHeight);
      if (size <= 0) return const SizedBox.shrink();
      final locations = <String, Offset>{
        for (var i = 0; i < castles.length; i++)
          castles[i].id: _position(i, size),
      };
      final origin = locations[widget.tribeId];
      final destination = locations[march?.target];
      return InteractiveViewer(
        transformationController: _transform,
        boundaryMargin: const EdgeInsets.all(70),
        minScale: .65,
        maxScale: 4,
        constrained: false,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/tribes/world-terrain.webp',
                  fit: BoxFit.cover,
                  semanticLabel: 'تضاريس خريطة العالم',
                ),
              ),
              for (final castle in castles)
                _marker(castle, locations[castle.id]!),
              if (march != null && origin != null && destination != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder(
                      valueListenable: _clock,
                      builder: (_, now, child) => _MarchOverlay(
                        from: origin,
                        to: destination,
                        march: march,
                        now: now,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Offset _position(int index, double size) {
    final slot = (index * 17 + 6) % 48;
    return Offset(size * ((slot % 6 + .5) / 6), size * ((slot ~/ 6 + .5) / 8));
  }

  Widget _marker(WorldCastle castle, Offset at) => Positioned(
    left: at.dx - 34,
    top: at.dy - 32,
    width: 68,
    child: Tooltip(
      message: castle.name,
      child: Material(
        color: _selected?.id == castle.id
            ? const Color(0xFF56335B)
            : const Color(0xED261A31),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(
            color: castle.id == widget.tribeId
                ? Colors.cyanAccent
                : Colors.amber.shade300,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _selected = castle),
          child: Column(
            children: [
              Image.asset(
                'assets/tribes/design-${castle.style}.webp',
                width: 66,
                height: 42,
                fit: BoxFit.cover,
              ),
              Padding(
                padding: const EdgeInsets.all(2),
                child: Text(
                  castle.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _MarchOverlay extends StatelessWidget {
  const _MarchOverlay({
    required this.from,
    required this.to,
    required this.march,
    required this.now,
  });

  final Offset from;
  final Offset to;
  final TribeMarch march;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final ageMs = now.difference(march.sentAt).inMilliseconds;
    final finishMs = march.travelSeconds * 1000;
    if (ageMs >= finishMs) {
      if (!march.isAttack || ageMs >= finishMs + 20000)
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
    final progress = (ageMs / finishMs).clamp(0.0, 1.0);
    final color = march.isAttack ? Colors.amberAccent : Colors.tealAccent;
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _RoutePainter(from, to, color)),
        ),
        if (!march.isAttack || (march.units['cavalry'] ?? 0) > 0)
          _traveler(progress, 'world-horse', 36),
        if (march.isAttack && (march.units['catapults'] ?? 0) > 0)
          _traveler(math.max(0, progress - .07), 'world-catapult', 33),
        if (march.isAttack &&
            ((march.units['infantry'] ?? 0) + (march.units['archers'] ?? 0)) >
                0)
          _traveler(math.max(0, progress - .14), 'world-infantry', 29),
      ],
    );
  }

  Widget _traveler(double progress, String sprite, double size) {
    final at = Offset.lerp(from, to, progress)!;
    final bob = math.sin(now.millisecondsSinceEpoch / 160 + size) * 2;
    return Positioned(
      left: at.dx - size / 2,
      top: at.dy - size / 2 + bob,
      child: Image.asset(
        'assets/tribes/$sprite.webp',
        width: size,
        height: size,
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.from, this.to, this.color);

  final Offset from;
  final Offset to;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final count = math.max(2, ((to - from).distance / 7).round());
    final paint = Paint()..color = color;
    for (var i = 0; i <= count; i++) {
      canvas.drawCircle(Offset.lerp(from, to, i / count)!, 1.6, paint);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) =>
      from != oldDelegate.from ||
      to != oldDelegate.to ||
      color != oldDelegate.color;
}
