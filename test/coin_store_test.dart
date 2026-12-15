import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/coin_store_service.dart';

void main() {
  test(
    'the initial seven packages contain the requested quantities and prices',
    () {
      final config = CoinStoreConfig.fromMap(null);
      expect(config.packages, hasLength(7));
      expect(config.packages.map((pack) => (pack.coins, pack.priceHalalas)), [
        (220, 2200),
        (2100, 19900),
        (2700, 25000),
        (3900, 35000),
        (24000, 200000),
        (37000, 300000),
        (65000, 500000),
      ]);
      expect(config.offer.enabled, isFalse);
    },
  );

  test('scheduled discounts apply to the selected package in halalas', () {
    final start = DateTime.utc(2026, 12, 11, 9);
    final end = DateTime.utc(2026, 12, 11, 21);
    final offer = CoinOffer(
      enabled: true,
      title: 'عروض الجمعة',
      packageIndex: 4,
      discount: 20,
      startsAt: start,
      endsAt: end,
    );
    expect(offer.appliesTo(4), isTrue);
    expect(offer.appliesTo(5), isFalse);
    expect(offer.activeAt(start.subtract(const Duration(seconds: 1))), isFalse);
    expect(offer.activeAt(start), isTrue);
    expect(offer.activeAt(end), isFalse);
    expect(offer.discountedPrice(10000), 8000);
    expect(offer.discountedPrice(999), 799);
    expect(offer.discountedPrice(1), 1);
  });
}
