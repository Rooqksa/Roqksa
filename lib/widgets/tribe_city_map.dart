// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import 'tribe_city_walk.dart';

class TribeCityMap extends StatefulWidget {
  const TribeCityMap({
    super.key,
    required this.castle,
    this.city,
    this.onBuilding,
    this.royalInterior = false,
    this.onBuild,
  });

  final int castle;
  final bool royalInterior;
  final void Function(CityBuilding building, int plot)? onBuild;
  final TribeCity? city;
  final ValueChanged<CityBuilding>? onBuilding;

  @override
  State<TribeCityMap> createState() => _TribeCityMapState();
}

class _TribeCityMapState extends State<TribeCityMap> {
  static const _size = 560.0;
  static const _locations = [
    Offset(.51, .235),
    Offset(.20, .25),
    Offset(.80, .26),
    Offset(.18, .65),
    Offset(.19, .44),
    Offset(.50, .72),
    Offset(.79, .46),
    Offset(.79, .655),
  ];

  static const _royalBuildings = [
    Offset(.67, .205),
    Offset(.85, .465),
    Offset(.86, .63),
    Offset(.23, .49),
    Offset(.13, .29),
    Offset(.17, .66),
    Offset(.25, .78),
    Offset(.85, .605),
  ];
  static const _plots = [
    Offset(.48, .38),
    Offset(.64, .49),
    Offset(.36, .49),
    Offset(.50, .605),
  ];

  final _camera = TransformationController();
  int? _selectedPlot;
  CityBuilding? _preview;

  Size? _viewport;
  bool _walking = false;

  void _center({Offset? at, double? zoom}) {
    final viewport = _viewport;
    if (viewport == null) return;
    final center = viewport.center(Offset.zero);
    final point = at ?? const Offset(_size / 2, _size / 2);
    final scale =
        zoom ??
        math.max(viewport.width / 500, viewport.height / 600).clamp(.45, 1.65);
    _camera.value = Matrix4.diagonal3Values(scale, scale, scale)
      ..setTranslationRaw(
        center.dx - point.dx * scale,
        center.dy - point.dy * scale,
        0,
      );
  }

