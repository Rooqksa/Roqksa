import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

enum MarketResource {
  food('قمح'),
  wood('خشب'),
  stone('حجر');

  const MarketResource(this.label);
  final String label;
}

class TribeMarketTerms {
  TribeMarketTerms(Map<String, dynamic>? data)
    : enabled = data?['enabled'] == true,
      price = data?['price'] as int? ?? 0,
      days = data?['days'] as int? ?? 7,
      maxMarkets = data?['maxMarkets'] as int? ?? 5;

  final bool enabled;
  final int price;
  final int days;
  final int maxMarkets;
}

class TribeMarket {
  TribeMarket(this.id, Map<String, dynamic> data)
    : sellerUid = data['sellerUid'] as String,
      leaseId = data['leaseId'] as String,
      endsAt = (data['endsAt'] as Timestamp).toDate(),
      stock = _amounts(data['stock']),
      prices = _amounts(data['prices']);

  final String id;
  final String sellerUid;
  final String leaseId;
  final DateTime endsAt;
  final Map<MarketResource, int> stock;
  final Map<MarketResource, int> prices;

  bool activeAt(DateTime now) => endsAt.isAfter(now);

  static Map<MarketResource, int> _amounts(dynamic data) => {
    for (final resource in MarketResource.values)
      resource: (data as Map?)?[resource.name] as int? ?? 0,
  };
}

class TribeMarketService {
  const TribeMarketService();

  static const artwork = 'assets/tribes/world-resource-market.webp';
  static const _host = 'roqksa-agora.j222j2222.workers.dev';

  CollectionReference<Map<String, dynamic>> get _markets =>
      FirebaseFirestore.instance.collection('tribeMarkets');

  Stream<TribeMarketTerms> terms() => FirebaseFirestore.instance
      .doc('appConfig/tribeMarkets')
      .snapshots()
      .map((doc) => TribeMarketTerms(doc.data()));

  Stream<List<TribeMarket>> markets() => _markets.snapshots().map(
    (event) => [for (final doc in event.docs) TribeMarket(doc.id, doc.data())],
  );

  Stream<TribeMarket?> market(String id) => _markets
      .doc(id)
      .snapshots()
      .map((doc) => doc.exists ? TribeMarket(doc.id, doc.data()!) : null);

  Future<void> configure(bool enabled, int price, int days, int maxMarkets) =>
      _request('configure', {
        'enabled': enabled,
        'price': price,
        'days': days,
        'maxMarkets': maxMarkets,
      });

  Future<void> rent(String id, TribeMarketTerms terms) =>
      _request('rent', {'id': id, 'price': terms.price, 'days': terms.days});

  Future<void> grant(TribeMarket market, Map<MarketResource, int> amounts) =>
      _request('grant', {
        'id': market.id,
        'leaseId': market.leaseId,
        'values': amounts.map((key, value) => MapEntry(key.name, value)),
        'requestId': _markets.doc().id,
      });

  Future<void> prices(TribeMarket market, Map<MarketResource, int> amounts) =>
      _request('prices', {
        'id': market.id,
        'leaseId': market.leaseId,
        'values': amounts.map((key, value) => MapEntry(key.name, value)),
      });

  Future<void> buy(TribeMarket market, MarketResource resource, int quantity) =>
      _request('buy', {
        'id': market.id,
        'leaseId': market.leaseId,
        'resource': resource.name,
        'quantity': quantity,
        'unitPrice': market.prices[resource]!,
        'requestId': _markets.doc().id,
      });

  Future<void> _request(String action, Map<String, Object?> body) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || user?.uid != auth.currentUser?.uid) {
      throw StateError('سجّل الدخول لاستخدام أسواق الموارد.');
    }

    Future<http.Response> send() => http
        .post(
          Uri.https(_host, '/tribe-markets/$action'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 12));

    http.Response response;
    try {
      response = await send();
    } on TimeoutException {
      if (user?.uid != auth.currentUser?.uid) throw StateError('تغيّر الحساب.');
      response = await send();
    }
    if (user?.uid != auth.currentUser?.uid) throw StateError('تغيّر الحساب.');
    final Object? result;
    try {
      result = jsonDecode(response.body);
    } on FormatException {
      throw StateError('خدمة أسواق الموارد غير متاحة حاليًا.');
    }
    if (response.statusCode != 200 || result is! Map || result['ok'] != true) {
      final error = result is Map ? result['error'] : null;
      throw StateError(error is String ? error : 'تعذّر إتمام العملية.');
    }
  }
}
