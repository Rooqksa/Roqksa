import 'dart:convert';
import 'dart:ui' show Rect, Size;

import 'package:flutter/services.dart' show rootBundle;

import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_march_path.dart';
import 'package:roqksa/widgets/tribe_world_terrain.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('small worlds have room for every castle with relocation enabled', () async {
    final raw = await rootBundle.loadString(
      'assets/tribes/castle-relocation-tiles.json',
    );
    final tiles = List<String>.from(jsonDecode(raw) as List);

    for (final count in [1, 2, 3, 4, 5, 6, 8, 50]) {
      final layout = TribeWorldTerrain.castleLayout(count, tiles);
      final terrain = layout.terrain;
      final reserved = [
        terrain.palaceArea.inflate(102),
        for (final tile in tiles)
          TribeWorldTerrain.castleFootprint(terrain.relocationPoint(tile)),
      ];
      expect(layout.sites.toSet(), hasLength(count));
      for (final site in layout.sites) {
        expect(terrain.canPlaceCastle(site), isTrue);
        final footprint = TribeWorldTerrain.castleFootprint(site);
        expect(reserved.any(footprint.overlaps), isFalse);
      }
    }
  });

  test('marches can cross the flattened terrain near the west edge', () {
    const terrain = TribeWorldTerrain(1000);
    expect(terrain.canMarch(const Offset(87, 68)), isTrue);
    expect(terrain.canMarch(const Offset(160, 920)), isTrue);
    expect(
      terrain.marchPath(const Offset(75, 910), const Offset(210, 940)),
      isNotNull,
    );
  });

  test('five available market plots are stable and sit on open land', () {
    const terrain = TribeWorldTerrain(1260);
    final castles = terrain.castleSites(5);
    final plots = terrain.marketPlots(5, castles);
    expect(plots, hasLength(5));
    expect(plots.toSet(), hasLength(5));
    expect(plots, terrain.marketPlots(5, castles));
    expect(plots.every(terrain.canPlaceMarket), isTrue);
    expect(
      plots.every(
        (point) => castles.every((castle) => (castle - point).distance > 155),
      ),
      isTrue,
    );
  });

  test('march timing follows distance along each route segment', () {
    final route = TribeMarchPath([
      const Offset(40, 70),
      const Offset(140, 70),
      const Offset(140, 270),
    ]);

    expect(route.pointAt(-1), route.from);
    expect(route.pointAt(1.5), route.to);
    expect(route.distance, 300);
    expect(route.pointAt(.5), const Offset(140, 120));
    expect(route.directionAt(.15), const Offset(1, 0));
    expect(route.directionAt(.85), const Offset(0, 1));
  });

  test('a route with coincident markers has a stable position', () {
    final route = TribeMarchPath([const Offset(90, 90), const Offset(90, 90)]);
    expect(route.pointAt(.5), const Offset(90, 90));
    expect(route.directionAt(.5), Offset.zero);
  });

  test('march paths detour around peaks and stay on navigable terrain', () {
    const terrain = TribeWorldTerrain(1000);
    const from = Offset(263, 479);
    const to = Offset(469, 479);
    expect(terrain.canMarch(const Offset(368, 479)), isFalse);
    final route = terrain.marchPath(from, to)!;
    expect(route.points.length, greaterThan(2));
    expect(route.distance, greaterThan((to - from).distance));
    for (var index = 0; index <= 500; index++) {
      expect(terrain.canMarch(route.pointAt(index / 500)), isTrue);
    }
  });

  test('river crossings and castle sites share the same terrain', () {
    const terrain = TribeWorldTerrain(1600);
    expect(terrain.isWater(const Offset(.475 * 1600, .4 * 1600)), isTrue);
    expect(terrain.canMarch(const Offset(.475 * 1600, .4 * 1600)), isFalse);
    expect(terrain.canMarch(const Offset(.534 * 1600, .443 * 1600)), isTrue);
    final sites = terrain.castleSites(50);
    expect(sites.toSet(), hasLength(50));
    expect(sites.every(terrain.canPlaceCastle), isTrue);
    expect(terrain.castleSites(50), sites);
  });

  test('world castles occupy exactly two tiles per side without overlap', () {
    const terrain = TribeWorldTerrain(1600);
    const reserved = Rect.fromLTWH(594, 580, 455, 430);
    final sites = terrain.castleSites(50, reserved: reserved);
    expect(sites, hasLength(50));

    final occupied = <(int, int)>{};
    for (final site in sites) {
      final footprint = TribeWorldTerrain.castleFootprint(site);
      const tile = TribeWorldTerrain.castleTileSize;
      expect(footprint.size, Size.square(tile * 2));
      expect(footprint.left % tile, 0);
      expect(footprint.top % tile, 0);
      expect(footprint.overlaps(reserved), isFalse);
      final column = footprint.left ~/ tile;
      final row = footprint.top ~/ tile;
      for (var dy = 0; dy < 2; dy++) {
        for (var dx = 0; dx < 2; dx++) {
          expect(occupied.add((column + dx, row + dy)), isTrue);
        }
      }
    }
  });

  test('nearby castles leave a gap while staying on safe ground', () {
    const terrain = TribeWorldTerrain(1260);
    final sites = terrain.castleSites(3);
    expect(sites.every(terrain.canPlaceCastle), isTrue);
    for (var index = 0; index < sites.length; index++) {
      for (final other in sites.take(index)) {
        expect(
          (sites[index] - other).distance,
          greaterThanOrEqualTo(1260 * .14),
        );
      }
    }
  });
}
