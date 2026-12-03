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
  });

  final int castle;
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

  final _camera = TransformationController();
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
                      'assets/tribes/city-theme-${widget.castle}.webp',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      semanticLabel: 'خريطة القلعة',
                    ),
                  ),
                  if (widget.city != null && widget.onBuilding != null)
                    for (final building in CityBuilding.values)
                      _building(building, widget.city!),
                ],
              ),
            ),
          ),
          PositionedDirectional(
            bottom: 8,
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

  Widget _building(CityBuilding building, TribeCity city) {
    final position = _locations[building.index] * _size;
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
