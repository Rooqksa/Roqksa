import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/castle_skin_service.dart';

void main() {
  test('each castle unlocks its designated skin at hall level 20', () {
    const official = {1: 1, 2: 5, 3: 6, 4: 8};
    for (final entry in official.entries) {
      expect(CastleSkin.resolve(entry.key, 19, null), isNull);
      expect(CastleSkin.resolve(entry.key, 20, null), entry.value);
      expect(CastleSkin.resolve(entry.key, 21, 0), entry.value);
      expect(CastleSkin.resolve(entry.key, 20, 9), 9);
    }
  });
}
