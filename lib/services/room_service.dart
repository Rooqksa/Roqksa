import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RoomService {
  RoomService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static String roomIdForName(String name) {
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return 'roqksa_room_$hash';
  }

  Future<String> createRoom({
    required String name,
    required String description,
    required String category,
    required bool isPrivate,
    required String micMode,
    required int seatCount,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('يجب تسجيل الدخول قبل إنشاء غرفة.');
    }
    final cleanName = name.trim();
    if (cleanName.length < 3 || cleanName.length > 40) {
      throw ArgumentError('اسم الغرفة يجب أن يكون بين 3 و40 حرفاً.');
    }
    if (description.trim().length > 160) {
      throw ArgumentError('وصف الغرفة يجب ألا يتجاوز 160 حرفاً.');
    }
    if (!['approval', 'open'].contains(micMode)) {
      throw ArgumentError('وضع المايك غير صالح.');
    }
    if (![8, 10, 12, 14, 16, 20, 24].contains(seatCount)) {
      throw ArgumentError('عدد المقاعد غير صالح.');
    }
    if (!['تعـارف', 'مجالس', 'هدوء', 'ألعاب', 'عام'].contains(category)) {
      throw ArgumentError('تصنيف الغرفة غير صالح.');
    }

    final roomId = roomIdForName(cleanName);
    final ref = _firestore.collection('rooms').doc(roomId);
    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(ref);
      if (existing.exists) {
        throw StateError('اسم الغرفة مستخدم، اختر اسماً آخر.');
      }
      transaction.set(ref, {
        'hostId': user.uid,
        'title': cleanName,
        'description': description.trim(),
        'category': category,
        'visibility': isPrivate ? 'private' : 'public',
        'micMode': micMode,
        'seatCount': seatCount,
        'memberIds': [user.uid],
        'moderatorIds': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'active': true,
      });
    });
    return roomId;
  }
}
