import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

enum PalaceSite {
  palace('القصر الكبير', 3),
  north('البرج الشمالي', 1),
  east('البرج الشرقي', 1),
  south('البرج الجنوبي', 1),
  west('البرج الغربي', 1);

  const PalaceSite(this.label, this.days);
  final String label;
  final int days;
}

Map<String, dynamic> _decode(Object? raw) =>
    raw is String ? Map<String, dynamic>.from(jsonDecode(raw) as Map) : {};

class PalaceSettings {
  PalaceSettings(Map<String, dynamic>? data)
    : enabled = data?['enabled'] == true,
      epoch = data?['epoch'] as String?,
      gifts = _decode(data?['gifts']);

  final bool enabled;
  final String? epoch;
  final Map<String, dynamic> gifts;
}

class PalaceOccupation {
  PalaceOccupation(Object? raw) : fields = _decode(raw);
  final Map<String, dynamic> fields;

  String? ownerAt(DateTime now) =>
      (fields['heldUntil'] as int? ?? 0) > now.millisecondsSinceEpoch
      ? fields['ownerName'] as String?
      : null;

  DateTime? get heldUntil => _time(fields['heldUntil']);
  DateTime? get closesAt => _time(fields['closesAt']);
  static DateTime? _time(Object? value) =>
      value is int ? DateTime.fromMillisecondsSinceEpoch(value) : null;

  bool isContestedBy(PalaceSettings settings) =>
      settings.enabled &&
      settings.epoch != null &&
      fields['epoch'] == settings.epoch &&
      closesAt != null;

  String? get leading => (fields['leading'] as Map?)?['name'] as String?;
}

class PalaceService {
  const PalaceService();

  static const artwork = 'assets/tribes/world-grand-palace-lake.webp';

  Stream<PalaceSettings> settings() => FirebaseFirestore.instance
      .doc('appConfig/palace')
      .snapshots()
      .map((doc) => PalaceSettings(doc.data()));

  Stream<Map<String, PalaceOccupation>> objectives() => FirebaseFirestore
      .instance
      .collection('palaceObjectives')
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            doc.id: PalaceOccupation(doc.data()['state']),
        },
      );

  Future<Map<String, dynamic>> call(
    String action, [
    Map<String, dynamic> input = const {},
  ]) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || user?.uid != auth.currentUser?.uid) {
      throw StateError('سجّل الدخول أولًا.');
    }
    final response = await http
        .post(
          Uri.https('roqksa-agora.j222j2222.workers.dev', '/palace/$action'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(input),
        )
        .timeout(const Duration(seconds: 16));
    if (user?.uid != auth.currentUser?.uid) throw StateError('تغيّر الحساب.');
    final result = _decode(response.body);
    if (response.statusCode != 200) {
      throw StateError(result['error'] as String? ?? 'تعذّر الاتصال بالقصر.');
    }
    return result;
  }
}