  void _zoom(double factor) {
    final viewport = _viewport;
    if (viewport == null) return;
    final center = _camera.toScene(viewport.center(Offset.zero));
    _center(
      at: center,
      zoom: (_camera.value.getMaxScaleOnAxis() * factor).clamp(.38, 2.8),
    );
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _walking
      ? TribeCityWalk(
          castle: widget.castle,
          city: widget.city,
          onBuilding: widget.onBuilding,
          onMap: () => setState(() => _walking = false),
        )
      : _overview();

  Widget _overview() => LayoutBuilder(
    builder: (context, bounds) {
      final viewport = Size(bounds.maxWidth, bounds.maxHeight);
      if (viewport.isEmpty) return const SizedBox.shrink();
      if (_viewport != viewport) {
        final old = _viewport;
        _viewport = viewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _viewport != viewport) return;
          if (old == null) {
            _center();
          } else {
            _center(
              at: _camera.toScene(old.center(Offset.zero)),
              zoom: _camera.value.getMaxScaleOnAxis(),
            );
          }
        });
      }
      final city = widget.city;
      final plot = _selectedPlot;
      final picking =
          widget.royalInterior &&
          widget.onBuild != null &&
          city != null &&
          city.upgrade == null &&
          plot != null &&
          city.buildingAt(plot) == null;
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF29251E)),
          InteractiveViewer(
            transformationController: _camera,
            minScale: .38,
            maxScale: 2.8,
            boundaryMargin: const EdgeInsets.all(280),
            constrained: false,
            child: SizedBox.square(
              dimension: _size,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      widget.royalInterior
                          ? 'assets/tribes/royal-interior.webp'
                          : 'assets/tribes/city-theme-${widget.castle}.webp',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      semanticLabel: 'خريطة القلعة',
                    ),
                  ),
                  if (city != null && widget.onBuilding != null) ...[
                    for (final building in CityBuilding.values)
                      if (!building.expansion) _building(building, city),
                    if (widget.royalInterior)
                      for (var index = 0; index < _plots.length; index++)
                        _plot(index, city, picking && index == plot),
                  ],
                ],
              ),
            ),
          ),
          PositionedDirectional(
            bottom: picking ? 182 : 8,
            start: 8,
            child: Column(
              children: [
                _control(
                  'تجوّل ثلاثي الأبعاد',
                  Icons.directions_walk,
                  () => setState(() => _walking = true),
                ),
                _control('توسيط القلعة', Icons.center_focus_strong, _center),
                _control('تقريب', Icons.add, () => _zoom(1.25)),
                _control('إبعاد', Icons.remove, () => _zoom(.8)),
              ],
            ),
          ),
          if (picking)
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: _buildTray(city, plot),
            ),
        ],
      );
    },
  );

  Widget _control(String label, IconData icon, VoidCallback tap) =>
      IconButton.filledTonal(
        onPressed: tap,
        tooltip: label,
        icon: Icon(icon),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xED2B241C),
          foregroundColor: const Color(0xFFFFE2A0),
        ),
      );

  Widget _plot(int index, TribeCity city, bool selected) {
    final position = _plots[index] * _size;
    final existing = city.buildingAt(index);
    final job = city.upgrade;
    final constructing = job != null && job.fromLevel == 0 && job.plot == index;
    final building = existing ?? (constructing ? job.building : null);
    final art = building ?? (selected ? _preview : null);
    final label = constructing
        ? '${job.building.label} · قيد البناء'
        : building?.label ?? 'أرض للبناء ${index + 1}';
    final canSelect =
        widget.onBuild != null &&
        city.upgrade == null &&
        CityBuilding.values.any(
          (item) => item.expansion && city.level(item) == 0,
        );
    void tap() {
      if (existing != null) {
        widget.onBuilding?.call(existing);
      } else if (canSelect) {
        setState(() {
          _selectedPlot = index;
          _preview = null;
        });
      }
    }

    return Positioned(
      left: position.dx - 39,
      top: position.dy - 49,
      width: 78,
      height: 76,
      child: Semantics(
        button: existing != null || canSelect,
        label: label,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: existing != null || canSelect ? tap : null,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CustomPaint(
                  size: const Size(78, 37),
                  painter: _PlotOutline(selected || constructing),
                ),
              ),
              if (art != null)
                Positioned(
                  bottom: 9,
                  left: 2,
                  right: 2,
                  height: 68,
                  child: Opacity(
                    opacity: existing != null ? 1 : .55,
                    child: Image.asset(
                      'assets/tribes/royal-${art.name}.webp',
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              if (building != null)
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: const Color(0xED310C16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFFFEAC5),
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
  }

  Widget _buildTray(TribeCity city, int plot) {
    final preview = _preview;
    final ready = preview != null && city.canUpgrade(preview, plot: plot);
    return Material(
      color: const Color(0xF3340D1A),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFC39357)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('اختر المبنى')),
                IconButton(
                  tooltip: 'إغلاق البناء',
                  onPressed: () => setState(() {
                    _preview = null;
                    _selectedPlot = null;
                  }),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Wrap(
              spacing: 5,
              children: [
                for (final item in CityBuilding.values)
                  if (item.expansion && city.level(item) == 0)
                    ChoiceChip(
                      avatar: Image.asset(
                        'assets/tribes/royal-${item.name}.webp',
                        excludeFromSemantics: true,
                      ),
                      label: Text(item.label),
                      selected: preview == item,
                      onSelected: (_) => setState(() => _preview = item),
                    ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: ready ? () => widget.onBuild!(preview, plot) : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE9BC77),
                  foregroundColor: const Color(0xFF310D18),
                ),
                child: const Text('بناء'),
              ),
            ),
            if (preview != null && !ready)
              const Text('الموارد الحالية لا تكفي للبناء.'),
          ],
        ),
      ),
    );
  }

  Widget _building(CityBuilding building, TribeCity city) {
    final positions = widget.royalInterior ? _royalBuildings : _locations;
    final position = positions[building.index] * _size;
    final level = city.level(building);
    final improving = city.upgrade?.building == building;
    return Positioned(
      left: position.dx - 58,
      top: position.dy - 47,
      width: 116,
      height: 88,
      child: Semantics(
        button: true,
        label: '${building.label}، المستوى $level',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onBuilding!(building),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: improving
                    ? const Color(0xFFF2C269)
                    : const Color(0xED2B241C),
                border: Border.all(color: const Color(0xFFCCAA6C)),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  improving
                      ? '${building.label} · قيد الترقية'
                      : '${building.label} · $level',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: improving
                        ? const Color(0xFF2E2210)
                        : const Color(0xFFFFEAC5),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlotOutline extends CustomPainter {
  const _PlotOutline(this.highlight);

  final bool highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = Path()
      ..moveTo(size.width / 2, 1)
      ..lineTo(size.width - 1, size.height / 2)
      ..lineTo(size.width / 2, size.height - 1)
      ..lineTo(1, size.height / 2)
      ..close();
    canvas.drawPath(
      shape,
      Paint()
        ..color = highlight ? const Color(0x604BA044) : const Color(0x2B43251A),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..color = highlight ? const Color(0xFFB4F09D) : const Color(0xFFD1AB7A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 2 : 1,
    );
  }

  @override
  bool shouldRepaint(_PlotOutline oldDelegate) =>
      oldDelegate.highlight != highlight;
}
