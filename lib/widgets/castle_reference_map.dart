// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';

/// Coordinates are measured against the supplied castle illustration.
class CastleReferenceMap extends StatefulWidget {
  const CastleReferenceMap({
    super.key,
    required this.city,
    required this.clock,
    required this.onBuilding,
    required this.onLandmark,
    this.onBuildings,
  });

  final TribeCity? city;
  final ValueListenable<DateTime> clock;
  final ValueChanged<CityBuilding> onBuilding;
  final ValueChanged<String> onLandmark;
  final VoidCallback? onBuildings;

  @override
  State<CastleReferenceMap> createState() => _CastleReferenceMapState();
}

class _CastleReferenceMapState extends State<CastleReferenceMap> {
  final _camera = TransformationController();

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _zoom(Size viewport, double factor) {
    final oldScale = _camera.value.getMaxScaleOnAxis();
    final scale = (oldScale * factor).clamp(1.0, 4.0).toDouble();
    if (scale == oldScale) return;
    final center = Offset(
      viewport.width / 2,
      math.min(viewport.height, viewport.width * _mapHeight / _mapWidth) / 2,
    );
    final translate = center - _camera.toScene(center) * scale;
    _camera.value = Matrix4.diagonal3Values(scale, scale, scale)
      ..setTranslationRaw(
        translate.dx.clamp(viewport.width * (1 - scale), 0).toDouble(),
        translate.dy.clamp(viewport.height * (1 - scale), 0).toDouble(),
        0,
      );
  }

  static const artwork = 'assets/tribes/castle-interior-reference.jpg';
  static const _mapWidth = 1180.0;
  static const _mapTop = 126.0;
  static const _mapHeight = 1458.0 - _mapTop;

