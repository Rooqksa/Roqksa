import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class CastleBagItem {
  CastleBagItem(this.data);

  final Map<String, dynamic> data;
  String get id => data['id'] as String;
  String get category => data['category'] as String;
  String get name => data['name'] as String;
  String get icon => data['icon'] as String;
  String? get badge => data['badge'] as String?;
  int get price => data['price'] as int;
  int get units => data['units'] as int? ?? 1;
  bool get hidden => data['hidden'] == true;
  bool get rare => data['rare'] == true;
  bool get usable => data['available'] != false;
  String? get template => data['template'] as String?;
  String? get description => data['description'] as String?;
}

class CastleBagState {
  CastleBagState(Map<String, dynamic> data)
    : revision = data['revision'] as int,
      balance = data['balance'] as int,
      capacity = data['capacity'] as int,
      copper = data['copper'] as int? ?? 0,
      effects = Map<String, int>.from(data['effects'] as Map? ?? const {}),
      isOwner = data['isOwner'] == true,
      leader = data['leader'] == true,
      stock = Map<String, int>.from(data['stock'] as Map),
      owned = Map<String, int>.from(data['owned'] as Map),
      catalog = (data['catalog'] as List)
          .map((item) => CastleBagItem(item as Map<String, dynamic>))
          .toList(growable: false);

  final int revision, balance, capacity, copper;
  final bool isOwner, leader;
  final Map<String, int> stock, owned, effects;
  final List<CastleBagItem> catalog;
}

class CastleBagService {
  const CastleBagService(this.tribeId, this.secondary);

  final String tribeId;
  final bool secondary;

  String newRequestId() =>
      FirebaseFirestore.instance.collection('appConfig').doc().id;

  Future<CastleBagState> load() async =>
      CastleBagState(await _request('state', const {}));

  Future<void> configure(int revision, Map<String, Object> settings) async {
    await _request('configure', {'revision': revision, 'settings': settings});
  }

  Future<void> harvest() async {
    await _request('harvest', const {});
  }

  Future<({int used, String? notice})> apply({
    required bool buying,
    required CastleBagItem item,
    required int revision,
    required String requestId,
  }) async {
    final result = await _request(buying ? 'buy' : 'use', {
      'id': item.id,
      'requestId': requestId,
      if (buying) 'price': item.price,
      if (buying) 'revision': revision,
    });
    return (used: result['used'] as int, notice: result['notice'] as String?);
  }

  Future<Map<String, dynamic>> _request(
    String action,
    Map<String, Object> fields,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null) throw StateError('سجّل الدخول للمتابعة.');
    final response = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/castle-bag/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            ...fields,
            'tribeId': tribeId,
            'secondary': secondary,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (FirebaseAuth.instance.currentUser?.uid != user?.uid) {
      throw StateError('تغيّر حساب المستخدم.');
    }
    final body = jsonDecode(response.body);
    if (response.statusCode != 200 || body is! Map<String, dynamic>) {
      final message = body is Map ? body['error'] : null;
      throw StateError(message is String ? message : 'تعذّر إكمال الطلب.');
    }
    return body;
  }
}
