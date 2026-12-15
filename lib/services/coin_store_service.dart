import 'package:cloud_firestore/cloud_firestore.dart';

enum CoinPurchaseMode { free, paid }

class CoinPurchaseSettings {
  const CoinPurchaseSettings();

  DocumentReference<Map<String, dynamic>> get document =>
      FirebaseFirestore.instance.doc('appConfig/coinPurchaseMode');

  static CoinPurchaseMode fromData(Map<String, dynamic>? data) =>
      data?['mode'] == 'paid' ? CoinPurchaseMode.paid : CoinPurchaseMode.free;

  Stream<CoinPurchaseMode> watch() =>
      document.snapshots().map((snapshot) => fromData(snapshot.data()));

  Future<void> save(CoinPurchaseMode mode) => document.set({'mode': mode.name});
}

class CoinPackage {
  const CoinPackage(this.coins, this.priceHalalas);

  final int coins;
  final int priceHalalas;

  Map<String, int> toMap() => {
    'coins': coins,
    'priceHalalas': priceHalalas,
  };
}

class CoinOffer {
  const CoinOffer({
    required this.enabled,
    required this.title,
    required this.packageIndex,
    required this.discount,
    required this.startsAt,
    required this.endsAt,
  });

  final bool enabled;
  final String title;
  final int packageIndex;
  final int discount;
  final DateTime? startsAt;
  final DateTime? endsAt;

  bool activeAt(DateTime now) {
    final start = startsAt;
    final end = endsAt;
    return enabled && start != null && end != null &&
        !now.isBefore(start) && now.isBefore(end);
  }

  bool appliesTo(int index) => packageIndex == -1 || packageIndex == index;

  int discountedPrice(int priceHalalas) =>
      ((priceHalalas * (100 - discount) + 50) ~/ 100).clamp(1, priceHalalas);

  Map<String, Object?> toMap() => {
    'enabled': enabled,
    'title': title,
    'packageIndex': packageIndex,
    'discount': discount,
    'startsAt': startsAt,
    'endsAt': endsAt,
  };
}

class CoinStoreConfig {
  const CoinStoreConfig({
    required this.packages,
    required this.offer,
    this.revision,
  });

  static const initial = CoinStoreConfig(
    packages: [
      CoinPackage(220, 2200),
      CoinPackage(2100, 19900),
      CoinPackage(2700, 25000),
      CoinPackage(3900, 35000),
      CoinPackage(24000, 200000),
      CoinPackage(37000, 300000),
      CoinPackage(65000, 500000),
    ],
    offer: CoinOffer(
      enabled: false,
      title: 'عروض الجمعة',
      packageIndex: -1,
      discount: 20,
      startsAt: null,
      endsAt: null,
    ),
  );

  final List<CoinPackage> packages;
  final CoinOffer offer;
  final Timestamp? revision;

  factory CoinStoreConfig.fromMap(Map<String, dynamic>? data) {
    if (data == null) return initial;
    final packs = data['packages'] as List;
    final promo = data['offer'] as Map;
    return CoinStoreConfig(
      packages: [
        for (final pack in packs.cast<Map>())
          CoinPackage(pack['coins'] as int, pack['priceHalalas'] as int),
      ],
      offer: CoinOffer(
        enabled: promo['enabled'] as bool,
        title: promo['title'] as String,
        packageIndex: promo['packageIndex'] as int,
        discount: promo['discount'] as int,
        startsAt: (promo['startsAt'] as Timestamp?)?.toDate(),
        endsAt: (promo['endsAt'] as Timestamp?)?.toDate(),
      ),
      revision: data['updatedAt'] as Timestamp?,
    );
  }

  bool hasDiscountedPackage(CoinOffer offer) => packages.indexed.any(
    (entry) {
      final price = entry.$2.priceHalalas;
      return offer.appliesTo(entry.$1) &&
          price > 0 &&
          offer.discountedPrice(price) < price;
    },
  );
}

class CoinStoreConflict implements Exception {
  const CoinStoreConflict();
}

class CoinStoreService {
  const CoinStoreService();

  static const String path = 'appConfig/coinStore';

  Stream<CoinStoreConfig> watch() => FirebaseFirestore.instance
      .doc(path)
      .snapshots()
      .map((snapshot) => CoinStoreConfig.fromMap(snapshot.data()));

  Future<void> save(CoinStoreConfig config) async {
    final db = FirebaseFirestore.instance;
    final reference = db.doc(path);
    await db.runTransaction((transaction) async {
      final old = await transaction.get(reference);
      if (old.data()?['updatedAt'] != config.revision) {
        throw const CoinStoreConflict();
      }
      transaction.set(reference, {
        'packages': config.packages.map((pack) => pack.toMap()).toList(),
        'offer': config.offer.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
