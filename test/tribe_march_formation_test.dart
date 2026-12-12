import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_city_service.dart';
import 'package:roqksa/widgets/tribe_march_formation.dart';

void main() {
  test('a large army keeps the same bounded display as a small army', () {
    final types = ArmyUnit.values.take(4).toList();
    for (var mask = 1; mask < (1 << types.length); mask++) {
      final small = {
        for (var i = 0; i < types.length; i++)
          types[i].name: (mask & (1 << i)) == 0 ? 0 : 1,
      };
      final large = small.map((key, count) => MapEntry(key, count * 100000));
      final layout = TribeMarchFormation.layoutFor(small);
      final largeLayout = TribeMarchFormation.layoutFor(large);
      expect(largeLayout.rows, layout.rows);
      expect(largeLayout.columns, layout.columns);
      expect(layout.rows.length * layout.columns, inInclusiveRange(4, 12));
      expect(layout.rows.map((unit) => unit.name).toSet(),
          small.keys.where((key) => small[key]! > 0).toSet());
    }
  });

  test('frontline and ranged ranks precede siege, regardless of map order', () {
    final layout = TribeMarchFormation.layoutFor({
      'catapults': 5,
      'archers': 140,
      'infantry': 235,
      'cavalry': 42,
    });
    expect(layout.rows, [
      ArmyUnit.cavalry,
      ArmyUnit.infantry,
      ArmyUnit.archers,
      ArmyUnit.catapults,
    ]);
    expect(layout.columns, 3);
    expect(TribeMarchFormation.layoutFor({}).rows, isEmpty);
    final advanced = TribeMarchFormation.layoutFor({
      'warElephants': 5, 'spearmen': 25, 'eliteArchers': 12, 'rams': 4,
    });
    expect(advanced.rows, layout.rows);
  });
}
