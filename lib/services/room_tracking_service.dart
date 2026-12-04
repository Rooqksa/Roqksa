import 'package:cloud_firestore/cloud_firestore.dart';

enum RoomTrackingMode { off, request, open }

class RoomTrackingService {
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> profile(String uid) =>
      _db.collection('publicProfiles').doc(uid);

  CollectionReference<Map<String, dynamic>> _followers(String owner) =>
      _db.collection('roomTracking').doc(owner).collection('followers');

  DocumentReference<Map<String, dynamic>> grant(String owner, String viewer) =>
      _followers(owner).doc(viewer);

  Stream<QuerySnapshot<Map<String, dynamic>>> requests(
    String owner,
    int version,
  ) =>
      _followers(owner)
          .where('version', isEqualTo: version)
          .where('status', isEqualTo: 'pending')
          .snapshots();

  DocumentReference<Map<String, dynamic>> location(String uid) =>
      _db.collection('roomLocations').doc(uid);

  int version(Map<String, dynamic>? profile) =>
      profile?['roomTrackingConsentVersion'] as int? ?? 0;

  RoomTrackingMode mode(Map<String, dynamic>? profile) {
    if (profile?['roomTrackingAllowed'] != true) return RoomTrackingMode.off;
    return profile?['roomTrackingMode'] == 'open'
        ? RoomTrackingMode.open
        : RoomTrackingMode.request;
  }

  Future<void> follow(String owner, String viewer) async {
    final ref = grant(owner, viewer);
    await _db.runTransaction((transaction) async {
      final settings = (await transaction.get(profile(owner))).data();
      final current = (await transaction.get(ref)).data();
      final consent = version(settings);
      final tracking = mode(settings);
      if (tracking == RoomTrackingMode.off) return;
      if (current?['version'] == consent) return;
      transaction.set(ref, {
        'status': tracking == RoomTrackingMode.open ? 'following' : 'pending',
        'version': consent,
        'requestedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> respond(
    String owner,
    String viewer, {
    required bool allow,
  }) async {
    final ref = grant(owner, viewer);
    await _db.runTransaction((transaction) async {
      final settings = (await transaction.get(profile(owner))).data();
      final request = (await transaction.get(ref)).data();
      if (mode(settings) != RoomTrackingMode.request ||
          request?['status'] != 'pending' ||
          request?['version'] != version(settings))
        return;
      transaction.update(ref, {'status': allow ? 'approved' : 'rejected'});
    });
  }

  Future<void> publish(
    String uid,
    String roomId,
    String sessionId, {
    required bool claim,
  }) async {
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
      if (room.data()?['visibility'] != 'public' ||
          room.data()?['active'] != true) {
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
          if (data?.containsKey('roomTrackingMode') ?? false)
            'roomTrackingMode': 'request',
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

  Future<void> setMode(String uid, RoomTrackingMode mode) async {
    final ref = profile(uid);
    await _db.runTransaction((transaction) async {
      final current = await transaction.get(ref);
      final data = current.data();
      if (data?['roomTrackingMode'] == mode.name) return;
      final update = {
        'roomTrackingAllowed': mode != RoomTrackingMode.off,
        'roomTrackingMode': mode.name,
        'roomTrackingConsentVersion': version(data) + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (current.exists) {
        transaction.update(ref, update);
      } else {
        transaction.set(ref, {
          ...update,
          'uid': uid,
          'giftsCount': 0,
          'postsCount': 0,
        });
      }
    });
  }
}
