import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_city_service.dart';
import 'package:roqksa/widgets/tribe_march_formation.dart';

void main() {
  test('equal mixed armies use 8, 12 and 40 representative figures', () {
    for (final (total, columns, rows) in [
      (2000, 2, 4), (10000, 3, 4), (100000, 5, 8),
    ]) {
      final layout = TribeMarchFormation.layoutFor({
        for (final key in ['infantry', 'archers', 'cavalry', 'catapults'])
          key: total ~/ 4,
      });
      expect(layout.columns, columns);
      expect(layout.rows.length, rows);
    }
  });

  test('rank density and total size have independent thresholds', () {
    for (final (count, columns) in [
      (9999, 2), (10000, 3), (49999, 3), (50000, 5),
    ]) {
      expect(TribeMarchFormation.layoutFor({'infantry': count}).columns, columns);
    }
    expect(TribeMarchFormation.layoutFor({
      'infantry': 19999, 'spearmen': 1, 'archers': 19999,
    }).rows, [ArmyUnit.infantry, ArmyUnit.infantry, ArmyUnit.archers]);
  });

  test('frontline and ranged ranks precede siege, regardless of map order', () {
    final layout = TribeMarchFormation.layoutFor({
      'catapults': 5,
      'archers': 140,
      'infantry': 235,
      'cavalry': 42,
    });
    expect(layout.rows, [
      ArmyUnit.infantry,
      ArmyUnit.archers,
      ArmyUnit.cavalry,
      ArmyUnit.catapults,
    ]);
    expect(layout.columns, 2);
    expect(TribeMarchFormation.layoutFor({}).rows, isEmpty);
    final advanced = TribeMarchFormation.layoutFor({
      'warElephants': 5, 'spearmen': 25, 'eliteArchers': 12, 'rams': 4,
    });
    expect(advanced.rows, layout.rows);
  });
}
