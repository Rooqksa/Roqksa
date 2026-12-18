import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

const royalWorker = 'roqksa-agora.j222j2222.workers.dev';

Future<Map<String, dynamic>> royalConvoyRequest(
  String action, [Map<String, Object?> values = const {}]
) async {
  final uri = Uri.https(royalWorker, '/royal-convoy/$action');
  final http.Response response;
  if (action == 'announcement') {
    response = await http.get(uri).timeout(const Duration(seconds: 8));
  } else {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('سجّل الدخول أولًا.');
    response = await http.post(uri, headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    }, body: jsonEncode(values)).timeout(const Duration(seconds: 12));
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  if (response.statusCode != 200) {
    throw StateError(data['error']?.toString() ?? 'تعذّر الاتصال بقافلة المملكة.');
  }
  return data;
}
