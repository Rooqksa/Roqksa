import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class Tribe {
  Tribe.fromJson(Map<String, dynamic> data)
      : id = data['id'] as String,
        name = data['name'] as String,
        description = data['description'] as String,
        leaderUid = data['leaderUid'] as String,
        level = (data['level'] as int).clamp(1, 15).toInt(),
        createdAt = DateTime.tryParse(data['createdAt'] as String? ?? ''),
        maxMembers = data['maxMembers'] as int? ?? 50,
        memberUids = List<String>.from(data['memberUids'] as List);

  final String id;
  final String name;
  final String description;
  final String leaderUid;
  final int level;
  final DateTime? createdAt;
  final int maxMembers;
  final List<String> memberUids;
}

class TribeDetails {
  TribeDetails.fromJson(Map<String, dynamic> data)
      : tribe = Tribe.fromJson(data['tribe'] as Map<String, dynamic>),
        isMember = data['isMember'] == true,
        canJoin = data['canJoin'] == true,
        pending = data['pending'] == true,
        applicants = List<String>.from(data['applicants'] as List);

  final Tribe tribe;
  final bool isMember;
  final bool canJoin;
  final bool pending;
  final List<String> applicants;
}

class TribeService {
  const TribeService();

  Future<Map<String, dynamic>> _call(String action, Map<String, dynamic> body) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null) throw StateError('سجّل الدخول أولاً.');
    final token = await user.getIdToken();
    if (token == null || auth.currentUser?.uid != user.uid) {
      throw StateError('تعذر التحقق من الحساب.');
    }
    final response = await http.post(
      Uri.https('roqksa-agora.j222j2222.workers.dev', '/tribes/$action'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 25));
    if (auth.currentUser?.uid != user.uid) throw StateError('تغيّر الحساب.');
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) throw StateError('تعذر تحميل بيانات القبيلة.');
    if (response.statusCode != 200) {
      final message = data['error'];
      throw StateError(response.statusCode < 500 && message is String
          ? message
          : 'تعذر إكمال طلب القبيلة. أعد المحاولة.');
    }
    return data;
  }

  Future<Tribe?> forMember(String uid) async {
    final result = await _call('profile', {'uid': uid});
    final data = result['tribe'];
    return data is Map<String, dynamic> ? Tribe.fromJson(data) : null;
  }

  Future<TribeDetails> details(String id) async =>
      TribeDetails.fromJson(await _call('details', {'id': id}));

  Future<void> save(String name, String description, {String? id}) async {
    await _call(id == null ? 'create' : 'edit', {
      'name': name, 'description': description, if (id != null) 'id': id,
    });
  }

  Future<void> join(String id) async {
    await _call('join', {'id': id});
  }

  Future<void> leave(String id) async {
    await _call('leave', {'id': id});
  }

  Future<void> decide(String id, String uid, bool accept) async {
    await _call('decide', {'id': id, 'uid': uid, 'accept': accept});
  }
}
