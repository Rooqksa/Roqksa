import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class WheelWalletService {
  const WheelWalletService();

  Future<Map<String, dynamic>> state() => _request('state', const {});

  Future<Map<String, dynamic>> ownerPreview(int id) =>
      _request('owner-preview', {'id': id});

  Future<Map<String, dynamic>> settings() => _request('admin', const {});

  Future<Map<String, dynamic>> saveSettings({
    required bool autoConfirm,
    String? reserve,
  }) => _request('admin', {
    'settings': {
      'autoConfirm': autoConfirm,
      if (reserve != null) 'reserve': reserve,
    },
  });

  Future<Map<String, dynamic>> result(int round) =>
      _request('result', {'id': round});

  Future<Map<String, dynamic>> pick(int id, Map<int, int> picks) =>
      _request('pick', {
        'id': id,
        'picks': picks.map((index, amount) => MapEntry('$index', amount)),
      });

  Future<Map<String, dynamic>> _request(
    String action,
    Map<String, Object?> body,
  ) async {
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
            '/wheel-wallet/$action',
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
        message is String ? message : 'تعذر تحديث رصيد المحفظة.',
      );
    }
    return data;
  }
}
