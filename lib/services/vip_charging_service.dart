import 'package:cloud_firestore/cloud_firestore.dart';

import 'coin_store_service.dart';

class VipChargingConfig {
  const VipChargingConfig(this.thresholds, this.nameEffects);

  static const levelCount = 17;
  static const maxThreshold = 1000000000000;
  final List<int> thresholds;
  final List<String> nameEffects;

  static VipChargingConfig? read(Map<String, dynamic>? data) {
    if (data == null) return null;
    return VipChargingConfig(
      List<int>.from(data['thresholds'] as List),
      List<String>.from(data['nameEffects'] as List),
    );
  }

  int earnedLevel(int total) {
    final next = thresholds.indexWhere((threshold) => total < threshold);
    return next == -1 ? thresholds.length : next;
  }

  String? effectFor(int level) {
    if (level < 1 || level > nameEffects.length) return null;
    final effect = nameEffects[level - 1];
    return effect.isEmpty ? null : effect;
  }
}

class VipChargingService {
  const VipChargingService();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get _config => _db.doc('appConfig/vipCharging');

  DocumentReference<Map<String, dynamic>> progress(String uid) =>
      _db.collection('vipChargingProgress').doc(uid);

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      _db.collection('publicProfiles').doc(uid);

  Stream<VipChargingConfig?> watchConfig() =>
      _config.snapshots().map((doc) => VipChargingConfig.read(doc.data()));

  Future<void> saveConfig(VipChargingConfig config) => _config.set({
    'thresholds': config.thresholds,
    'nameEffects': config.nameEffects,
  });

  Stream<int> watchTotal(String uid) => progress(uid).snapshots().map(
    (doc) => doc.data()?['total'] as int? ?? 0,
  );

  Future<void> countOrder(DocumentReference<Map<String, dynamic>> orderRef) async {
    await _db.runTransaction((transaction) async {
      final order = (await transaction.get(orderRef)).data();
      if (order == null || order['status'] == 'rejected') {
        throw StateError('Order is unavailable for approval.');
      }
      if (order['vipCounted'] == true) return;
      final mode = await transaction.get(const CoinPurchaseSettings().document);
      if (CoinPurchaseSettings.fromData(mode.data()) != CoinPurchaseMode.paid ||
          !_isPaidOrder(order)) {
        throw StateError('تنشيط الشحن المدفوع مطلوب لاحتساب هذا الطلب.');
      }

      final uid = order['uid'] as String;
      final progressRef = progress(uid);
      final profileRef = _profile(uid);
      final progressData = (await transaction.get(progressRef)).data();
      final profile = (await transaction.get(profileRef)).data();
      final config = VipChargingConfig.read((await transaction.get(_config)).data());
      final total = (progressData?['total'] as int? ?? 0) + (order['coins'] as int);

      transaction.update(orderRef, {
        if (order['status'] == 'pending') ...{
          'status': 'approved',
          'reviewedAt': FieldValue.serverTimestamp(),
        },
        'vipCounted': true,
      });
      transaction.set(progressRef, {'total': total, 'orderId': orderRef.id});
      _writePromotion(transaction, profileRef, profile, config, total);
    });
  }

  void _writePromotion(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> reference,
    Map<String, dynamic>? profile,
    VipChargingConfig? config,
    int total,
  ) {
    final level = config?.earnedLevel(total) ?? 0;
    if (profile != null && level > (profile['chargeVipLevel'] as int? ?? 0)) {
      transaction.update(reference, {'chargeVipLevel': level});
    }
  }

  Future<void> syncApprovedOrders() async {
    final settings = await const CoinPurchaseSettings().document.get();
    if (CoinPurchaseSettings.fromData(settings.data()) != CoinPurchaseMode.paid) return;
    final orders = await _db.collection('coinTopUpOrders')
        .where('status', isEqualTo: 'approved').get();
    for (final order in orders.docs) {
      final data = order.data();
      if (data['vipCounted'] != true && _isPaidOrder(data)) await countOrder(order.reference);
    }

    final accounts = await _db.collection('vipChargingProgress').get();
    for (final account in accounts.docs) {
      await _db.runTransaction((transaction) async {
        final mode = await transaction.get(const CoinPurchaseSettings().document);
        if (CoinPurchaseSettings.fromData(mode.data()) != CoinPurchaseMode.paid) return;
        final profileRef = _profile(account.id);
        final profile = (await transaction.get(profileRef)).data();
        final total = (await transaction.get(account.reference)).data()?['total'] as int? ?? 0;
        final config = VipChargingConfig.read((await transaction.get(_config)).data());
        _writePromotion(transaction, profileRef, profile, config, total);
      });
    }
  }

  bool _isPaidOrder(Map<String, dynamic> data) =>
      (data['purchaseMode'] ?? 'paid') == 'paid' &&
      (data['priceHalalas'] as int? ?? 0) > 0;
}
