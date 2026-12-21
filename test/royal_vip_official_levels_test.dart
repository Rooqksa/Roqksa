import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/vip_level_perks.dart';
import 'package:roqksa/services/vip_service.dart';
import 'package:roqksa/vip_kit/vip_kit_collection.dart';

void main() {
  test('official kits reserve ranks 18 and 19 without increasing earned ranks',
      () {
    for (final kit in VipKitCollection.values) {
      expect(
          VipService.levelOf(
              {'officialVipLevel': kit.level, 'chargeVipLevel': 17}),
          kit.level);
      expect(
          VipService.levelOf(
              {'vipLevel': kit.level, 'chargeVipLevel': kit.level}),
          0);
      expect(VipService.equippedFrameLevelOf({'officialVipLevel': kit.level}),
          kit.level);
      expect(VipKitCollection.forLevel(kit.level), kit);
      final plan = VipPerkPlan.defaultsFor(kit.level);
      expect(plan.style(VipPerk.royalFrame), kit.level);
      expect(plan.style(VipPerk.entranceEffect), kit.level);
      expect(VipService.bubbleCatalogLevel(plan.style(VipPerk.chatBubble)),
          kit.level);
    }
    expect(VipKitCollection.forLevel(8), isNull);
    expect(VipService.officialLevelOf({'officialVipLevel': 20}), isNull);
  });
}
