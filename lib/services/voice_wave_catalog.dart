import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

enum VoiceWaveCollection {
  circular('موجات حول المايك'),
  pulse('موجات النبض'),
  rotating('الموجات الدوّارة'),
  fantasy('الموجات الخيالية'),
  animated('الموجات المتحركة');

  const VoiceWaveCollection(this.label);

  final String label;
  static const designsPerCollection = 50;
  static const firstAnimatedId = 201;
  static const lastId = 250;

  static bool isAnimated(int id) => id >= firstAnimatedId && id <= lastId;

  Iterable<int> get ids => Iterable<int>.generate(
    designsPerCollection,
    (offset) => index * designsPerCollection + offset + 1,
  );
}

class VoiceWaveListing {
  const VoiceWaveListing({this.visible = true, this.price});

  final bool visible;
  final int? price;

  static String labelFor(int id) => VoiceWaveCollection.isAnimated(id)
      ? 'موجة متحركة ${id - VoiceWaveCollection.firstAnimatedId + 1}'
      : 'موجة $id';

  static VoiceWaveListing resolve(int id, VoiceWaveListing? configured) =>
      VoiceWaveListing(
        visible: configured?.visible ?? true,
        price:
            configured?.price ??
            (VoiceWaveCollection.isAnimated(id)
                ? (id - VoiceWaveCollection.firstAnimatedId + 1) * 5000
                : null),
      );

  String get priceLabel => switch (price) {
    null => 'غير مسعّرة',
    0 => 'مجانية',
    final amount => '$amount كونز',
  };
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
          price: doc.data()['price'] as int?,
        ),
    },
  );

  Future<void> setVisible(int id, bool visible) =>
      _listings.doc('$id').set({'visible': visible}, SetOptions(merge: true));

  Future<void> setPrice(int id, int price) =>
      _listings.doc('$id').set({'price': price}, SetOptions(merge: true));

  CollectionReference<Map<String, dynamic>> _purchases(String uid) =>
      FirebaseFirestore.instance.collection('voiceWavePurchases/$uid/waves');

  Stream<bool> watchOwnership(String uid, int id) =>
      _purchases(uid).doc('$id').snapshots().map((doc) => doc.exists);

  Stream<List<int>> watchOwnedWaves(String uid) =>
      _purchases(uid).snapshots().map(
        (snapshot) =>
            snapshot.docs
                .map((doc) => int.tryParse(doc.id))
                .whereType<int>()
                .where((id) => id >= 1 && id <= VoiceWaveCollection.lastId)
                .toList()
              ..sort(),
      );

  Stream<int?> watchEquipped(String uid) => FirebaseFirestore.instance
      .doc('equippedVoiceWaves/$uid')
      .snapshots()
      .map((doc) => doc.data()?['id'] as int?);

  Future<void> purchase(String uid, int id, int price) =>
      _change(uid, 'purchase', {'id': id, 'price': price});

  Future<void> equip(String uid, int id, {required bool equipped}) =>
      _change(uid, equipped ? 'equip' : 'unequip', {'id': id});

  Future<void> _change(String uid, String action, Map<String, int> body) async {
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