  static const _sites = <_Site>[
    _Site(
      'قصر الإمارة',
      CityBuilding.hall,
      Rect.fromLTWH(268, 103, 635, 481),
      badge: Offset(589, 506),
    ),
    _Site(
      'ثكنة المشاة',
      CityBuilding.barracks,
      Rect.fromLTWH(33, 472, 249, 220),
      badge: Offset(167, 499),
    ),
    _Site(
      'الحظائر',
      CityBuilding.stable,
      Rect.fromLTWH(239, 577, 264, 220),
      badge: Offset(368, 605),
    ),
    _Site(
      'برج المراقبة',
      CityBuilding.watchtower,
      Rect.fromLTWH(880, 479, 256, 219),
      badge: Offset(1002, 506),
    ),
    _Site(
      'الأكاديمية',
      CityBuilding.academy,
      Rect.fromLTWH(651, 572, 241, 219),
      badge: Offset(791, 609),
    ),
    _Site(
      'ميدان الرماية',
      CityBuilding.archeryRange,
      Rect.fromLTWH(28, 705, 255, 206),
      badge: Offset(151, 730),
    ),
    _Site(
      'مركز الأبحاث',
      CityBuilding.eliteAcademy,
      Rect.fromLTWH(443, 692, 230, 220),
      badge: Offset(581, 721),
    ),
    _Site(
      'الحداد',
      CityBuilding.workshop,
      Rect.fromLTWH(865, 711, 264, 190),
      badge: Offset(998, 737),
    ),
    _Site(
      'المستشفى',
      null,
      Rect.fromLTWH(243, 831, 261, 209),
      badge: Offset(368, 849),
    ),
    _Site(
      'المخازن',
      CityBuilding.warehouse,
      Rect.fromLTWH(654, 831, 254, 214),
      badge: Offset(780, 850),
    ),
    _Site(
      'السوق',
      CityBuilding.market,
      Rect.fromLTWH(622, 997, 125, 94),
      badge: Offset(670, 1002),
      caption: Offset(682, 1071),
    ),
    _Site('سور القلعة', null, Rect.fromLTWH(426, 1082, 327, 229)),
    _Site(
      'المزارع',
      CityBuilding.farm,
      Rect.fromLTWH(0, 1113, 171, 176),
      badge: Offset(95, 1137),
    ),
    _Site(
      'المزارع',
      CityBuilding.farm,
      Rect.fromLTWH(147, 1198, 183, 177),
      badge: Offset(238, 1219),
    ),
    _Site(
      'المزارع',
      CityBuilding.farm,
      Rect.fromLTWH(286, 1277, 218, 175),
      badge: Offset(395, 1300),
    ),
    _Site(
      'مناشر الخشب',
      CityBuilding.lumberyard,
      Rect.fromLTWH(694, 1280, 182, 169),
      badge: Offset(783, 1301),
    ),
    _Site(
      'مناجم الحديد',
      null,
      Rect.fromLTWH(846, 1193, 170, 175),
      badge: Offset(942, 1219),
    ),
    _Site(
      'مقالع الحجر',
      CityBuilding.quarry,
      Rect.fromLTWH(1002, 1117, 175, 173),
      badge: Offset(1092, 1137),
    ),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = constraints.biggest;
      return Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: const Color(0xFF33291C),
            child: InteractiveViewer(
              transformationController: _camera,
              maxScale: 4,
              boundaryMargin: const EdgeInsets.all(16),
              child: _map(),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 10,
            child: ValueListenableBuilder(
              valueListenable: _camera,
              builder: (context, matrix, _) {
                final scale = matrix.getMaxScaleOnAxis();
                return Row(
                  children: [
                    _cameraButton(
                      Icons.remove,
                      'تصغير خريطة القلعة',
                      scale <= 1 ? null : () => _zoom(viewport, .8),
                    ),
                    const SizedBox(width: 6),
                    _cameraButton(
                      Icons.add,
                      'تكبير خريطة القلعة',
                      scale >= 4 ? null : () => _zoom(viewport, 1.25),
                    ),
                  ],
                );
              },
            ),
          ),
          if (widget.onBuildings case final openBuildings?)
            Positioned(
              left: 12,
              bottom: 10,
              child: FilledButton.tonalIcon(
                onPressed: openBuildings,
                icon: const Icon(Icons.location_city_outlined),
                label: const Text('كل المباني'),
              ),
            ),
        ],
      );
    },
  );

  Widget _cameraButton(IconData icon, String label, VoidCallback? onPressed) =>
      IconButton.filledTonal(
        icon: Icon(icon),
        tooltip: label,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF342819),
          foregroundColor: const Color(0xFFFFE0A0),
        ),
      );

  Widget _map() => Align(
    alignment: Alignment.topCenter,
    child: FittedBox(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: _mapWidth,
        height: _mapHeight,
        child: Stack(
          children: [
            const Positioned(
              top: -_mapTop,
              left: 0,
              width: 1227,
              height: 1631,
              child: ClipPath(
                clipper: _CastleArtworkClipper(),
                child: Image(
                  image: AssetImage(artwork),
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            if (widget.city case final town?) ...[
              for (final site in _sites) _target(site, town),
              for (final site in _sites)
                if (site.badge case final badge?) _level(site, badge, town),
              for (final site in _sites)
                if (site.caption case final at?)
                  Positioned(
                    left: at.dx - 48,
                    top: at.dy - _mapTop - 14,
                    width: 96,
                    height: 28,
                    child: IgnorePointer(child: _tag(site.label)),
                  ),
              // Replace the baked countdown and caption with the live label.
              Positioned(
                left: 703,
                top: 727 - _mapTop,
                width: 166,
                height: 56,
                child: IgnorePointer(child: _timer(town, CityBuilding.academy)),
              ),
              if (town.upgrade case final job?)
                for (final site in _sites)
                  if (site.building == job.building &&
                      site.building != CityBuilding.academy &&
                      site.label != 'المزارع')
                    Positioned(
                      left: site.area.center.dx - 65,
                      top: site.area.bottom - _mapTop - 41,
                      width: 130,
                      height: 32,
                      child: IgnorePointer(child: _timer(town, job.building)),
                    ),
              if (town.upgrade?.building != CityBuilding.eliteAcademy)
                Positioned(
                  left: 520,
                  top: 878 - _mapTop,
                  width: 132,
                  height: 29,
                  child: IgnorePointer(child: _tag('مركز الأبحاث')),
                ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _target(_Site site, TribeCity town) {
    final building = site.building;
    final level = building == null ? null : town.level(building);
    return Positioned.fromRect(
      rect: site.area.shift(const Offset(0, -_mapTop)),
      child: Semantics(
        button: true,
        label: level == null
            ? site.label
            : level == 0
            ? '${site.label} · غير مبني'
            : '${site.label} · مستوى $level',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => building == null
              ? widget.onLandmark(site.label)
              : widget.onBuilding(building),
        ),
      ),
    );
  }

  Widget _level(_Site site, Offset badge, TribeCity town) {
    final building = site.building;
    final upgrade = town.upgrade;
    final active = building != null && upgrade?.building == building;
    final level = building == null ? 0 : town.level(building);
    return Positioned(
      left: badge.dx - 31,
      top: badge.dy - _mapTop - 30,
      width: 62,
      height: 62,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment.topLeft,
              colors: [Color(0xFF6B522C), Color(0xFF2F2210)],
            ),
            border: Border.all(color: const Color(0xFFE5BD60), width: 3),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 7)],
          ),
          child: Center(
            child: active && building != CityBuilding.academy
                ? const Icon(
                    Icons.construction_rounded,
                    size: 30,
                    color: Color(0xFFFFE08F),
                  )
                : Text(
                    level == 0 ? (building == null ? '–' : '+') : '$level',
                    style: const TextStyle(
                      color: Color(0xFFFFF2CA),
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _timer(TribeCity town, CityBuilding building) {
    final upgrade = town.upgrade;
    if (upgrade == null || upgrade.building != building)
      return _tag('الأكاديمية');
    return ValueListenableBuilder(
      valueListenable: widget.clock,
      builder: (context, now, _) {
        final seconds = upgrade.remaining(now).inSeconds;
        String part(int value) => '$value'.padLeft(2, '0');
        return _tag(
          '${part(seconds ~/ 3600)}:${part(seconds ~/ 60 % 60)}:${part(seconds % 60)}',
        );
      },
    );
  }

  Widget _tag(String label) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF3C3224),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Center(
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFFFFF2CA),
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        textDirection: TextDirection.ltr,
      ),
    ),
  );
}

/// Excludes the original portrait and the corner of the old navigation globe.
class _CastleArtworkClipper extends CustomClipper<Path> {
  const _CastleArtworkClipper();

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addRect(const Rect.fromLTRB(0, 0, 118, 180))
    ..addRect(const Rect.fromLTRB(0, 1420, 163, 1631));

  @override
  bool shouldReclip(covariant _CastleArtworkClipper oldClipper) => false;
}

class _Site {
  const _Site(this.label, this.building, this.area, {this.badge, this.caption});
  final String label;
  final CityBuilding? building;
  final Rect area;
  final Offset? badge;
  final Offset? caption;
}
