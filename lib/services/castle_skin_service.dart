import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class CastleSkin {
  const CastleSkin(this.id, this.name);

  static const store = [
    CastleSkin(3, 'عنقاء النار'),
    CastleSkin(4, 'الريشة الذهبية'),
    CastleSkin(7, 'الشفق الزمردي'),
    CastleSkin(9, 'نجمة الجليد'),
    CastleSkin(10, 'الفلك الذهبي'),
  ];

  static const unlockLevel = 20;
  static const _officialStyles = {1: 1, 2: 5, 3: 6, 4: 8};

  final int id;
  final String name;

  static int? resolve(int style, int? level, int? equipped) {
    if (store.any((skin) => skin.id == equipped)) return equipped;
    return (level ?? 1) >= unlockLevel ? _officialStyles[style] : null;
  }

  static String preview(int id) => 'assets/tribes/castle-skin-$id-preview.webp';
  static String sprite(int id) => 'assets/tribes/castle-skin-$id.webp';

  static String mapArtwork(int style, int? level, int? equipped) {
    final skin = resolve(style, level, equipped);
    return skin == null
        ? 'assets/tribes/world-castle-$style.webp'
        : sprite(skin);
  }
}

class CastleSkinListing {
  CastleSkinListing(Map<String, dynamic> data)
    : visible = data['visible'] == true,
      price = data['price'] as int;

  final bool visible;
  final int price;
}

class CastleSkinService {
  const CastleSkinService();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Stream<Map<int, CastleSkinListing>> listings({bool admin = false}) {
    final collection = _db.collection('castleSkinListings');
    final query = admin
        ? collection
        : collection.where('visible', isEqualTo: true);
    return query.snapshots().map(
      (snapshot) => {
        for (final doc in snapshot.docs)
          if (int.tryParse(doc.id) case final int id)
            id: CastleSkinListing(doc.data()),
      },
    );
  }

  Stream<Set<int>> purchases(String uid) => _db
      .collection('castleSkinPurchases/$uid/skins')
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            if (int.tryParse(doc.id) case final int id) id,
        },
      );

  Future<void> configure(int id, bool visible, int price) =>
      _request('configure', {'id': id, 'visible': visible, 'price': price});

  Future<void> purchase(int id, int price) =>
      _request('purchase', {'id': id, 'price': price});

  Future<void> equip(int id, String tribeId, {required bool remove}) =>
      _request(remove ? 'unequip' : 'equip', {'id': id, 'tribeId': tribeId});

  Future<void> _request(String action, Map<String, Object> input) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || auth.currentUser?.uid != user?.uid) {
      throw StateError('سجّل الدخول أولًا.');
    }
    Future<http.Response> send() => http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/castle-skins/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(input),
        )
        .timeout(const Duration(seconds: 12));

    http.Response response;
    try {
      response = await send();
    } on TimeoutException {
      if (action != 'purchase' || auth.currentUser?.uid != user?.uid) rethrow;
      response = await send();
    }
    if (auth.currentUser?.uid != user?.uid) throw StateError('تغيّر الحساب.');
    final Object? result;
    try {
      result = jsonDecode(response.body);
    } on FormatException {
      throw StateError('متجر زينات القلاع غير متاح حاليًا.');
    }
    if (response.statusCode != 200 || result is! Map || result['ok'] != true) {
      final error = result is Map ? result['error'] : null;
      throw StateError(error is String ? error : 'تعذّر إتمام العملية.');
    }
  }
}
