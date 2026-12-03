// ignore_for_file: deprecated_member_use

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../services/tribe_city_service.dart';

const _gold = Color(0xFFFFDEA0);
const _ink = Color(0xED292018);

class TribeCityWalk extends StatefulWidget {
  const TribeCityWalk({
    super.key,
    required this.castle,
    required this.city,
    required this.onBuilding,
    required this.onMap,
  });

  final int castle;
  final TribeCity? city;
  final ValueChanged<CityBuilding>? onBuilding;
  final VoidCallback onMap;

  @override
  State<TribeCityWalk> createState() => _TribeCityWalkState();
}

class _TribeCityWalkState extends State<TribeCityWalk>
    with SingleTickerProviderStateMixin {
  final _camera = _WalkCamera();
  final _focus = FocusNode();
  final _directions = <Object, Offset>{};
  late final _scene = _CityScene(widget.castle);
  late final Ticker _ticker = createTicker(_step);
  Duration _last = Duration.zero;
  ui.Image? _plaster;

  @override
  void initState() {
    super.initState();
    _loadPlaster();
  }

  Future<void> _loadPlaster() async {
    try {
      final data = await rootBundle.load('assets/tribes/walk-plaster.webp');
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      try {
        final image = (await codec.getNextFrame()).image;
        if (mounted) {
          setState(() => _plaster = image);
        } else {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {
      // Flat material colors still render if a texture is unavailable.
    }
  }

  void _step(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1000000).clamp(0.0, .05);
    _last = elapsed;
    final input = _directions.values.fold(Offset.zero, (a, b) => a + b);
    if (input == Offset.zero) return;
    final angle = _camera.yaw;
    final delta = Offset(
          input.dx * math.cos(angle) + input.dy * math.sin(angle),
          -input.dx * math.sin(angle) + input.dy * math.cos(angle),
        ) *
        (dt * 5.2 / math.max(input.distance, 1));
    var position = _camera.position;
    final horizontal = position + Offset(delta.dx, 0);
    if (_scene.canWalk(horizontal)) position = horizontal;
    final vertical = position + Offset(0, delta.dy);
    if (_scene.canWalk(vertical)) position = vertical;
    if (position != _camera.position) _camera.move(position);
  }

  void _setDirection(Object key, Offset? value) {
    if (value == null) {
      _directions.remove(key);
      if (_directions.isEmpty) _ticker.stop();
    } else {
      _directions[key] = value;
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.keyW ||
      LogicalKeyboardKey.arrowUp =>
        const Offset(0, 1),
      LogicalKeyboardKey.keyS ||
      LogicalKeyboardKey.arrowDown =>
        const Offset(0, -1),
      LogicalKeyboardKey.keyA ||
      LogicalKeyboardKey.arrowLeft =>
        const Offset(-1, 0),
      LogicalKeyboardKey.keyD ||
      LogicalKeyboardKey.arrowRight =>
        const Offset(1, 0),
      _ => null,
    };
    if (direction == null) return KeyEventResult.ignored;
    _setDirection(event.logicalKey, event is KeyUpEvent ? null : direction);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _plaster?.dispose();
    _camera.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _handleKey,
        onFocusChange: (focused) {
          if (!focused) {
            _directions.clear();
            _ticker.stop();
          }
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (details) => _camera.look(details.delta),
                  child: CustomPaint(
                      painter: _CityPainter(_scene, _camera, _plaster)),
                ),
                if (widget.city != null && widget.onBuilding != null)
                  ListenableBuilder(
                    listenable: _camera,
                    builder: (context, _) => Stack(
                      children: [
                        for (final site in _sites)
                          if (_scene.marker(site, _camera, size)
                              case final Offset point)
                            Positioned(
                              left: (point.dx - 58)
                                  .clamp(0.0, math.max(0, size.width - 116)),
                              top: point.dy,
                              width: 116,
                              child: FilledButton(
                                style: _button,
                                onPressed: () =>
                                    widget.onBuilding!(site.building),
                                child: Text(
                                  '${site.building.label} · ${widget.city!.level(site.building)}',
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: FilledButton.icon(
                    style: _button,
                    onPressed: widget.onMap,
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('خريطة المدينة'),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _control(
                          'تقدم', Icons.keyboard_arrow_up, const Offset(0, 1)),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _control(
                              'يسار', Icons.chevron_left, const Offset(-1, 0)),
                          _control('تراجع', Icons.keyboard_arrow_down,
                              const Offset(0, -1)),
                          _control(
                              'يمين', Icons.chevron_right, const Offset(1, 0)),
                        ],
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: IconButton.filled(
                    style: _button,
                    tooltip: 'العودة إلى البوابة',
                    onPressed: _camera.reset,
                    icon: const Icon(Icons.restart_alt),
                  ),
                ),
                const Positioned(
                  top: 56,
                  left: 12,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _ink,
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('اسحب لتدوير الكاميرا',
                            style: TextStyle(color: _gold, fontSize: 11)),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );

  static final _button = ButtonStyle(
    foregroundColor: const WidgetStatePropertyAll(_gold),
    backgroundColor: const WidgetStatePropertyAll(_ink),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
  );

  Widget _control(String label, IconData icon, Offset direction) => Listener(
        onPointerDown: (event) => _setDirection(event.pointer, direction),
        onPointerUp: (event) => _setDirection(event.pointer, null),
        onPointerCancel: (event) => _setDirection(event.pointer, null),
        child: IconButton.filled(
          style: _button,
          tooltip: label,
          onPressed: () {},
          icon: Icon(icon),
        ),
      );
}

class _WalkCamera extends ChangeNotifier {
  static const start = Offset(0, -15);
  Offset position = start;
  double yaw = 0;
  double pitch = -.06;

  void move(Offset next) {
    position = next;
    notifyListeners();
  }

  void look(Offset delta) {
    yaw = (yaw - delta.dx * .005) % (2 * math.pi);
    pitch = (pitch + delta.dy * .004).clamp(-.75, .65);
    notifyListeners();
  }

  void reset() {
    yaw = 0;
    pitch = -.06;
    move(start);
  }
}

typedef _Site = ({CityBuilding building, Rect plot, double height});

const _sites = <_Site>[
  (
    building: CityBuilding.hall,
    plot: Rect.fromLTRB(-5, 13, 5, 20),
    height: 7.4
  ),
  (
    building: CityBuilding.barracks,
    plot: Rect.fromLTRB(8, 9, 15, 15),
    height: 4.8
  ),
  (
    building: CityBuilding.warehouse,
    plot: Rect.fromLTRB(-15, 9, -8, 15),
    height: 4.1
  ),
  (
    building: CityBuilding.farm,
    plot: Rect.fromLTRB(9, -17, 16, -11),
    height: 1.5
  ),
  (
    building: CityBuilding.lumberyard,
    plot: Rect.fromLTRB(-16, -6, -9, 0),
    height: 3.1
  ),
  (
    building: CityBuilding.quarry,
    plot: Rect.fromLTRB(-16, -17, -9, -11),
    height: 2.3
  ),
  (
    building: CityBuilding.stable,
    plot: Rect.fromLTRB(9, -6, 16, 0),
    height: 3.2
  ),
  (
    building: CityBuilding.workshop,
    plot: Rect.fromLTRB(8, 17, 15, 21),
    height: 3.8
  ),
];

typedef _Point = ({double x, double y, double z});
typedef _Face = ({List<_Point> vertices, Color color, bool plaster});

_Point _point(double x, double y, double z) => (x: x, y: y, z: z);

class _CityScene {
  _CityScene(int castle) {
    final wall = switch (castle) {
      2 => const Color(0xFFAC9986),
      3 => const Color(0xFFDCB495),
      4 => const Color(0xFFB9A2B0),
      _ => const Color(0xFFC2946C),
    };
    final paving = math.Random(71);
    for (var z = -21; z < 23; z += 2) {
      for (var x = -18; x < 18; x += 2) {
        final street = x >= -6 && x < 6 || z >= 1 && z < 7;
        final base = street ? const Color(0xFFBAA68C) : const Color(0xFFA6845F);
        _ground(Rect.fromLTWH(x.toDouble(), z.toDouble(), 2, 2),
            _shade(base, .9 + paving.nextDouble() * .16),
            plaster: true);
      }
    }
    _box(const Rect.fromLTRB(-18, 22, 18, 23), 0, 4.2, wall, plaster: true);
    _box(const Rect.fromLTRB(-18, -22, -17, 22), 0, 4.2, wall, plaster: true);
    _box(const Rect.fromLTRB(17, -22, 18, 22), 0, 4.2, wall, plaster: true);
    for (final side in [-1.0, 1.0]) {
      final x = side * 16.5;
      for (final z in [-21.0, 21.0]) {
        _building(Rect.fromCenter(center: Offset(x, z), width: 3, height: 3),
            6.6, wall);
      }
      final edge = side < 0 ? -18.0 : 3.0;
      _box(Rect.fromLTWH(edge, -22, 15, 1), 0, 4.2, wall, plaster: true);
    }

    for (final site in _sites) {
      switch (site.building) {
        case CityBuilding.farm:
          _ground(site.plot, const Color(0xFF73563B), y: .025);
          for (var i = 0; i < 9; i++) {
            final x = site.plot.left + i * .75 + .25;
            _box(Rect.fromLTWH(x, site.plot.top + .3, .42, 5.4), .02, .50,
                const Color(0xFFB8923D));
          }
        case CityBuilding.quarry:
          for (var i = 0; i < 8; i++) {
            _box(
                Rect.fromLTWH(site.plot.left + 1 + i % 4 * 1.2,
                    site.plot.top + 1 + i ~/ 4 * 1.4, .97, .95),
                0,
                .6 + i % 3 * .35,
                const Color(0xFFC6BAA5));
          }
        default:
          _building(site.plot, site.height, wall);
      }
    }

    _box(const Rect.fromLTRB(-5.65, 12.4, 5.65, 20.15), 0, .32,
        const Color(0xFFAC8B66),
        plaster: true);
    _box(const Rect.fromLTRB(-6, 12.16, 6, 20.15), 0, .15,
        const Color(0xFFC19D78),
        plaster: true);
    _box(const Rect.fromLTRB(-2, 1, 2, 5), 0, .46, const Color(0xFFC1A782));
    _ground(
        const Rect.fromLTRB(-1.68, 1.32, 1.68, 4.68), const Color(0xFF4E8084),
        y: .47);
    _box(const Rect.fromLTRB(-.25, 2.72, .25, 3.28), .46, 1.14,
        const Color(0xFFD4BE98));
    for (final point in const [
      Offset(-6.5, 4.5),
      Offset(6.5, 4.5),
      Offset(-5, -12),
      Offset(5, -12),
      Offset(-6.6, 11),
      Offset(6.6, 11)
    ]) {
      _palm(point);
    }
  }

  final faces = <_Face>[];

  bool canWalk(Offset point) {
    if (point.dx.abs() > 16.5 || point.dy < -20.5 || point.dy > 21.3)
      return false;
    if (const Rect.fromLTRB(-2, 1, 2, 5).inflate(.4).contains(point))
      return false;
    return !_sites.any((site) => site.plot.inflate(.43).contains(point));
  }

  Offset? marker(_Site site, _WalkCamera camera, Size size) {
    final target = Offset(site.plot.center.dx, site.plot.top - .25);
    if ((target - camera.position).distance > 24) return null;
    final delta = target - camera.position;
    if (_sites.any((other) =>
        other != site &&
        List.generate(12, (i) => camera.position + delta * (i / 12))
            .any(other.plot.contains))) return null;
    final view =
        _toView(_point(target.dx, site.height * .75, target.dy), camera);
    if (view.z < 1.2) return null;
    final point = _project(view, size);
    return point.dx < 28 ||
            point.dx > size.width - 28 ||
            point.dy < 58 ||
            point.dy > size.height - 110
        ? null
        : point;
  }

  void _ground(Rect rect, Color color, {double y = 0, bool plaster = false}) {
    faces.add((
      vertices: [
        _point(rect.left, y, rect.top),
        _point(rect.right, y, rect.top),
        _point(rect.right, y, rect.bottom),
        _point(rect.left, y, rect.bottom)
      ],
      color: color,
      plaster: plaster,
    ));
  }

  void _box(Rect rect, double bottom, double top, Color color,
      {bool plaster = false}) {
    final a = _point(rect.left, bottom, rect.top);
    final b = _point(rect.right, bottom, rect.top);
    final c = _point(rect.right, bottom, rect.bottom);
    final d = _point(rect.left, bottom, rect.bottom);
    final ae = _point(a.x, top, a.z);
    final be = _point(b.x, top, b.z);
    final ce = _point(c.x, top, c.z);
    final de = _point(d.x, top, d.z);
    faces.addAll([
      (vertices: [a, b, be, ae], color: _shade(color, .93), plaster: plaster),
      (vertices: [c, d, de, ce], color: _shade(color, .67), plaster: plaster),
      (vertices: [b, c, ce, be], color: _shade(color, .75), plaster: plaster),
      (vertices: [d, a, ae, de], color: _shade(color, .84), plaster: plaster),
    ]);
    _ground(rect, _shade(color, 1.12), y: top);
  }

  void _building(Rect rect, double height, Color wall) {
    _box(rect.inflate(.12), 0, .42, _shade(wall, .71));
    _box(rect, .42, height, wall, plaster: true);
    _box(
        rect.inflate(.09), height - .42, height - .22, const Color(0xFFD3B79A));
    for (var x = rect.left + .1; x < rect.right - .4; x += .86) {
      _box(Rect.fromLTWH(x, rect.top, .44, .42), height, height + .47, wall);
      _box(Rect.fromLTWH(x, rect.bottom - .42, .44, .42), height, height + .47,
          wall);
    }
    final door = Rect.fromLTWH(rect.center.dx - .7, rect.top - .12, 1.4, .16);
    _box(door.inflate(.11), .32, height * .59, const Color(0xFF66472F));
    _box(door, .32, height * .54, const Color(0xFF38271B));
    for (var i = 1; i < 6; i++) {
      _box(Rect.fromLTWH(door.left + i * .20, door.top - .015, .029, .022), .35,
          height * .52, const Color(0xFF796047));
    }
    for (final side in [-1.0, 1.0]) {
      final x = rect.center.dx + side * rect.width * .31;
      _box(Rect.fromLTWH(x - .26, rect.top - .055, .52, .07), height * .60,
          height * .77, const Color(0xFF654B38));
      _box(Rect.fromLTWH(x - .32, rect.top - .09, .64, .11), height * .58,
          height * .61, const Color(0xFFDBBF9D));
    }
    if (height > 4) {
      for (var x = rect.left + .45; x < rect.right - .30; x += .84) {
        final y = height * .82;
        faces.add((
          vertices: [
            _point(x, y, rect.top - .032),
            _point(x + .24, y, rect.top - .032),
            _point(x + .12, y + .19, rect.top - .032),
          ],
          color: const Color(0xFFE5C6A3),
          plaster: false,
        ));
      }
    }
    if (rect.width >= 6 && height > 4) {
      _box(Rect.fromLTWH(rect.center.dx - .45, rect.top - .18, .9, .05),
          height * .66, height * .98, const Color(0xFF74332D));
      for (var i = 0; i < 3; i++) {
        _box(
            Rect.fromLTWH(rect.center.dx - .45, rect.top - .19, .9, .016),
            height * (.71 + i * .08),
            height * (.725 + i * .08),
            const Color(0xFFBC9E74));
      }
    }
  }

  void _palm(Offset point) {
    _box(Rect.fromCenter(center: point, width: .28, height: .28), 0, 3.5,
        const Color(0xFF76583D));
    const centerHeight = 3.32;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final dx = math.cos(angle);
      final dz = math.sin(angle);
      faces.add((
        vertices: [
          _point(point.dx, centerHeight, point.dy),
          _point(point.dx + dx * .92 - dz * .22, 3.79,
              point.dy + dz * .92 + dx * .22),
          _point(point.dx + dx * 1.65, 2.98, point.dy + dz * 1.65),
          _point(point.dx + dx * .86 + dz * .16, 3.38,
              point.dy + dz * .86 - dx * .16),
        ],
        color: i.isEven ? const Color(0xFF657746) : const Color(0xFF475734),
        plaster: false,
      ));
    }
  }
}

Color _shade(Color color, double scale) => Color.from(
      alpha: 1,
      red: (color.r * scale).clamp(0, 1),
      green: (color.g * scale).clamp(0, 1),
      blue: (color.b * scale).clamp(0, 1),
    );

_Point _toView(_Point point, _WalkCamera camera) {
  final dx = point.x - camera.position.dx;
  final dz = point.z - camera.position.dy;
  final y = point.y - 1.68;
  final sin = math.sin(camera.yaw);
  final cos = math.cos(camera.yaw);
  final depth = dz * cos + dx * sin;
  final pitchSin = math.sin(camera.pitch);
  final pitchCos = math.cos(camera.pitch);
  return _point(dx * cos - dz * sin, y * pitchCos - depth * pitchSin,
      depth * pitchCos + y * pitchSin);
}

Offset _project(_Point p, Size size) {
  final focal = math.max(size.width * .69, size.height * .54);
  return Offset(size.width / 2 + focal * p.x / p.z,
      size.height * .48 - focal * p.y / p.z);
}

class _CityPainter extends CustomPainter {
  _CityPainter(this.scene, this.camera, this.plaster) : super(repaint: camera);

  final _CityScene scene;
  final _WalkCamera camera;
  final ui.Image? plaster;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final horizon = _project(
            _toView(
                _point(math.sin(camera.yaw) * 1000, 1.68,
                    math.cos(camera.yaw) * 1000),
                camera),
            size)
        .dy
        .clamp(0.0, size.height);
    canvas.drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF638EA6), Color(0xFFDCC6AC), Color(0xFFB39572)],
            stops: [0, .56, 1],
          ).createShader(area));
    canvas.drawRect(Rect.fromLTRB(0, horizon, size.width, size.height),
        Paint()..color = const Color(0xFF9B7955));

    final projected =
        <({Path path, Color color, double depth, List<_Point>? texture})>[];
    for (final face in scene.faces) {
      final view = face.vertices.map((p) => _toView(p, camera)).toList();
      final visible = _clipNear(view);
      if (visible.length < 3) continue;
      final points = visible.map((p) => _project(p, size)).toList();
      final path = Path()..addPolygon(points, true);
      if (!path.getBounds().overlaps(area)) continue;
      final depth = visible.fold(0.0, (sum, p) => sum + p.z) / visible.length;
      projected.add((
        path: path,
        color: face.color,
        depth: depth,
        texture: face.plaster ? view : null
      ));
    }
    projected.sort((a, b) => b.depth.compareTo(a.depth));
    final fill = Paint();
    final detail = Paint()..blendMode = BlendMode.softLight;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .55;
    for (final item in projected) {
      canvas.drawPath(item.path, fill..color = item.color);
      if (plaster != null && item.texture != null) {
        final shader = _textureShader(plaster!, item.texture!, size);
        if (shader != null) canvas.drawPath(item.path, detail..shader = shader);
      }
      canvas.drawPath(item.path, line..color = _shade(item.color, .85));
    }
  }

  ui.ImageShader? _textureShader(
      ui.Image image, List<_Point> vertices, Size size) {
    final origin = vertices.first;
    final focal = math.max(size.width * .69, size.height * .54);
    final cx = size.width * .5;
    final cy = size.height * .48;
    _Point step(_Point end) {
      final x = end.x - origin.x, y = end.y - origin.y, z = end.z - origin.z;
      final scale = 2 / (image.width * math.sqrt(x * x + y * y + z * z));
      return _point(x * scale, y * scale, z * scale);
    }

    final u = step(vertices[1]), v = step(vertices[3]);
    final matrix = Matrix4.zero()..setEntry(2, 2, 1);
    for (final (index, point) in [u, v, origin].indexed) {
      final column = index == 2 ? 3 : index;
      matrix.setEntry(0, column, cx * point.z + focal * point.x);
      matrix.setEntry(1, column, cy * point.z - focal * point.y);
      matrix.setEntry(3, column, point.z);
    }
    if (matrix.determinant().abs() < .000001) return null;
    return ui.ImageShader(
        image, TileMode.repeated, TileMode.repeated, matrix.storage,
        filterQuality: FilterQuality.low);
  }

  // Near-plane clipping keeps walls and pavement stable as the camera passes them.
  List<_Point> _clipNear(List<_Point> vertices) {
    const near = .3;
    final visible = <_Point>[];
    var from = vertices.last;
    for (final to in vertices) {
      if ((from.z < near) != (to.z < near)) {
        final t = (near - from.z) / (to.z - from.z);
        visible.add(_point(
            from.x + t * (to.x - from.x), from.y + t * (to.y - from.y), near));
      }
      if (to.z >= near) visible.add(to);
      from = to;
    }
    return visible;
  }

  @override
  bool shouldRepaint(_CityPainter oldDelegate) =>
      oldDelegate.scene != scene ||
      oldDelegate.camera != camera ||
      oldDelegate.plaster != plaster;
}
