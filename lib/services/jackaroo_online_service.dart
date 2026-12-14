import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

typedef JackarooData = Map<String, dynamic>;

class JackarooOnlineService {
  JackarooOnlineService(this.roomId, {this.wild = false});
  final bool wild;
  final String? roomId;

  DocumentReference<JackarooData> get _table {
    final db = FirebaseFirestore.instance;
    final room = roomId;
    return room == null
        ? db.doc('jackarooTables/${wild ? 'wild' : 'popular'}')
        : db.doc('rooms/$room/jackaroo/${wild ? 'wild' : 'live'}');
  }

  Stream<JackarooData?> watchTable() => _table.snapshots().map((doc) {
    final state = doc.data()?['state'] as String?;
    return state == null ? null : jsonDecode(state) as JackarooData;
  });

  Stream<JackarooData?> watchHand(String uid) =>
      _table.collection('hands').doc(uid).snapshots().map((doc) => doc.data());

  Future<void> act(String action, Map<String, Object?> body) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null || FirebaseAuth.instance.currentUser?.uid != user?.uid) {
      throw StateError('سجّل الدخول أولاً.');
    }
    final response = await http
        .post(
          Uri.https('roqksa-agora.j222j2222.workers.dev', '/jackaroo/$action'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'roomId': roomId, 'wild': wild, ...body}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw StateError(
        data is Map && data['error'] is String
            ? data['error'] as String
            : 'تعذّر تحديث المباراة.',
      );
    }
  }
}
