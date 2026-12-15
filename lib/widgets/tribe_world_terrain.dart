import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'tribe_march_path.dart';

/// Coordinates are normalized to the isometric terrain texture. The ridges,
/// river and crossings below are registered to the visible landmarks.
class TribeWorldTerrain {
  const TribeWorldTerrain(this.size);

  final double size;
  static const _division = 72;
  static const _waterline = <Offset>[
    Offset(.245, .162),
    Offset(.279, .198),
    Offset(.274, .222),
    Offset(.318, .274),
    Offset(.320, .320),
    Offset(.402, .353),
    Offset(.475, .400),
    Offset(.489, .426),
    Offset(.566, .455),
    Offset(.633, .499),
    Offset(.608, .548),
    Offset(.620, .586),
    Offset(.579, .609),
    Offset(.548, .643),
    Offset(.594, .669),
    Offset(.634, .719),
    Offset(.748, .696),
    Offset(.865, .735),
  ];
  static const _crossings = <Offset>[
    Offset(.306, .257),
    Offset(.534, .443),
    Offset(.547, .638),
  ];
  static const _ridgePeaks = <(double, double, double, double)>[
    (.520, .095, .1, .082),
    (.767, .028, .082, .065),
    (.765, .173, .095, .054),
    (.848, .226, .075, .057),
    (.560, .238, .067, .06),
    (.623, .301, .107, .067),
    (.368, .481, .081, .053),
    (.226, .58, .085, .056),
    (.357, .784, .083, .047),
    (.71, .871, .071, .055),
    (.822, .937, .08, .05),
  ];

  Iterable<Rect> get ridges => _ridgePeaks.map(
    (ridge) => Rect.fromCenter(
      center: Offset(ridge.$1 * size, ridge.$2 * size),
      width: ridge.$3 * size * 2,
      height: ridge.$4 * size * 2,
    ),
  );

  double elevation(Offset point) {
    final p = point / size;
    var height = 0.0;
    for (final (x, y, width, depth) in _ridgePeaks) {
      final dx = (p.dx - x) / width;
      final dy = (p.dy - y) / depth;
      height = math.max(height, 1 - dx * dx - dy * dy);
    }
    return height;
  }

  static double _segmentDistance(Offset point, Offset from, Offset to) {
    final delta = to - from;
    final diff = point - from;
    final along =
        ((diff.dx * delta.dx + diff.dy * delta.dy) / delta.distanceSquared)
            .clamp(0.0, 1.0);
    return (point - (from + delta * along)).distanceSquared;
  }

  bool isWater(Offset point) {
    final p = point / size;
    if (p.dx >= .82 + .078 * math.cos(p.dy * 13) + .035 * math.sin(p.dy * 39)) {
      return true;
    }
    for (var index = 1; index < _waterline.length; index++) {
      if (_segmentDistance(p, _waterline[index - 1], _waterline[index]) <
          .00013) {
        return true;
      }
    }
    return false;
  }

  bool canMarch(Offset point) {
    final p = point / size;
    if (p.dx < .018 ||
        p.dx > .965 ||
        p.dy < .018 ||
        p.dy > .982 ||
        elevation(point) > .57) {
      return false;
    }
    return !isWater(point) ||
        _crossings.any((bridge) => (bridge - p).distanceSquared < .0013);
  }

  static const castleTileSize = 44.0;
  static const castleFootprintTiles = 2;
  static const castleFootprintSize = castleTileSize * castleFootprintTiles;

  static Rect castleFootprint(Offset center) => Rect.fromCenter(
    center: center,
    width: castleFootprintSize,
    height: castleFootprintSize,
  );

  bool canPlaceCastle(Offset point) {
    final footprint = castleFootprint(point);
    return [
      footprint.center,
      footprint.topLeft,
      footprint.topCenter,
      footprint.topRight,
      footprint.centerLeft,
      footprint.centerRight,
      footprint.bottomLeft,
      footprint.bottomCenter,
      footprint.bottomRight,
    ].every(_buildable);
  }

  bool canPlaceMarket(Offset point) {
    final buffer = math.min(44.0, size * .026);
    return [
      point,
      point.translate(buffer, 0),
      point.translate(-buffer, 0),
      point.translate(0, buffer),
      point.translate(0, -buffer),
    ].every(_buildable);
  }

  bool _buildable(Offset point) =>
      canMarch(point) && !isWater(point) && elevation(point) <= .22;

  List<Offset> marketPlots(
    int count,
    Iterable<Offset> castles, {
    Rect? reserved,
  }) {
    if (count <= 0) return const [];
    final random = math.Random(418);
    final candidates = [
      for (var row = 1; row < 24; row++)
        for (var column = 1; column < 20; column++)
          Offset(
            size * (.06 + (column + random.nextDouble()) * .036),
            size * (.035 + (row + random.nextDouble()) * .038),
          ),
    ]..shuffle(random);
    final sites = <Offset>[];
    for (final point in candidates) {
      if (!(reserved?.contains(point) ?? false) &&
          canPlaceMarket(point) &&
          castles.every((castle) => (castle - point).distance > 155) &&
          sites.every((site) => (site - point).distance > 100)) {
        sites.add(point);
        if (sites.length == count) break;
      }
    }
    return sites;
  }

