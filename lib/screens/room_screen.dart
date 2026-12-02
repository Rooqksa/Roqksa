// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import '../services/agora_voice_service.dart';
import '../services/room_tracking_service.dart';
import '../widgets/tribe_profile_section.dart';
import 'public_profile_screen.dart';
import 'tribe_screen.dart';

class RoomScreen extends StatefulWidget {
  const RoomScreen({
    super.key,
    required this.roomName,
    this.initialSeatCount,
    this.roomId,
    this.onMinimize,
    this.onExit,
    this.onBrowse,
  });
  final String roomName;
  final int? initialSeatCount;
  final String? roomId;
  final VoidCallback? onMinimize;
  final VoidCallback? onExit;
  final Future<void> Function(Widget page)? onBrowse;
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  bool _voiceConnecting = false, _voiceJoined = false, _micMuted = false;
  bool _voiceReconnecting = false;
  bool speakerEnabled = true;
  int _remoteUsers = 0;
  final AgoraVoiceService _voiceService = AgoraVoiceService();
  Future<void>? _voiceJoin;
  int requestedSeat = -1;
  final messageController = TextEditingController();
  Stream<QuerySnapshot<Map<String, dynamic>>>? _roomMessages;
  final _localMessages = <String>[];
  String? _presenceName;
  bool _sendingRoomMessage = false;
  DocumentReference<Map<String, dynamic>>? _presenceRef;
  Timer? _presenceHeartbeat;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _trackingSettings;
  Future<void> _trackingWrite = Future<void>.value();
  String? _trackingSession;
  bool _trackingEnabled = false;

