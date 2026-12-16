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

  static const artwork = 'assets/tribes/castle-interior-reference.jpg';
  static const _mapTop = 126.0;
  static const _mapHeight = 1458.0 - _mapTop;

  final TribeCity? city;
  final ValueListenable<DateTime> clock;
  final ValueChanged<CityBuilding> onBuilding;
  final ValueChanged<String> onLandmark;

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
                if (city case final town?) ...[
                  for (final site in _sites) _target(site, town),
                  for (final site in _sites)
                    if (site.badge case final badge?) _level(site, badge, town),
                  // Replace the baked countdown and caption with the live label.
                  Positioned(
                    left: 703,
                    top: 727 - _mapTop,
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
  Size _viewport = Size.zero;
  static const double _width = 1227;
  static const double _height = 1332;

  double get _fit => (_viewport.width / _width)
      .clamp(0.0, _viewport.height / _height).toDouble();

  void _reset() {
    if (_viewport.isEmpty) return;
    final scale = _fit;
    _controller.value = Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(2, 2, scale)
      ..setEntry(0, 3, (_viewport.width - _width * scale) / 2)
      ..setEntry(1, 3, (_viewport.height - _height * scale) / 2);
  }

  void _zoom(double factor) {
    if (_viewport.isEmpty) return;
    final old = _controller.value.getMaxScaleOnAxis();
    final next = (old * factor).clamp(_fit, _fit * 4).toDouble();
    final center = _viewport.center(Offset.zero);
    final scene = _controller.toScene(center);
    _controller.value = Matrix4.identity()
      ..translate(center.dx - scene.dx * next, center.dy - scene.dy * next)
      ..scale(next);
    if (next == _fit) _reset();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _button(IconData icon, String label, VoidCallback action) => Material(
    color: const Color(0xE618120C),
    shape: const CircleBorder(side: BorderSide(color: Color(0xFFD9AD4C))),
    child: IconButton(
      tooltip: label,
      onPressed: action,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
      iconSize: 17,
      icon: Icon(icon, color: const Color(0xFFFFE8A3)),
    ),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (size.isEmpty || !size.width.isFinite || !size.height.isFinite) {
        return const SizedBox.shrink();
      }
      if (_viewport != size) {
        _viewport = size;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _viewport == size) _reset();
        });
      }
      return ColoredBox(
        color: const Color(0xFFC8B38A),
        child: Stack(fit: StackFit.expand, children: [
          InteractiveViewer(
            transformationController: _controller,
            constrained: false,
            alignment: Alignment.topLeft,
            minScale: _fit,
            maxScale: _fit * 4,
            boundaryMargin: EdgeInsets.symmetric(
              horizontal: (_viewport.width / _fit - _width).clamp(0.0, double.infinity).toDouble() / 2,
              vertical: (_viewport.height / _fit - _height).clamp(0.0, double.infinity).toDouble() / 2,
            ),
            child: widget.child,
          ),
          Positioned(left: 8, bottom: 8, child: Column(children: [
            _button(Icons.add, 'تكبير', () => _zoom(1.25)),
            const SizedBox(height: 4),
            _button(Icons.remove, 'تصغير', () => _zoom(0.8)),
            const SizedBox(height: 4),
            _button(Icons.center_focus_strong, 'عرض القلعة كاملة', _reset),
          ])),
        ]),
      );
    }),
  );
}
