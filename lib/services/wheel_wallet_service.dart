import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class WheelWalletService {
  const WheelWalletService();

  Future<Map<String, dynamic>> state() => _request('state', const {});

  Future<Map<String, dynamic>> result(int round) =>
      _request('result', {'id': round});

  Future<Map<String, dynamic>> pick(int id, Map<int, int> picks) =>
      _request('pick', {
        'id': id,
        'picks': picks.map((index, amount) => MapEntry('$index', amount)),
      });

  Future<Map<String, dynamic>> reserveState() =>
      _request('state', const {}, ownerReserve: true);

  Future<Map<String, dynamic>> setReserve(String amount, int revision) =>
      _request('set', {
        'amount': amount,
        'revision': revision,
      }, ownerReserve: true);

  Future<Map<String, dynamic>> _request(
    String action,
    Map<String, Object?> body, {
    bool ownerReserve = false,
  }) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || user?.uid != auth.currentUser?.uid) {
      throw StateError('سجّل الدخول لاستخدام كونزات المحفظة.');
    }
    final response = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            ownerReserve
                ? '/owner/wheel-reserve/$action'
                : '/wheel-wallet/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 8));
    if (user?.uid != auth.currentUser?.uid) throw StateError('تغيّر الحساب.');
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic> || response.statusCode != 200) {
      final message = data is Map ? data['error'] : null;
      throw StateError(
        message is String
            ? message
            : (ownerReserve
                  ? 'تعذر تحديث احتياطي العجلة.'
                  : 'تعذر تحديث رصيد المحفظة.'),
      );
    }
    return data;
  }
}
