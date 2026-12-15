import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const castlePackQuantities = {
  'food': 'قمح',
  'wood': 'خشب',
  'stone': 'حجر',
  'speedup': 'تسريع (دقائق)',
  'shield8': 'درع ٨ ساعات',
  'shield24': 'درع ٢٤ ساعة',
  'randomTp': 'نقل عشوائي',
  'exactTp': 'نقل محدد',
};

class CastleMarketPack {
  const CastleMarketPack(this.data);

  final Map<String, dynamic> data;
  String get id => data['id'] as String;
  String get title => data['title'] as String;
  String get currency => data['currency'] as String;
  int get price => data['price'] as int;
  String get skin => data['castleSkin'] as String;
  List<Map<String, dynamic>> get extras => (data['extras'] as List)
      .map((item) => Map<String, dynamic>.from(item as Map))
      .toList(growable: false);
  int quantity(String key) => data[key] as int;
  String get priceInput =>
      currency == 'sar' ? (price / 100).toStringAsFixed(2) : '$price';
  String get priceLabel => formatPrice(price);

  Map<String, dynamic>? get offer => data['offer'] as Map<String, dynamic>?;
  int get offerPercent => offer?['percent'] as int? ?? 0;
  int? get offerEndsAt => offer?['endsAt'] as int?;

  Duration offerRemaining(DateTime now) =>
      Duration(milliseconds: (offerEndsAt ?? 0) - now.millisecondsSinceEpoch);

  int priceAt(DateTime now) {
    if (offerPercent <= 0 || offerRemaining(now) <= Duration.zero) return price;
    return ((price * (100 - offerPercent) + 50) ~/ 100).clamp(1, price).toInt();
  }

  String formatPrice(int amount) => currency == 'sar'
      ? '${(amount / 100).toStringAsFixed(2)} ر.س'
      : '$amount كونز';
}

class CastlePackCatalog {
  const CastlePackCatalog(this.packs, this.revision);
  final List<CastleMarketPack> packs;
  final int revision;
}

class CastleMarketPackService {
  const CastleMarketPackService();

  CollectionReference<Map<String, dynamic>> _receipts(String tribeId) =>
      FirebaseFirestore.instance.collection(
        'tribes/$tribeId/castlePackReceipts',
      );

  static Future<List<CastleMarketPack>> defaults() async => _decode(
    await rootBundle.loadString('assets/tribes/castle-market-defaults.json'),
  );

  static List<CastleMarketPack> _decode(String json) =>
      (jsonDecode(json) as List)
          .map(
            (pack) => CastleMarketPack(Map<String, dynamic>.from(pack as Map)),
          )
          .toList(growable: false);

  Stream<CastlePackCatalog> watch() => FirebaseFirestore.instance
      .doc('appConfig/castleMarketPacks')
      .snapshots()
      .asyncMap((doc) async {
        final data = doc.data();
        return data == null
            ? CastlePackCatalog(await defaults(), 0)
            : CastlePackCatalog(
                _decode(data['payload'] as String),
                data['revision'] as int,
              );
      });

  Stream<List<CastleMarketPack>> inventory(String tribeId, bool secondary) =>
      _receipts(tribeId)
          .where('city', isEqualTo: secondary ? 'secondCity' : 'city')
          .snapshots()
          .map(
            (snapshot) => [
              for (final doc in snapshot.docs)
                CastleMarketPack(
                  jsonDecode(doc.data()['payload'] as String)
                      as Map<String, dynamic>,
                ),
            ],
          );

  String newId() => FirebaseFirestore.instance.collection('appConfig').doc().id;

  Future<void> save(List<CastleMarketPack> packs, int revision) => _send(
    'configure',
    {'packs': packs.map((p) => p.data).toList(), 'revision': revision},
  );

  Future<void> buy(
    CastleMarketPack pack,
    int revision,
    String tribeId,
    bool secondary,
    String requestId, {
    required int quotedPrice,
  }) => _send('buy', {
    'id': pack.id,
    'price': quotedPrice,
    'revision': revision,
    'tribeId': tribeId,
    'secondary': secondary,
    'requestId': requestId,
  });

  Future<void> relocate(String tribeId, String tile, String expectedTile) =>
      _send('relocate', {
        'tribeId': tribeId,
        'tile': tile,
        'expectedTile': expectedTile,
      });

  Future<void> _send(String action, Map<String, Object> body) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('سجّل الدخول للمتابعة.');
    final result = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/castle-market-packs/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (result.statusCode != 200) {
      final error = jsonDecode(result.body);
      throw StateError(
        error is Map && error['error'] is String
            ? error['error'] as String
            : 'تعذّر تنفيذ الطلب.',
      );
    }
  }
}
