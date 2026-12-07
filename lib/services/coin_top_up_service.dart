import 'package:cloud_firestore/cloud_firestore.dart';

import 'vip_charging_service.dart';

class CoinTopUpOrder {
  const CoinTopUpOrder(this.id, this.uid, this.coins, this.priceHalalas,
      this.reference, this.status, this.createdAt, {this.isGift = false});

  factory CoinTopUpOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return CoinTopUpOrder(
      doc.id,
      data['uid'] as String,
      data['coins'] as int,
      data['priceHalalas'] as int,
      data['reference'] as String,
      data['status'] as String,
      (data['createdAt'] as Timestamp?)?.toDate(),
      isGift: data['purchaseMode'] == 'ownerGift',
    );
  }

  final String id;
  final String uid;
  final int coins;
  final int priceHalalas;
  final String reference;
  final String status;
  final DateTime? createdAt;
  final bool isGift;
  bool get isFree => priceHalalas == 0;
}

class CoinTopUpService {
  const CoinTopUpService();

  CollectionReference<Map<String, dynamic>> get _orders =>
      FirebaseFirestore.instance.collection('coinTopUpOrders');

  DocumentReference<Map<String, dynamic>> get _settings =>
      FirebaseFirestore.instance.doc('appConfig/coinTopUp');

  Stream<String> watchInstructions() =>
      _settings.snapshots().map((doc) => doc.data()?['instructions'] as String? ?? '');

  Future<void> saveInstructions(String instructions) =>
      _settings.set({'instructions': instructions.trim()});

  Stream<List<CoinTopUpOrder>> watchOwnOrders(String uid) =>
      _watch(_orders.where('uid', isEqualTo: uid));

  Stream<List<CoinTopUpOrder>> watchPendingOrders() =>
      _watch(_orders.where('status', isEqualTo: 'pending').limit(100));

  Stream<List<CoinTopUpOrder>> _watch(Query<Map<String, dynamic>> query) =>
      query.snapshots().map((snapshot) {
        final orders = snapshot.docs.map(CoinTopUpOrder.fromDoc).toList();
        orders.sort((a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
            .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0));
        return orders;
      });

  Future<void> request({
    required String uid,
    required int index,
    required int coins,
    required int priceHalalas,
    required String reference,
  }) async {
    await _orders.add({
      'uid': uid,
      'packageIndex': index,
      'coins': coins,
      'priceHalalas': priceHalalas,
      'reference': reference.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> claimFree({
    required String uid,
    required int index,
    required int coins,
  }) async {
    await _orders.add({
      'uid': uid,
      'packageIndex': index,
      'coins': coins,
      'priceHalalas': 0,
      'reference': '',
      'status': 'approved',
      'purchaseMode': 'free',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> decide(String id, {required bool approve}) => approve
      ? const VipChargingService().countOrder(_orders.doc(id))
      : _orders.doc(id).update({
          'status': 'rejected',
          'reviewedAt': FieldValue.serverTimestamp(),
        });
}
