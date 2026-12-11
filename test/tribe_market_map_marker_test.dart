import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_market_service.dart';
import 'package:roqksa/widgets/tribe_market_map_marker.dart';

void main() {
  testWidgets(
    'a rented market can be opened beside a castle with no buildable plot',
    (tester) async {
      final start = DateTime.utc(2026, 12, 11);
      final end = start.add(const Duration(days: 1));
      final clock = ValueNotifier(start);
      addTearDown(clock.dispose);
      final market = TribeMarket('castle', {
        'sellerUid': 'renter',
        'leaseId': 'lease',
        'endsAt': Timestamp.fromDate(end),
      });
      var opened = 0;
      const castlePoint = Offset(150, 150);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(
            children: [
              TribeMarketMapMarker(
                castlePoint: castlePoint,
                groundPoint: null,
                castleName: 'نجد',
                market: market,
                clock: clock,
                onOpen: () => opened++,
              ),
            ],
          ),
        ),
      );

      final sign = find.text('سوق');
      expect(sign, findsOneWidget);
      expect(tester.getCenter(sign).dx, greaterThan(castlePoint.dx));
      await tester.tap(sign);
      expect(opened, 1);

      clock.value = end;
      await tester.pump();
      expect(sign, findsNothing);
    },
  );
}
