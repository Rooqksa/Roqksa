import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppStaffRole {
  const AppStaffRole({
    required this.uid,
    required this.title,
    required this.active,
    required this.vipLimit,
    required this.vipTarget,
  });

  final String uid;
  final String title;
  final bool active;
  final int vipLimit;
  final String? vipTarget;

  factory AppStaffRole.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return AppStaffRole(
      uid: doc.id,
      title: data['title'] as String,
      active: data['active'] == true,
      vipLimit: data['vipLimit'] as int,
      vipTarget: data['vipTarget'] as String?,
    );
  }

  bool canRaiseVipFor(String target, String? owner) =>
      active && vipLimit > 0 && target != uid && target != owner &&
      (vipTarget == null || vipTarget == target);
}

class AppStaffService {
  const AppStaffService();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _roles =>
      _db.collection('appStaff');
  CollectionReference<Map<String, dynamic>> get _audit =>
      _db.collection('ownerAudit');
  String get _actor => FirebaseAuth.instance.currentUser!.uid;

  Stream<AppStaffRole?> watchRole(String uid) => _roles.doc(uid).snapshots().map(
    (doc) => doc.exists ? AppStaffRole.fromDocument(doc) : null,
  );

  Stream<List<AppStaffRole>> watchStaff() => _roles
      .where('active', isEqualTo: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(AppStaffRole.fromDocument).toList()
        ..sort((a, b) => a.title.compareTo(b.title)));

  Stream<QuerySnapshot<Map<String, dynamic>>> watchAudit() =>
      _audit.orderBy('createdAt', descending: true).limit(50).snapshots();

  Future<void> saveRole(AppStaffRole role) async {
    final actor = _actor;
    final audit = _audit.doc();
    final batch = _db.batch();
    batch.set(_roles.doc(role.uid), {
      'ownerUid': actor,
      'title': role.title.trim(),
      'active': role.active,
      'vipLimit': role.active ? role.vipLimit : 0,
      'vipTarget': role.active ? role.vipTarget : null,
      'auditId': audit.id,
    });
    batch.update(_db.collection('publicProfiles').doc(role.uid), {
      'staffTitle': role.active ? role.title.trim() : FieldValue.delete(),
    });
    batch.set(audit, {
      'action': role.active ? 'saveStaffRole' : 'revokeStaffRole',
      'actorUid': actor,
      'targetUid': role.uid,
      'title': role.title.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> raiseVip(String targetUid, int level) async {
    final actor = _actor;
    final audit = _audit.doc();
    final profile = _db.collection('publicProfiles').doc(targetUid);
    await _db.runTransaction((transaction) async {
      final data = (await transaction.get(profile)).data();
      if (data == null) throw StateError('الحساب غير موجود');
      final previous = data['vipLevel'] as int? ?? 0;
      final charged = data['chargeVipLevel'] as int? ?? 0;
      if (level <= previous || level <= charged) {
        throw StateError('اختر مستوى أعلى من المستوى الحالي');
      }
      transaction.update(profile, {
        'vipLevel': level,
        'staffVipAuditId': audit.id,
      });
      transaction.set(audit, {
        'action': 'raiseStaffVip',
        'actorUid': actor,
        'targetUid': targetUid,
        'previousLevel': previous,
        'level': level,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
