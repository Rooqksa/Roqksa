// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/screens/official_vip_screen.dart';
import 'package:roqksa/services/coin_store_service.dart';
import 'package:roqksa/services/vip_level_perks.dart';

void main() {
  testWidgets('VIP 17 reuses the catalog when returning from VIP 16',
      (tester) async {
    final catalog = StreamController<Map<int, VipPerkPlan>>.broadcast();
    addTearDown(catalog.close);

    await tester.pumpWidget(MaterialApp(
      home: OfficialVipScreen.withStreams(
        uid: 'vip-member',
        profile: Stream.value({'officialVipLevel': 17}),
        perks: catalog.stream,
        purchaseMode: Stream.value(CoinPurchaseMode.free),
      ),
    ));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    catalog.add(const {
      16: VipPerkPlan(enabled: {VipPerk.rankBadge}),
      17: VipPerkPlan(
          active: true, enabled: {VipPerk.rankBadge, VipPerk.vipSupport}),
    });
    await tester.pumpAndSettle();

    expect(find.text('شعار VIP 17'), findsOneWidget);
    expect(find.text('دعم VIP'), findsOneWidget);

    final hero = find.byWidgetPredicate((widget) =>
        widget is Image &&
        widget.image == const AssetImage('assets/royal-vip/hero-custom.webp'));
    final rect = tester.getRect(hero);
    final number = tester.getCenter(find.text('17'));
    expect((number.dx - rect.left) / rect.width, closeTo(.175, .012));
    expect((number.dy - rect.top) / rect.height, closeTo(.59, .016));

    for (final level in [16, 17]) {
      await tester.tap(find.byTooltip('اختر المستوى للمعاينة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('VIP $level'));
      await tester.pumpAndSettle();
      expect(find.text('شعار VIP $level'), findsOneWidget);
      expect(find.text('دعم VIP'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