  Rect get palaceArea {
    final width = math.min(750.0, size * .45);
    return Rect.fromCenter(
      center: Offset(size / 2, size / 2),
      width: width,
      height: width * .75,
    );
  }

  Offset relocationPoint(String tile) {
    final parts = tile.split('-');
    return Offset(double.parse(parts.first), double.parse(parts.last)) *
        (size / 12);
  }

  static ({TribeWorldTerrain terrain, List<Offset> sites}) castleLayout(
    int count,
    List<String> relocationTiles,
  ) {
    var size = math.max(1260.0, math.sqrt(count) * 550);
    while (true) {
      final terrain = TribeWorldTerrain(size);
      final sites = terrain.castleSites(
        count,
        reserved: terrain.palaceArea.inflate(102),
        relocationSites: relocationTiles.map(terrain.relocationPoint).toList(),
      );
      if (sites.length == count) return (terrain: terrain, sites: sites);

      // Reserved areas can leave too few valid plots on the initial map.
      size *= 1.2;
    }
  }

  List<Offset> castleSites(int count, {Rect? reserved, Iterable<Offset> relocationSites = const []}) {
    if (count == 0) return [];
    final center = Offset(size * .49, size * .49);
    const half = castleFootprintSize / 2;
    final sites =
        [
              for (var y = half; y + half <= size; y += castleFootprintSize)
                for (var x = half; x + half <= size; x += castleFootprintSize)
                  Offset(x, y),
            ]
            .where(
              (point) =>
                  !(reserved?.overlaps(castleFootprint(point)) ?? false) &&
                  relocationSites.every((site) =>
                      !castleFootprint(site).overlaps(castleFootprint(point))) &&
                  canPlaceCastle(point),
            )
            .toList();
    sites.sort((a, b) {
      final distance = (a - center).distanceSquared.compareTo(
        (b - center).distanceSquared,
      );
      if (distance != 0) return distance;
      final row = a.dy.compareTo(b.dy);
      return row != 0 ? row : a.dx.compareTo(b.dx);
    });
    if (count <= 8) {
      final separation = size * .14;
      final spaced = <Offset>[];
      for (final site in sites) {
        if (spaced.every((other) => (other - site).distance >= separation)) {
          spaced.add(site);
          if (spaced.length == count) return spaced;
        }
      }
    }
    return sites.take(count).toList(growable: false);
  }

  bool _clear(Offset from, Offset to) {
    final steps = math.max(1, ((to - from).distance / (size / 520)).ceil());
    return Iterable<int>.generate(steps + 1)
        .every((index) => canMarch(Offset.lerp(from, to, index / steps)!));
  }

  TribeMarchPath? marchPath(Offset from, Offset to) {
    if (_clear(from, to)) return TribeMarchPath([from, to]);
    final step = size / _division;
    Offset point((int, int) cell) => Offset(cell.$1 * step, cell.$2 * step);
    (int, int)? snap(Offset anchor) {
      final x = (anchor.dx / step).round();
      final y = (anchor.dy / step).round();
      final cells =
          [
            for (var dy = -2; dy <= 2; dy++)
              for (var dx = -2; dx <= 2; dx++) (x + dx, y + dy),
          ]..sort(
            (a, b) => (point(a) - anchor).distanceSquared.compareTo(
              (point(b) - anchor).distanceSquared,
            ),
          );
      for (final cell in cells) {
        if (_clear(anchor, point(cell))) return cell;
      }
      return null;
    }

    final start = snap(from);
    final end = snap(to);
    if (start == null || end == null) return null;
    final previous = <(int, int), (int, int)>{};
    final costs = {(start.$1, start.$2): 0.0};
    final open = SplayTreeSet<({(int, int) cell, double cost, double total})>((
      a,
      b,
    ) {
      final priority = a.total.compareTo(b.total);
      if (priority != 0) return priority;
      final row = a.cell.$2.compareTo(b.cell.$2);
      return row == 0 ? a.cell.$1.compareTo(b.cell.$1) : row;
    })..add((cell: start, cost: 0, total: 0));

    while (open.isNotEmpty) {
      final current = open.first;
      open.remove(current);
      final cell = current.cell;
      if (current.cost != costs[cell]) continue;
      if (cell == end) {
        final back = [to, point(end)];
        for (var next = end; next != start;) {
          next = previous[next]!;
          back.add(point(next));
        }
        back.add(from);
        final nodes = back.reversed.toList();
        final route = [from];
        var index = 0;
        while (index < nodes.length - 1) {
          var next = nodes.length - 1;
          while (next > index + 1 && !_clear(nodes[index], nodes[next])) {
            next--;
          }
          route.add(nodes[next]);
          index = next;
        }
        return TribeMarchPath(route);
      }
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          final neighbor = (cell.$1 + dx, cell.$2 + dy);
          final next = point(neighbor);
          if (!_clear(point(cell), next)) continue;
          final cost =
              current.cost +
              math.sqrt(dx * dx + dy * dy) * (1 + elevation(next) * .8);
          if (cost >= (costs[neighbor] ?? double.infinity)) continue;
          costs[neighbor] = cost;
          previous[neighbor] = cell;
          open.add((
            cell: neighbor,
            cost: cost,
            total: cost + (point(end) - next).distance / step,
          ));
        }
      }
    }
    return null;
  }
}
