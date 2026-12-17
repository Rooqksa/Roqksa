import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

typedef AgencyOperation = ({
  String id,
  String type,
  String memberId,
  String pack,
  String status,
  int coins,
  int priceHalalas,
});

class AgencySnapshot {
  AgencySnapshot.fromJson(Map<String, dynamic> json)
    : active = json['active'] == true,
      balance = json['balance'] as int,
      operations = [
        for (final row in json['operations'] as List? ?? const [])
          (
            id: row['id'] as String,
            type: row['type'] as String,
            memberId: row['memberId'] as String,
            pack: row['pack'] as String,
            status: row['status'] as String,
            coins: row['coins'] as int,
            priceHalalas: row['priceHalalas'] as int,
          ),
      ];

  final bool active;
  final int balance;
  final List<AgencyOperation> operations;
}

class AgencyRejected implements Exception {
  const AgencyRejected(this.message);

  final String message;
}

class CoinAgencyService {
  const CoinAgencyService();

  static String newOperationId() =>
      FirebaseFirestore.instance.collection('coinAgencies').doc().id;

  Stream<bool> watchActive(String uid) =>
      FirebaseFirestore.instance.collection('coinAgencies').doc(uid)
          .snapshots().map((snapshot) => snapshot.data()?['active'] == true)
          .distinct();

  Future<AgencySnapshot> dashboard({String? targetUid}) async =>
      AgencySnapshot.fromJson(
        targetUid == null
            ? await request('dashboard')
            : await request('owner-dashboard', {'targetUid': targetUid}),
      );

  Future<Map<String, dynamic>> request(
    String action, [
    Map<String, Object?> fields = const {},
  ]) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || user?.uid != auth.currentUser?.uid) {
      throw StateError('سجّل الدخول لعرض الوكالة.');
    }
    final response = await http.post(
      Uri.https('roqksa-agora.j222j2222.workers.dev', '/coin-agency/$action'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(fields),
    ).timeout(const Duration(seconds: 25));
    if (user?.uid != auth.currentUser?.uid) throw StateError('تغيّر الحساب.');
    final payload = jsonDecode(response.body);
    if (payload is Map<String, dynamic> && response.statusCode == 200 &&
        (payload.containsKey('balance') || payload.containsKey('active'))) {
      return payload;
    }
    if (response.statusCode < 500 && payload is Map<String, dynamic> &&
        payload['error'] is String) {
      throw AgencyRejected(payload['error'] as String);
    }
    throw StateError('تعذّر الاتصال بخدمة الوكالة. حاول مرة أخرى.');
  }
}
