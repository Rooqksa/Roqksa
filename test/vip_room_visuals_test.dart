import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/vip_room_visuals.dart';

void main() {
  test(
    'room effects follow the current VIP level and animation thresholds',
    () {
      expect(VipRoomVisuals.forLevel(5), isNull);
      expect(VipRoomVisuals.forLevel(20), isNull);
      expect(VipRoomVisuals.forLevel(18)!.theme.first.toARGB32(), 0xFFFFBE62);
      expect(VipRoomVisuals.forLevel(19)!.theme.first.toARGB32(), 0xFF9CE8FF);
      expect(
        VipRoomVisuals.levels,
        orderedEquals(List.generate(14, (i) => i + 6)),
      );
      expect(VipRoomVisuals.forLevel(9)!.animatedFrame, isFalse);
      expect(VipRoomVisuals.forLevel(10)!.animatedFrame, isTrue);
      expect(VipRoomVisuals.forLevel(11)!.waveRings, 2);
      expect(VipRoomVisuals.forLevel(12)!.waveRings, 3);
    },
  );

  test('owner overrides affect each color independently', () {
    final defaults = VipRoomVisuals.forLevel(6)!;
    final customized = VipRoomVisuals.forLevel(6, {'wave': 0x123456})!;
    expect(defaults.equippedWaveTint, isNull);
    expect(customized.equippedWaveTint!.toARGB32(), 0xFF123456);
    expect(customized.frameColors, defaults.frameColors);
    expect(customized.bubbleColors, defaults.bubbleColors);
  });
}
