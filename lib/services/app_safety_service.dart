import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ReportEvidence {
  const ReportEvidence(this.bytes, this.mime);

  static const maxBytes = 600 * 1024;
  final Uint8List bytes;
  final String mime;
}

class AppSafetyService {
  const AppSafetyService();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('safetyReports');

  DocumentReference<Map<String, dynamic>> accountBan(String uid) =>
      _db.collection('accountBans').doc(uid);

  Future<void> banAccount(String uid, String reason) => accountBan(uid).set({
    'actorUid': _uid,
    'reason': reason,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> unbanAccount(String uid) => accountBan(uid).delete();

  Future<void> submitReport({
    required String targetId,
    required String targetKind,
    required String description,
    ReportEvidence? photo,
    ReportEvidence? audio,
  }) async {
    final report = _reports.doc();
    final batch = _db.batch();
    batch.set(report, {
      'reporterUid': _uid,
      'targetId': targetId,
      'targetKind': targetKind,
      'description': description,
      'photo': photo != null,
      'audio': audio != null,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final entry in {'photo': photo, 'audio': audio}.entries) {
      final evidence = entry.value;
      if (evidence != null) {
        batch.set(report.collection('evidence').doc(entry.key), {
          'bytes': Blob(evidence.bytes),
          'mime': evidence.mime,
        });
      }
    }
    await batch.commit();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> reviewQueue() =>
      _reports.orderBy('createdAt', descending: true).limit(50).snapshots();

  Future<ReportEvidence?> readEvidence(String reportId, String kind) async {
    final attachment = await _reports
        .doc(reportId)
        .collection('evidence')
        .doc(kind)
        .get();
    final data = attachment.data();
    return data == null
        ? null
        : ReportEvidence((data['bytes'] as Blob).bytes, data['mime'] as String);
  }

  Future<void> reviewReport(String reportId, {required bool resolved}) =>
      _reports.doc(reportId).update({
        'status': resolved ? 'resolved' : 'dismissed',
        'reviewerUid': _uid,
        'reviewedAt': FieldValue.serverTimestamp(),
      });

  Query<Map<String, dynamic>> get publicRooms => _db
      .collection('rooms')
      .where('visibility', isEqualTo: 'public')
      .where('active', isEqualTo: true)
      .limit(40);

  Future<void> openObservation(String roomId) async {
    await _db.collection('roomReviews').doc(roomId).collection('sessions').add({
      'observerUid': _uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
