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

  static const _royalBuildings = {
    CityBuilding.hall: Offset(.65, .24),
    CityBuilding.barracks: Offset(.77, .43),
    CityBuilding.warehouse: Offset(.80, .59),
    CityBuilding.farm: Offset(.22, .43),
    CityBuilding.lumberyard: Offset(.24, .29),
    CityBuilding.quarry: Offset(.20, .62),
    CityBuilding.stable: Offset(.32, .75),
    CityBuilding.workshop: Offset(.70, .76),
  };
  static const _plots = [
    Offset(.48, .38),
    Offset(.64, .49),
    Offset(.36, .49),
    Offset(.50, .605),
    Offset(.40, .81),
    Offset(.57, .84),
  ];

  final _camera = TransformationController();
  int? _selectedPlot;
  CityBuilding? _preview;

  Size? _viewport;
  bool _walking = false;

  double _minimumZoom(Size viewport) => widget.royalInterior
      ? math.max(viewport.width, viewport.height) / _size
      : .38;

  double _maximumZoom(Size viewport) =>
      math.max(2.8, _minimumZoom(viewport) * 2.6);

  void _center({Offset? at, double? zoom}) {
    final viewport = _viewport;
    if (viewport == null) return;
    final center = viewport.center(Offset.zero);
    final point = at ?? const Offset(_size / 2, _size / 2);
    final minimum = _minimumZoom(viewport);
    final initial = widget.royalInterior
        ? minimum * 1.06
        : math
              .max(viewport.width / 500, viewport.height / 600)
              .clamp(.45, 1.65);
    final scale = (zoom ?? initial)
        .clamp(minimum, _maximumZoom(viewport))
        .toDouble();
    final requested = center - point * scale;
    final translation = widget.royalInterior
        ? Offset(
            requested.dx
                .clamp(math.min(0, viewport.width - _size * scale), 0)
                .toDouble(),
            requested.dy
                .clamp(math.min(0, viewport.height - _size * scale), 0)
                .toDouble(),
          )
        : requested;
    _camera.value = Matrix4.diagonal3Values(scale, scale, scale)
      ..setTranslationRaw(translation.dx, translation.dy, 0);
  }

  void _zoom(double factor) {
    final viewport = _viewport;
    if (viewport == null) return;
    _center(
      at: _camera.toScene(viewport.center(Offset.zero)),
      zoom: _camera.value.getMaxScaleOnAxis() * factor,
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
            minScale: _minimumZoom(viewport),
            maxScale: _maximumZoom(viewport),
            boundaryMargin: widget.royalInterior
                ? EdgeInsets.zero
                : const EdgeInsets.all(280),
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
          if (widget.royalInterior)
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: _cameraControls(),
                  ),
                  if (picking) _buildTray(city, plot),
                ],
              ),
            )
          else
            PositionedDirectional(
              bottom: 8,
              start: 8,
              child: Column(children: _cameraControls()),
            ),
        ],
      );
    },
  );

  List<Widget> _cameraControls() => [
    _control(
      'تجوّل ثلاثي الأبعاد',
      Icons.directions_walk,
      () => setState(() => _walking = true),
    ),
    _control('توسيط القلعة', Icons.center_focus_strong, _center),
    _control('تقريب', Icons.add, () => _zoom(1.25)),
    _control('إبعاد', Icons.remove, () => _zoom(.8)),
  ];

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
        : building == null
        ? 'أرض للبناء ${index + 1}'
        : '${building.label} · ${city.level(building)}';
    final canSelect =
        widget.onBuild != null &&
        city.upgrade == null &&
        CityBuilding.values.any(
          (item) =>
              item.expansion &&
              item.reservedPlot == null &&
              city.level(item) == 0 &&
              city.level(CityBuilding.hall) >= item.minimumHall,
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
              if (existing != null)
                _buildingShadow(bottom: 9, width: 52, height: 14),
              if (art != null)
                Positioned(
                  bottom: 9,
                  left: 2,
                  right: 2,
                  height: 68,
                  child: Opacity(
                    opacity: existing != null ? 1 : .55,
                    child: Image.asset(
                      art.artwork,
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
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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
                  if (item.expansion &&
                      item.reservedPlot == null &&
                      city.level(item) == 0 &&
                      city.level(CityBuilding.hall) >= item.minimumHall)
                    ChoiceChip(
                      avatar: Image.asset(
                        item.artwork,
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

  Widget _buildingShadow({
    required double bottom,
    required double width,
    required double height,
  }) => Positioned(
    bottom: bottom,
    width: width,
    height: height,
    child: const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [Color(0x9C2A180F), Color(0x002A180F)],
        ),
      ),
    ),
  );

  Widget _building(CityBuilding building, TribeCity city) {
    final position =
        (widget.royalInterior
            ? _royalBuildings[building]!
            : _locations[building.index]) *
        _size;
    final hasArt = widget.royalInterior && building != CityBuilding.hall;
    final level = city.level(building);
    final improving = city.upgrade?.building == building;
    return Positioned(
      left: position.dx - 58,
      top: position.dy - (widget.royalInterior ? 72 : 47),
      width: 116,
      height: widget.royalInterior ? 102 : 88,
      child: Semantics(
        button: true,
        label:
            '${building.label}، ${building == CityBuilding.hall ? CastleRank.label(level) : 'المستوى $level'}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onBuilding!(building),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              if (hasArt) _buildingShadow(bottom: 19, width: 72, height: 20),
              if (hasArt)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 19,
                  height: 81,
                  child: Image.asset(
                    building.artwork,
                    alignment: Alignment.bottomCenter,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: improving
                      ? const Color(0xFFF2C269)
                      : const Color(0xFA321019),
                  border: Border.all(color: const Color(0xFFCCAA6C)),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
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
                      fontSize: widget.royalInterior ? 13 : 12,
                      fontWeight: FontWeight.w700,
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
        ..color = highlight ? const Color(0x604BA044) : const Color(0x50432217),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..color = highlight ? const Color(0xFFB4F09D) : const Color(0xFFFFDE9F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 2.5 : 1.5,
    );
  }

  @override
  bool shouldRepaint(_PlotOutline oldDelegate) =>
      oldDelegate.highlight != highlight;
}
