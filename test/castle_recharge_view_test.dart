// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/castle_market_pack_service.dart';
import 'package:roqksa/widgets/castle_recharge_view.dart';

CastleMarketPack _pack(String id, String title, String currency, int price) =>
    CastleMarketPack({
      'id': id,
      'title': title,
      'currency': currency,
      'price': price,
      'food': 120000,
      for (final key in castlePackQuantities.keys)
        if (key != 'food') key: 0,
      'castleSkin': '',
      'extras': [],
    });

void main() {
  test('discount uses the same rounded price up to its expiry', () {
    final expires = DateTime.utc(2026, 12, 16, 12);
    final pack = CastleMarketPack({
      ..._pack('royal', 'الحماية الملكية', 'sar', 1879).data,
      'offer': {'percent': 50, 'endsAt': expires.millisecondsSinceEpoch},
    });
    final active = expires.subtract(const Duration(milliseconds: 1));
    expect(pack.formatPrice(pack.priceAt(active)), '9.40 ر.س');
    expect(pack.priceAt(expires), 1879);
  });

  testWidgets('carousel uses live pack details and only allows coin purchase', (
    tester,
  ) async {
    CastleMarketPack? bought;
    final riyals = _pack('royal', 'الحماية الملكية', 'sar', 1879);
    final coins = _pack('resources', 'الموارد السريعة', 'coins', 220);
    void noop() {}
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: CastleRechargeView(
              packs: [riyals, coins],
              balance: 2340,
              onBack: noop,
              onWallet: noop,
              onHelp: noop,
              onSubscriptions: noop,
              onOffers: noop,
              onMissions: noop,
              onInventory: noop,
              onBuy: (pack, _) => bought = pack,
              canBuy: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('🪙 2,340'), findsOneWidget);
    expect(find.text('18.79 ر.س'), findsOneWidget);
    expect(find.text('× 120,000'), findsOneWidget);
    final priceButton = find.widgetWithText(TextButton, '18.79 ر.س');
    expect(tester.widget<TextButton>(priceButton).onPressed, isNull);
    expect(find.text('تعديل'), findsNothing);

    await tester.tap(find.byTooltip('الباقة التالية'));
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, '220 كونز'));
    expect(bought, same(coins));
    expect(tester.takeException(), isNull);
  });
}
