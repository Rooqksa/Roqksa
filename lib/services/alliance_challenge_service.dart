import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AllianceChallengeService {
  const AllianceChallengeService();

  Future<Map<String, dynamic>> call(
    String action, [
    Map<String, dynamic> body = const {},
  ]) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (user == null || token == null || auth.currentUser?.uid != user.uid) {
      throw StateError('سجّل الدخول أولاً.');
    }
    final response = await http
        .post(
          Uri.https('roqksa-agora.j222j2222.workers.dev', '/alliances/$action'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (auth.currentUser?.uid != user.uid) throw StateError('تغيّر الحساب.');
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw StateError('تعذر تحميل تحدي الحلفاء.');
    }
    if (response.statusCode != 200) {
      final message = data['error'];
      throw StateError(
        response.statusCode < 500 && message is String
            ? message
            : 'تعذر الاتصال بخدمة تحدي الحلفاء.',
      );
    }
    return data;
  }
}

String allianceError(Object error) => error is StateError
    ? error.message.toString()
    : 'تعذر الاتصال بخدمة تحدي الحلفاء.';
