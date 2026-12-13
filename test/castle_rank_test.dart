import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_city_service.dart';
import 'package:roqksa/services/tribe_world_service.dart';

void main() {
  test('castle rank names start after 30 and end at king', () {
    expect(CastleRank.label(30), 'المستوى 30');
    expect(List.generate(5, (i) => CastleRank.label(31 + i)), [
      'جنرال',
      'سلطات',
      'هيبة ١',
      'هيبة ٢',
      'ملك',
    ]);
    expect(CastleRank.finalLevel, 35);
    expect(CastleRank.label(40), 'ملك');
  });

  test('secondary map castle uses the same tribe name and its own level', () {
    const primary = WorldCastle(
      id: 'tribe',
      name: 'اسم القبيلة',
      style: 2,
      hallLevel: 35,
      secondHallLevel: 1,
    );
    final secondary = primary.secondCastle!;
    expect(secondary.id, isNot(primary.id));
    expect(secondary.tribeId, primary.id);
    expect(secondary.name, primary.name);
    expect(secondary.hallLevel, 1);
    expect(secondary.secondCastle, isNull);
  });
}
