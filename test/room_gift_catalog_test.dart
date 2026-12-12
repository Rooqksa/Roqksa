import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_gift_audio.dart';
import 'package:roqksa/services/room_gift_catalog.dart';

void main() {
  test('room gifts have individual sounds and feature gifts keep the 20-second display', () {
    final designs = RoomGiftDesign.gifts;
    expect(designs, hasLength(42));
    expect(designs.map((gift) => gift.name).toSet(), hasLength(42));
    expect(designs.take(2).map((gift) => gift.duration.inSeconds), [20, 20]);
    final sounds = {
      for (final design in designs)
        roomGiftSound(design)
            .sublist(44)
            .fold<int>(0, (value, byte) => (value * 31 + byte) & 0x3fffffff),
    };
    expect(sounds, hasLength(42));
  });
}
