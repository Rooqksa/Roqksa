// ignore_for_file: deprecated_member_use

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';

/// Coordinates are measured against the supplied castle illustration.
class CastleReferenceMap extends StatelessWidget {
  const CastleReferenceMap({
    super.key,
    required this.city,
    required this.clock,
    required this.onBuilding,
    required this.onLandmark,
  });

  static const artwork = 'assets/tribes/IMG_4879.jpeg';
  static const _mapTop = 149.0;
  static const _mapHeight = 1504.0 - _mapTop;

  final TribeCity? city;
  final ValueListenable<DateTime> clock;
  final ValueChanged<CityBuilding> onBuilding;
  final ValueChanged<String> onLandmark;

  static const _sites = <_Site>[
    _Site(
      'قصر الإمارة',
      CityBuilding.hall,
      Rect.fromLTWH(390, 350, 450, 340),
      badge: Offset(619, 638),
    ),
    _Site(
      'ثكنة المشاة',
      CityBuilding.barracks,
      Rect.fromLTWH(230, 625, 190, 150),
      badge: Offset(329, 633),
    ),
    _Site(
      'الحظائر',
      CityBuilding.stable,
      Rect.fromLTWH(375, 700, 190, 135),
      badge: Offset(466, 705),
    ),
    _Site(
      'برج المراقبة',
      CityBuilding.watchtower,
      Rect.fromLTWH(810, 630, 190, 150),
      badge: Offset(901, 637),
    ),
    _Site(
      'الأكاديمية',
      CityBuilding.academy,
      Rect.fromLTWH(675, 705, 165, 125),
      badge: Offset(757, 708),
    ),
    _Site(
      'ميدان الرماية',
      CityBuilding.archeryRange,
      Rect.fromLTWH(220, 780, 190, 135),
      badge: Offset(319, 788),
    ),
    _Site(
      'مركز الأبحاث',
      CityBuilding.eliteAcademy,
      Rect.fromLTWH(530, 780, 170, 135),
      badge: Offset(611, 784),
    ),
    _Site(
      'الحداد',
      CityBuilding.workshop,
      Rect.fromLTWH(820, 790, 170, 135),
      badge: Offset(899, 795),
    ),
    _Site(
      'المستشفى',
      null,
      Rect.fromLTWH(380, 865, 190, 135),
      badge: Offset(467, 871),
    ),
    _Site(
      'المخازن',
      CityBuilding.warehouse,
      Rect.fromLTWH(660, 865, 190, 135),
      badge: Offset(750, 872),
    ),
    _Site('سور القلعة', null, Rect.fromLTWH(490, 1030, 240, 150)),
    _Site(
      'المزارع',
      CityBuilding.farm,
      Rect.fromLTWH(40, 1030, 190, 155),
      badge: Offset(148, 1042),
    ),
    _Site(
      'المزارع',
      CityBuilding.farm,
      Rect.fromLTWH(185, 1110, 190, 155),
      badge: Offset(288, 1120),
    ),
    _Site(
      'المزارع',
      CityBuilding.farm,
      Rect.fromLTWH(340, 1190, 190, 155),
      badge: Offset(441, 1200),
    ),
    _Site(
      'مناشر الخشب',
      CityBuilding.lumberyard,
      Rect.fromLTWH(690, 1190, 190, 155),
      badge: Offset(786, 1200),
    ),
    _Site(
      'مناجم الحديد',
      null,
      Rect.fromLTWH(850, 1110, 190, 155),
      badge: Offset(943, 1120),
    ),
    _Site(
      'مقالع الحجر',
      CityBuilding.quarry,
      Rect.fromLTWH(990, 1030, 190, 155),
      badge: Offset(1089, 1042),
    ),
  ];

  @override
  Widget build(BuildContext context) => _CastleCamera(
    child: SizedBox(
      width: 1227,
      height: _mapHeight,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                const Positioned(
                  top: -_mapTop,
                  left: 0,
                  width: 1227,
                  height: 1702.5,
                  child: Image(
                      image: AssetImage(artwork),
                      fit: BoxFit.fill,
                      excludeFromSemantics: true,
                  ),
                ),
                if (city case final town?) ...[
                  for (final site in _sites) _target(site, town),
                  for (final site in _sites)
                    if (site.badge case final badge?) _level(site, badge, town),
                  // Replace the baked countdown and caption with the live label.
                  Positioned(
                    left: 675,
                    top: 790 - _mapTop,
                    width: 166,
                    height: 56,
                    child: IgnorePointer(
                      child: _timer(town, CityBuilding.academy),
                    ),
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
                          child: IgnorePointer(
                            child: _timer(town, job.building),
                          ),
                        ),
                  if (town.upgrade?.building != CityBuilding.eliteAcademy)
                    Positioned(
                      left: 545,
                      top: 890 - _mapTop,
                      width: 132,
                      height: 29,
                      child: IgnorePointer(child: _tag('مركز الأبحاث')),
                    ),
                ],
              ],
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
          onTap: () =>
              building == null ? onLandmark(site.label) : onBuilding(building),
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
                    level == 0 ? '–' : '$level',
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
      valueListenable: clock,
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

class _Site {
  const _Site(this.label, this.building, this.area, {this.badge});
  final String label;
  final CityBuilding? building;
  final Rect area;
  final Offset? badge;
}

class _CastleCamera extends StatefulWidget {
  const _CastleCamera({required this.child});
  final Widget child;

  @override
  State<_CastleCamera> createState() => _CastleCameraState();
}

class _CastleCameraState extends State<_CastleCamera> {
  final TransformationController _controller = TransformationController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (size.isEmpty || !size.width.isFinite || !size.height.isFinite) {
        return const SizedBox.shrink();
      }
      return InteractiveViewer(
        transformationController: _controller,
        minScale: 1,
        maxScale: 4,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: FittedBox(
            fit: BoxFit.contain,
            child: widget.child,
          ),
        ),
      );
    }),
  );
}
