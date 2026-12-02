import 'package:cloud_firestore/cloud_firestore.dart';

class RoomTrackingService {
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> profile(String uid) =>
      _db.collection('publicProfiles').doc(uid);

  DocumentReference<Map<String, dynamic>> grant(String owner, String viewer) =>
      _db.collection('roomTracking').doc(owner).collection('followers').doc(viewer);

  DocumentReference<Map<String, dynamic>> location(String uid) =>
      _db.collection('roomLocations').doc(uid);

  int version(Map<String, dynamic>? profile) =>
      profile?['roomTrackingConsentVersion'] as int? ?? 0;

  Future<void> publish(String uid, String roomId, String sessionId, {required bool claim}) async {
    final ref = location(uid);
    await _db.runTransaction((transaction) async {
      final location = await transaction.get(ref);
      if (!claim && location.data()?['sessionId'] != sessionId) return;
      final settings = (await transaction.get(profile(uid))).data();
      if (settings?['roomTrackingAllowed'] != true) {
        if (location.data()?['sessionId'] == sessionId) transaction.delete(ref);
        return;
      }
      final room = await transaction.get(_db.collection('rooms').doc(roomId));
      if (room.data()?['visibility'] != 'public' || room.data()?['active'] != true) {
        if (location.data()?['sessionId'] == sessionId) transaction.delete(ref);
        return;
      }
      transaction.set(ref, {
        'roomId': roomId,
        'sessionId': sessionId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> clear(String uid, String sessionId) async {
    final ref = location(uid);
    await _db.runTransaction((transaction) async {
      if ((await transaction.get(ref)).data()?['sessionId'] == sessionId) {
        transaction.delete(ref);
      }
    });
  }

  Future<void> allowFriend(String uid, String friendUid) async {
    final profileRef = profile(uid);
    await _db.runTransaction((transaction) async {
      final data = (await transaction.get(profileRef)).data();
      final enabled = data?['roomTrackingAllowed'] == true;
      final consent = version(data) + (enabled ? 0 : 1);
      if (!enabled) {
        transaction.update(profileRef, {
          'roomTrackingAllowed': true,
          'roomTrackingConsentVersion': consent,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      transaction.set(grant(uid, friendUid), {
        'status': 'approved',
        'version': consent,
      });
    });
  }

  Future<void> setVisibility(String uid, bool visible) async {
    await profile(uid).update({
      'roomTrackingAllowed': visible,
      'roomTrackingConsentVersion': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
