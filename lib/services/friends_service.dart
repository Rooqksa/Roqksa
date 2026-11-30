import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FriendsService {
  FriendsService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final Random _random = Random.secure();

  String? get currentUid => _auth.currentUser?.uid;

  bool _validMemberId(String value) => RegExp(r'^\\d{8}$').hasMatch(value);

  Future<String> ensureMemberId() async {
    final uid = currentUid;
    if (uid == null) throw StateError('يجب تسجيل الدخول أولاً.');

    final userRef = _firestore.collection('users').doc(uid);
    final profileRef = _firestore.collection('publicProfiles').doc(uid);

    for (var attempt = 0; attempt < 40; attempt++) {
      final memberId = (10000000 + _random.nextInt(90000000)).toString();
      final registryRef = _firestore.collection('memberIds').doc(memberId);

      final allocated = await _firestore.runTransaction<String?>((transaction) async {
        final registry = await transaction.get(registryRef);
        final user = await transaction.get(userRef);
        final profile = await transaction.get(profileRef);
        final userId = user.data()?['memberId'];
        final profileId = profile.data()?['memberId'];

        if (userId != null || profileId != null) {
          if (userId is String &&
              profileId == userId &&
              _validMemberId(userId) &&
              registry.exists &&
              registry.data()?['uid'] == uid) {
            return userId;
          }
          throw StateError('بيانات معرّف العضو غير متطابقة. نحتاج إلى مراجعتها قبل التعديل.');
        }
        if (registry.exists) return null;

        final now = FieldValue.serverTimestamp();
        transaction.set(registryRef, {'uid': uid, 'createdAt': now});
        transaction.set(userRef, {
          'uid': uid,
          'memberId': memberId,
          'updatedAt': now,
        }, SetOptions(merge: true));

        final profileData = <String, dynamic>{
          'uid': uid,
          'displayName': profile.data()?['displayName'] ?? user.data()?['displayName'] ?? 'عضو 3ynksa',
          'memberId': memberId,
          'updatedAt': now,
        };
        if (!profile.exists) {
          profileData.addAll({
            'photoUrl': null,
            'bio': '',
            'country': '',
            'hideCountry': false,
            'giftsCount': 0,
            'postsCount': 0,
          });
        }
        transaction.set(profileRef, profileData, SetOptions(merge: true));
        return memberId;
      });
      if (allocated != null) return allocated;
    }
    throw StateError('تعذر إنشاء معرّف فريد الآن. حاول مرة أخرى.');
  }

  Future<Map<String, dynamic>> findByMemberId(String value) async {
    final id = value.trim();
    if (!_validMemberId(id)) throw ArgumentError('أدخل معرّفاً مكوّناً من 8 أرقام.');
    final registry = await _firestore.collection('memberIds').doc(id).get();
    final uid = registry.data()?['uid'];
    if (!registry.exists || uid is! String || uid.isEmpty) {
      throw StateError('لم يتم العثور على هذا المعرّف.');
    }
    final profile = await _firestore.collection('publicProfiles').doc(uid).get();
    if (!profile.exists || profile.data()?['memberId'] != id) {
      throw StateError('تعذر التحقق من ملف صاحب هذا المعرّف.');
    }
    return {'uid': uid, ...profile.data()!};
  }

  Future<String> sendRequest(String memberId) async {
    final senderUid = currentUid;
    if (senderUid == null) throw StateError('يجب تسجيل الدخول أولاً.');
    final target = await findByMemberId(memberId);
    final recipientUid = target['uid'] as String;
    if (recipientUid == senderUid) throw StateError('لا يمكنك إضافة حسابك صديقاً.');

    final requestRef = _firestore.collection('friendRequests').doc('${senderUid}_${recipientUid}');
    final senderFriendRef = _firestore.collection('friendships').doc(senderUid).collection('friends').doc(recipientUid);
    final recipientFriendRef = _firestore.collection('friendships').doc(recipientUid).collection('friends').doc(senderUid);

    return _firestore.runTransaction<String>((transaction) async {
      final request = await transaction.get(requestRef);
      final senderFriend = await transaction.get(senderFriendRef);
      final recipientFriend = await transaction.get(recipientFriendRef);
      if (senderFriend.exists &&
          recipientFriend.exists &&
          senderFriend.data()?['status'] == 'accepted' &&
          recipientFriend.data()?['status'] == 'accepted') {
        return 'accepted';
      }
      if (request.exists && request.data()?['status'] == 'pending') {
        if (request.data()?['recipientUid'] == senderUid) {
          throw StateError('لديك طلب وارد من هذا العضو؛ افتح الطلب لقبوله.');
        }
        return 'pending';
      }
      final now = FieldValue.serverTimestamp();
      if (request.exists) {
        transaction.update(requestRef, {
          'status': 'pending',
          'updatedAt': now,
        });
      } else {
        transaction.set(requestRef, {
          'senderUid': senderUid,
          'recipientUid': recipientUid,
          'memberId': memberId.trim(),
          'status': 'pending',
          'createdAt': now,
          'updatedAt': now,
        });
      }
      return 'pending';
    });
  }

  Future<void> respond(String requestId, {required bool accept}) async {
    final uid = currentUid;
    if (uid == null) throw StateError('يجب تسجيل الدخول أولاً.');
    final requestRef = _firestore.collection('friendRequests').doc(requestId);
    String? senderUid;
    await _firestore.runTransaction((transaction) async {
      final request = await transaction.get(requestRef);
      if (!request.exists) throw StateError('طلب الصداقة غير موجود.');
      final data = request.data()!;
      senderUid = data['senderUid'] as String?;
      if (data['recipientUid'] != uid) throw StateError('هذا الطلب ليس موجهاً إليك.');
      if (data['status'] == 'accepted' && accept) return;
      if (data['status'] != 'pending') throw StateError('تم التعامل مع هذا الطلب مسبقاً.');
      transaction.update(requestRef, {
        'status': accept ? 'accepted' : 'rejected',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    if (accept && senderUid != null) {
      final left = _firestore.collection('friendships').doc(senderUid).collection('friends').doc(uid);
      final right = _firestore.collection('friendships').doc(uid).collection('friends').doc(senderUid);
      await _firestore.runTransaction((transaction) async {
        final request = await transaction.get(requestRef);
        final a = await transaction.get(left);
        final b = await transaction.get(right);
        if (!request.exists || request.data()?['status'] != 'accepted') {
          throw StateError('لم يتم اعتماد طلب الصداقة.');
        }
        final now = FieldValue.serverTimestamp();
        if (!a.exists) {
          transaction.set(left, {'status': 'accepted', 'friendUid': uid, 'createdAt': now});
        }
        if (!b.exists) {
          transaction.set(right, {'status': 'accepted', 'friendUid': senderUid, 'createdAt': now});
        }
      });
    }
  }

  Future<void> removeFriend(String friendUid) async {
    final uid = currentUid;
    if (uid == null) throw StateError('يجب تسجيل الدخول أولاً.');
    if (friendUid == uid || friendUid.isEmpty) throw ArgumentError('الصديق غير صالح.');
    final left = _firestore.collection('friendships').doc(uid).collection('friends').doc(friendUid);
    final right = _firestore.collection('friendships').doc(friendUid).collection('friends').doc(uid);
    final forwardRequest = _firestore.collection('friendRequests').doc('${uid}_${friendUid}');
    final reverseRequest = _firestore.collection('friendRequests').doc('${friendUid}_${uid}');

    final forwardSnapshot = await forwardRequest.get();
    final reverseSnapshot = await reverseRequest.get();
    final requestRef = forwardSnapshot.data()?['status'] == 'accepted'
        ? forwardRequest
        : reverseSnapshot.data()?['status'] == 'accepted'
            ? reverseRequest
            : throw StateError('طلب الصداقة الأصلي غير موجود أو غير مقبول.');
    await _firestore.runTransaction((transaction) async {
      final a = await transaction.get(left);
      final b = await transaction.get(right);
      final request = await transaction.get(requestRef);
      if (!request.exists) throw StateError('طلب الصداقة الأصلي غير موجود.');
      if (request.data()?['status'] == 'removed') return;
      if (!a.exists || !b.exists ||
          a.data()?['status'] != 'accepted' ||
          b.data()?['status'] != 'accepted' ||
          request.data()?['status'] != 'accepted') {
        throw StateError('الصداقة غير موجودة أو لا يمكن التحقق منها.');
      }
      transaction.update(requestRef, {
        'status': 'removed',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    await _firestore.runTransaction((transaction) async {
      final request = await transaction.get(requestRef);
      final a = await transaction.get(left);
      final b = await transaction.get(right);
      if (!request.exists || request.data()?['status'] != 'removed') {
        throw StateError('تعذر اعتماد إزالة الصداقة.');
      }
      if (a.exists) transaction.delete(left);
      if (b.exists) transaction.delete(right);
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFriends() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();
    return _firestore.collection('friendships').doc(uid).collection('friends')
        .orderBy('createdAt', descending: true).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchIncoming() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();
    return _firestore.collection('friendRequests')
        .where('recipientUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchOutgoing() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();
    return _firestore.collection('friendRequests')
        .where('senderUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending').snapshots();
  }

  Future<Map<String, dynamic>?> loadPublicProfile(String uid) async {
    final doc = await _firestore.collection('publicProfiles').doc(uid).get();
    if (!doc.exists) return null;
    return {'uid': uid, ...doc.data()!};
  }
}