  void _publishTracking(String uid, {required bool claim}) {
    final session = _trackingSession;
    if (session == null) return;
    _trackingWrite = _trackingWrite.then<void>((_) async {
      if (!mounted) return;
      final tracking = RoomTrackingService();
      if (_trackingEnabled) {
        await tracking.publish(uid, _roomDocumentId, session, claim: claim);
      } else {
        await tracking.clear(uid, session);
      }
    }).catchError((Object _) {});
  }

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _roomSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _myMicRequestSubscription;
  Map<String, dynamic>? _roomData;
  bool _roomMetadataLoaded = false;
  bool _roomMetadataLoadFailed = false;
  bool _micRequestPending = false;
  User? get _currentUser {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>? get _participantsStream {
    try {
      return FirebaseFirestore.instance.collection('rooms')
          .doc(_roomDocumentId)
          .collection('participants').snapshots();
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final configuredLayout = _seatCounts.indexOf(widget.initialSeatCount ?? 12);
    if (configuredLayout >= 0) seatLayout = configuredLayout;
    // Load room permissions before enabling the microphone. A failed read
    // must never silently fall back to the open-microphone mode.
    if (Firebase.apps.isNotEmpty) {
      if (widget.roomId != null && _currentUser != null) {
        _roomMessages = _roomRef.collection('messages').orderBy('createdAt', descending: true)
            .limit(50).snapshots();
      }
      _roomSubscription = FirebaseFirestore.instance
          .collection('rooms').doc(_roomDocumentId)
          .snapshots().listen(
        (snapshot) {
          if (mounted) {
            setState(() {
              _roomData = snapshot.data();
              final configuredSeats = _roomData?['seatCount'] as int? ?? 12;
              final configuredLayout = _seatCounts.indexOf(configuredSeats);
              if (configuredLayout >= 0) seatLayout = configuredLayout;
              _roomMetadataLoaded = true;
              _roomMetadataLoadFailed = false;
            });
          }
        },
        onError: (Object error) {
          if (mounted) {
            setState(() {
              _roomMetadataLoaded = true;
              _roomMetadataLoadFailed = true;
            });
          }
        },
      );
      _joinRoomPresence();
    } else {
      _roomMetadataLoaded = true;
      _roomMetadataLoadFailed = true;
    }
  }

  Future<void> _joinRoomPresence() async {
    if (Firebase.apps.isEmpty) return;
    final user = _currentUser;
    if (user == null) return;
    final ref = FirebaseFirestore.instance.collection('rooms')
        .doc(_roomDocumentId).collection('participants').doc(user.uid);
    _presenceRef = ref;
    var displayName = user.displayName?.trim();
    var photoUrl = user.photoURL;
    try {
      final profile = await FirebaseFirestore.instance
          .collection('publicProfiles').doc(user.uid).get();
      final data = profile.data() ?? <String, dynamic>{};
      final savedName = data['displayName'];
      final savedPhoto = data['photoUrl'];
      if (savedName is String && savedName.trim().isNotEmpty) displayName = savedName.trim();
      if (savedPhoto is String && savedPhoto.trim().isNotEmpty) photoUrl = savedPhoto.trim();
    } catch (_) {}
    displayName = (displayName == null || displayName.isEmpty) ? 'عضو' : displayName;
    try {
      final existingPresence = await ref.get();
      if (!mounted) return;
      if (existingPresence.exists) {
        await ref.update({
          'displayName': displayName,
          'photoUrl': photoUrl ?? '',
          'lastSeenAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.set({
          'uid': user.uid,
          'displayName': displayName,
          'photoUrl': photoUrl ?? '',
          'joinedAt': FieldValue.serverTimestamp(),
          'lastSeenAt': FieldValue.serverTimestamp(),
        });
      }
      if (!mounted) return;
      setState(() => _presenceName = displayName);
      if (widget.roomId != null) {
        final tracking = RoomTrackingService();
        _trackingSession = FirebaseFirestore.instance.collection('roomLocations').doc().id;
        _trackingSettings = tracking.profile(user.uid).snapshots().listen((snapshot) {
          final enabled = snapshot.data()?['roomTrackingAllowed'] == true;
          if (!mounted || enabled == _trackingEnabled) return;
          _trackingEnabled = enabled;
          _publishTracking(user.uid, claim: enabled);
        }, onError: (Object _) {});
      }
      _presenceHeartbeat?.cancel();
      _presenceHeartbeat = Timer.periodic(const Duration(seconds: 40), (_) async {
        try {
          await ref.update({'lastSeenAt': FieldValue.serverTimestamp()});
          if (_trackingEnabled) _publishTracking(user.uid, claim: false);
        } catch (_) {}
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تسجيل حضورك في الغرفة: $error')),
        );
      }
    }
  }
  static const aqua = Color(0xFF31E4D4);
  static const green = Color(0xFF27D34D);

  @override
  void dispose() {
    _presenceHeartbeat?.cancel();
    _trackingSettings?.cancel();
    final trackingSession = _trackingSession;
    final trackingUid = _presenceRef?.id;
    if (trackingSession != null && trackingUid != null) {
      unawaited(_trackingWrite.then((_) =>
          RoomTrackingService().clear(trackingUid, trackingSession)).catchError((Object _) {}));
    }
    _roomSubscription?.cancel();
    _myMicRequestSubscription?.cancel();
    final presence = _presenceRef;
    if (presence != null) {
      unawaited(presence.delete().catchError((_) {}));
    }
    final user = _currentUser;
    if (Firebase.apps.isNotEmpty && user != null) {
      unawaited(_roomRef.collection('micGrants').doc(user.uid)
          .delete().catchError((_) {}));
    }
    unawaited(_leaveVoice());
    messageController.dispose();
    super.dispose();
  }

  Future<void> _leaveVoice() async {
    try {
      await _voiceJoin;
    } catch (_) {}
    try {
      await _voiceService.leave();
    } catch (_) {}
  }

  void _exitRoom() {
    final exit = widget.onExit;
    if (exit != null) {
      exit();
    } else {
      Navigator.pop(context);
    }
  }

  String get _roomDocumentId => widget.roomId ?? _channelNameForRoom(widget.roomName);

  String _channelNameForRoom(String name) {
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return 'roqksa_room_$hash';
  }

  DocumentReference<Map<String, dynamic>> get _roomRef =>
      FirebaseFirestore.instance.collection('rooms')
          .doc(_roomDocumentId);

  Future<int> _resolveSeatIndex() async {
    final user = _currentUser;
    if (user == null) throw StateError('سجّل الدخول أولاً.');
    final configuredCapacity = (_roomData?['seatCount'] as int?) ?? _seatCounts[seatLayout];
    final capacity = math.min(configuredCapacity, _seatCounts[seatLayout]);
    final snapshot = await _roomRef.collection('participants').get();
    final now = DateTime.now();
    final others = snapshot.docs.where((doc) {
      if (doc.id == user.uid) return false;
      final lastSeen = doc.data()['lastSeenAt'];
      return lastSeen is Timestamp &&
          now.difference(lastSeen.toDate()).inSeconds <= 100;
    }).toList()
      ..sort((a, b) {
        final at = a.data()['joinedAt'];
        final bt = b.data()['joinedAt'];
        if (at is! Timestamp || bt is! Timestamp) return 0;
        return at.compareTo(bt);
      });
    final lockedSeats = ((_roomData?['lockedSeats'] as List?) ?? const []).whereType<int>().toSet();
    final occupied = <int>{...lockedSeats};
    final unassigned = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    for (final doc in others) {
      final rawSeat = doc.data()['seatIndex'];
      if (rawSeat is int && rawSeat >= 0 && rawSeat < capacity &&
          !occupied.contains(rawSeat)) {
        occupied.add(rawSeat);
      } else {
        unassigned.add(doc);
      }
    }
    for (var index = 0; index < unassigned.length; index++) {
      var next = 0;
      while (next < capacity && occupied.contains(next)) {
        next++;
      }
      if (next < capacity) occupied.add(next);
    }

    if (requestedSeat >= 0) {
      if (requestedSeat >= capacity || occupied.contains(requestedSeat)) {
        throw StateError('المقعد ${requestedSeat + 1} لم يعد متاحاً. اختر مقعداً آخر.');
      }
      return requestedSeat;
    }
    for (var seat = 0; seat < capacity; seat++) {
      if (!occupied.contains(seat)) return seat;
    }
    throw StateError('اكتملت مقاعد الغرفة.');
  }

  Future<void> _assignMySeat(int seatIndex) async {
    final user = _currentUser;
    if (user == null) throw StateError('انتهت جلسة تسجيل الدخول.');
    await _joinRoomPresence();
    await _roomRef.collection('participants').doc(user.uid).update({
      'seatIndex': seatIndex,
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _handleMicAction() async {
    if (_voiceReconnecting) return;
    if (_voiceJoined) {
      await _toggleVoice();
      return;
    }
    if (_voiceConnecting || _micRequestPending) return;
    final user = _currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('سجّل الدخول أولاً لاستخدام المايك.')),
      );
      return;
    }

    if (!_roomMetadataLoaded || _roomMetadataLoadFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر التحقق من إعدادات الغرفة. أعد المحاولة بعد التأكد من الاتصال.')),
      );
      return;
    }
    final micMode = _roomData?['micMode'] as String? ?? 'open';
    final hostId = _roomData?['hostId'] as String?;
    try {
      final seatIndex = await _resolveSeatIndex();
      if (micMode == 'approval' && user.uid != hostId) {
        final requestRef = _roomRef.collection('micRequests').doc();
        final profile = await FirebaseFirestore.instance
            .collection('publicProfiles').doc(user.uid).get();
        final rawDisplayName = ((profile.data()?['displayName'] as String?) ??
            user.displayName ?? 'عضو').trim();
        final displayName = rawDisplayName.isEmpty
            ? 'عضو'
            : String.fromCharCodes(rawDisplayName.runes.take(60));
        await requestRef.set({
          'uid': user.uid,
          'displayName': displayName,
          'seatIndex': seatIndex,
          'status': 'pending',
          'requestedAt': FieldValue.serverTimestamp(),
        });
        if (!mounted) return;
        setState(() => _micRequestPending = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم إرسال طلب الصعود إلى المقعد ${seatIndex + 1}.')),
        );
        await _myMicRequestSubscription?.cancel();
        _myMicRequestSubscription = requestRef.snapshots().listen((snapshot) async {
          final status = snapshot.data()?['status'];
          if (status == 'accepted' && mounted) {
            await _myMicRequestSubscription?.cancel();
            setState(() => _micRequestPending = false);
            try {
              await _assignMySeat(seatIndex);
              await _toggleVoice();
            } catch (error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('تمت الموافقة لكن تعذر حجز المقعد: $error')),
                );
              }
            }
          } else if (status == 'rejected' && mounted) {
            await _myMicRequestSubscription?.cancel();
            setState(() => _micRequestPending = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('لم تتم الموافقة على طلب المايك.')),
            );
          }
        }, onError: (Object error) {
          if (mounted) {
            setState(() => _micRequestPending = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('انقطع الاتصال بمتابعة طلب المايك.')),
            );
          }
        });
        return;
      }
      await _assignMySeat(seatIndex);
      await _toggleVoice();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر الانضمام إلى المقعد: $error')),
        );
      }
    }
  }

  Future<void> _decideMicRequest(
    QueryDocumentSnapshot<Map<String, dynamic>> request, {
    required bool accept,
  }) async {
    final data = request.data();
    final uid = data['uid'] as String?;
    final seatIndex = data['seatIndex'] as int?;
    if (uid == null || uid.isEmpty || seatIndex == null) return;
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.update(request.reference, {
        'status': accept ? 'accepted' : 'rejected',
        'decidedAt': FieldValue.serverTimestamp(),
      });
      final grantRef = _roomRef.collection('micGrants').doc(uid);
      if (accept) {
        batch.set(grantRef, {
          'uid': uid,
          'seatIndex': seatIndex,
          'active': true,
          'grantedAt': FieldValue.serverTimestamp(),
        });
      } else {
        batch.delete(grantRef);
      }
      await batch.commit();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تحديث صلاحية المايك: $error')),
        );
      }
    }
  }

  void _showMicRequests() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF073A48),
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * .55,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('طلبات الصعود إلى المايك',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _roomRef.collection('micRequests')
                      .where('status', isEqualTo: 'pending').snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(child: Text('تعذر تحميل الطلبات', style: TextStyle(color: Colors.white)));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final requests = snapshot.data!.docs;
                    if (requests.isEmpty) {
                      return const Center(child: Text('لا توجد طلبات معلّقة', style: TextStyle(color: Colors.white70)));
                    }
                    return ListView(
                      children: requests.map((request) {
                        final data = request.data();
                        final name = data['displayName'] as String? ?? 'عضو';
                        final seat = (data['seatIndex'] as int? ?? 0) + 1;
                        return ListTile(
                          title: Text(name, style: const TextStyle(color: Colors.white)),
                          subtitle: Text('طلب المقعد $seat', style: const TextStyle(color: Colors.white70)),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                tooltip: 'قبول',
                                icon: const Icon(Icons.check_circle, color: Colors.greenAccent),
                                onPressed: () => _decideMicRequest(request, accept: true),
                              ),
                              IconButton(
                                tooltip: 'رفض',
                                icon: const Icon(Icons.cancel, color: Colors.redAccent),
                                onPressed: () => _decideMicRequest(request, accept: false),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleVoice() async {
    if (_voiceConnecting) return;
    if (_voiceJoined) {
      final nextMuted = !_micMuted;
      try {
        await _voiceService.setMicrophoneMuted(nextMuted);
        if (mounted) setState(() => _micMuted = nextMuted);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر تغيير حالة الميكروفون.')),
          );
        }
      }
      return;
    }

    setState(() => _voiceConnecting = true);
    try {
      final join = _voiceService.join(
        channelName: _roomDocumentId,
        onLocalJoin: () {
          if (mounted) setState(() => _voiceJoined = true);
        },
        onRemoteUserJoined: (uid) {
          if (mounted) setState(() => _remoteUsers++);
        },
        onRemoteUserLeft: (uid) {
          if (mounted) setState(() => _remoteUsers = math.max(0, _remoteUsers - 1));
        },
        onConnectionStateChanged: (state) {
          if (!mounted) return;
          final wasReconnecting = _voiceReconnecting;
          setState(() {
            _voiceReconnecting = state == ConnectionStateType.connectionStateReconnecting;
            if (state == ConnectionStateType.connectionStateFailed ||
                state == ConnectionStateType.connectionStateDisconnected) {
              _voiceJoined = false;
              _voiceConnecting = false;
            } else if (state == ConnectionStateType.connectionStateConnected) {
              _voiceJoined = true;
              _voiceConnecting = false;
            }
          });
          if (state == ConnectionStateType.connectionStateReconnecting) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('انقطع الاتصال مؤقتاً، جارٍ إعادة الاتصال بالصوت...')),
            );
          } else if (state == ConnectionStateType.connectionStateFailed) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تعذرت إعادة الاتصال. اضغط تشغيل الصوت للمحاولة مجدداً.')),
            );
          } else if (state == ConnectionStateType.connectionStateConnected && wasReconnecting) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('عاد الاتصال بالغرفة الصوتية.')),
            );
          }
        },
      );
      _voiceJoin = join;
      await join;
      if (mounted) {
        setState(() => _voiceJoined = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم الاتصال بالغرفة الصوتية.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تشغيل الصوت: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _voiceConnecting = false);
    }
  }

  Future<void> sendMessage() async {
    final user = _currentUser;
    final name = _presenceName;
    final value = messageController.text.trim();
    if (value.isEmpty || value.length > 500 || _sendingRoomMessage) return;
    if (_roomMessages == null) {
      setState(() => _localMessages.add(value));
      messageController.clear();
      FocusScope.of(context).unfocus();
      return;
    }
    if (user == null || name == null) return;
    setState(() => _sendingRoomMessage = true);
    try {
      await _roomRef.collection('messages').add({
        'senderId': user.uid,
        'senderName': name,
        'text': value,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      if (messageController.text.trim() == value) messageController.clear();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال الرسالة إلى الروم.')),
      );
    } finally {
      if (mounted) setState(() => _sendingRoomMessage = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF063B4A),
    resizeToAvoidBottomInset: true,
    body: Stack(children: [
      const Positioned.fill(child: _RoomBackdrop()),
      SafeArea(child: Column(children: [
        _header(), _roomBanner(), Expanded(child: _seatsArea()),
        _chatArea(), _bottomBar(),
      ])),
    ]),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
    child: Row(children: [
      _circleButton(Icons.arrow_back_rounded, widget.onMinimize ?? _exitRoom),
      const SizedBox(width: 8),
      const Text('روكسا', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
      const Expanded(child: Text('💗  نجوم الغرفة', maxLines: 1,
        overflow: TextOverflow.ellipsis, textAlign: TextAlign.right,
        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold))),
      if (widget.onMinimize != null) ...[
        const SizedBox(width: 6),
        Tooltip(
          message: 'تصغير الروم',
          child: _circleButton(Icons.minimize_rounded, widget.onMinimize!),
        ),
      ],
      const SizedBox(width: 8), _circleButton(Icons.more_vert, _roomMenu),
    ]),
  );

  Widget _circleButton(IconData icon, VoidCallback onTap) => Material(
    color: Colors.black.withOpacity(.22), shape: const CircleBorder(),
    child: InkWell(onTap: onTap, customBorder: const CircleBorder(),
      child: SizedBox(width: 38, height: 38, child: Icon(icon, color: Colors.white, size: 21))),
  );

  Widget _roomBanner() {
    final host = _roomData?['hostId'];
    final category = _roomData?['category'] as String?;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 3, 14, 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xD51D1C38),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x426C78A5)),
        ),
        child: Row(children: [
          Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: const Color(0x3334D8C8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.graphic_eq, color: Color(0xFF69E9D8), size: 20),
          ),
          const SizedBox(width: 9),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text((_roomData?['title'] as String?) ?? widget.roomName,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              if (host is String && host.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: TribeProfileSection(
                    uid: host,
                    compact: true,
                    roomHeader: true,
                    onOpenTribe: widget.onBrowse == null ? null :
                      (id) => widget.onBrowse!(TribeScreen(id: id)),
                  ),
                ),
            ],
          )),
          if (category != null) ...[
            const SizedBox(width: 8),
            Text(category, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ]),
      ),
    );
  }

  int seatLayout = 0;

  static const _seatLayoutNames = [
    '12',
    '10',
    '8',
    '20',
    '16',
    '14',
    '20 VIP',
    '10 VIP',
    '24',
  ];
  static const _seatCounts = [12, 10, 8, 20, 16, 14, 20, 10, 24];

  void _showSeatLayouts() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        backgroundColor: const Color(0xFFFDFDFD),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * .86,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
            child: Column(children: [
              const Text('عدد المقاعد',
                style: TextStyle(color: Color(0xFF20212B), fontSize: 25, fontWeight: FontWeight.w900)),
              const SizedBox(height: 16),
              Expanded(child: GridView.builder(
                itemCount: _seatCounts.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, crossAxisSpacing: 9, mainAxisSpacing: 10,
                  childAspectRatio: .82,
                ),
                itemBuilder: (context, i) {
                  final selected = seatLayout == i;
                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => seatLayout = i),
                    child: Column(children: [
                      Expanded(child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Color(0xFF064354), Color(0xFF087F91), Color(0xFF08AFC1)],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: selected ? const Color(0xFF19D3C6) : Colors.transparent, width: 3),
                        ),
                        child: Stack(children: [
                          if (selected) const Positioned(left: 8, top: 8,
                            child: Icon(Icons.check_circle, color: Color(0xFF19D3C6), size: 28)),
                          ..._seatPoints(i).asMap().entries.map((entry) {
                            final point = entry.value;
                            final speakerSeat = (i == 1 || i == 3 || i == 5) && entry.key < 2;
                            return Align(
                              alignment: Alignment(point.dx * 2 - 1, point.dy * 2 - 1),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Container(
                                  width: (i == 6 || i == 7) && entry.key < 2 ? 25 : 18,
                                  height: (i == 6 || i == 7) && entry.key < 2 ? 25 : 18,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF102F40),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white54, width: .8),
                                  ),
                                  child: const Icon(Icons.mic, color: Colors.white, size: 10),
                                ),
                                if (speakerSeat)
                                  Text('S${entry.key + 1}', style: const TextStyle(color: Colors.white, fontSize: 6, height: 1)),
                              ]),
                            );
                          }),
                          if (i == 1) const Positioned(left: 0, right: 0, top: 13,
                            child: Icon(Icons.mic, color: Color(0xFFB8FFF4), size: 16)),
                          if (i == 2) const Positioned(left: 0, right: 0, top: 0, bottom: 0,
                            child: Center(child: Icon(Icons.mic, color: Color(0xFFB8FFF4), size: 19))),
                        ]),
                      )),
                      const SizedBox(height: 5),
                      Text(_seatLayoutNames[i], style: TextStyle(
                        color: selected ? const Color(0xFF19CDBF) : Colors.grey.shade600,
                        fontSize: 22, fontWeight: FontWeight.w800)),
                    ]),
                  );
                },
              )),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, height: 54,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF19CDBF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('حسناً', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  List<Offset> _seatPoints(int layout) {
    final count = _seatCounts[layout];
    if (layout == 2) {
      return List.generate(8, (i) {
        final angle = -math.pi / 2 + (2 * math.pi * i / 8);
        return Offset(.5 + .36 * math.cos(angle), .5 + .36 * math.sin(angle));
      });
    }
    if (layout == 1 || layout == 5 || layout == 3 || layout == 7) {
      final remaining = count - 2;
      final columns = layout == 3 ? 6 : 4;
      final rows = (remaining / columns).ceil();
      return [
        const Offset(.38, .12), const Offset(.62, .12),
        ...List.generate(remaining, (i) => Offset(
          ((i % columns) + .5) / columns,
          .38 + ((i ~/ columns) + .5) / rows * .55,
        )),
      ];
    }
    if (layout == 6) {
      const vip = [Offset(.25, .15), Offset(.75, .15), Offset(.25, .43), Offset(.75, .43)];
      return [...vip, ...List.generate(16, (i) => Offset(
        ((i % 6) + .5) / 6, .68 + (i ~/ 6) * .19,
      ))];
    }
    if (layout == 8) {
      return List.generate(24, (i) => Offset(
        ((i % 6) + .5) / 6, ((i ~/ 6) + .5) / 4,
      ));
    }
    final columns = 4;
    final rows = (count / columns).ceil();
    return List.generate(count, (i) => Offset(
      ((i % columns) + .5) / columns,
      ((i ~/ columns) + .5) / rows,
    ));
  }

  Widget _seatsArea() => LayoutBuilder(builder: (context, constraints) {
    final points = _seatPoints(seatLayout);
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 2, 5, 2),
      child: Column(children: [
        Align(
          alignment: Alignment.centerRight,
          child: InkWell(
            onTap: _showSeatLayouts,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(.28),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: aqua.withOpacity(.55)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.event_seat, color: aqua, size: 17),
                const SizedBox(width: 6),
                Text(_seatLayoutNames[seatLayout],
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(width: 5),
                const Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 17),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _participantsStream,
          builder: (context, snapshot) {
            final now = DateTime.now();
            final members = (snapshot.data?.docs ?? [])
                .map((doc) => doc.data())
                .where((member) {
                  final lastSeen = member['lastSeenAt'];
                  return lastSeen is Timestamp &&
                      now.difference(lastSeen.toDate()).inSeconds <= 100;
                }).toList()
              ..sort((a, b) {
                final at = a['joinedAt'];
                final bt = b['joinedAt'];
                if (at is! Timestamp || bt is! Timestamp) return 0;
                return at.compareTo(bt);
              });
            final configuredCapacity = (_roomData?['seatCount'] as int?) ?? points.length;
            final visiblePoints = points.take(math.min(points.length, configuredCapacity)).toList();
            final seatMembers = List<Map<String, dynamic>?>.filled(visiblePoints.length, null);
            final unassignedMembers = <Map<String, dynamic>>[];
            for (final member in members) {
              final rawSeat = member['seatIndex'];
              if (rawSeat is int && rawSeat >= 0 && rawSeat < seatMembers.length &&
                  seatMembers[rawSeat] == null) {
                seatMembers[rawSeat] = member;
              } else {
                unassignedMembers.add(member);
              }
            }
            var nextFreeSeat = 0;
            for (final member in unassignedMembers) {
              while (nextFreeSeat < seatMembers.length &&
                  seatMembers[nextFreeSeat] != null) {
                nextFreeSeat++;
              }
              if (nextFreeSeat < seatMembers.length) {
                seatMembers[nextFreeSeat] = member;
                nextFreeSeat++;
              }
            }
            return LayoutBuilder(builder: (context, area) {
              final areaW = area.maxWidth;
              final areaH = area.maxHeight;
              return Stack(clipBehavior: Clip.hardEdge, children: [
                for (var i = 0; i < visiblePoints.length; i++)
                  Positioned(
                    left: (visiblePoints[i].dx * areaW - 35).clamp(0.0, areaW - 70).toDouble(),
                    top: (visiblePoints[i].dy * areaH - 39).clamp(0.0, areaH - 78).toDouble(),
                    child: SizedBox(
                      width: 70,
                      height: 78,
                      child: _seat(i, seatMembers[i]),
                    ),
                  ),
                if (snapshot.hasError)
                  const Positioned(left: 8, right: 8, bottom: 4,
                    child: Text('تعذر تحديث قائمة أعضاء الغرفة',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 10))),
                if (seatLayout == 2)
              Positioned(
                left: areaW / 2 - 27,
                top: areaH / 2 - 27,
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF102D43),
                    border: Border.all(color: aqua, width: 2),
                    boxShadow: [BoxShadow(color: aqua.withOpacity(.4), blurRadius: 16)],
                  ),
                  child: const Icon(Icons.mic, color: Colors.white, size: 29),
                ),
              ),
          ]);
            });
          }),
        ),
      ]),
    );
  });

  Widget _seat(int index, Map<String, dynamic>? member) {
    final occupied = member != null;
    final name = member?['displayName'] as String? ?? '';
    final photoUrl = member?['photoUrl'] as String? ?? '';
    final memberUid = member?['uid'];
    final isMe = memberUid != null && memberUid == _currentUser?.uid;
    final lockedSeats = ((_roomData?['lockedSeats'] as List?) ?? const []).whereType<int>().toSet();
    final seatLocked = lockedSeats.contains(index);
    return Tooltip(
      message: seatLocked ? 'مقعد مقفل' : occupied ? name : 'مقعد فارغ',
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: () {
          if (seatLocked && !occupied) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('هذا المقعد مقفل من مضيف الغرفة.')),
            );
            return;
          }
          if (!occupied) {
            setState(() => requestedSeat = index);
            final micMode = _roomData?['micMode'] as String? ?? 'open';
            final message = !_roomMetadataLoaded || _roomMetadataLoadFailed
                ? 'تعذر التحقق من إعدادات الغرفة.'
                : micMode == 'approval'
                    ? 'المقعد ${index + 1} فارغ. اضغط «طلب المايك» لإرسال طلب للمضيف.'
                    : 'المقعد ${index + 1} فارغ. اضغط «تشغيل الصوت» للصعود مباشرة.';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(message)),
            );
          } else if (!isMe && memberUid is String && memberUid.isNotEmpty && widget.onBrowse != null) {
            unawaited(widget.onBrowse!(PublicProfileScreen(userId: memberUid)));
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(isMe ? 'هذا مقعدك' : 'عضو الغرفة: $name')),
            );
          }
        },
        child: LayoutBuilder(builder: (context, box) {
          final d = math.min(box.maxWidth * .76, box.maxHeight * .72)
              .clamp(38.0, 82.0).toDouble();
          final hasPhoto = photoUrl.startsWith('https://') || photoUrl.startsWith('http://');
          return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: box.maxWidth,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: d, height: d,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: seatLocked ? Colors.white.withOpacity(.07) : Colors.white.withOpacity(.17),
                      border: Border.all(
                        color: occupied ? aqua.withOpacity(.85) : Colors.white.withOpacity(.10),
                        width: occupied ? 2 : 1,
                      ),
                      boxShadow: occupied
                          ? [BoxShadow(color: aqua.withOpacity(.18), blurRadius: 12)]
                          : null,
                    ),
                    child: ClipOval(
                      child: occupied && hasPhoto
                          ? Image.network(photoUrl, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _memberFallback(name, d))
                          : occupied
                              ? _memberFallback(name, d)
                              : Icon(seatLocked ? Icons.lock : Icons.add,
                                  color: Colors.white.withOpacity(seatLocked ? .85 : .55), size: d * .55),
                    ),
                  ),
                  if (memberUid is String && memberUid.isNotEmpty)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Center(
                        child: TribeProfileSection(
                          key: ValueKey(memberUid),
                          uid: memberUid,
                          compact: true,
                          onOpenTribe: widget.onBrowse == null ? null :
                            (id) => widget.onBrowse!(TribeScreen(id: id)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              occupied ? (isMe ? '$name (أنت)' : name) : 'مقعد ${index + 1}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isMe ? green : Colors.white.withOpacity(.82),
                fontSize: 10, fontWeight: FontWeight.w600,
              ),
            ),
          ]);
        }),
      ),
    );
  }

  Widget _memberFallback(String name, double size) {
    final initial = name.trim().isEmpty ? 'ع' : name.trim().substring(0, 1);
    return Container(
      color: const Color(0xFF155B68),
      alignment: Alignment.center,
      child: Text(initial, style: TextStyle(
        color: Colors.white, fontSize: size * .42, fontWeight: FontWeight.bold,
      )),
    );
  }

  Widget _chatArea() => SizedBox(height: MediaQuery.of(context).size.height * .28,
    child: Stack(children: [
      Positioned.fill(child: IgnorePointer(child: Container(decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Colors.transparent, const Color(0xFF001B28).withOpacity(.72)]))))),
      Column(children: [
        Expanded(child: StreamBuilder(
          stream: _roomMessages,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Align(
                alignment: Alignment.bottomRight,
                child: Padding(padding: EdgeInsets.all(8), child: Text('تعذر تحميل دردشة الروم.')),
              );
            }
            final docs = snapshot.data?.docs ?? const [];
            return ListView.builder(
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: _roomMessages == null ? _localMessages.length : docs.length,
              itemBuilder: (context, index) {
                final data = _roomMessages == null
                    ? {'text': _localMessages[_localMessages.length - 1 - index]}
                    : docs[index].data();
                return Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 5),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xC3212035),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text.rich(
                      TextSpan(children: [
                        if (data['senderName'] != null)
                          TextSpan(text: '${data['senderName']}  ',
                            style: const TextStyle(color: Color(0xFF7FEBDC), fontWeight: FontWeight.w800)),
                        TextSpan(text: data['text'] as String? ?? ''),
                      ]),
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                );
              },
            );
          },
        )),
        Padding(padding: const EdgeInsets.fromLTRB(10, 2, 10, 5), child: Row(children: [
          IconButton(
            tooltip: 'إرسال إلى الروم',
            onPressed: _sendingRoomMessage || (_roomMessages != null && _presenceName == null) ? null : sendMessage,
            icon: const Icon(Icons.send_rounded, size: 19),
          ),
          _chatIcon(Icons.card_giftcard, _giftSheet),
          const SizedBox(width: 6),
          Expanded(child: TextField(controller: messageController, textDirection: TextDirection.rtl,
            maxLength: 500,
            textInputAction: TextInputAction.send, onSubmitted: (_) => sendMessage(),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(counterText: '',
              hintText: _roomMessages == null ? 'دردشة محلية…' : 'اكتب في الروم…', hintStyle: const TextStyle(color: Colors.white60),
              filled: true, fillColor: Colors.black.withOpacity(.25), isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide.none)))),
          _chatIcon(Icons.emoji_emotions_outlined, _emojiSheet),
          _chatIcon(_voiceConnecting ? Icons.hourglass_top_rounded :
            (_voiceJoined && !_micMuted ? Icons.mic_rounded : Icons.mic_off_rounded), _handleMicAction),
          _chatIcon(speakerEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            () async {
              final next = !speakerEnabled;
              if (_voiceJoined) await _voiceService.setSpeakerEnabled(next);
              if (mounted) setState(() => speakerEnabled = next);
            }),
        ])),
      ]),
    ]),
  );

  Widget _chatIcon(IconData icon, VoidCallback onTap) => IconButton(onPressed: onTap,
    icon: Icon(icon, color: Colors.white.withOpacity(.88), size: 24),
    padding: const EdgeInsets.symmetric(horizontal: 5), constraints: const BoxConstraints(minWidth: 38));

  String get _voiceButtonLabel {
    if (_voiceReconnecting) return 'جارٍ استعادة الاتصال';
    if (_voiceConnecting) return 'جاري الاتصال';
    if (_micRequestPending) return 'بانتظار الموافقة';
    if (_voiceJoined) return _micMuted ? 'فتح المايك' : 'كتم المايك';
    if (!_roomMetadataLoaded) return 'جار تحميل الإعدادات';
    if (_roomMetadataLoadFailed) return 'المايك غير متاح';
    final mode = _roomData?['micMode'] as String? ?? 'open';
    final hostId = _roomData?['hostId'] as String?;
    return mode == 'approval' && hostId != _currentUser?.uid
        ? 'طلب المايك'
        : 'تشغيل الصوت';
  }

  Widget _bottomBar() => Container(padding: const EdgeInsets.fromLTRB(8, 4, 8, 7),
    color: Colors.black.withOpacity(.25),
    child: Row(children: [
      Expanded(child: _bottomAction(Icons.chat_bubble_outline, 'الدردشة', () {})),
      Expanded(child: _bottomAction(Icons.card_giftcard, 'الهدايا', _giftSheet, color: const Color(0xFFFF9BCB))),
      Expanded(child: _bottomAction(Icons.menu, 'القائمة', _roomMenu)),
      Expanded(child: _bottomAction(
        _voiceConnecting ? Icons.hourglass_top_rounded :
          (_voiceJoined && !_micMuted ? Icons.mic_rounded : Icons.mic_off_rounded),
        _voiceButtonLabel,
        _handleMicAction,
        color: aqua,
      )),
      Expanded(child: _bottomAction(Icons.exit_to_app, 'خروج', _exitRoom)),
    ]));

  Widget _bottomAction(IconData icon, String label, VoidCallback onTap, {Color color = Colors.white}) =>
    InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 25), const SizedBox(height: 2),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 9)),
      ])));

  void _giftSheet() => showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF073A48),
    builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: Wrap(
      alignment: WrapAlignment.spaceAround, spacing: 18, runSpacing: 18,
      children: ['🌹','❤️','🎁','💎','👑','🦋','⭐','🎉'].map((g) =>
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(g, style: const TextStyle(fontSize: 32)))).toList()))));

  void _emojiSheet() => showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF073A48),
    builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Wrap(
      spacing: 12, runSpacing: 12, children: ['😀','😂','😍','🥰','😎','👏','👍','❤️','🔥','🌹','🙏','🥳'].map((e) =>
        TextButton(onPressed: () { messageController.text += e; Navigator.pop(ctx); },
          child: Text(e, style: const TextStyle(fontSize: 28)))).toList()))));

  Future<void> _showRoomSettings() async {
    if (_roomData?['hostId'] != _currentUser?.uid) return;
    final titleController = TextEditingController(
      text: (_roomData?['title'] as String?) ?? widget.roomName,
    );
    final descriptionController = TextEditingController(
      text: (_roomData?['description'] as String?) ?? '',
    );
    var category = (_roomData?['category'] as String?) ?? 'عام';
    var visibility = (_roomData?['visibility'] as String?) ?? 'public';
    var micMode = (_roomData?['micMode'] as String?) ?? 'approval';
    var seatCount = (_roomData?['seatCount'] as int?) ?? 12;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إعدادات الغرفة'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      maxLength: 40,
                      decoration: const InputDecoration(labelText: 'اسم الغرفة'),
                    ),
                    TextField(
                      controller: descriptionController,
                      maxLength: 160,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'وصف الغرفة'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: category,
                      decoration: const InputDecoration(labelText: 'التصنيف'),
                      items: const ['عام', 'تعـارف', 'مجالس', 'هدوء', 'ألعاب']
                          .map((value) => DropdownMenuItem(value: value, child: Text(value)))
                          .toList(),
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => category = value);
                      },
                    ),
                    DropdownButtonFormField<String>(
                      value: visibility,
                      decoration: const InputDecoration(labelText: 'خصوصية الغرفة'),
                      items: const [
                        DropdownMenuItem(value: 'public', child: Text('عامة')),
                        DropdownMenuItem(value: 'private', child: Text('خاصة — للمالك حالياً')),
                      ],
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => visibility = value);
                      },
                    ),
                    DropdownButtonFormField<String>(
                      value: micMode,
                      decoration: const InputDecoration(labelText: 'نظام المايك'),
                      items: const [
                        DropdownMenuItem(value: 'approval', child: Text('طلب مقعد — بموافقة المضيف')),
                        DropdownMenuItem(value: 'open', child: Text('مفتوح للجميع')),
                      ],
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => micMode = value);
                      },
                    ),
                    DropdownButtonFormField<int>(
                      value: seatCount,
                      decoration: const InputDecoration(labelText: 'عدد المقاعد'),
                      items: const [8, 10, 12, 14, 16, 20, 24]
                          .map((value) => DropdownMenuItem(value: value, child: Text('$value مقعد')))
                          .toList(),
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => seatCount = value);
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  final title = titleController.text.trim();
                  final description = descriptionController.text.trim();
                  if (title.length < 3 || title.length > 40) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('اسم الغرفة يجب أن يكون بين 3 و40 حرفاً.')),
                    );
                    return;
                  }
                  if (description.length > 160) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('الوصف طويل جداً.')),
                    );
                    return;
                  }
                  setDialogState(() => saving = true);
                  try {
                    if (seatCount < ((_roomData?['seatCount'] as int?) ?? 12)) {
                      final activeParticipants = await _roomRef.collection('participants').get();
                      final now = DateTime.now();
                      final seatsBeyondNewCapacity = activeParticipants.docs.where((doc) {
                        final data = doc.data();
                        final lastSeen = data['lastSeenAt'];
                        final claimedSeat = data['seatIndex'];
                        return lastSeen is Timestamp &&
                            now.difference(lastSeen.toDate()).inSeconds <= 100 &&
                            claimedSeat is int && claimedSeat >= seatCount;
                      });
                      if (seatsBeyondNewCapacity.isNotEmpty) {
                        throw StateError('لا يمكن تقليل المقاعد قبل إخلاء المقاعد الأعلى.');
                      }
                    }
                    await _roomRef.update({
                      'title': title,
                      'description': description,
                      'category': category,
                      'visibility': visibility,
                      'micMode': micMode,
                      'seatCount': seatCount,
                      'updatedAt': FieldValue.serverTimestamp(),
                    });
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم حفظ إعدادات الغرفة.')),
                      );
                    }
                  } catch (error) {
                    if (dialogContext.mounted) setDialogState(() => saving = false);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذر حفظ الإعدادات: $error')),
                      );
                    }
                  }
                },
                child: saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('حفظ الإعدادات'),
              ),
            ],
          ),
        ),
      ),
    );
    titleController.dispose();
    descriptionController.dispose();
  }

  Future<void> _showInviteMemberDialog() async {
    final uidController = TextEditingController();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('دعوة عضو'),
            content: SizedBox(
              width: 420,
              height: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                const Text('أدخل معرّف حساب Firebase UID للعضو. لن يتمكن من رؤية الغرفة أو بياناتها قبل إضافته هنا.'),
                const SizedBox(height: 12),
                TextField(
                  controller: uidController,
                  maxLength: 128,
                  decoration: const InputDecoration(
                    labelText: 'معرّف العضو UID',
                    hintText: 'Firebase UID',
                  ),
                ),
                const SizedBox(height: 8),
                const Text('قائمة الأعضاء المصرح لهم بالدخول:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ...(((_roomData?['memberIds'] as List<dynamic>?) ?? const <dynamic>[])
                    .whereType<String>()
                    .where((memberId) => memberId != _currentUser?.uid)
                    .map((memberId) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(memberId, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'إلغاء الدعوة',
                        icon: const Icon(Icons.person_remove_alt_1, color: Colors.redAccent),
                        onPressed: saving ? null : () async {
                          setDialogState(() => saving = true);
                          try {
                            await _roomRef.update({
                              'memberIds': FieldValue.arrayRemove([memberId]),
                              'updatedAt': FieldValue.serverTimestamp(),
                            });
                            if (dialogContext.mounted) setDialogState(() => saving = false);
                          } catch (error) {
                            if (dialogContext.mounted) setDialogState(() => saving = false);
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('تعذر إلغاء الدعوة: $error')),
                            );
                          }
                        },
                      ),
                    ))),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  final uid = uidController.text.trim();
                  final ownerId = _currentUser?.uid;
                  if (uid.isEmpty || uid.length > 128 || ownerId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('أدخل معرّف UID صالحاً.')),
                    );
                    return;
                  }
                  if (uid == ownerId) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('أنت مالك الغرفة بالفعل.')),
                    );
                    return;
                  }
                  setDialogState(() => saving = true);
                  try {
                    await _roomRef.update({
                      'memberIds': FieldValue.arrayUnion([uid]),
                      'updatedAt': FieldValue.serverTimestamp(),
                    });
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تمت إضافة العضو إلى قائمة المسموح لهم.')),
                      );
                    }
                  } catch (error) {
                    setDialogState(() => saving = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('تعذرت الدعوة: $error')),
                    );
                  }
                },
                child: saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('إرسال الدعوة'),
              ),
            ],
          ),
        ),
      ),
    );
    uidController.dispose();
  }

  Future<void> _showSeatLocks() async {
    if (_roomData?['hostId'] != _currentUser?.uid) return;
    final capacity = (_roomData?['seatCount'] as int?) ?? 12;
    final locked = ((_roomData?['lockedSeats'] as List?) ?? const []).whereType<int>().toSet();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('قفل وفتح المقاعد'),
          content: SizedBox(
            width: 360,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(capacity, (index) {
                final isLocked = locked.contains(index);
                return FilterChip(
                  avatar: Icon(isLocked ? Icons.lock : Icons.lock_open, size: 18),
                  label: Text('مقعد ${index + 1}'),
                  selected: isLocked,
                  onSelected: (value) async {
                    final next = {...locked};
                    if (value) { next.add(index); } else { next.remove(index); }
                    try {
                      await _roomRef.update({
                        'lockedSeats': next.toList()..sort(),
                        'updatedAt': FieldValue.serverTimestamp(),
                      });
                      setDialogState(() { locked..clear()..addAll(next); });
                    } catch (error) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('تعذر تغيير قفل المقعد: $error')),
                        );
                      }
                    }
                  },
                );
              }),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
        ),
      ),
    );
  }

  void _roomMenu() => showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF073A48),
    builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (_roomData?['hostId'] == _currentUser?.uid && _roomData?['visibility'] == 'private')
        ListTile(leading: const Icon(Icons.person_add_alt_1, color: aqua), title: const Text('دعوة عضو إلى الغرفة الخاصة', style: TextStyle(color: Colors.white)), onTap: () { Navigator.pop(ctx); _showInviteMemberDialog(); }),
      if (_roomData?['hostId'] == _currentUser?.uid)
        ListTile(leading: const Icon(Icons.settings, color: aqua), title: const Text('إعدادات الغرفة', style: TextStyle(color: Colors.white)), onTap: () { Navigator.pop(ctx); _showRoomSettings(); }),
      if (_roomData?['hostId'] == _currentUser?.uid)
        ListTile(leading: const Icon(Icons.mic, color: aqua), title: const Text('طلبات الصعود للمايك', style: TextStyle(color: Colors.white)), onTap: () { Navigator.pop(ctx); _showMicRequests(); }),
      ListTile(leading: const Icon(Icons.people, color: aqua), title: const Text('أعضاء الغرفة', style: TextStyle(color: Colors.white)), onTap: () => Navigator.pop(ctx)),
      if (_roomData?['hostId'] == _currentUser?.uid)
        ListTile(leading: const Icon(Icons.lock, color: aqua), title: const Text('المقاعد والأقفال', style: TextStyle(color: Colors.white)), onTap: () { Navigator.pop(ctx); _showSeatLocks(); }),
    ])));
}

