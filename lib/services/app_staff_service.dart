import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum StaffPermission {
  kick('طرد عضو من الروم'),
  unkick('رفع الطرد من الروم'),
  mute('كتم مايك عضو'),
  unmute('رفع كتم المايك'),
  approveMic('الموافقة على طلب الصعود للمايك'),
  rejectMic('رفض طلب الصعود للمايك'),
  inviteMic('دعوة عضو للمايك'),
  removeMic('إنزال عضو من المايك'),
  lockSeat('قفل مقعد مايك'),
  unlockSeat('فتح مقعد مايك'),
  closeRoom('إغلاق روم مخالف'),
  pinRoom('تثبيت روم في قائمة الشائع'),
  warnMember('إرسال تحذير لعضو'),
  chatTimeout('منع الكتابة في دردشة الروم مؤقتًا'),
  deleteChat('حذف رسالة مخالفة من الروم'),
  grantBadge('منح شارة'),
  revokeBadge('سحب شارة'),
  approveTopUp('اعتماد طلب شحن بعد التحقق من الدفع'),
  rejectTopUp('رفض طلب شحن'),
  reviewReports('مراجعة البلاغات والأدلة'),
  manageAccountBans('حظر الحسابات ورفع الحظر'),
  observePublicRooms('دخول الرومات العامة كمراقب بدون ظهور الاسم'),
  viewAudit('عرض سجل إجراءات المشرفين');

  const StaffPermission(this.label);
  final String label;
}

class AppStaffRole {
  const AppStaffRole({
    required this.uid,
    required this.title,
    required this.active,
    required this.vipLimit,
    required this.vipTarget,
    required this.roomPermissions,
    this.ownerUid,
  });

  final String uid;
  final String title;
  final bool active;
  final int vipLimit;
  final String? vipTarget;
  final Set<StaffPermission> roomPermissions;
  final String? ownerUid;

  factory AppStaffRole.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    final flags = data['roomPermissions'];
    return AppStaffRole(
      uid: doc.id,
      title: data['title'] as String,
      active: data['active'] == true,
      vipLimit: data['vipLimit'] as int,
      vipTarget: data['vipTarget'] as String?,
      ownerUid: data['ownerUid'] as String?,
      roomPermissions: {
        if (flags is List)
          for (final permission in StaffPermission.values)
            if (flags.contains(permission.name)) permission,
      },
    );
  }

  bool canRaiseVipFor(String target) =>
      active && vipLimit > 0 && target != uid && target != ownerUid &&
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
      'roomPermissions': [
        if (role.active)
          for (final permission in role.roomPermissions) permission.name,
      ],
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
