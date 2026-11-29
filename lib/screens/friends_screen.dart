import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/social_service.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final SocialService _social = SocialService();

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      _message(success);
    } catch (error) {
      _message('تعذر تنفيذ العملية: ' + error.toString());
    }
  }

  Future<void> _addFriend() async {
    final controller = TextEditingController();
    final uid = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة صديق'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'معرّف حساب الصديق UID'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('إرسال الطلب'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (uid == null || uid.isEmpty) return;
    await _run(() => _social.sendFriendRequest(uid), 'تم إرسال طلب الصداقة.');
  }

  Widget _section(String title, IconData icon, Widget child) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: const Color(0xFF31BFAE)),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 10),
        child,
      ]),
    ),
  );

  Widget _requests() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _social.watchFriendRequests(),
    builder: (context, snapshot) {
      final docs = snapshot.data?.docs ?? [];
      if (snapshot.hasError) return const Text('تعذر تحميل طلبات الصداقة.');
      if (docs.isEmpty) return const Text('لا توجد طلبات صداقة جديدة.');
      return Column(children: docs.map((doc) {
        final id = doc.id;
        final shortId = id.length > 9 ? id.substring(0, 9) : id;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('طلب صداقة من ' + shortId),
          trailing: Wrap(spacing: 2, children: [
            IconButton(
              tooltip: 'قبول',
              onPressed: () => _run(() => _social.respondFriendRequest(id, accept: true), 'تم قبول طلب الصداقة.'),
              icon: const Icon(Icons.check_circle, color: Colors.green),
            ),
            IconButton(
              tooltip: 'رفض',
              onPressed: () => _run(() => _social.respondFriendRequest(id, accept: false), 'تم رفض طلب الصداقة.'),
              icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent),
            ),
          ]),
        );
      }).toList());
    },
  );

  Widget _trackingRequests() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _social.watchTrackingRequests(),
    builder: (context, snapshot) {
      final docs = snapshot.data?.docs ?? [];
      if (snapshot.hasError) return const Text('تعذر تحميل طلبات التتبّع.');
      if (docs.isEmpty) return const Text('لا توجد طلبات تتبّع معلّقة.');
      return Column(children: docs.map((doc) {
        final id = doc.id;
        final shortId = id.length > 9 ? id.substring(0, 9) : id;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('طلب تتبّع من ' + shortId),
          subtitle: const Text('لن يرى غرفك إلا بعد موافقتك.'),
          trailing: Wrap(spacing: 2, children: [
            IconButton(
              tooltip: 'سماح',
              onPressed: () => _run(() => _social.respondRoomTrackingRequest(id, approve: true), 'وافقت على طلب التتبّع.'),
              icon: const Icon(Icons.check_circle, color: Colors.green),
            ),
            IconButton(
              tooltip: 'رفض',
              onPressed: () => _run(() => _social.respondRoomTrackingRequest(id, approve: false), 'تم رفض طلب التتبّع.'),
              icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent),
            ),
          ]),
        );
      }).toList());
    },
  );

  Widget _outgoingTrackingRequests() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _social.watchOutgoingTrackingRequests(),
    builder: (context, snapshot) {
      final docs = snapshot.data?.docs ?? [];
      if (snapshot.hasError) return const Text('تعذر تحميل طلباتك المرسلة.');
      if (docs.isEmpty) return const Text('لا توجد طلبات تتبّع مرسلة حالياً.');
      return Column(children: docs.map((doc) {
        final targetId = doc.id;
        final shortId = targetId.length > 9 ? targetId.substring(0, 9) : targetId;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('طلب معلّق إلى ' + shortId),
          subtitle: const Text('بانتظار موافقة صديقك'),
          trailing: TextButton(
            onPressed: () => _run(
              () => _social.cancelTrackingRequest(targetId),
              'تم إلغاء طلب التتبّع.',
            ),
            child: const Text('إلغاء الطلب'),
          ),
        );
      }).toList());
    },
  );

  Widget _followers() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _social.watchTrackingFollowers(),
    builder: (context, snapshot) {
      final docs = snapshot.data?.docs ?? [];
      if (snapshot.hasError) return const Text('تعذر تحميل قائمة المتابعين.');
      if (docs.isEmpty) return const Text('لا يوجد أصدقاء يتابعون انتقالاتك.');
      return Column(children: docs.map((doc) {
        final id = doc.id;
        final shortId = id.length > 9 ? id.substring(0, 9) : id;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('صديق يتابعك (' + shortId + ')'),
          trailing: TextButton(
            onPressed: () => _run(() => _social.revokeFollower(id), 'أوقفت هذا الصديق من تتبّعك.'),
            child: const Text('إيقاف'),
          ),
        );
      }).toList());
    },
  );

  Widget _friends() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _social.watchFriends(),
    builder: (context, snapshot) {
      final docs = snapshot.data?.docs ?? [];
      if (snapshot.hasError) return const Text('تعذر تحميل قائمة الأصدقاء.');
      if (docs.isEmpty) return const Text('لا يوجد أصدقاء بعد. أرسل طلب صداقة للبدء.');
      return Column(children: docs.map((doc) {
        final friendId = doc.id;
        final shortId = friendId.length > 9 ? friendId.substring(0, 9) : friendId;
        return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: FirebaseFirestore.instance.collection('publicProfiles').doc(friendId).get(),
          builder: (context, profileSnapshot) {
            final profile = profileSnapshot.data?.data() ?? {};
            final name = profile['displayName'] as String? ?? 'صديق Roqksa';
            final photo = profile['photoUrl'] as String?;
            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _social.watchMyTrackingGrant(friendId),
              builder: (context, grantSnapshot) {
                final tracking = grantSnapshot.data?.data()?['active'] == true;
                return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: tracking ? _social.watchFriendRoom(friendId) : null,
                  builder: (context, roomSnapshot) {
                    final room = roomSnapshot.data?.data();
                    final roomTitle = room?['roomTitle'] as String?;
                    final updatedAt = room?['updatedAt'];
                    final isLive = updatedAt is Timestamp &&
                        DateTime.now().difference(updatedAt.toDate()).inSeconds <= 100;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: photo != null && photo.isNotEmpty ? NetworkImage(photo) : null,
                        child: photo == null || photo.isEmpty ? const Icon(Icons.person) : null,
                      ),
                      title: Text(name),
                      subtitle: tracking
                          ? Text(isLive
                              ? (roomTitle == null || roomTitle.isEmpty ? 'متصل في غرفة' : 'في الغرفة: ' + roomTitle)
                              : 'لا يوجد تحديث حديث للموقع')
                          : Text('UID: ' + shortId),
                      trailing: Wrap(spacing: 0, children: [
                        IconButton(
                          tooltip: tracking ? 'إيقاف التتبّع' : 'طلب تتبّع',
                          onPressed: () => tracking
                              ? _run(() => _social.stopTrackingFriend(friendId), 'أوقفت تتبّع هذا الصديق.')
                              : _run(() => _social.requestRoomTracking(friendId), 'أرسلت طلب التتبّع، بانتظار موافقة صديقك.'),
                          icon: Icon(
                            tracking ? Icons.location_disabled_rounded : Icons.location_searching_rounded,
                            color: tracking ? Colors.orange : const Color(0xFF31BFAE),
                          ),
                        ),
                        IconButton(
                          tooltip: 'إزالة الصديق',
                          onPressed: () => _run(() => _social.removeFriend(friendId), 'تمت إزالة الصداقة وإلغاء صلاحيات التتبّع.'),
                          icon: const Icon(Icons.person_remove_alt_1, color: Colors.redAccent),
                        ),
                      ]),
                    );
                  },
                );
              },
            );
          },
        );
      }).toList());
    },
  );

  @override
  Widget build(BuildContext context) {
    if (FirebaseAuth.instance.currentUser == null) {
      return const Scaffold(body: Center(child: Text('سجّل الدخول لاستخدام الأصدقاء.')));
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأصدقاء والتتبّع'),
          actions: [IconButton(tooltip: 'إضافة صديق', onPressed: _addFriend, icon: const Icon(Icons.person_add_alt_1))],
        ),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _section('طلبات الصداقة', Icons.person_add_alt, _requests()),
            _section('طلبات تتبّع الغرف الواردة', Icons.notifications_active_outlined, _trackingRequests()),
            _section('طلبات التتبّع المرسلة', Icons.outbox_outlined, _outgoingTrackingRequests()),
            _section('أصدقائي', Icons.people_alt_outlined, _friends()),
            _section('من يتابع انتقالاتي؟', Icons.visibility_outlined, _followers()),
          ],
        ),
      ),
    );
  }
}
