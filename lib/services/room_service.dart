import 'dart:math' as math;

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

  CollectionReference<Map<String, dynamic>> _personalRooms(String uid, String list) =>
      _firestore.collection('users').doc(uid).collection(list);

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFollowedRooms(String uid) =>
      _personalRooms(uid, 'roomFollows').orderBy('followedAt', descending: true).snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchRecentRooms(String uid) =>
      _personalRooms(uid, 'recentRooms').orderBy('visitedAt', descending: true).limit(50).snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchJoinedRooms(String uid) =>
      _firestore.collection('rooms').where('memberIds', arrayContains: uid).snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchOwnedRooms(String uid) =>
      _firestore.collection('rooms').where('hostId', isEqualTo: uid).snapshots();

  Stream<bool> watchFollowing(String roomId, String uid) =>
      _personalRooms(uid, 'roomFollows').doc(roomId).snapshots()
          .map((snapshot) => snapshot.exists);

  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> findPublicRoomForHost(
    String hostUid,
  ) async {
    final rooms = await _firestore.collection('rooms')
        .where('visibility', isEqualTo: 'public')
        .where('hostId', isEqualTo: hostUid)
        .where('active', isEqualTo: true)
        .limit(1)
        .get();
    return rooms.docs.firstOrNull;
  }

  Future<void> setFollowing(String roomId, bool following) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('يجب تسجيل الدخول.');
    final ref = _personalRooms(uid, 'roomFollows').doc(roomId);
    if (following) {
      await ref.set({'followedAt': FieldValue.serverTimestamp()});
    } else {
      await ref.delete();
    }
  }

  Future<void> recordRoomVisit(String roomId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('يجب تسجيل الدخول.');
    await _personalRooms(uid, 'recentRooms').doc(roomId).set({'visitedAt': FieldValue.serverTimestamp()});
  }

  Future<void> clearRecentRooms() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('يجب تسجيل الدخول.');
    final collection = _personalRooms(uid, 'recentRooms');
    while (_auth.currentUser?.uid == uid) {
      final page = await collection.limit(400).get();
      if (page.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  Future<void> shareWithFriend(String roomId, String friendUid) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('يجب تسجيل الدخول.');
    final roomRef = _firestore.collection('rooms').doc(roomId);
    final notice = _personalRooms(friendUid, 'roomNotices').doc(roomId);
    await _firestore.runTransaction((transaction) async {
      final room = (await transaction.get(roomRef)).data();
      if (room == null || room['active'] != true) throw StateError('الغرفة غير متاحة.');
      final isPrivate = room['visibility'] == 'private';
      if (isPrivate) {
        if (room['hostId'] != uid) throw StateError('صاحب الغرفة هو من يرسل الدعوات الخاصة.');
        final members = room['memberIds'] as List<dynamic>? ?? [];
        if (!members.contains(friendUid)) {
          transaction.update(roomRef, {
            'memberIds': FieldValue.arrayUnion([friendUid]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
      transaction.set(notice, {
        'roomName': room['title'],
        'createdAt': FieldValue.serverTimestamp(),
        if (!isPrivate) 'sharedBy': uid,
      });
    });
  }

  Stream<bool> watchSupport(String roomId, String uid) => _firestore.collection('rooms')
      .doc(roomId).collection('supporters').doc(uid).snapshots()
      .map((snapshot) => snapshot.exists);

  Future<void> setSupport(String roomId, bool support) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('يجب تسجيل الدخول.');
    final room = _firestore.collection('rooms').doc(roomId);
    final vote = room.collection('supporters').doc(uid);
    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(vote);
      if (existing.exists == support) return;
      transaction.update(room, {'supportCount': FieldValue.increment(support ? 1 : -1)});
      if (support) {
        transaction.set(vote, {'createdAt': FieldValue.serverTimestamp()});
      } else {
        transaction.delete(vote);
      }
    });
  }

  static String roomIdForName(String name) {
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return 'roqksa_room_$hash';
  }

  static final _roomNumberPattern = RegExp(r'^[1-9][0-9]{7}$');

  static bool isRoomNumber(String value) => _roomNumberPattern.hasMatch(value);

  CollectionReference<Map<String, dynamic>> get _roomNumbers =>
      _firestore.collection('roomPublicIds');

  Future<String?> resolveRoomNumber(String number) async {
    if (!isRoomNumber(number)) return null;
    final snapshot = await _roomNumbers.doc(number).get();
    return snapshot.data()?['roomId'] as String?;
  }

  Future<String?> ensureRoomNumber(String roomId) {
    final room = _firestore.collection('rooms').doc(roomId);
    return _withRoomNumber<String>((transaction, number, reservation) async {
      final data = (await transaction.get(room)).data();
      if (data == null) return (done: true, value: null);
      final existing = data['publicRoomId'];
      if (existing is String && isRoomNumber(existing)) {
        return (done: true, value: existing);
      }
      if (!await _roomNumberAvailable(transaction, reservation)) {
        return (done: false, value: null);
      }
      transaction.set(reservation, {'roomId': roomId});
      transaction.update(room, {'publicRoomId': number});
      return (done: true, value: number);
    });
  }

  Future<T?> _withRoomNumber<T>(
    Future<({bool done, T? value})> Function(
      Transaction transaction,
      String number,
      DocumentReference<Map<String, dynamic>> reservation,
    )
    allocate,
  ) async {
    final random = math.Random.secure();
    for (var attempt = 0; attempt < 8; attempt++) {
      final number = (10000000 + random.nextInt(90000000)).toString();
      final reservation = _roomNumbers.doc(number);
      final result = await _firestore.runTransaction(
        (transaction) => allocate(transaction, number, reservation),
      );
      if (result.done) return result.value;
    }
    throw StateError('تعذر تخصيص معرّف للروم. حاول مرة ثانية.');
  }

  Future<bool> _roomNumberAvailable(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> reservation,
  ) async {
    try {
      return !(await transaction.get(reservation)).exists;
    } on FirebaseException catch (error) {
      // A reservation belonging to a private room is unreadable to outsiders.
      if (error.code == 'permission-denied') return false;
      rethrow;
    }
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

    // Firestore-generated IDs allow different users to create rooms with the
    // same display name without overwriting or colliding with one another.
    final ref = _firestore.collection('rooms').doc();
    final roomId = await _withRoomNumber<String>((
      transaction,
      number,
      reservation,
    ) async {
      if (!await _roomNumberAvailable(transaction, reservation)) {
        return (done: false, value: null);
      }
      transaction.set(reservation, {'roomId': ref.id});
      transaction.set(ref, {
        'publicRoomId': number,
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
      return (done: true, value: ref.id);
    });
    if (roomId == null) throw StateError('تعذر إنشاء الروم.');
    return roomId;
  }
}