class _RoomBackdrop extends StatelessWidget {
  const _RoomBackdrop();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _RoomBackdropPainter(), child: const SizedBox.expand());
}

class _RoomBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF211D3D), Color(0xFF453557), Color(0xFF64455B), Color(0xFF0C2430)]).createShader(rect));
    final star = Paint()..color = const Color(0xFFB8F8F4).withOpacity(.42);
    for (int i = 0; i < 220; i++) {
      final x = ((i * 73) % 997) / 997 * size.width;
      final y = ((i * 137) % 1009) / 1009 * size.height * .72;
      canvas.drawCircle(Offset(x, y), i % 7 == 0 ? 1.15 : .55, star);
    }
    final mountain = Path()..moveTo(0, size.height * .78)
      ..lineTo(size.width * .23, size.height * .73)..lineTo(size.width * .40, size.height * .77)
      ..lineTo(size.width * .58, size.height * .68)..lineTo(size.width * .70, size.height * .74)
      ..lineTo(size.width * .84, size.height * .70)..lineTo(size.width, size.height * .76)
      ..lineTo(size.width, size.height)..lineTo(0, size.height)..close();
    canvas.drawPath(mountain, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF302642), Color(0xFF111B2C)]).createShader(rect));
    final peak = Path()..moveTo(size.width * .35, size.height)..lineTo(size.width * .50, size.height * .72)
      ..lineTo(size.width * .66, size.height)..close();
    canvas.drawPath(peak, Paint()..color = const Color(0xFF001B2A).withOpacity(.9));
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
