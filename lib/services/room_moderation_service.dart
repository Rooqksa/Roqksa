import 'package:cloud_firestore/cloud_firestore.dart';

enum RoomRole {
  visitor('زائر'),
  member('عضو'),
  moderator('مشرف'),
  superModerator('سوبر'),
  host('مالك الروم');

  const RoomRole(this.label);

  final String label;
}

class RoomModerationService {
  const RoomModerationService(this.room);

  final DocumentReference<Map<String, dynamic>> room;

  CollectionReference<Map<String, dynamic>> get controls => room.collection('moderation');

  RoomRole roleFor(String uid, Map<String, dynamic>? roomData, Map<String, dynamic>? control) {
    if (roomData?['hostId'] == uid) return RoomRole.host;
    return switch (control?['role']) {
      'super' => RoomRole.superModerator,
      'moderator' => RoomRole.moderator,
      _ => (roomData?['memberIds'] as List?)?.contains(uid) == true
          ? RoomRole.member
          : RoomRole.visitor,
    };
  }

  Future<void> join(String uid) => room.update({
    'memberIds': FieldValue.arrayUnion([uid]),
  });

  Future<void> removeFromMic(String uid) async {
    final batch = room.firestore.batch();
    batch.update(room.collection('participants').doc(uid), {
      'seatIndex': FieldValue.delete(),
      'displaySeatIndex': FieldValue.delete(),
    });
    batch.delete(room.collection('micGrants').doc(uid));
    await batch.commit();
  }

  Future<void> update(String uid, {String? role, bool? muted, bool? kicked}) async {
    final control = controls.doc(uid);
    final participant = room.collection('participants').doc(uid);
    final grant = room.collection('micGrants').doc(uid);
    await room.firestore.runTransaction((transaction) async {
      final previous = (await transaction.get(control)).data();
      final revokeVoice = muted == true || kicked == true;
      final present = revokeVoice && (await transaction.get(participant)).exists;
      transaction.set(control, {
        'role': role ?? previous?['role'] ?? 'member',
        'muted': muted ?? previous?['muted'] ?? false,
        'kicked': kicked ?? previous?['kicked'] ?? false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!revokeVoice) return;
      if (present) {
        if (kicked == true) {
          transaction.delete(participant);
        } else {
          transaction.update(participant, {
            'seatIndex': FieldValue.delete(),
            'displaySeatIndex': FieldValue.delete(),
          });
        }
      }
      transaction.delete(grant);
    });
  }
}
