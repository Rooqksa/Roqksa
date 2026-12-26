// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/agora_voice_service.dart';
import '../services/app_safety_service.dart';
import '../services/app_staff_service.dart';

class RoomObservationScreen extends StatefulWidget {
  const RoomObservationScreen({super.key, required this.owner, this.initialRoom = ''});
  final String initialRoom;

  final bool owner;

  @override
  State<RoomObservationScreen> createState() => _RoomObservationScreenState();
}

class _RoomObservationScreenState extends State<RoomObservationScreen> {
  late final _rooms = const AppSafetyService().publicRooms.snapshots();
  bool _opening = false;
  late String _query = widget.initialRoom.trim().toLowerCase();

  Future<void> _open(QueryDocumentSnapshot<Map<String, dynamic>> room) async {
    if (_opening) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    setState(() => _opening = true);
    try {
      await const AppSafetyService().openObservation(room.id);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        ThemedPageRoute(page: 'ObserveRoom',
          builder: (_) =>
              _ObserveRoom(room: room.reference, owner: widget.owner, uid: uid),
        ),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذّر فتح المراقبة. غادر الروم إن كنت حاضرًا فيه، وتحقّق من صلاحيتك.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('مراقبة الرومات العامة')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _rooms,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(child: Text('تعذّر تحميل الرومات العامة.'));
          final rooms = snapshot.data?.docs;
          if (rooms == null)
            return const Center(child: CircularProgressIndicator());
          final matchingRooms = rooms.where((room) {
            final data = room.data();
            return [data['title'], data['publicRoomId'], room.id].any(
              (value) => (value?.toString() ?? '').toLowerCase().contains(_query),
            );
          }).toList();
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextFormField(
                  initialValue: widget.initialRoom,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'اسم الغرفة أو رقمها',
                  ),
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                ),
              ),
              const ListTile(
                subtitle: Text(
                  'استماع وقراءة فقط. اسمك ما يظهر في الحاضرين، والروم يعرض تنبيه المراجعة.',
                ),
              ),
              if (rooms.isEmpty)
                const ListTile(title: Text('ما فيه رومات عامة نشطة.'))
              else if (matchingRooms.isEmpty)
                const ListTile(title: Text('ما فيه غرفة تطابق البحث.')),
              for (final room in matchingRooms)
                _roomTile(room),
            ],
          );
        },
      ),
    ),
  );
  Widget _roomTile(QueryDocumentSnapshot<Map<String, dynamic>> room) {
    final data = room.data();
    final number = data['publicRoomId']?.toString();
    final seats = data['seatCount'];
    final micMode = switch (data['micMode']) {
      'open' => 'المايك مفتوح',
      'approval' => 'الصعود للمايك بموافقة المضيف',
      _ => null,
    };
    final details = [
      if (number != null && number.isNotEmpty) 'رقم الغرفة $number',
      if (seats is int) '$seats مقعد',
      if (micMode != null) micMode,
    ];
    return ListTile(
      title: Text(data['title'] as String? ?? 'روم همس الخليج'),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: const Icon(Icons.visibility_outlined),
      onTap: _opening ? null : () => _open(room),
    );
  }
}

class _ObserveRoom extends StatefulWidget {
  const _ObserveRoom({
    required this.room,
    required this.owner,
    required this.uid,
  });

  final DocumentReference<Map<String, dynamic>> room;
  final bool owner;
  final String uid;

  @override
  State<_ObserveRoom> createState() => _ObserveRoomState();
}

class _ObserveRoomState extends State<_ObserveRoom> {
  late final _room = widget.room.snapshots();
  late final _role = widget.owner
      ? null
      : const AppStaffService().watchRole(widget.uid);
  late final _ownRoomControls = widget.room
      .collection('moderation')
      .doc(widget.uid)
      .snapshots();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('مراجعة الروم')),
      body: StreamBuilder<AppStaffRole?>(
        stream: _role,
        builder: (context, role) {
          if (!widget.owner &&
              !(role.data?.active == true &&
                  role.data!.roomPermissions.contains(
                    StaffPermission.observePublicRooms,
                  ))) {
            return Center(
              child: role.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : const Text('صلاحية المراقبة غير متاحة.'),
            );
          }
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _room,
            builder: (context, snapshot) {
              final room = snapshot.data?.data();
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator());
              if (room?['visibility'] != 'public' ||
                  room?['active'] != true ||
                  snapshot.hasError) {
                return const Center(
                  child: Text('الروم العام غير متاح للمراجعة الآن.'),
                );
              }
              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _ownRoomControls,
                builder: (context, controls) {
                  if (controls.connectionState == ConnectionState.waiting)
                    return const Center(child: CircularProgressIndicator());
                  if (controls.hasError ||
                      controls.data?.data()?['kicked'] == true) {
                    return const Center(
                      child: Text('لا تملك صلاحية مراجعة هذا الروم.'),
                    );
                  }
                  return _PublicRoomFeed(room: widget.room);
                },
              );
            },
          );
        },
      ),
    ),
  );
}

class _PublicRoomFeed extends StatefulWidget {
  const _PublicRoomFeed({required this.room});

  final DocumentReference<Map<String, dynamic>> room;

  @override
  State<_PublicRoomFeed> createState() => _PublicRoomFeedState();
}

class _PublicRoomFeedState extends State<_PublicRoomFeed> {
  final _voice = AgoraVoiceService();
  late final _messages = widget.room
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(40)
      .snapshots();
  Future<void>? _joining;
  bool _listening = false;
  String? _error;

  Future<void> _toggleAudio() async {
    if (_joining != null) return;
    if (_listening) {
      setState(() => _listening = false);
      await _voice.leave();
      return;
    }
    _voice.preparePlayback();
    final join = _voice.join(
      channelName: widget.room.id,
      onRemoteUserJoined: (_) {},
      onRemoteUserLeft: (_) {},
      onLocalJoin: () {},
      onConnectionStateChanged: (_) {},
      onSpeechDetected: (_, __) {},
    );
    setState(() {
      _joining = join;
      _error = null;
    });
    try {
      await join;
      if (mounted) setState(() => _listening = _voice.isJoined);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تشغيل صوت الروم.');
    } finally {
      if (mounted) setState(() => _joining = null);
    }
  }

  Future<void> _closeAudio() async {
    try {
      await _joining;
    } catch (_) {
      // Release the player even when joining failed.
    }
    await _voice.leave();
  }

  @override
  void dispose() {
    unawaited(_closeAudio());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: const Icon(Icons.headphones_outlined),
        title: const Text('وضع المراقب · استماع وقراءة'),
        subtitle: _error == null ? null : Text(_error!),
        trailing: TextButton(
          onPressed: _joining != null ? null : _toggleAudio,
          child: Text(_listening ? 'إيقاف الصوت' : 'تشغيل الصوت'),
        ),
      ),
      Expanded(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _messages,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return const Center(child: Text('تعذّر قراءة دردشة الروم.'));
            final documents = snapshot.data?.docs;
            if (documents == null)
              return const Center(child: CircularProgressIndicator());
            final messages = documents
                .map((document) => document.data())
                .where((data) => data['text'] is String)
                .toList();
            if (messages.isEmpty)
              return const Center(child: Text('لا توجد رسائل.'));
            return ListView.builder(
              reverse: true,
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final message = messages[i];
                return ListTile(
                  title: Text(message['senderName'] as String? ?? 'عضو'),
                  subtitle: Text(message['text'] as String),
                );
              },
            );
          },
        ),
      ),
    ],
  );
}
