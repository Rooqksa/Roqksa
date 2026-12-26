import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef PendingFriendRequest = ({String id, String uid});
typedef PendingFriendRequests = ({
  List<PendingFriendRequest> incoming,
  List<PendingFriendRequest> outgoing,
});

typedef FriendRequestEvent = ({
  String id,
  String uid,
  bool incoming,
  String status,
  DateTime? createdAt,
  DateTime? updatedAt,
});

class FriendsService {
  FriendsService({FirebaseFirestore? firestore, FirebaseFunctions? functions, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String? get currentUid => _auth.currentUser?.uid;

  Future<Map<String, dynamic>> _memberCall(
    String path,
    Map<String, dynamic> body, {
    bool showServerError = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('يجب تسجيل الدخول أولاً.');
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) throw StateError('تعذر اعتماد الحساب.');
    final response = await http.post(
      Uri.parse('https://roqksa-agora.j222j2222.workers.dev/' + path),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 25));
    if (_auth.currentUser?.uid != user.uid) throw StateError('تغير الحساب.');
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 || data is! Map) {
      throw StateError(
        showServerError && data is Map && data['error'] is String
            ? data['error'] as String
            : 'تعذر إكمال الطلب. حاول مرة أخرى.',
      );
    }
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> profileStats(String target, {bool? liked}) =>
      _memberCall('profile/stats', {'target': target, if (liked != null) 'liked': liked});

  Future<String> ensureMemberId() async {
    final data = await _memberCall('member-id/ensure', {});
    final id = data['memberId'];
    if (id is! String || !RegExp(r'^[0-9]{8}$').hasMatch(id)) {
      throw StateError('تعذر إنشاء الأيدي.');
    }
    return id;
  }

  Future<Map<String, dynamic>> findByMemberId(String value) async {
    final id = value.trim();
    if (id.isEmpty || id.length > 24) throw ArgumentError('أدخل أيدي صالحاً.');
    final data = await _memberCall('member-id/lookup', {'memberId': id});
    final uid = data['uid'];
    if (uid is! String || uid.isEmpty || uid.contains('/')) throw StateError('لم يتم العثور على العضو.');
    final profile = await loadPublicProfile(uid);
    if (profile == null) throw StateError('لم يتم العثور على العضو.');
    return profile;
  }

  Future<String> grantPremiumId(String uid, String premiumId, {String style = 'ember'}) async {
    final result = await _memberCall('owner/premium-id/grant', {
      'targetUid': uid,
      'premiumId': premiumId.trim(),
      'style': style,
    }, showServerError: true);
    final alias = result['displayId'];
    if (result['ok'] != true || alias is! String) throw StateError('تعذّر منح الآيدي.');
    return alias;
  }

  Future<void> revokePremiumId(String uid) async {
    final result = await _memberCall(
      'owner/premium-id/revoke', {'targetUid': uid}, showServerError: true,
    );
    if (result['ok'] != true) throw StateError('تعذّر سحب الآيدي.');
  }

  Future<String> sendRequest(String memberId) async {
    final result = await _memberCall('friends/send', {'memberId': memberId.trim()});
    final status = result['status'];
    if (status != 'pending' && status != 'accepted') throw StateError('تعذر إرسال الطلب.');
    return status as String;
  }

  Future<void> respond(String requestId, {required bool accept}) async {
    final result = await _memberCall('friends/respond', {'requestId': requestId, 'accept': accept});
    if (result['status'] != (accept ? 'accepted' : 'rejected')) throw StateError('تعذر تحديث الطلب.');
  }

  Future<void> cancelRequest(String requestId) async {
    final data = await _memberCall('friends/cancel', {'requestId': requestId});
    if (data['success'] != true) throw StateError('تعذر سحب الطلب.');
  }

  Future<void> removeFriend(String friendUid) async {
    final result = await _memberCall('friends/remove', {'friendUid': friendUid});
    if (result['success'] != true) throw StateError('تعذر حذف الصديق.');
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFriends() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();
    return _firestore.collection('friendships').doc(uid).collection('friends').orderBy('createdAt', descending: true).snapshots();
  }

  Future<PendingFriendRequests> pendingRequests() async {
    final data = await _memberCall('friends/requests', {});
    List<PendingFriendRequest> parseList(String key) =>
        (data[key] as List<dynamic>).map((entry) {
          final request = entry as Map<String, dynamic>;
          return (id: request['id'] as String, uid: request['uid'] as String);
        }).toList();
    return (incoming: parseList('incoming'), outgoing: parseList('outgoing'));
  }

  Future<List<FriendRequestEvent>> requestHistory() async {
    final uid = currentUid;
    if (uid == null) throw StateError('يجب تسجيل الدخول أولاً.');
    try {
      final requests = _firestore.collection('friendRequests');
      final directions = await Future.wait([
        requests.where('recipientUid', isEqualTo: uid).get(const GetOptions(source: Source.server)),
        requests.where('senderUid', isEqualTo: uid).get(const GetOptions(source: Source.server)),
      ]);
      if (currentUid != uid) throw StateError('تغير الحساب.');
      return [
        for (var direction = 0; direction < directions.length; direction++)
          for (final doc in directions[direction].docs)
            if (doc.data()['status'] == 'pending' || doc.data()['status'] == 'accepted' ||
                doc.data()['status'] == 'rejected')
              (
                id: doc.id,
                uid: doc.data()[direction == 0 ? 'senderUid' : 'recipientUid'] as String,
                incoming: direction == 0,
                status: doc.data()['status'] as String,
                createdAt: (doc.data()['createdAt'] as Timestamp?)?.toDate(),
                updatedAt: (doc.data()['updatedAt'] as Timestamp?)?.toDate(),
              ),
      ];
    } on FirebaseException {
      if (currentUid != uid) throw StateError('تغير الحساب.');
      return _requestHistoryFromWorker();
    }
  }

  Future<List<FriendRequestEvent>> _requestHistoryFromWorker() async {
    final data = await _memberCall('friends/requests', {'includeHistory': true});
    return [
      for (final key in ['incoming', 'outgoing'])
        for (final raw in data[key] as List<dynamic>)
          (
            id: raw['id'] as String,
            uid: raw['uid'] as String,
            incoming: key == 'incoming',
            status: raw['status'] as String? ?? 'pending',
            createdAt: DateTime.tryParse(raw['createdAt'] as String? ?? ''),
            updatedAt: DateTime.tryParse(raw['updatedAt'] as String? ?? ''),
          ),
    ];
  }

  Future<Map<String, dynamic>?> loadPublicProfile(String uid) async {
    final doc = await _firestore.collection('publicProfiles').doc(uid).get();
    if (!doc.exists) return null;
    return {'uid': uid, ...doc.data()!};
  }
}
