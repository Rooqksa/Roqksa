import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

abstract final class VoiceWaveCollection {
  static const animatedLabel = 'الموجات المتحركة';
  static const designsPerCollection = 50;
  static const firstAnimatedId = 201;
  static const lastId = 255;
  static const selectedDesigns = {251: 7, 252: 20, 253: 26, 254: 27, 255: 30};

  static bool isAnimated(int id) => id >= firstAnimatedId && id <= lastId;

  static final animatedIds = List<int>.unmodifiable([
    ...selectedDesigns.keys,
    for (var id = firstAnimatedId; id < selectedDesigns.keys.first; id++) id,
  ]);
}

enum VoiceWaveTerm {
  daily('يوم واحد', 'dailyPrice'),
  weekly('أسبوع', 'weeklyPrice'),
  monthly('شهر (٣٠ يومًا)', 'monthlyPrice');

  const VoiceWaveTerm(this.label, this.priceField);

  final String label;
  final String priceField;
}

class VoiceWaveListing {
  const VoiceWaveListing({this.visible = true, this.prices = const {}});

  final bool visible;
  final Map<VoiceWaveTerm, int> prices;

  static String labelFor(int id) {
    final design = VoiceWaveCollection.selectedDesigns[id];
    if (design != null) return 'موجة التصميم $design';
    return VoiceWaveCollection.isAnimated(id)
        ? 'موجة متحركة ${id - VoiceWaveCollection.firstAnimatedId + 1}'
        : 'موجة $id';
  }

  String get priceLabel {
    if (prices.isEmpty) return 'غير مسعّرة';
    final lowest = prices.values.reduce((a, b) => a < b ? a : b);
    return lowest == 0 ? 'تتوفر مدة مجانية' : 'من $lowest كونز';
  }
}

class VoiceWaveCatalog {
  const VoiceWaveCatalog();

  static const maxPrice = 1000000000;

  CollectionReference<Map<String, dynamic>> get _listings =>
      FirebaseFirestore.instance.collection('voiceWaveListings');

  Stream<Map<int, VoiceWaveListing>> watch() => _listings.snapshots().map(
    (snapshot) => {
      for (final doc in snapshot.docs)
        int.parse(doc.id): VoiceWaveListing(
          visible: doc.data()['visible'] != false,
          prices: {
            for (final term in VoiceWaveTerm.values)
              if (doc.data()[term.priceField] case final int price) term: price,
          },
        ),
    },
  );

  Future<void> setVisible(int id, bool visible) =>
      _listings.doc('$id').set({'visible': visible}, SetOptions(merge: true));

  Future<void> setPrices(int id, Map<VoiceWaveTerm, int> prices) =>
      _listings.doc('$id').set({
        for (final term in VoiceWaveTerm.values) term.priceField: prices[term],
      }, SetOptions(merge: true));

  CollectionReference<Map<String, dynamic>> _purchases(String uid) =>
      FirebaseFirestore.instance.collection('voiceWavePurchases/$uid/waves');

  Stream<bool> watchOwnership(String uid, int id) =>
      _watchActive(_purchases(uid).doc('$id').snapshots().map((doc) => [doc]))
          .map((ids) => ids.isNotEmpty);

  Stream<List<int>> watchOwnedWaves(String uid) => _watchActive(
    _purchases(uid).snapshots().map((snapshot) => snapshot.docs),
  );

  Stream<int?> watchEquipped(String uid) => _watchActive(
    FirebaseFirestore.instance
        .doc('equippedVoiceWaves/$uid')
        .snapshots()
        .map((doc) => [doc]),
    idFromData: true,
  ).map((ids) => ids.firstOrNull);

  Stream<List<int>> _watchActive(
    Stream<List<DocumentSnapshot<Map<String, dynamic>>>> snapshots, {
    bool idFromData = false,
  }) => Stream.multi((controller) {
    Timer? expiry;
    var documents = <DocumentSnapshot<Map<String, dynamic>>>[];

    void emit() {
      expiry?.cancel();
      final now = DateTime.now();
      DateTime? nextExpiry;
      final active = <int>[];
      for (final doc in documents) {
        final data = doc.data();
        if (data == null) continue;
        final id = idFromData ? data['id'] : int.tryParse(doc.id);
        if (id is! int || id < 1 || id > VoiceWaveCollection.lastId) continue;
        if (data['expiresAt'] case final Timestamp timestamp) {
          final end = timestamp.toDate();
          if (!end.isAfter(now)) continue;
          if (nextExpiry == null || end.isBefore(nextExpiry)) nextExpiry = end;
        }
        active.add(id);
      }
      controller.add(active..sort());
      if (nextExpiry != null) expiry = Timer(nextExpiry.difference(now), emit);
    }

    final subscription = snapshots.listen(
      (snapshot) {
        documents = snapshot;
        emit();
      },
      onError: controller.addError,
      onDone: () {
        expiry?.cancel();
        controller.close();
      },
    );
    controller.onCancel = () async {
      expiry?.cancel();
      await subscription.cancel();
    };
  });

  Future<void> purchase(String uid, int id, VoiceWaveTerm term, int price) =>
      _change(uid, 'purchase', {'id': id, 'term': term.name, 'price': price});

  Future<void> equip(String uid, int id, {required bool equipped}) =>
      _change(uid, equipped ? 'equip' : 'unequip', {'id': id});

  Future<void> _change(
    String uid,
    String action,
    Map<String, Object> body,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null || user?.uid != uid) {
      throw const FormatException('سجّل الدخول للمتابعة.');
    }
    final response = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/voice-waves/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode == 200) return;
    final data = jsonDecode(response.body);
    final message = data is Map ? data['error'] : null;
    throw FormatException(message is String ? message : 'تعذّر إكمال العملية.');
  }
}
