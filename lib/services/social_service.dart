import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Trusted backend access for friendships and consent-based room tracking.
class SocialService {
  SocialService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'us-central1'),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('يجب تسجيل الدخول أولاً.');
    return uid;
  }

  Future<void> _call(String name, Map<String, Object?> data) async {
    await _functions.httpsCallable(name).call<void>(data);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFriends() {
    return _firestore.collection('friendships').doc(_uid)
        .collection('friends').where('status', isEqualTo: 'accepted').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFriendRequests() {
    return _firestore.collection('friendRequests').doc(_uid)
        .collection('incoming').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchTrackingRequests() {
    return _firestore.collection('roomTrackingRequests').doc(_uid)
        .collection('incoming').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchOutgoingTrackingRequests() {
    return _firestore.collection('roomTrackingRequestsByRequester').doc(_uid)
        .collection('outgoing').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchTrackingFollowers() {
    return _firestore.collection('roomTrackingGrants').doc(_uid)
        .collection('followers').where('active', isEqualTo: true).snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchFriendRoom(String friendId) {
    return _firestore.collection('roomTrackingLocations').doc(friendId).snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMyTrackingGrant(String targetId) {
    return _firestore.collection('roomTrackingGrants').doc(targetId)
        .collection('followers').doc(_uid).snapshots();
  }

  Future<void> sendFriendRequest(String targetId) =>
      _call('sendFriendRequest', {'targetId': targetId});

  Future<void> respondFriendRequest(String senderId, {required bool accept}) =>
      _call('respondFriendRequest', {'senderId': senderId, 'accept': accept});

  Future<void> removeFriend(String friendId) =>
      _call('removeFriend', {'friendId': friendId});

  Future<void> requestRoomTracking(String targetId) =>
      _call('requestRoomTracking', {'targetId': targetId});

  Future<void> respondRoomTrackingRequest(String requesterId, {required bool approve}) =>
      _call('respondRoomTrackingRequest', {'requesterId': requesterId, 'approve': approve});

  Future<void> stopTrackingFriend(String targetId) =>
      _call('stopRoomTracking', {'targetId': targetId});

  Future<void> cancelTrackingRequest(String targetId) =>
      _call('stopRoomTracking', {'cancelTargetId': targetId});

  Future<void> revokeFollower(String followerId) =>
      _call('stopRoomTracking', {'revokeFollowerId': followerId});

  Future<void> publishRoom(String roomId, {String roomTitle = ''}) =>
      _call('publishRoomTrackingLocation', {'roomId': roomId, 'roomTitle': roomTitle});

  Future<void> clearRoom() => _call('clearRoomTrackingLocation', const {});

  Future<void> setTrackingPreference(bool allowed) =>
      _call('setRoomTrackingPreference', {'allowed': allowed});
}
