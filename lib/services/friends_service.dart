import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FriendsService {
  FriendsService({FirebaseFirestore? firestore, FirebaseFunctions? functions, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'us-central1'),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  String? get currentUid => _auth.currentUser?.uid;

  Future<String> ensureMemberId() async {
    final result = await _functions.httpsCallable('ensureMemberId').call();
    final data = Map<String, dynamic>.from(result.data as Map);
    return data['memberId'] as String;
  }

  Future<Map<String, dynamic>> findByMemberId(String value) async {
    final id = value.trim();
    if (!RegExp(r'^\d{8}$').hasMatch(id)) throw ArgumentError('أدخل معرّفاً مكوّناً من 8 أرقام.');
    final snapshot = await _firestore.collection('publicProfiles').where('memberId', isEqualTo: id).limit(1).get();
    if (snapshot.docs.isEmpty) throw StateError('لم يتم العثور على هذا المعرّف.');
    return {'uid': snapshot.docs.first.id, ...snapshot.docs.first.data()};
  }

  Future<String> sendRequest(String memberId) async {
    final result = await _functions.httpsCallable('sendFriendRequest').call({'memberId': memberId});
    return Map<String, dynamic>.from(result.data as Map)['status'] as String;
  }

  Future<void> respond(String requestId, {required bool accept}) async {
    await _functions.httpsCallable('respondFriendRequest').call({'requestId': requestId, 'accept': accept});
  }

  Future<void> removeFriend(String friendUid) async {
    await _functions.httpsCallable('removeFriend').call({'friendUid': friendUid});
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFriends() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();
    return _firestore.collection('friendships').doc(uid).collection('friends').orderBy('createdAt', descending: true).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchIncoming() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();
    return _firestore.collection('friendRequests').where('recipientUid', isEqualTo: uid).where('status', isEqualTo: 'pending').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchOutgoing() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();
    return _firestore.collection('friendRequests').where('senderUid', isEqualTo: uid).where('status', isEqualTo: 'pending').snapshots();
  }

  Future<Map<String, dynamic>?> loadPublicProfile(String uid) async {
    final doc = await _firestore.collection('publicProfiles').doc(uid).get();
    if (!doc.exists) return null;
    return {'uid': uid, ...doc.data()!};
  }
}
