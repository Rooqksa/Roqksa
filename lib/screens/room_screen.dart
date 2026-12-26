import '../services/chat_frame_catalog.dart';
import '../widgets/gold_chat_frames.dart';
import '../widgets/roqksa_palette.dart';
// ignore_for_file: deprecated_member_use
import '../widgets/page_colors.dart';
import 'dart:async';
import '../widgets/hidden_guest_game.dart';
import '../widgets/improv_stage.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import '../widgets/official_rank_art.dart';
import '../widgets/mic_vip_wings.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import '../services/agora_voice_service.dart';
import '../services/direct_chat_service.dart';
import '../services/room_tracking_service.dart';
import '../services/room_photo.dart';
import 'room_photo_editor_screen.dart';
import '../services/friends_service.dart';
import '../services/gifted_mic_wave_service.dart';
import '../services/last_chair_service.dart';
import '../services/mic_style_service.dart';
import '../services/voice_wave_catalog.dart';
import '../widgets/mic_seat_style.dart';
import '../widgets/mic_speaking_wave.dart';
import '../widgets/gifted_fire_mic_wave.dart';
import '../widgets/balanced_mic_wave.dart';
import '../widgets/voice_wave_art.dart';
import '../games/room_game_round.dart';
import '../services/room_game_service.dart';
import '../services/room_service.dart';
import '../services/room_gift_service.dart';
import '../services/room_gift_presence.dart';
import '../services/room_presence_events_stub.dart'
    if (dart.library.js_interop) '../services/room_presence_events_web.dart';
import '../services/room_gift_catalog.dart';
import '../widgets/live_room_gift.dart';
import '../widgets/room_gift_sheet.dart';
import '../widgets/room_gift_ranking.dart';
import '../services/room_moderation_service.dart';
import '../services/app_staff_service.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/room_members_design.dart';
import '../widgets/room_seat_actions.dart';
import '../widgets/room_reaction_picker.dart';
import '../services/room_reaction_service.dart';
import '../widgets/member_name.dart';
import '../widgets/vip_color.dart';
import '../widgets/vip_avatar_frame.dart';
import '../widgets/royal_vip_room_entry.dart';
import '../widgets/vip_svga_entrance.dart';
import '../services/vip_entrance_clips.dart';
import '../vip_kit/vip_kit_collection.dart';
import '../widgets/vip_chat_style.dart';
import '../services/vip_service.dart';
import '../services/vip_room_visuals.dart';
import '../services/vip_level_perks.dart';
import '../services/vip_charging_service.dart';
import '../services/tribe_service.dart';
import '../widgets/tribe_controls.dart';
import '../widgets/room_thumbnail.dart';
import '../widgets/room_details_sheet.dart';
import '../widgets/room_tribe_design.dart';
import '../widgets/room_title_card.dart';
import '../widgets/room_tribe_badge.dart';
import '../widgets/room_appearance.dart';
import '../services/room_appearance_service.dart';
import 'room_game_screen.dart';
import 'jackaroo_online_screen.dart';
import '../services/jackaroo_online_service.dart';
import 'safety_reports_screen.dart';
import 'room_appearance_screen.dart';
import 'public_profile_screen.dart';
import 'game_screen.dart';
import 'local_carrom_screen.dart';
import '../widgets/room_baloot.dart';
import 'last_chair_admin_screen.dart';
import 'last_chair_screen.dart';
import 'mic_subscription_screen.dart';
import 'tribe_screen.dart';

class RoomScreen extends StatefulWidget {
  const RoomScreen({
    this.onJoinTrackedRoom,
    this.voiceService,
    super.key,
    required this.roomName,
    this.initialSeatCount,
    this.roomId,
    this.onMinimize,
    this.onExit,
    this.onBrowse,
    this.onMessages,
    this.onCardChanged,
  });
  final String roomName;
  final int? initialSeatCount;
  final String? roomId;
  final VoidCallback? onMinimize;
  final VoidCallback? onExit;
  final Future<void> Function(String pageId, Widget page)? onBrowse;
  final VoidCallback? onMessages;
  final void Function(Map<String, dynamic>?)? onCardChanged;
  final Future<void> Function(String roomId)? onJoinTrackedRoom;
  final AgoraVoiceService? voiceService;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> with WidgetsBindingObserver {
  static const _copper = Color(0xFFE39A62);
  static const _cream = Color(0xFFFFE4BE);
  static const _copperPanel = Color(0xFF6E2916);
  static const _darkCopper = Color(0xFF39160E);
  static const _copperGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF944526), _copperPanel],
  );

  bool _voiceConnecting = false, _voiceJoined = false, _micMuted = false;
  bool _hasMicSeat = false;
  bool _publishingMic = false;
  bool _micBusy = false;
  bool _seatBusy = false;
  bool _noiseIsolation = false;
  RoomVoiceEcho _voiceEcho = RoomVoiceEcho.off;
  bool _changingVoiceEffects = false;
  late final _inboxUid = _currentUser?.uid;
  late final _inbox = _inboxUid == null ? null : DirectChatService().conversations(_inboxUid);
  bool _triedRoomNumber = false;
  String? get _publicRoomNumber {
    final value = _roomData?['publicRoomId'];
    return value is String && RoomService.isRoomNumber(value) ? value : null;
  }

  Future<void> _assignRoomNumber() async {
    try {
      await RoomService().ensureRoomNumber(_roomDocumentId);
    } catch (error) {
      debugPrint('Could not assign room number: $error');
    }
  }

  Future<void> _copyRoomNumber(String number) async {
    try {
      await Clipboard.setData(ClipboardData(text: number));
      if (mounted) _notifyRoom('تم نسخ معرّف الروم');
    } catch (_) {
      if (mounted) _notifyRoom('تعذر نسخ معرّف الروم');
    }
  }

  late final _roomGames = {
    for (final game in RoomGame.values) game: RoomGameService(_roomDocumentId, game),
  };
  late final _jackarooTables = {
    for (final game in [RoomGame.jackaroo, RoomGame.jackarooWild])
      game: JackarooOnlineService(_roomDocumentId, wild: game == RoomGame.jackarooWild).watchTable(),
  };
  late final _gameTables = {
    for (final entry in _roomGames.entries) entry.key: entry.value.watch(),
  };

  late final _lastChair = LastChairService(_roomDocumentId);
  late final _lastChairOwner = _currentUser?.getIdTokenResult();
  final _speaking = <int, Timer>{};
  final _speechLevels = <int, ValueNotifier<double>>{};
  final _truthPermit=ValueNotifier<String>('');
  final _micStyles = <String, Stream<({int design, int? rgb})?>>{};
  final _equippedWaves = <String, Stream<int?>>{};
  final _giftedMicWaves = <String, Stream<String?>>{};
  late final _subscriptionVisible = const MicStyleService().visibility();
  late final _appearanceVisible = const RoomAppearanceService().visibility();
  late final _appearanceSubscription = _inboxUid == null
      ? null
      : const RoomAppearanceService().watch(_inboxUid);
  final _rtcUids = <String, int>{};
  final _chatFrames = const ChatFrameCatalog();
  late final _chatFrameListings = _chatFrames.watchListings();
  final _chatFrameSelections = <String, Stream<({int id, String source})?>>{};
  final _chatProfiles = <String, Stream<Map<String, dynamic>?>>{};
  final _seatProfiles = <String, Stream<Map<String, dynamic>?>>{};
  final _lastSeatLevel = <String, int>{};

  Stream<Map<String, dynamic>?> _watchRoomProfile(String uid) =>
      const VipService().watchProfile(uid).map((profile) {
        if (profile == null) {
          _lastSeatLevel.remove(uid);
        } else {
          _lastSeatLevel[uid] = VipService.levelOf(profile);
        }
        return profile;
      });
  final _chatTribes = <String, Future<Tribe?>>{};
  bool _movingSeat = false;
  bool get _allowSeatMoves => _roomData?['allowSeatMoves'] == true;
  bool _voiceReconnecting = false;
  bool _resumingVoice = false;
  bool _restoreOpenMic = false;
  int _resumeGeneration = 0;
  Timer? _voiceRecoveryTimer;
  final _seenParticipants = <String, Timestamp>{};
  bool speakerEnabled = true;
  late final _voiceService = widget.voiceService ?? AgoraVoiceService();
  Future<void>? _voiceJoin;
  final messageController = TextEditingController();
  final _messageFocus = FocusNode();
  Stream<QuerySnapshot<Map<String, dynamic>>>? _roomMessages;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _royalVipEntries;
  final _seenRoyalVipEntries = <String>{};
  final _royalVipQueue = <({RoyalVipArrival arrival, int? svgaLevel})>[];
  Future<void> _royalVipResolution = Future<void>.value();
  int _pendingRoyalVipResolutions = 0;
  Timer? _royalVipQueueTimer;
  RoyalVipArrival? _royalVipArrival;
  ({String id, int level})? _svgaVipArrival;
  late final bool _hasSharedChat =
      Firebase.apps.isNotEmpty && widget.roomId != null && _currentUser != null;
  late final _vipPlans = _hasSharedChat
      ? const VipLevelPerks().watchAll()
      : null;
  late final _vipRoomVisuals = _hasSharedChat
      ? const VipRoomVisualService().watch()
      : null;
  late final _chatVipColors = _hasSharedChat ? const VipService().watchColors() : null;
  late final _vipChargingConfig = _hasSharedChat
      ? const VipChargingService().watchConfig()
      : null;
  late final _entry = _roomRef.collection('messages').doc();
  Future<void>? _presenceStart;
  final _localMessages = <String>[];
  String? _presenceName;
  String _originalPhoto = '';
  String? _mask;
  bool _isMystery(Map<String,dynamic>? p) => p?['displayName']==hiddenGuestName &&
      p?['photoUrl']=='' && p?['seatIndex'] is int;
  bool _maskedUid(String uid) => _seatAudioParticipants.any((p)=>p['uid']==uid && _isMystery(p));

  Future<void> _finishMystery() async {
    while(mounted && _mask!=null && (_micBusy || _seatBusy)){
      await Future<void>.delayed(const Duration(milliseconds:150));
    }
    if(mounted && _mask!=null && _roomData?['hiddenGameEnabled']!=true) await _leaveMySeat();
  }

  Future<void> _acceptMystery(int seat,String effect,Timestamp sent) async {
    if (_hasMicSeat || _seatBusy || _micRequestPending || _micBusy) return;
    final allowed=await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(
      title:const Text(hiddenGameTitle),
      content:Text('دعوة للمقعد ${seat+1} بصوت ${hiddenEffects[effect]}. سيظهر قناع بدل اسمك وصورتك على المقعد. سيُفتح المايك بعد الموافقة إذا كان متاحًا. قد يتعرف عليك الآخرون من نشاطك السابق أو صوتك.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(dialog,false),child:const Text('رفض')),
        FilledButton(onPressed:()=>Navigator.pop(dialog,true),child:const Text('أوافق وأشارك')),
      ]));
    if (!mounted || allowed!=true || _hasMicSeat || _micBusy) return;
    if (_roomData?['hiddenGameEnabled']!=true || sent!=_seenSeatInvitation ||
        DateTime.now().difference(sent.toDate()).inMinutes>=2) {
      _notifyRoom('انتهت صلاحية الدعوة.');
      return;
    }
    await _takeMicSeat(seat,mask:effect);
  }

  Future<void> _inviteMystery(int index) async {
    final effect=await showModalBottomSheet<String>(context:context,showDragHandle:true,
      builder:(sheet)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const ListTile(title:Text(hiddenGameTitle),subtitle:Text('اختر مؤثر صوت الضيف')),
        for(final item in hiddenEffects.entries)
          ListTile(leading:const Icon(Icons.graphic_eq),title:Text(item.value),
            onTap:()=>Navigator.pop(sheet,item.key)),
      ])));
    if(mounted && effect!=null) await _inviteToSeat(index,mask:effect);
  }

  bool _blockReveal() {
    if(_mask==null) return false;
    _notifyRoom('غادر المقعد المخفي أولاً حتى لا تظهر هويتك.');
    return true;
  }

  Future<void> _startSeatVoice() async {
    if (!_hasMicSeat || (_mask!=null && _roomData?['hiddenGameEnabled']!=true)) {
      throw StateError('المقعد غير متاح');
    }
    _voiceService.hiddenEffect = _mask;
    await _voiceService.startMicrophone(_roomDocumentId);
  }
  bool _sendingRoomMessage = false;
  bool _sendingReaction = false;
  late final _reactionFreePacks = _inboxUid == null ? null
      : const RoomReactionService().watchFreePacks();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _roomReactionSubscription;
  final _reactionsByMember = <String, ({String id, Timestamp stamp, RoomReaction sticker, String? partner, bool isTarget, Timer expiry})>{};
  DocumentReference<Map<String, dynamic>>? _presenceRef;
  Timer? _presenceHeartbeat;
  void Function()? _stopPresenceRecovery;
  bool _refreshingPresence = false;
  DateTime? _lastPresenceRefresh;
  DateTime? _lastTrackingRefresh;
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

  late final _moderation = RoomModerationService(_roomRef);
  StreamSubscription<AppStaffRole?>? _staffRoleSubscription;
  AppStaffRole? _staffRole;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _staffChatSubscription;
  Timestamp? _lastStaffWarning;
  DateTime? _chatBlockedUntil;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _moderationSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _ownModerationSubscription;
  Map<String, Map<String, dynamic>> _roomControlsByUid = {};
  bool _moderatorMuted = false;
  bool _balootOpen = false;
  void _openBaloot(){
    if(!_hasSharedChat||_kicked){
      _notifyRoom('ادخل غرفة بحسابك للعب مع أربعة أعضاء');
      return;
    }
    _messageFocus.unfocus();
    setState(()=>_balootOpen=true);
  }
  bool _kicked = false;
  int? _mySeatIndex;
  Set<int> get _mutedSeats => ((_roomData?['mutedSeats'] as List?) ?? const [])
      .whereType<int>().toSet();
  bool get _mySeatMuted => _hasMicSeat && _mutedSeats.contains(_mySeatIndex);
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _seatAudioSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _seatInvitationSubscription;
  List<Map<String, dynamic>> _seatAudioParticipants = const [];
  Timestamp? _seenSeatInvitation;

  RoomRole _role(String uid) => _moderation.roleFor(uid, _roomData, _roomControlsByUid[uid]);
  RoomRole get _myRole => _role(_currentUser?.uid ?? '');
  bool _canManageMember(String uid) => _myRole.index >= RoomRole.moderator.index &&
      _myRole.index > _role(uid).index;

  bool _staffCan(StaffPermission permission) =>
      _staffRole?.active == true && _roomData?['active'] == true &&
      _staffRole!.roomPermissions.contains(permission);

  bool _canDecideMic(String uid, {required bool accept}) =>
      _canModerateAction(uid, accept ? 'approveMic' : 'rejectMic');

  bool get _canEditRoom =>
      _hasSharedChat &&
      _currentUser != null &&
      _roomData?['hostId'] == _currentUser?.uid;

  bool get _canShareRoom =>
      _currentUser != null &&
      _roomData?['active'] == true &&
      (_roomData?['visibility'] == 'public' || _canEditRoom);

  bool get _canReviewMic =>
      _hasSharedChat &&
      _currentUser != null &&
      (_myRole.index >= RoomRole.moderator.index ||
          _staffCan(StaffPermission.approveMic) ||
          _staffCan(StaffPermission.rejectMic));

  bool _canLockSeat(bool lock) => _hasSharedChat && (_myRole == RoomRole.host ||
      _staffCan(lock ? StaffPermission.lockSeat : StaffPermission.unlockSeat));

  bool _canModerateAction(String uid, String action) {
    if (_canManageMember(uid)) return true;
    final staff = _staffRole;
    return staff != null && staff.active && _roomData?['active'] == true &&
        uid != staff.uid && uid != staff.ownerUid &&
        _role(uid).index < RoomRole.moderator.index &&
        staff.roomPermissions.any((permission) => permission.name == action);
  }

  late final _participantsStream = _watchParticipants();
  late final _roomGifts = _hasSharedChat ? RoomGiftService(_roomRef) : null;
  late final _giftStreamStart = DateTime.now().subtract(const Duration(seconds: 2));
  late final _liveRoomGifts = _roomGifts?.live(_giftStreamStart);
  bool _sendingGift = false;
  bool _giftSound = true;
  late final _giftPrices = const RoomGiftCatalog().prices();

  Stream<QuerySnapshot<Map<String, dynamic>>>? _watchParticipants() {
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
    WidgetsBinding.instance.addObserver(this);
    _voiceService.onAudioInterrupted = _scheduleAudioRecovery;
    final configuredLayout = _seatCounts.indexOf(widget.initialSeatCount ?? 12);
    if (configuredLayout >= 0) seatLayout = configuredLayout;
    // Load room permissions before enabling the microphone. A failed read
    // must never silently fall back to the open-microphone mode.
    if (Firebase.apps.isNotEmpty) {
      _roomSubscription = FirebaseFirestore.instance
          .collection('rooms').doc(_roomDocumentId)
          .snapshots(includeMetadataChanges: true).listen(
        (snapshot) {
          if (mounted && !_kicked && !snapshot.metadata.isFromCache &&
              !snapshot.metadata.hasPendingWrites && snapshot.data()?['active'] == false) {
            _kicked = true;
            _notifyRoom('تم إغلاق الروم.');
            _exitRoom();
            return;
          }
          if (mounted) {
            setState(() {
              _roomData = snapshot.data();
              final configuredSeats = _roomData?['seatCount'] as int? ?? 12;
              final configuredLayout = _seatCounts.indexOf(configuredSeats);
              if (configuredLayout >= 0) seatLayout = configuredLayout;
              _roomMetadataLoaded = true;
              _roomMetadataLoadFailed = false;
            });
            widget.onCardChanged?.call(_roomData);
          if (_mask!=null && _roomData?['hiddenGameEnabled']!=true) unawaited(_finishMystery());
            if (_mySeatMuted) unawaited(_stopModeratedMicrophone());
            unawaited(_syncModeratedAudio());
            if (snapshot.exists && !snapshot.metadata.isFromCache &&
                _currentUser != null && _publicRoomNumber == null && !_triedRoomNumber) {
              _triedRoomNumber = true;
              unawaited(_assignRoomNumber());
            }
          }
        },
        onError: (Object error) {
          if (mounted) {
            setState(() {
              _roomMetadataLoaded = true;
              _roomMetadataLoadFailed = true;
            });
            widget.onCardChanged?.call(null);
          }
        },
      );
      if (_currentUser case final User user when widget.roomId != null) {
        _staffRoleSubscription = const AppStaffService().watchRole(user.uid).listen(
          (role) {
            if (mounted) setState(() => _staffRole = role);
          },
          onError: (Object _) {
            if (mounted) setState(() => _staffRole = null);
          },
        );
        _staffChatSubscription = _roomRef.collection('staffChat').doc(user.uid)
            .snapshots().listen((snapshot) {
          if (!mounted || snapshot.metadata.hasPendingWrites) return;
          final data = snapshot.data();
          final timeout = data?['timeoutAt'];
          final minutes = data?['minutes'];
          _chatBlockedUntil = timeout is Timestamp && minutes is int
              ? timeout.toDate().add(Duration(minutes: minutes))
              : null;
          final warnedAt = data?['warnedAt'];
          if (warnedAt is Timestamp && warnedAt != _lastStaffWarning) {
            _lastStaffWarning = warnedAt;
            if (DateTime.now().difference(warnedAt.toDate()) < const Duration(minutes: 1)) {
              _notifyRoom('تنبيه من مشرف الروم. التزم بقواعد الدردشة.');
            }
          }
        }, onError: (Object _) {});
        _seatAudioSubscription = _participantsStream?.listen((snapshot) {
          if (!mounted) return;
          final current = <String>{};
          for (final doc in snapshot.docs) {
            current.add(doc.id);
            final seen = doc.data()['lastSeenAt'];
            if (seen is Timestamp) _seenParticipants[doc.id] = seen;
          }
          _seenParticipants.removeWhere((uid, _) => !current.contains(uid));
          final previousMutedSeats = _mutedSeatMembers();
          _seatAudioParticipants = [
            for (final doc in snapshot.docs) {...doc.data(), 'uid': doc.id},
          ];
          if (_hasMicSeat && _seatAudioParticipants.any((member) =>
              member['uid'] == user.uid && member['seatIndex'] == null)) {
            setState(() {
              _hasMicSeat = false;
              _restoreOpenMic = false;
              _mySeatIndex = null;
              _mask = null;
              _micMuted = true;
            });
            unawaited(_stopModeratedMicrophone());
          }
          if (!setEquals(previousMutedSeats, _mutedSeatMembers())) {
            unawaited(_syncModeratedAudio());
          }
        }, onError: (Object _) {});
        _seatInvitationSubscription = _roomRef.collection('seatInvitations')
            .doc(user.uid).snapshots().listen((snapshot) {
          if (!mounted || snapshot.metadata.hasPendingWrites) return;
          final data = snapshot.data();
          final seat = data?['seatIndex'];
          final sent = data?['createdAt'];
          if (seat is! int || sent is! Timestamp || sent == _seenSeatInvitation ||
              DateTime.now().difference(sent.toDate()) >= const Duration(minutes: 2)) {
            return;
          }
          _seenSeatInvitation = sent;
        final effect=data?['hiddenEffect'];
        if(effect!=null) {
          if(effect is! String || !hiddenEffects.containsKey(effect)) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:Text('$hiddenGameTitle • ${hiddenEffects[effect]}'),
            duration:const Duration(seconds:30),
            action:SnackBarAction(label:'عرض الدعوة',onPressed:(){
              if(mounted) unawaited(_acceptMystery(seat,effect,sent));
            })));
          return;
        }
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('دعاك مالك الروم إلى المقعد ${seat + 1}.'),
            duration: const Duration(seconds: 22),
            action: SnackBarAction(
              label: 'اجلس',
              onPressed: () {
                if (!mounted) return;
                if (_hasMicSeat) {
                  unawaited(_moveToSeat(seat));
                } else {
                  unawaited(_takeMicSeat(seat));
                }
              },
            ),
          ));
        }, onError: (Object _) {});
        _ownModerationSubscription = _moderation.controls.doc(user.uid).snapshots().listen((snapshot) {
          if (!mounted || _kicked || snapshot.metadata.hasPendingWrites) return;
          final controls = snapshot.data();
          if (controls?['kicked'] == true) {
            _kicked = true;
            _notifyRoom('تم إخراجك من الروم.');
            _exitRoom();
            return;
          }
          final muted = controls?['muted'] == true;
          if (_moderatorMuted == muted) return;
          setState(() => _moderatorMuted = muted);
          if (muted) {
            _notifyRoom('كتمك مشرف الروم.');
            unawaited(_stopModeratedMicrophone());
          }
        }, onError: (Object _) {});
        _moderationSubscription = _moderation.controls.snapshots().listen((snapshot) {
          if (!mounted) return;
          setState(() => _roomControlsByUid = {
            for (final doc in snapshot.docs) doc.id: doc.data(),
          });
          unawaited(_syncModeratedAudio());
        }, onError: (Object _) {});
      }
      unawaited(_joinRoomPresence().then((_) async {
        if (!mounted || _currentUser == null || _kicked) return;
        try {
          await _connectVoice();
        } catch (error) {
          debugPrint('Room audience connection failed: $error');
        }
      }));
    } else {
      _roomMetadataLoaded = true;
      _roomMetadataLoadFailed = true;
    }
  }

  void _scheduleAudioRecovery() {
    _voiceRecoveryTimer?.cancel();
    _voiceRecoveryTimer = Timer(const Duration(milliseconds: 550), () {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_resumeRoom());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_resumeRoom());
    } else {
      _resumeGeneration++;
    }
  }

  Future<void> _resumeRoom() async {
    if (!mounted || _currentUser == null || _kicked) return;
    unawaited(_refreshRoomPresence());
    if (_resumingVoice) return;
    _resumingVoice = true;
    final generation = _resumeGeneration;
    bool isCurrent() => mounted && !_kicked && generation == _resumeGeneration;
    _voiceService.preparePlayback();
    try {
      if (_voiceReconnecting) return;
      await _connectVoice();
      if (!isCurrent() || !_hasMicSeat || _moderatorMuted || _mySeatMuted ||
          _micBusy || _seatBusy) {
        return;
      }
      final restore = _restoreOpenMic;
      if (!restore && (!_publishingMic || _micMuted)) return;

      setState(() => _micBusy = true);
      try {
        if (restore) {
          await _startSeatVoice();
        } else {
          await _voiceService.recoverMicrophone();
        }
        if (!isCurrent() || !_hasMicSeat || _moderatorMuted || _mySeatMuted) {
          await _voiceService.stopMicrophone();
          if (mounted) setState(() => _publishingMic = false);
          return;
        }
        setState(() {
          _restoreOpenMic = false;
          _publishingMic = true;
          _micMuted = false;
        });
        try {
          if (_noiseIsolation) await _voiceService.setNoiseIsolation(true);
          if (_voiceEcho != RoomVoiceEcho.off) await _voiceService.setEcho(_voiceEcho);
        } catch (error) {
          debugPrint('Room voice effects could not be restored: $error');
          if (mounted) setState(() {
            _noiseIsolation = false;
            _voiceEcho = RoomVoiceEcho.off;
          });
        }
      } catch (error) {
        debugPrint('Room microphone recovery failed: $error');
        if (isCurrent()) {
          setState(() {
            _publishingMic = false;
            _micMuted = true;
            _restoreOpenMic = false;
          });
          _notifyRoom('توقّف المايك. اضغط على زر المايك لإعادة تشغيله.');
        }
      } finally {
        if (mounted) {
          setState(() => _micBusy = false);
          if ((_moderatorMuted || _mySeatMuted) && _publishingMic) {
            unawaited(_stopModeratedMicrophone());
          }
        }
      }
    } catch (error) {
      debugPrint('Room audio recovery failed: $error');
    } finally {
      _resumingVoice = false;
    }
  }

  Future<void> _joinRoomPresence() {
    if (_presenceName != null && (!_hasSharedChat || _roomMessages != null)) {
      return Future<void>.value();
    }
    return _presenceStart ??= _startRoomPresence().whenComplete(() {
      _presenceStart = null;
    });
  }

  Future<void> _startRoomPresence() async {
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
    displayName = (displayName == null || displayName.isEmpty)
        ? 'عضو' : String.fromCharCodes(displayName.runes.take(60));
    try {
      Timestamp? joinedAt;
      if (_hasSharedChat) {
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final previous = await transaction.get(ref);
          if (!mounted) return;
          if (previous.data()?['entryId'] == _entry.id) return;
          final now = FieldValue.serverTimestamp();
          transaction.set(ref, {
            'uid': user.uid,
            'displayName': displayName,
            'photoUrl': photoUrl ?? '',
            'joinedAt': now,
            'lastSeenAt': now,
            'entryId': _entry.id,
            if (previous.exists) ...{
              'seatIndex': FieldValue.delete(),
              'displaySeatIndex': FieldValue.delete(),
            },
          }, SetOptions(merge: true));
          transaction.set(_entry, {
            'senderId': user.uid,
            'senderName': displayName,
            'kind': 'entry',
            'createdAt': now,
          });
        });
        if (!mounted) return;
        final entry = await _entry.get(const GetOptions(source: Source.server));
        final savedTime = entry.data()?['createdAt'];
        if (savedTime is! Timestamp) throw StateError('تعذر تحديد وقت الدخول.');
        joinedAt = savedTime;
      } else {
        final existing = await ref.get();
        if (!mounted) return;
        final now = FieldValue.serverTimestamp();
        await ref.set({
          'uid': user.uid,
          'displayName': displayName,
          'photoUrl': photoUrl ?? '',
          'lastSeenAt': now,
          if (!existing.exists) 'joinedAt': now,
        }, SetOptions(merge: true));
      }
      if (!mounted) return;
      setState(() {
        _presenceName = displayName;
      _originalPhoto = photoUrl ?? '';
        if (joinedAt != null) {
          _roomMessages = _roomRef.collection('messages')
              .where('createdAt', isGreaterThanOrEqualTo: joinedAt)
              .orderBy('createdAt', descending: true).limit(50).snapshots();
        }
      });
      await _roomReactionSubscription?.cancel();
      if (!mounted) return;
      if (joinedAt != null) {
        await _royalVipEntries?.cancel();
        if (!mounted) return;
        _royalVipEntries = _roomRef.collection('messages')
            .where('createdAt', isGreaterThanOrEqualTo: joinedAt)
            .orderBy('createdAt', descending: true).limit(50).snapshots()
            .listen(_showRoyalVipArrivals, onError: (Object _) {});
        _roomReactionSubscription = _roomRef.collection('reactions')
            .where('createdAt', isGreaterThanOrEqualTo: joinedAt)
            .orderBy('createdAt', descending: true).limit(50).snapshots()
            .listen(_showLiveReactions, onError: (Object _) {});
      }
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
      _stopPresenceRecovery?.call();
      _lastPresenceRefresh = null;
      void refresh() => unawaited(_refreshRoomPresence());
      _stopPresenceRecovery = watchRoomPresenceRecovery(refresh);
      _presenceHeartbeat = Timer.periodic(roomPresenceHeartbeatInterval, (_) => refresh());
      refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تسجيل حضورك في الغرفة: $error')),
        );
      }
    }
  }
  Future<void> _refreshRoomPresence() async {
    final presence = _presenceRef;
    if (!mounted || _kicked || presence == null || _presenceName == null ||
        _refreshingPresence) return;
    final now = DateTime.now();
    final last = _lastPresenceRefresh;
    if (last != null && now.difference(last) >= Duration.zero &&
        now.difference(last) < const Duration(seconds: 2)) return;
    _lastPresenceRefresh = now;
    _refreshingPresence = true;
    try {
      await presence.update({'lastSeenAt': FieldValue.serverTimestamp()});
      final lastTracking = _lastTrackingRefresh;
      if (mounted && !_kicked && _trackingEnabled &&
          (lastTracking == null || now.difference(lastTracking) >= const Duration(seconds: 40))) {
        _lastTrackingRefresh = now;
        _publishTracking(presence.id, claim: false);
      }
    } catch (_) {
      // The next interval or reconnect event retries the presence update.
    } finally {
      _refreshingPresence = false;
    }
  }

  void _showRoyalVipArrivals(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted || _kicked || snapshot.metadata.isFromCache) return;
    // Inspect confirmed documents so a locally pending entry cannot trigger an effect.
    for (final document in snapshot.docs.reversed) {
      final data = document.data();
      final uid = data['senderId'];
      final name = data['senderName'];
      final created = data['createdAt'];
      if (document.metadata.hasPendingWrites || data['kind'] != 'entry' ||
          uid is! String || name is! String || name.trim().isEmpty || created is! Timestamp) {
        continue;
      }
      final age = DateTime.now().difference(created.toDate());
      if (age > const Duration(seconds: 12) || age < const Duration(seconds: -5) ||
          !_seenRoyalVipEntries.add(document.id)) {
        continue;
      }
      if (_seenRoyalVipEntries.length > 120) _seenRoyalVipEntries.remove(_seenRoyalVipEntries.first);
      // Resolve concurrently, but enqueue in the observed arrival order.
      if (_pendingRoyalVipResolutions + _royalVipQueue.length >= 30) continue;
      _pendingRoyalVipResolutions++;
      final pending = _resolveRoyalVipArrival(document.id, uid, name);
      _royalVipResolution = _royalVipResolution.then((_) async {
        try {
          final entry = await pending;
          if (!mounted || _kicked || entry == null) return;
          _royalVipQueue.add(entry);
          _playNextRoyalVipArrival();
        } finally {
          _pendingRoyalVipResolutions--;
        }
      });
    }
  }

  Future<({RoyalVipArrival arrival, int? svgaLevel})?> _resolveRoyalVipArrival(
    String id, String uid, String name,
  ) async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('publicProfiles').doc(uid)
          .get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 4));
      final profile = snapshot.data();
      final level = VipService.levelOf(profile);
      if (level == 0 || !mounted || _kicked) return null;
      final format = const VipEntranceClips().formatOf(level)
          .timeout(const Duration(seconds: 2), onTimeout: () => null)
          .catchError((Object _) => null);
      VipKitCollection? collection;
      if (VipKitCollection.forLevel(level) != null) {
        final settings = await FirebaseFirestore.instance.collection('vipLevelPerks').doc('$level')
            .get().timeout(const Duration(seconds: 3));
        final plan = VipPerkPlan.fromData(settings.data());
        collection = VipKitCollection.forLevel(
          plan.active ? plan.style(VipPerk.entranceEffect) : level,
        );
      }
      final clipFormat = await format;
      final customSvga = clipFormat == VipEntranceFormat.svga;
      if (!mounted || _kicked || (collection == null && clipFormat == null)) return null;
      final photo = profile?['photoUrl'];
      return (
        arrival: RoyalVipArrival(
          id: id, memberName: name, collection: collection ?? VipKitCollection.gold,
          photoUrl: photo is String ? photo : '', allowRemote: !customSvga,
          clipLevel: level,
        ),
        svgaLevel: customSvga ? level : null,
      );
    } catch (_) {
      // Only a confirmed profile can trigger an official entry effect.
      return null;
    }
  }

  void _playNextRoyalVipArrival() {
    if (!mounted || _kicked || _royalVipArrival != null ||
        _royalVipQueueTimer?.isActive == true || _royalVipQueue.isEmpty) return;
    final entry = _royalVipQueue.removeAt(0);
    setState(() {
      _royalVipArrival = entry.arrival;
      _svgaVipArrival = entry.svgaLevel == null
          ? null : (id: entry.arrival.id, level: entry.svgaLevel!);
    });
    // Fail-safe for a failed decoder, suspended animation or stalled browser.
    _royalVipQueueTimer = Timer(
      Duration(seconds: entry.svgaLevel == null ? 20 : 60),
      () => _finishRoyalVipArrival(entry.arrival.id),
    );
  }

  void _finishRoyalVipArrival(String id) {
    if (!mounted || _kicked || _royalVipArrival?.id != id) return;
    _royalVipQueueTimer?.cancel();
    setState(() {
      _royalVipArrival = null;
      _svgaVipArrival = null;
    });
    _royalVipQueueTimer = Timer(const Duration(milliseconds: 300), () {
      _royalVipQueueTimer = null;
      _playNextRoyalVipArrival();
    });
  }

  static const aqua = Color(0xFF31E4D4);
  static const green = Color(0xFF27D34D);

  @override
  void dispose() {
    _truthPermit.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _voiceRecoveryTimer?.cancel();
    _roomReactionSubscription?.cancel();
    _royalVipEntries?.cancel();
    _royalVipQueueTimer?.cancel();
    _royalVipQueue.clear();
    for (final reaction in _reactionsByMember.values) {
      reaction.expiry.cancel();
    }
    _voiceService.onAudioInterrupted = null;
    _presenceHeartbeat?.cancel();
    _stopPresenceRecovery?.call();
    _clearSpeech();
    for (final level in _speechLevels.values) {
      level.dispose();
    }
    _trackingSettings?.cancel();
    final trackingSession = _trackingSession;
    final trackingUid = _presenceRef?.id;
    if (trackingSession != null && trackingUid != null) {
      unawaited(_trackingWrite.then((_) =>
          RoomTrackingService().clear(trackingUid, trackingSession)).catchError((Object _) {}));
    }
    _roomSubscription?.cancel();
    _ownModerationSubscription?.cancel();
    _staffRoleSubscription?.cancel();
    _staffChatSubscription?.cancel();
    _moderationSubscription?.cancel();
    _myMicRequestSubscription?.cancel();
    _seatAudioSubscription?.cancel();
    _seatInvitationSubscription?.cancel();
    final presence = _presenceRef;
    if (presence != null) {
      unawaited((_hasSharedChat
          ? FirebaseFirestore.instance.runTransaction<void>((transaction) async {
              final state = await transaction.get(presence);
              if (state.data()?['entryId'] != _entry.id) return;
              transaction.delete(presence);
              transaction.delete(_roomRef.collection('micGrants').doc(presence.id));
            })
          : presence.delete()).catchError((_) {}));
    }
    final user = _currentUser;
    if (!_hasSharedChat && Firebase.apps.isNotEmpty && user != null) {
      unawaited(_roomRef.collection('micGrants').doc(user.uid)
          .delete().catchError((_) {}));
    }
    unawaited(_leaveVoice());
    messageController.dispose();
    _messageFocus.dispose();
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

  Future<void> _stopModeratedMicrophone() async {
    if (_micBusy || !_publishingMic) return;
    setState(() => _micBusy = true);
    try {
      await _voiceService.stopMicrophone();
    } catch (error) {
      debugPrint('Room microphone stop failed: $error');
      await _leaveVoice();
      if (mounted) {
        setState(() => _voiceJoined = false);
        try {
          await _connectVoice();
        } catch (error) {
          debugPrint('Room audience reconnection failed: $error');
        }
      }
    } finally {
      if (mounted) setState(() {
        _micBusy = false;
        _publishingMic = false;
        _micMuted = true;
      });
    }
  }

  Set<int> _mutedSeatMembers() => {
    for (final member in _seatAudioParticipants)
      if (member['uid'] is String &&
          _mutedSeats.contains(member['displaySeatIndex'] ?? member['seatIndex']))
        AgoraVoiceService.rtcUidFor(member['uid'] as String),
  };

  Future<void> _syncModeratedAudio() async {
    try {
      await _voiceService.setModeratedSpeakers({
        for (final entry in _roomControlsByUid.entries)
          if (entry.value['muted'] == true || entry.value['kicked'] == true)
            AgoraVoiceService.rtcUidFor(entry.key),
        ..._mutedSeatMembers(),
      });
    } catch (error) {
      debugPrint('Room moderation audio update failed: $error');
    }
  }

  void _notifyRoom(String message, {bool floating = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      behavior: floating ? SnackBarBehavior.floating : null,
    ));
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

  Future<int> _resolveSeatIndex({int? preferred}) async {
    final user = _currentUser;
    if (user == null) throw StateError('سجّل الدخول أولاً.');
    final configuredCapacity = (_roomData?['seatCount'] as int?) ?? _seatCounts[seatLayout];
    final capacity = math.min(configuredCapacity, _seatCounts[seatLayout]);
    final snapshot = await _roomRef.collection('participants').get();
    final now = DateTime.now();
    final occupied = ((_roomData?['lockedSeats'] as List?) ?? const []).whereType<int>().toSet();
    for (final doc in snapshot.docs) {
      if (doc.id == user.uid) continue;
      final data = doc.data();
      final lastSeen = data['lastSeenAt'];
      final seat = data['displaySeatIndex'] ?? data['seatIndex'];
      if (lastSeen is Timestamp && now.difference(lastSeen.toDate()).inSeconds < 100 && seat is int) {
        occupied.add(seat);
      }
    }
    final desired = preferred;
    if (desired != null) {
      if (desired >= capacity || occupied.contains(desired)) {
        throw StateError('المقعد ${desired + 1} لم يعد متاحاً.');
      }
      return desired;
    }
    for (var seat = 0; seat < capacity; seat++) {
      if (!occupied.contains(seat)) return seat;
    }
    throw StateError('اكتملت مقاعد الغرفة.');
  }

  Future<void> _assignMySeat(int seatIndex, {String? mask}) async {
    final user = _currentUser;
    if (user == null) throw StateError('انتهت جلسة تسجيل الدخول.');
    if (_presenceName == null) await _joinRoomPresence();
    if (!mounted) return;
    final presence = _roomRef.collection('participants').doc(user.uid);
    if (_allowSeatMoves) {
      await _claimSeatPosition(presence, seatIndex, authorizeSeat: true, mask: mask);
    } else {
      await presence.update({
        'seatIndex': seatIndex,
        'displayName': mask==null ? _presenceName! : hiddenGuestName,
        'photoUrl': mask==null ? _originalPhoto : '',
        'lastSeenAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> _claimSeatPosition(
    DocumentReference<Map<String, dynamic>> presence, int index, {bool authorizeSeat = false, String? mask}
  ) async {
    final seat = await _resolveSeatIndex(preferred: index);
    final claim = _roomRef.collection('seatClaims').doc(seat.toString());
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final member = (await transaction.get(presence)).data();
      final holderUid = (await transaction.get(claim)).data()?['uid'];
      if (member == null || (!authorizeSeat && member['seatIndex'] is! int)) {
        throw StateError('اصعد للمايك أولاً.');
      }
      if (holderUid is String && holderUid != presence.id) {
        final holderRef = _roomRef.collection('participants').doc(holderUid);
        final holder = (await transaction.get(holderRef)).data();
        final seen = holder?['lastSeenAt'];
        if (holder?['displaySeatIndex'] == seat && seen is Timestamp &&
            DateTime.now().difference(seen.toDate()).inSeconds < 100) {
          throw StateError('المقعد مشغول.');
        }
      }
      if (!mounted) throw StateError('غادرت الغرفة.');
      transaction.set(claim, {'uid': presence.id});
      transaction.update(presence, {
        if (authorizeSeat) 'seatIndex': seat,
        if(authorizeSeat) ...{
        'displayName': mask==null ? _presenceName! : hiddenGuestName,
        'photoUrl': mask==null ? _originalPhoto : '',
        },
        // The original seat authorizes Agora. Moving only changes the displayed position.
        'displaySeatIndex': seat,
        'lastSeenAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> _moveToSeat(int seat) async {
    if(_mask!=null) return;
    final presence = _presenceRef;
    if (_movingSeat || !_allowSeatMoves || !_hasMicSeat || presence == null) return;
    _movingSeat = true;
    try {
      await _claimSeatPosition(presence, seat);
      if (mounted) {
        setState(() => _mySeatIndex = seat);
        if (_mySeatMuted) unawaited(_stopModeratedMicrophone());
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الانتقال. اختر مقعداً فارغاً ومفتوحاً.')),
      );
    } finally {
      _movingSeat = false;
    }
  }

  Future<void> _takeMicSeat(int seat, {String? mask}) async {
    if (_moderatorMuted || _kicked) {
      _notifyRoom('المايك غير متاح لك حالياً.');
      return;
    }
    if (_seatBusy || _micRequestPending) return;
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
    _voiceService.preparePlayback();
    setState(() => _seatBusy = true);
    try {
      final seatIndex = await _resolveSeatIndex(preferred: seat);
      if (!mounted) return;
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
          'displayName': mask==null ? displayName : hiddenGuestName,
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
            if (!_micRequestPending) return;
            setState(() {
              _micRequestPending = false;
              _seatBusy = true;
            });
            await _myMicRequestSubscription?.cancel();
            try {
              await _occupyMicSeat(seatIndex,mask:mask);
            } catch (error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('تمت الموافقة لكن تعذر حجز المقعد: $error')),
                );
              }
            } finally {
              if (mounted) setState(() => _seatBusy = false);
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
      await _occupyMicSeat(seatIndex,mask:mask);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر الانضمام إلى المقعد: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _seatBusy = false);
    }
  }

  Future<void> _occupyMicSeat(int seat, {String? mask}) async {
    if (mask!=null && (_roomData?['hiddenGameEnabled']!=true || !hiddenEffects.containsKey(mask))) {
      throw StateError('اللعبة غير مفعلة');
    }
    await _assignMySeat(seat,mask:mask);
    if (!mounted) return;
    setState(() {
      _hasMicSeat = true;
      _mask=mask;
      _mySeatIndex = seat;
    });
    if(mask!=null && _roomData?['hiddenGameEnabled']!=true){
      unawaited(_finishMystery());
      return;
    }
    if (_mySeatMuted) {
      _notifyRoom('جلست على مقعد مكتوم.');
    } else {
      await _toggleMicrophone();
    }
  }

  Future<void> _decideMicRequest(
    QueryDocumentSnapshot<Map<String, dynamic>> request, {
    required bool accept,
  }) async {
    final data = request.data();
    final uid = data['uid'] as String?;
    final seatIndex = data['seatIndex'] as int?;
    if (uid == null || uid.isEmpty || seatIndex == null ||
        !_canDecideMic(uid, accept: accept)) return;
    try {
      if (accept) await _resolveSeatIndex(preferred: seatIndex);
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
          'requestId': request.id,
        });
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
                    final requests = snapshot.data!.docs.where((request) {
                      final uid = request.data()['uid'];
                      return uid is String && (_canDecideMic(uid, accept: true) || _canDecideMic(uid, accept: false)) &&
                          _roomControlsByUid[uid]?['muted'] != true &&
                          _roomControlsByUid[uid]?['kicked'] != true;
                    }).toList();
                    if (requests.isEmpty) {
                      return const Center(child: Text('لا توجد طلبات معلّقة', style: TextStyle(color: Colors.white70)));
                    }
                    return ListView(
                      children: requests.map((request) {
                        final data = request.data();
                        final name = data['displayName'] as String? ?? 'عضو';
                        final seat = (data['seatIndex'] as int? ?? 0) + 1;
                        final uid = data['uid'] as String;
                        return ListTile(
                          title: Text(name, style: const TextStyle(color: Colors.white)),
                          subtitle: Text('طلب المقعد $seat', style: const TextStyle(color: Colors.white70)),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              if (_canDecideMic(uid, accept: true)) IconButton(
                                tooltip: 'قبول',
                                icon: const Icon(Icons.check_circle, color: Colors.greenAccent),
                                onPressed: () => _decideMicRequest(request, accept: true),
                              ),
                              if (_canDecideMic(uid, accept: false)) IconButton(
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

  void _onSpeechDetected(int uid, double level) {
    if (!mounted || !_voiceJoined) return;
    final owner = _currentUser?.uid;
    if (_micMuted && owner != null &&
        uid == _rtcUids.putIfAbsent(owner, () => AgoraVoiceService.rtcUidFor(owner))) return;
    final normalizedLevel = level.clamp(0.0, 1.0).toDouble();
    _speechLevels.putIfAbsent(uid, () => ValueNotifier(normalizedLevel)).value = normalizedLevel;
    final previous = _speaking[uid];
    previous?.cancel();
    _speaking[uid] = Timer(const Duration(milliseconds: 750), () {
      if (mounted) setState(() => _speaking.remove(uid));
    });
    if (previous == null) setState(() {});
  }

  void _clearSpeech() {
    for (final timer in _speaking.values) {
      timer.cancel();
    }
    _speaking.clear();
  }

  Future<void> _toggleMicrophone() async {
    if (_micBusy || _moderatorMuted || _mySeatMuted || _kicked || !_hasMicSeat || !mounted) return;
    _voiceService.preparePlayback();
    setState(() => _micBusy = true);
    try {
      if (_publishingMic && _voiceService.isJoined) {
        final muted = !_micMuted;
        await _voiceService.setMicrophoneMuted(muted);
        if (mounted) setState(() {
          _micMuted = muted;
          if (muted) _restoreOpenMic = false;
        });
      } else {
        try {
          await _voiceJoin;
        } catch (_) {
          // The speaker can still connect after a failed listener connection.
        }
        if (!mounted || _moderatorMuted || _mySeatMuted || _kicked) return;
        await _connectVoice(seated: true);
        if (!mounted || _moderatorMuted || _mySeatMuted || _kicked) return;
        await _startSeatVoice();
        if (!mounted || _moderatorMuted || _mySeatMuted || _kicked) {
          await _voiceService.stopMicrophone();
          return;
        }
        setState(() {
          _publishingMic = true;
          _micMuted = false;
          _noiseIsolation = false;
          _voiceEcho = RoomVoiceEcho.off;
        });
      }
    } catch (error) {
      if (mounted) _notifyRoom('تعذر تشغيل المايك: $error');
    } finally {
      if (mounted) {
        setState(() => _micBusy = false);
        if ((_moderatorMuted || _mySeatMuted) && _publishingMic) unawaited(_stopModeratedMicrophone());
      }
    }
  }

  Future<void> _connectVoice({bool seated = false}) {
    if (!mounted || _kicked || _voiceService.isJoined) return Future.value();
    return _voiceJoin ??= _joinVoice(seated: seated).whenComplete(() {
      _voiceJoin = null;
    });
  }

  Future<void> _joinVoice({required bool seated}) async {
    setState(() => _voiceConnecting = true);
    try {
      await _voiceService.join(
        channelName: _roomDocumentId,
        roomAudioMuted: !speakerEnabled,
        seated: seated,
        onLocalJoin: () {
          if (mounted) setState(() => _voiceJoined = true);
        },
        onRemoteUserJoined: (_) {},
        onRemoteUserLeft: (_) {},
        onSpeechDetected: _onSpeechDetected,
        onConnectionStateChanged: (state) {
          if (!mounted) return;
          final wasReconnecting = _voiceReconnecting;
          final disconnected = state == ConnectionStateType.connectionStateFailed ||
              state == ConnectionStateType.connectionStateDisconnected;
          setState(() {
            _voiceReconnecting = state == ConnectionStateType.connectionStateReconnecting;
            if (disconnected) {
              _restoreOpenMic = _restoreOpenMic || (_publishingMic && !_micMuted);
              _voiceJoined = false;
              _publishingMic = false;
              _clearSpeech();
            } else if (state == ConnectionStateType.connectionStateConnected) {
              _voiceJoined = true;
            }
          });
          if (disconnected || (state == ConnectionStateType.connectionStateConnected &&
              (wasReconnecting || _restoreOpenMic))) {
            _scheduleAudioRecovery();
          }
        },
      );
      if (!mounted) return;
      await _voiceService.setRoomAudioMuted(!speakerEnabled);
      await _syncModeratedAudio();
    } finally {
      if (mounted) setState(() => _voiceConnecting = false);
    }
  }

  Future<void> sendMessage({String? quickText}) async {
    if(_blockReveal()) return;
    final user = _currentUser;
    final name = _presenceName;
    final value = quickText ?? messageController.text.trim();
    if (value.isEmpty || value.length > 500 || _sendingRoomMessage) return;
    if (_chatBlockedUntil?.isAfter(DateTime.now()) == true) {
      _notifyRoom('الكتابة موقوفة مؤقتًا في هذا الروم.');
      return;
    }
    if (!_hasSharedChat) {
      setState(() => _localMessages.add(value));
      if (quickText == null) messageController.clear();
      FocusScope.of(context).unfocus();
      return;
    }
    if (user == null || name == null || _roomMessages == null) return;
    setState(() => _sendingRoomMessage = true);
    try {
      await _roomRef.collection('messages').add({
        'senderId': user.uid,
        'senderName': name,
        'text': value,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      if (quickText == null && messageController.text.trim() == value) messageController.clear();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال الرسالة إلى الروم.')),
      );
    } finally {
      if (mounted) setState(() => _sendingRoomMessage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _inboxUid == null ? null : _appearanceVisible,
      builder: (context, visibility) => StreamBuilder<RoomAppearanceSubscription>(
        stream: visibility.data == true && !visibility.hasError
            ? _appearanceSubscription : null,
        builder: (context, snapshot) {
          final subscription = snapshot.data;
          final design = visibility.data == true && !visibility.hasError &&
                  !snapshot.hasError && subscription?.active == true
              ? subscription!.design : officialRoomAppearance;
          return StreamBuilder<Map<int, Map<String, dynamic>>>(
            stream: _vipRoomVisuals,
            builder: (context, visuals) => StreamBuilder<Map<int, VipPerkPlan>>(
              stream: _vipPlans,
              builder: (context, plans) => _buildRoom(
                design,
                VipRoomVisuals.withPlans(visuals.data ?? const {}, plans.data ?? const {}),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRoom(int design, Map<int, Map<String, dynamic>> visuals) {
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final liveGifts = _kicked ? null : _liveRoomGifts;
    final appearance = RoomAppearance.designs[design - 1];
    final themed = RoqksaPalette.of(context);
    final roomSurface = design == officialRoomAppearance
        ? themed.background : appearance.surface;
    return Scaffold(
      backgroundColor: roomSurface,
      body: Stack(fit: StackFit.expand, children: [
        if (design != officialRoomAppearance)
          _RoomBackdrop(design: design, surface: roomSurface),
        SafeArea(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _participantsStream,
            builder: (context, participants) => LayoutBuilder(
              builder: (context, viewport) {
                final phone = viewport.maxWidth < 600;
                final circular = seatLayout == 2;
                final seatFraction = phone
                    ? (circular ? .40 : .47)
                    : (circular
                        ? (viewport.maxHeight < 500 ? .40 : .54)
                        : (viewport.maxHeight < 500 ? .45 : .58));
                final seatHeight = math.min(
                  phone ? 405.0 : (circular ? 430.0 : 475.0),
                  viewport.maxHeight * seatFraction,
                );
                final chat = Stack(fit: StackFit.expand, children: [
                  _chatArea(visuals),
                  if (_roomGifts != null && !_kicked && !typing &&
                      viewport.maxHeight >= 330 && !participants.hasError)
                    Positioned(
                      left: 16,
                      bottom: 36,
                      child: _floatingGiftMember(participants.data),
                    ),
                  if (liveGifts != null)
                    LiveRoomGift(
                      events: liveGifts,
                      tribal: true,
                      sound: _giftSound,
                      typing: typing,
                    ),
                ]);
                final grid16 = !typing && viewport.maxHeight >= 330 &&
                    seatLayout == _sixteenSeatLayout &&
                    (_roomData?['seatCount'] as int? ?? widget.initialSeatCount ?? 16) >= 16;
                return Column(children: [
                  if (viewport.maxHeight >= 175)
                  if(_hasSharedChat && _roomData?['truthSession'] is String &&
                      (_roomData!['truthSession'] as String).isNotEmpty)
                    TruthBanner(
                      key:ValueKey('truth-${_roomData!['truthSession']}-${_roomData!['truthUntil']}'),
                      room:_roomDocumentId,session:_roomData!['truthSession'] as String,
                      actor:_roomData?['truthActor'] as String? ?? '',
                      end:_roomData?['truthUntil'] as int? ?? 0,
                      host:_myRole==RoomRole.host,
                      mine:_currentUser?.uid==_roomData?['truthActor'],
                      ready:_hasMicSeat && _publishingMic && !_micMuted && !_moderatorMuted &&
                          !_mySeatMuted && _mask==null && !_kicked,
                      permit:_truthPermit,
                    ),
                    ColoredBox(color: themed.chrome, child: _roomHeader(compact: phone)),
                  if (_hasSharedChat && _roomData?['improvSession'] is String &&
                      (_roomData!['improvSession'] as String).isNotEmpty)
                    ImprovStrip(
                      key: ValueKey(_roomData!['improvSession']),
                      room:_roomDocumentId,
                      session:_roomData!['improvSession'] as String,
                      story:_roomData?['improvScenario'] as String? ?? '',
                      end:_roomData?['improvEnd'] as int? ?? 0,
                      host:_myRole==RoomRole.host,
                      speaking:_hasMicSeat && _publishingMic && !_micMuted &&
                          !_mySeatMuted && !_moderatorMuted && _mask==null && !_kicked,
                      voice:_voiceService,
                    ),
                  Expanded(
                    child: Stack(fit: StackFit.expand, children: [
                      Column(children: [
                        if (!typing && viewport.maxHeight >= 330 && _roomData?['visibility'] == 'public')
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            child: Text('قد تراجع الإدارة الصوت والدردشة في الرومات العامة.',
                              textDirection: TextDirection.rtl,
                              style: TextStyle(color: Colors.white, fontSize: 11,
                                shadows: [Shadow(color: Colors.black, blurRadius: 8)])),
                          ),
                        if (_balootOpen && !_kicked && _hasSharedChat) ...[
                          if(viewport.maxHeight>=270)
                            _balootMics(participants.data,visuals),
                          Expanded(flex:typing?2:4,child:RoomBaloot(_roomDocumentId,
                            ()=>setState(()=>_balootOpen=false),key:ValueKey(_roomDocumentId))),
                          Expanded(child:chat),
                        ] else if (grid16)
                          Expanded(
                            child: _sixteenSeatBody(
                              participants,
                              visuals: visuals,
                              chat: chat,
                              chatLimit: MediaQuery.sizeOf(context).height * .38,
                            ),
                          )
                        else ...[
                          if (!typing && viewport.maxHeight >= 220)
                            SizedBox(
                              height: seatHeight,
                              child: _seatsArea(participants, compact: phone, visuals: visuals),
                            )
                          else if (typing && viewport.maxHeight >= 225)
                            _typingSeats(participants.data, visuals),
                          Expanded(child: chat),
                        ],
                      ]),
                    ]),
                  ),
                  ColoredBox(color: themed.chrome, child: _roomControls()),
                ]);
              },
            ),
          ),
        ),
        if (_hasSharedChat && !_kicked && !typing && !_balootOpen)
          Positioned(
            left: 8,
            top: MediaQuery.paddingOf(context).top + 76,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 150, maxWidth: 176),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BalootInvite(_roomDocumentId,_openBaloot),
                    for (final entry in _jackarooTables.entries)
                      StreamBuilder<JackarooData?>(
                        stream: entry.value,
                        builder: (context, snapshot) {
                          final table = snapshot.data;
                          if (table == null || !['lobby', 'playing'].contains(table['status']) ||
                              DateTime.now().millisecondsSinceEpoch - (table['updated'] as int) >
                                  const Duration(minutes: 15).inMilliseconds) {
                            return const SizedBox.shrink();
                          }
                          final count = (table['players'] as List).whereType<String>().length;
                          if (count == 0) return const SizedBox.shrink();
                          return ActionChip(
                            backgroundColor: const Color(0xEF57132D),
                            label: Text('${entry.key == RoomGame.jackarooWild ? 'الأعاصير' : 'جاكارو'} · $count/4',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _cream)),
                            avatar: const Icon(Icons.style_rounded, color: _cream, size: 17),
                            onPressed: () => unawaited(_openRoomGame(entry.key)),
                          );
                        },
                      ),
                    for (final game in RoomGame.values.where((game) => !_jackarooTables.containsKey(game)))
                      StreamBuilder<DocumentSnapshot<RoomGameData>>(
                        stream: _gameTables[game],
                        builder: (context, snapshot) {
                          final table = snapshot.data?.data();
                          if (table == null || !RoomGameService.available(table)) {
                            return const SizedBox.shrink();
                          }
                          final count = RoomGameService.players(table).length;
                          final target = RoomGameService.target(table);
                          return ActionChip(
                            backgroundColor: const Color(0xEF57132D),
                            side: const BorderSide(color: Color(0xFFA9476A)),
                            label: Text('${game.title} · $count/$target',
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: _cream)),
                            avatar: const Icon(Icons.visibility_outlined, color: _cream, size: 17),
                            tooltip: 'مشاهدة ${game.title}',
                            onPressed: () => unawaited(_openRoomGame(game, watchOnly: true)),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (liveGifts != null)
          Positioned.fill(
            child: LiveRoomGift(
              events: liveGifts,
              sound: _giftSound,
              typing: typing,
            ),
          ),
        if (_svgaVipArrival case final entry? when _hasSharedChat && !_kicked)
          Positioned.fill(
            child: IgnorePointer(
              child: VipSvgaEntrance(
                key: ValueKey(entry.id),
                load: () => const VipEntranceClips().playback(
                  entry.level, format: VipEntranceFormat.svga,
                ),
                onUnavailable: () => _finishRoyalVipArrival(entry.id),
                onCompleted: () => _finishRoyalVipArrival(entry.id),
              ),
            ),
          ),
        if (_royalVipArrival case final entry? when _hasSharedChat && !_kicked)
          Positioned.fill(
            child: RoyalVipRoomEntry(
              key: ValueKey('banner-${entry.id}'),
              arrival: entry,
              sound: _giftSound,
              onFinished: _svgaVipArrival == null
                  ? () => _finishRoyalVipArrival(entry.id) : null,
            ),
          ),
      ]),
    );
  }

  Widget _roomHeader({required bool compact}) {
    final room = _roomData ?? <String, dynamic>{};
    final host = room['hostId'];
    final name = (room['title'] as String?) ?? widget.roomName;
    final photo = room['photoBytes'];
    final photoUrl = room['photoUrl'] as String?;
    final level = room['level'];
    final canEdit = host is String && host == _currentUser?.uid;
    final hasPhoto = photo is Blob || (photoUrl != null && photoUrl.isNotEmpty);

    final number = _publicRoomNumber;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PopupMenuButton<bool>(
              tooltip: 'مغادرة الغرفة',
              icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
              onSelected: (leave) {
                if (leave) {
                  _exitRoom();
                } else {
                  widget.onMinimize?.call();
                }
              },
              itemBuilder: (_) => [
                if (widget.onMinimize != null)
                  const PopupMenuItem(value: false, child: Text('تصغير ومواصلة الاستماع')),
                const PopupMenuItem(value: true, child: Text('مغادرة الغرفة')),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RoomTitleCard(
                      key: const ValueKey('room-title-card'),
                      compact: compact,
                      name: name,
                      number: number,
                      photoBytes: photo is Blob ? photo.bytes : null,
                      photoUrl: photoUrl,
                      photoFraming: hasPhoto
                          ? RoomPhotoFraming.fromRoom(room, fallback: RoomPhotoFraming.featured)
                          : null,
                      onEdit: _showRoomDetails,
                      onEditPhoto: canEdit && hasPhoto
                          ? () => openRoomPhotoEditor(
                              context,
                              room: _roomRef,
                              data: room,
                              title: name,
                            )
                          : null,
                      onCopy: number == null ? null : () => _copyRoomNumber(number),
                    ),
                    if (compact) const SizedBox(height: 3),
                    Row(children: [
                      if (host is String && host.isNotEmpty)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: RoomTribeBadge(
                              uid: host,
                              onOpenTribe: widget.onBrowse == null ? null :
                                (id) => widget.onBrowse!('TribeScreen', TribeScreen(id: id, onJoinRoom: widget.onJoinTrackedRoom)),
                            ),
                          ),
                        ),
                      if (host is String && host.isNotEmpty)
                        const Padding(
                          padding: EdgeInsetsDirectional.only(end: 6),
                          child: SizedBox(height: 15, child: VerticalDivider(width: 1, color: _cream)),
                        ),
                      _roomLevelBadge(level is int && level > 0 ? level : 1, compact: compact),
                    ]),
                  ],
                ),
              ),
            ),
            if (_canShareRoom)
              _roomButton(Icons.ios_share_rounded, 'مشاركة الروم', _inviteToRoom)
            else
              const SizedBox(width: 38),
          ],
        ),
      ),
    );
  }

  Widget _roomLevelBadge(int level, {required bool compact}) => Tooltip(
    message: 'مستوى الروم',
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: 7, vertical: compact ? 2 : 4),
      decoration: BoxDecoration(
        gradient: _copperGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _copper),
      ),
      child: Text(
        'المستوى $level',
        textDirection: TextDirection.rtl,
        style: TextStyle(color: Colors.white, fontSize: compact ? 10 : 12, fontWeight: FontWeight.w800),
      ),
    ),
  );

  Widget _roomButton(IconData icon, String label, VoidCallback? onPressed, {Color color = Colors.white}) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        style: IconButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(38, 44),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: color,
        ),
      );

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
  static const _sixteenSeatLayout = 4;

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
    if (layout == 0 || layout == 1 || layout == 5 || layout == 3 || layout == 7) {
      final remaining = count - 2;
      final columns = layout == 3 ? 6 : 4;
      final rows = (remaining / columns).ceil();
      return [
        const Offset(.36, .12), const Offset(.64, .12),
        ...List.generate(remaining, (i) {
          final row = i ~/ columns;
          final rowSize = math.min(columns, remaining - row * columns);
          return Offset(
            ((i % columns) + .5) / rowSize,
            .29 + (row + .5) / rows * .69,
          );
        }),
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

  Widget _seatLayoutControl() => Tooltip(
    message: 'تخطيط المقاعد',
    child: InkWell(
      onTap: _showSeatLayouts,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0x66201B2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x55ADC1DB)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.event_seat, color: aqua, size: 17),
            const SizedBox(width: 6),
            Text(
              _seatLayoutNames[seatLayout],
              style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 17),
          ],
        ),
      ),
    ),
  );

  Widget _sixteenSeatBody(
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot, {
    required Map<int, Map<String, dynamic>> visuals,
    required Widget chat,
    required double chatLimit,
  }) {
    final members = _activeRoomMembers(snapshot.data);
    final seatMembers = List<Map<String, dynamic>?>.filled(16, null);
    for (final member in members) {
      final seat = member['displaySeatIndex'] ?? member['seatIndex'];
      if (seat is int && seat >= 0 && seat < 16) seatMembers[seat] ??= member;
    }
    final seatColumns = <String, double>{
      for (var i = 0; i < seatMembers.length; i++)
        if (seatMembers[i]?['uid'] case final String uid) uid: (3 - i % 4).toDouble(),
    };

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: LayoutBuilder(builder: (context, area) {
          const columnGap = 6.0;
          const rowGap = 12.0;
          const padding = EdgeInsets.fromLTRB(10, 4, 10, 0);
          const listenersHeight = 36.0;
          final labelHeight = _seatLabelSpace(context, 2);
          final slotWidth = math.max(0.0, (area.maxWidth - padding.horizontal - 3 * columnGap) / 4);
          final available = math.max(0.0, area.maxHeight - listenersHeight);
          final chatFloor = math.min(144.0, available * .30);
          final rowHeight = math.min(
            math.min(78.0, slotWidth) + labelHeight,
            math.max(0.0, (available - chatFloor - padding.vertical - 3 * rowGap) / 4),
          );
          return Column(children: [
            Padding(
              padding: padding,
              child: Column(
                key: const ValueKey('room-sixteen-seat-grid'),
                children: [
                  for (var row = 0; row < 4; row++) ...[
                    if (row > 0) const SizedBox(height: rowGap),
                    SizedBox(
                      height: rowHeight,
                      child: Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          for (var column = 0; column < 4; column++) ...[
                            if (column > 0) const SizedBox(width: columnGap),
                            Expanded(
                              child: _seat(
                                4 * row + column,
                                seatMembers[4 * row + column],
                                seatColumns: seatColumns,
                                visuals: visuals,
                                compact: true,
                                sixteenGrid: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(
              key: const ValueKey('room-sixteen-listeners'),
              height: listenersHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    Expanded(
                      child: snapshot.hasError
                          ? const Text('تعذر تحديث قائمة أعضاء الغرفة',
                              style: TextStyle(color: Colors.white70, fontSize: 10))
                          : _membersBar(members),
                    ),
                    _seatLayoutControl(),
                    _roomButton(Icons.list_rounded, 'معلومات الغرفة', _showRoomDetails),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  key: const ValueKey('room-sixteen-chat'),
                  constraints: BoxConstraints(maxHeight: chatLimit),
                  child: chat,
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }

  Widget _seatsArea(
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot, {
    required bool compact,
    required Map<int, Map<String, dynamic>> visuals,
  }) {
    final layoutPoints = _seatPoints(seatLayout);
    final points = compact && seatLayout != 2
        ? [
            for (final point in layoutPoints)
              Offset(
                point.dy == .12 ? .5 + (.5 - point.dx) * .72 : 1 - point.dx,
                point.dy,
              ),
          ]
        : layoutPoints;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 3),
      child: Column(children: [
        if (!compact)
          Align(alignment: Alignment.centerLeft, child: _seatLayoutControl()),
        const SizedBox(height: 3),
        Expanded(child: Builder(
          builder: (context) {
            final members = _activeRoomMembers(snapshot.data);
            final configuredCapacity = (_roomData?['seatCount'] as int?) ?? points.length;
            final visiblePoints = points.take(math.min(points.length, configuredCapacity)).toList();
            final seatMembers = List<Map<String, dynamic>?>.filled(visiblePoints.length, null);
            for (final member in members) {
              final rawSeat = member['displaySeatIndex'] ?? member['seatIndex'];
              if (rawSeat is int && rawSeat >= 0 && rawSeat < seatMembers.length &&
                  seatMembers[rawSeat] == null) {
                seatMembers[rawSeat] = member;
              }
            }
            final seatColumns = <String, double>{
              for (var i = 0; i < seatMembers.length; i++)
                if (seatMembers[i]?['uid'] case final String uid)
                  uid: visiblePoints[i].dx,
            };
            return Column(children: [
              Expanded(child: LayoutBuilder(builder: (context, area) {
                final areaW = area.maxWidth;
                final areaH = area.maxHeight;
                final columns = seatLayout == 3 || seatLayout == 6 || seatLayout == 8 ? 6 : 4;
                final circular = seatLayout == 2;
                final rows = visiblePoints.map((point) => point.dy).toSet().toList()..sort();
                final rowHeight = areaH / math.max(1, rows.length);
                final seatWidth = math.min(compact ? 70.0 : 80.0, areaW / columns);
                double widthAt(Offset point) => compact && point.dy == .12
                    ? math.min(seatWidth, areaW * .20)
                    : seatWidth;
                final seatHeight = math.min(compact ? 82.0 : 100.0, circular ? areaH * .25 : rowHeight);
                final horizontalSpread = compact && circular ? .88 : 1.0;
                final hubSize = math.min(compact ? 40.0 : 54.0, seatHeight);
                return Stack(clipBehavior: Clip.hardEdge, children: [
                  for (var i = 0; i < visiblePoints.length; i++)
                    Positioned(
                      left: ((.5 + (visiblePoints[i].dx - .5) * horizontalSpread) * areaW -
                              widthAt(visiblePoints[i]) / 2)
                          .clamp(0.0, areaW - widthAt(visiblePoints[i])).toDouble(),
                      top: ((circular
                                  ? visiblePoints[i].dy * areaH
                                  : (rows.indexOf(visiblePoints[i].dy) + .5) * rowHeight) -
                              seatHeight / 2)
                          .clamp(0.0, areaH - seatHeight).toDouble(),
                      child: SizedBox(
                        width: widthAt(visiblePoints[i]),
                        height: seatHeight,
                        child: _seat(
                          i, seatMembers[i], seatColumns: seatColumns, visuals: visuals,
                          compact: compact,
                        ),
                      ),
                    ),
                  if (snapshot.hasError)
                    const Positioned(left: 8, right: 8, bottom: 4,
                      child: Text('تعذر تحديث قائمة أعضاء الغرفة',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 10))),
                  if (circular)
                Positioned(
                  left: (areaW - hubSize) / 2,
                  top: (areaH - hubSize) / 2,
                  child: Container(
                    width: hubSize,
                    height: hubSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF102D43),
                      border: Border.all(color: aqua, width: 2),
                      boxShadow: [BoxShadow(color: aqua.withOpacity(.4), blurRadius: 16)],
                    ),
                    child: Icon(Icons.mic, color: Colors.white, size: hubSize * .54),
                  ),
                ),
                ]);
              })),
              Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    Expanded(
                      child: _participantsStream != null && !snapshot.hasError && snapshot.hasData
                          ? _membersBar(members)
                          : const SizedBox.shrink(),
                    ),
                    if (compact) _seatLayoutControl(),
                    _roomButton(Icons.list_rounded, 'معلومات الغرفة', _showRoomDetails),
                  ],
                ),
            ]);
          }),
        ),
      ]),
    );
  }

  Widget _balootMics(QuerySnapshot<Map<String,dynamic>>? snapshot,
      Map<int,Map<String,dynamic>> visuals){
    final count=(_roomData?['seatCount'] as int? ?? _seatPoints(seatLayout).length).clamp(1,20).toInt();
    final seats=List<Map<String,dynamic>?>.filled(count,null);
    final columns=<String,double>{};
    for(final member in _activeRoomMembers(snapshot)){
      final i=member['displaySeatIndex']??member['seatIndex'];
      if(i is int && i>=0 && i<count){
        seats[i]=member;
        columns[member['uid'] as String]=-i.toDouble();
      }
    }
    final order=List.generate(count,(i)=>i)
      ..sort((a,b)=>seats[a]==null&&seats[b]!=null?1:seats[b]==null&&seats[a]!=null?-1:a.compareTo(b));
    return SizedBox(height:68,child:LayoutBuilder(builder:(_,bounds)=>ListView(
      scrollDirection:Axis.horizontal,
      children:[for(final i in order)SizedBox(width:bounds.maxWidth/5,
        child:_seat(i,seats[i],seatColumns:columns,visuals:visuals,compact:true))],
    )));
  }

  Widget _typingSeats(
    QuerySnapshot<Map<String, dynamic>>? snapshot,
    Map<int, Map<String, dynamic>> visuals,
  ) {
    final seated = _activeRoomMembers(snapshot)
        .where((member) => (member['displaySeatIndex'] ?? member['seatIndex']) is int)
        .toList();
    if (seated.isEmpty) return const SizedBox.shrink();
    final seatColumns = <String, double>{
      for (var i = 0; i < seated.length; i++)
        seated[i]['uid'] as String:
            (Directionality.of(context) == TextDirection.rtl ? -i : i).toDouble(),
    };
    return SizedBox(
      height: 55,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final member in seated)
            SizedBox(
              width: 59,
              child: _seat(
                (member['displaySeatIndex'] ?? member['seatIndex']) as int,
                member,
                seatColumns: seatColumns,
                visuals: visuals,
              ),
            ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _activeRoomMembers(QuerySnapshot<Map<String, dynamic>>? snapshot) {
    final now = DateTime.now();
    return (snapshot?.docs ?? []).map((doc) => {...doc.data(), 'uid': doc.id})
        .where((member) {
          if (member['uid'] == _currentUser?.uid && _hasMicSeat) return true;
          final lastSeen = member['lastSeenAt'] ?? _seenParticipants[member['uid']];
          return lastSeen is Timestamp && now.difference(lastSeen.toDate()).inSeconds <= 100;
        }).toList()
      ..sort((first, second) {
        final a = first['joinedAt'];
        final b = second['joinedAt'];
        return a is Timestamp && b is Timestamp ? a.compareTo(b) : 0;
      });
  }

  Widget _membersBar(List<Map<String, dynamic>> members) => Align(
    alignment: Alignment.centerLeft,
    child: Material(
      color: const Color(0xCC211D31),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _showRoomMembers,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
            const Icon(Icons.people_outline_rounded, color: Colors.white, size: 16),
            const SizedBox(width: 5),
            Text('${members.length}', style: const TextStyle(color: Colors.white, fontSize: 12)),
            if (members.isNotEmpty) ...[
              const SizedBox(width: 8),
              for (final member in members.reversed.take(3))
                Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: RoomMemberAvatar(url: member['photoUrl'] as String?, radius: 10),
                ),
            ],
          ]),
        ),
      ),
    ),
  );

  void _openRoomMember(String uid, String name, String? photo) {
    if(_maskedUid(uid) || name==hiddenGuestName) return;
    final page = PublicProfileScreen(
      userId: uid,
      onJoinRoom: widget.onJoinTrackedRoom,
      onSendGift: _roomGifts == null ? null
          : (profileContext) => _giftSheet(contextOverride: profileContext, recipient: uid),
      fallbackName: name,
      fallbackPhoto: photo,
      roomName: _roomData?['title'] as String? ?? widget.roomName,
      roomRole: _role(uid).label,
    );
    final browse = widget.onBrowse;
    if (browse != null) {
      unawaited(browse('PublicProfileScreen', page));
    } else {
      unawaited(Navigator.of(context).push<void>(ThemedPageRoute(page: 'PublicProfileScreen', builder: (_) => page)));
    }
  }

  Future<void> _joinAsRoomMember() async {
    final uid = _currentUser?.uid;
    if (uid == null) return;
    try {
      await _moderation.join(uid);
      if (mounted) _notifyRoom('انضممت إلى الروم كعضو.');
    } catch (_) {
      if (mounted) _notifyRoom('تعذر الانضمام إلى عضوية الروم.');
    }
  }

  void _showRoomDetails() {
    final room = _roomData;
    final host = room?['hostId'];
    final uid = _currentUser?.uid;
    final number = _publicRoomNumber;
    final tribeFuture = uid != null && host is String && host.isNotEmpty
        ? const TribeService().forMember(host)
        : null;
    final following = _hasSharedChat && room?['active'] == true && uid != null
        ? RoomService().watchFollowing(_roomDocumentId, uid)
        : null;
    final level = room?['level'];
    final photo = room?['photoBytes'];
    final enrolled = (room?['memberIds'] as List?)?.whereType<String>() ?? const <String>[];
    final members = <String>{
      if (host is String && host.isNotEmpty) host,
      ...enrolled,
    };
    final roster = <String>{
      if (host is String && host.isNotEmpty) host,
      for (final entry in _roomControlsByUid.entries)
        if (entry.value['role'] == 'moderator' || entry.value['role'] == 'super') entry.key,
      ...members,
    }..removeWhere((id) => _roomControlsByUid[id]?['kicked'] == true);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (sheet) => FutureBuilder<Tribe?>(
        future: tribeFuture,
        builder: (context, tribe) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _participantsStream,
          builder: (context, presence) {
            final present = {
              for (final member in _activeRoomMembers(presence.data))
                member['uid'] as String: member,
            };
            final preview = roster.take(12);
            return RoomDetailsSheet(
              title: room?['title'] as String? ?? widget.roomName,
              number: number,
              level: level is int && level > 0 ? level : 1,
              thumbnail: RoomThumbnail(
                bytes: photo is Blob ? photo.bytes : null,
                url: room?['photoUrl'] as String?,
                size: 58,
                color: roomTribeSurface,
              ),
              tribe: tribe.data,
              memberCount: roster.length,
              members: [
                for (final id in preview)
                  _detailsMember(id, present[id], () => Navigator.pop(sheet)),
              ],
              following: following,
              onFollow: (value) => RoomService().setFollowing(_roomDocumentId, value),
              onCopy: number == null ? null : () => _copyRoomNumber(number),
              onMembers: () => _showRoomRoster(),
              seatingRule: room?['micMode'] == 'open' ? 'الجميع' : 'بموافقة المضيف',
              description: room?['description'] as String?,
              onSettings: _canEditRoom || _canReviewMic ? _showRoomSettings : null,
              onInvite: _canShareRoom ? _inviteToRoom : null,
              onTribe: (id) {
                Navigator.pop(sheet);
                final page = TribeScreen(id: id, onJoinRoom: widget.onJoinTrackedRoom);
                final browse = widget.onBrowse;
                if (browse != null) {
                  unawaited(browse('TribeScreen', page));
                } else {
                  unawaited(Navigator.of(this.context).push<void>(ThemedPageRoute(page: 'TribeScreen', builder: (_) => page)));
                }
              },
            );
          },
        ),
      ),
    );
  }

  Widget _detailsMember(
    String uid,
    Map<String, dynamic>? presence,
    VoidCallback close,
  ) => _isMystery(presence) ? const SizedBox(width:48,height:56,child:MysterySeat(speaking:false,muted:false)) : FutureBuilder<Map<String, dynamic>?>(
    future: _loadRosterProfile(uid),
    builder: (context, profile) {
      final name = (profile.data?['displayName'] ?? presence?['displayName']) as String? ?? 'عضو';
      final photo = (profile.data?['photoUrl'] ?? presence?['photoUrl']) as String?;
      final role = _role(uid);
      return InkWell(
        onTap: () {
          close();
          _openRoomMember(uid, name, photo);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: roomTribeGold),
                ),
                child: RoomMemberAvatar(url: photo, radius: 17),
              ),
              const SizedBox(height: 4),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
              if (role.index >= RoomRole.moderator.index)
                RoomTribeRole(role == RoomRole.host ? 'المالك' : role.label,
                  highlight: role == RoomRole.host),
            ],
          ),
        ),
      );
    },
  );

  void _showRoomMembers() => _openRoomMemberSheet();

  void _showRoomRoster({
    String filter = 'الأعضاء',
    bool fromSettings = false,
  }) => _openRoomMemberSheet(rosterFilter: filter, fromSettings: fromSettings);

  void _openRoomMemberSheet({String? rosterFilter, bool fromSettings = false}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (sheet) {
        var nameQuery = '';
        var alphabetical = false;
        final navigator = Navigator.of(sheet);
        final roster = rosterFilter != null;
        final memberList = StatefulBuilder(
          builder: (context, update) =>
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: !_hasSharedChat ? null : _roomRef.snapshots(),
                builder: (context, roomSnapshot) {
                  final room = roomSnapshot.data?.data() ?? _roomData;
                  final uid = _currentUser?.uid;
                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _participantsStream,
                    builder: (context, presence) =>
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: !_hasSharedChat
                              ? null
                              : _moderation.controls.snapshots(),
                          builder: (context, controlsSnapshot) {
                            final controls = controlsSnapshot.data == null
                                ? _roomControlsByUid
                                : {
                                    for (final doc
                                        in controlsSnapshot.data!.docs)
                                      doc.id: doc.data(),
                                  };
                            final present = {
                              for (final member in _activeRoomMembers(
                                presence.data,
                              ))
                                member['uid'] as String: member,
                            };
                            final localModerator =
                                _hasSharedChat &&
                                uid != null &&
                                _moderation
                                        .roleFor(uid, room, controls[uid])
                                        .index >=
                                    RoomRole.moderator.index;
                            final canReviewKicks =
                                localModerator ||
                                _staffCan(StaffPermission.unkick);
                            final canReviewMutes =
                                localModerator ||
                                _staffCan(StaffPermission.unmute);
                            final host = room?['hostId'];
                            final enrolled =
                                (room?['memberIds'] as List?)
                                    ?.whereType<String>() ??
                                const <String>[];
                            final members = switch (rosterFilter) {
                              'المشرفون' => [
                                if (host is String) host,
                                for (final entry in controls.entries)
                                  if (entry.key != host &&
                                      entry.value['kicked'] != true &&
                                      (entry.value['role'] == 'super' ||
                                          entry.value['role'] == 'moderator'))
                                    entry.key,
                              ],
                              'المكتومون' => [
                                if (canReviewMutes)
                                  for (final entry in controls.entries)
                                    if (entry.value['muted'] == true) entry.key,
                              ],
                              'القائمة السوداء' => [
                                if (canReviewKicks)
                                  for (final entry in controls.entries)
                                    if (entry.value['kicked'] == true)
                                      entry.key,
                              ],
                              'الأعضاء' =>
                                <String>{
                                      if (host is String) host,
                                      for (final entry in controls.entries)
                                        if (entry.value['role'] == 'super' ||
                                            entry.value['role'] == 'moderator')
                                          entry.key,
                                      ...enrolled,
                                    }
                                    .where(
                                      (id) => controls[id]?['kicked'] != true,
                                    )
                                    .toList(),
                              _ => present.keys.toList(),
                            };
                            return Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    0,
                                    14,
                                    8,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: RoomMemberSearch(
                                          onChanged: (text) => update(
                                            () => nameQuery = text
                                                .trim()
                                                .toLowerCase(),
                                          ),
                                        ),
                                      ),
                                      if (roster && rosterFilter == 'الأعضاء')
                                        TextButton.icon(
                                          onPressed: () => update(
                                            () => alphabetical = !alphabetical,
                                          ),
                                          icon: const Icon(
                                            Icons.swap_vert_rounded,
                                          ),
                                          label: Text(
                                            alphabetical
                                                ? 'الاسم'
                                                : 'الافتراضي',
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (!roster && presence.hasError)
                                  const ListTile(
                                    title: Text('تعذر تحديث الحاضرين.'),
                                  ),
                                if (controlsSnapshot.hasError && roster)
                                  const ListTile(
                                    title: Text('تعذر تحديث قائمة الأعضاء.'),
                                  ),
                                if (rosterFilter == 'الأعضاء' &&
                                    uid != null &&
                                    room?['visibility'] == 'public' &&
                                    room?['active'] == true &&
                                    !members.contains(uid) &&
                                    !enrolled.contains(uid) &&
                                    controls[uid]?['kicked'] != true)
                                  FilledButton.icon(
                                    onPressed: () {
                                      navigator.pop();
                                      unawaited(_joinAsRoomMember());
                                    },
                                    icon: const Icon(Icons.group_add_outlined),
                                    label: const Text('انضمام إلى الروم كعضو'),
                                  ),
                                Expanded(
                                  child: members.isEmpty
                                      ? const Center(
                                          child: Text(
                                            'لا يوجد أعضاء في هذه القائمة.',
                                          ),
                                        )
                                      : FutureBuilder<
                                          List<
                                            ({
                                              String uid,
                                              Map<String, dynamic>? profile,
                                            })
                                          >
                                        >(
                                          future:
                                              alphabetical ||
                                                  nameQuery.isNotEmpty
                                              ? Future.wait(
                                                  members.map(
                                                    (id) async => (
                                                      uid: id,
                                                      profile:
                                                          await _loadRosterProfile(
                                                            id,
                                                          ),
                                                    ),
                                                  ),
                                                )
                                              : null,
                                          builder: (context, profiles) {
                                            if ((alphabetical ||
                                                    nameQuery.isNotEmpty) &&
                                                profiles.connectionState ==
                                                    ConnectionState.waiting) {
                                              return const Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              );
                                            }
                                            final byId = {
                                              if (alphabetical ||
                                                  nameQuery.isNotEmpty)
                                                for (final entry
                                                    in profiles.data ?? [])
                                                  entry.uid: entry.profile,
                                            };
                                            String name(String id) =>
                                                ((byId[id]?['displayName'] ??
                                                                present[id]?['displayName'])
                                                            as String? ??
                                                        '')
                                                    .toLowerCase();
                                            final visible = members
                                                .where(
                                                  (id) =>
                                                      nameQuery.isEmpty ||
                                                      name(
                                                        id,
                                                      ).contains(nameQuery) ||
                                                      byId[id]?['memberId']
                                                              ?.toString()
                                                              .toLowerCase()
                                                              .contains(
                                                                nameQuery,
                                                              ) ==
                                                          true,
                                                )
                                                .toList();
                                            if (alphabetical) {
                                              visible.sort(
                                                (a, b) =>
                                                    name(a).compareTo(name(b)),
                                              );
                                            }
                                            if (visible.isEmpty) {
                                              return const Center(
                                                child: Text(
                                                  'لا توجد نتائج مطابقة.',
                                                ),
                                              );
                                            }
                                            return ListView.builder(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    14,
                                                    0,
                                                    14,
                                                    16,
                                                  ),
                                              itemCount: visible.length,
                                              itemBuilder: (context, index) {
                                                final id = visible[index];
                                                return _roomMemberRow(
                                                  id,
                                                  present[id],
                                                  controls,
                                                  navigator,
                                                );
                                              },
                                            );
                                          },
                                        ),
                                ),
                              ],
                            );
                          },
                        ),
                  );
                },
              ),
        );
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheet).bottom,
          ),
          child: RoomMembersSheet(
            onClose: navigator.pop,
            title: rosterFilter ?? 'في الغرفة',
            onRosterSettings:
                !fromSettings &&
                    rosterFilter == 'الأعضاء' &&
                    (_canEditRoom || _canReviewMic)
                ? _showRoomSettings
                : null,
            pages: [
              memberList,
              if (!roster)
                for (final received in [false, true])
                  RoomGiftRanking(
                    service: _roomGifts,
                    received: received,
                    onOpenMember: (uid, name, photo) {
                      navigator.pop();
                      _openRoomMember(uid, name, photo);
                    },
                  ),
            ],
          ),
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _loadRosterProfile(String uid) =>
      _rosterProfiles.putIfAbsent(uid, () async {
        try {
          return await FriendsService().loadPublicProfile(uid);
        } catch (_) {
          _rosterProfiles.remove(uid);
          return null;
        }
      });

  final _rosterProfiles = <String, Future<Map<String, dynamic>?>>{};

  Widget _roomMemberRow(String uid, Map<String, dynamic>? presence,
      Map<String, Map<String, dynamic>> controls, NavigatorState navigator) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: presence == null ? _loadRosterProfile(uid) : null,
      builder: (context, snapshot) {
        final member = presence ?? snapshot.data;
        final name = member?['displayName'] as String? ?? 'عضو همس الخليج';
        final photo = member?['photoUrl'] as String?;
        final control = controls[uid];
        final role = _moderation.roleFor(uid, _roomData, control);
        final muteAction = control?['muted'] == true ? 'unmute' : 'mute';
        final kickAction = control?['kicked'] == true ? 'unkick' : 'kick';
        final canMute = _canModerateAction(uid, muteAction);
        final canKick = _canModerateAction(uid, kickAction);
        final canRemoveMic = presence?['seatIndex'] is int &&
            _canModerateAction(uid, 'removeMic');
        final canAssignRole = _myRole == RoomRole.host && _canManageMember(uid);
        final canWarn = _staffCan(StaffPermission.warnMember) &&
            _canModerateAction(uid, 'warnMember');
        final canTimeout = _staffCan(StaffPermission.chatTimeout) &&
            _canModerateAction(uid, 'chatTimeout');
        final status = [
          if (control?['kicked'] == true) 'مطرود',
          if (control?['muted'] == true) 'مكتوم',
        ];
        return RoomMemberDesignRow(
          name: name,
          photo: photo,
          role: role,
          status: status.isEmpty ? null : status.join(' · '),
          onOpen: () { navigator.pop(); _openRoomMember(uid, name, photo); },
          options: !canAssignRole && !canMute && !canKick && !canRemoveMic && !canWarn && !canTimeout ? null : PopupMenuButton<String>(
            tooltip: 'إدارة العضو',
            onSelected: (action) => unawaited(_moderateMember(uid, name, action)),
            itemBuilder: (_) => [
              if (canAssignRole) ...[
                if (role != RoomRole.moderator) const PopupMenuItem(value: 'moderator', child: Text('تعيين مشرف')),
                if (role != RoomRole.superModerator) const PopupMenuItem(value: 'super', child: Text('تعيين سوبر')),
                if (role.index >= RoomRole.moderator.index)
                  const PopupMenuItem(value: 'member', child: Text('إزالة صلاحيات الإشراف')),
              ],
              if (canWarn)
                const PopupMenuItem(value: 'warnMember', child: Text('إرسال تحذير')),
              if (canTimeout)
                const PopupMenuItem(value: 'chatTimeout', child: Text('منع الكتابة مؤقتًا')),
              if (canRemoveMic)
                const PopupMenuItem(value: 'removeMic', child: Text('إنزال من المايك')),
              if (canMute)
                PopupMenuItem(
                  value: muteAction,
                  child: Text(muteAction == 'mute' ? 'كتم المايك' : 'رفع كتم المايك'),
                ),
              if (canKick)
                PopupMenuItem(
                  value: kickAction,
                  child: Text(kickAction == 'kick' ? 'طرد من الروم' : 'رفع الطرد'),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _moderateMember(String uid, String name, String action) async {
    if (!_canModerateAction(uid, action)) return;
    if (action == 'warnMember' || action == 'chatTimeout') {
      await _moderateRoomChat(uid, action);
      return;
    }
    if (action == 'kick') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('طرد $name من الروم'),
          content: const Text('سيغادر العضو الروم فورًا.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('طرد')),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    try {
      await switch (action) {
        'removeMic' => _moderation.removeFromMic(uid),
        'mute' => _moderation.update(uid, muted: true),
        'unmute' => _moderation.update(uid, muted: false),
        'kick' => _moderation.update(uid, kicked: true),
        'unkick' => _moderation.update(uid, kicked: false),
        _ => _moderation.update(uid, role: action),
      };
      if (mounted) _notifyRoom('تم تحديث صلاحيات $name.');
    } catch (_) {
      if (mounted) _notifyRoom('تعذر تحديث صلاحيات العضو.');
    }
  }

  Future<void> _moderateRoomChat(String uid, String action) async {
    final warning = action == 'warnMember';
    final minutes = warning ? null : await showDialog<int>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('مدة منع الكتابة'),
        children: [
          for (final duration in [5, 15, 60])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, duration),
              child: Text(duration == 60 ? 'ساعة' : '$duration دقيقة'),
            ),
        ],
      ),
    );
    if (!mounted || (!warning && minutes == null)) return;
    try {
      await _roomRef.collection('staffChat').doc(uid).set({
        if (warning) 'warnedAt': FieldValue.serverTimestamp(),
        if (!warning) 'timeoutAt': FieldValue.serverTimestamp(),
        if (minutes != null) 'minutes': minutes,
      }, SetOptions(merge: true));
      if (mounted) _notifyRoom(warning ? 'تم إرسال التحذير.' : 'تم منع الكتابة مؤقتًا.');
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر تحديث صلاحية الدردشة.');
    }
  }

  Future<void> _closeRoomForModeration() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('إغلاق الروم؟'),
        content: const Text('سيغادر جميع الأعضاء ويختفي الروم من قائمة الغرف النشطة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('إغلاق')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await _roomRef.update({'active': false, 'updatedAt': FieldValue.serverTimestamp()});
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر إغلاق الروم.');
    }
  }

  Future<void> _setRoomPin(bool pinned) async {
    try {
      await _roomRef.update({'staffPinned': pinned, 'updatedAt': FieldValue.serverTimestamp()});
      if (mounted) _notifyRoom(pinned ? 'تم تثبيت الروم في الشائع.' : 'تم إلغاء تثبيت الروم.');
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر تحديث تثبيت الروم.');
    }
  }

  Future<void> _leaveMySeat() async {
    final presence = _presenceRef;
    if (!_hasMicSeat || _seatBusy || _micBusy || presence == null) return;
    setState(() => _seatBusy = true);
    try {
      await _stopModeratedMicrophone();
      final batch = presence.firestore.batch();
      batch.update(presence, {
        if(_mask!=null) ...{'displayName':_presenceName!, 'photoUrl':_originalPhoto},
        'seatIndex': FieldValue.delete(),
        'displaySeatIndex': FieldValue.delete(),
        'lastSeenAt': FieldValue.serverTimestamp(),
      });
      batch.delete(_roomRef.collection('micGrants').doc(presence.id));
      await batch.commit();
      if (mounted) setState(() {
        _hasMicSeat = false;
        _mask=null;
        _restoreOpenMic = false;
        _mySeatIndex = null;
        _micMuted = true;
      });
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر تحرير المقعد. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _seatBusy = false);
    }
  }

  Future<void> _changeSeatSetting(String field, int index, bool enabled) async {
    if (field == 'lockedSeats' ? !_canLockSeat(enabled) : _myRole != RoomRole.host) return;
    try {
      await _roomRef.update({
        field: enabled ? FieldValue.arrayUnion([index]) : FieldValue.arrayRemove([index]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر حفظ إعداد المقعد.');
    }
  }

  Future<void> _inviteToSeat(int seat, {String? mask}) async {
    if (_myRole != RoomRole.host && !_staffCan(StaffPermission.inviteMic)) return;
    final uid = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheet).height * .45,
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _participantsStream,
              builder: (context, snapshot) {
                final members = (snapshot.data?.docs ?? []).where((doc) {
                  final data = doc.data();
                  final seen = data['lastSeenAt'];
                  return doc.id != _currentUser?.uid &&
                      (_myRole == RoomRole.host || _canModerateAction(doc.id, 'inviteMic')) &&
                      data['seatIndex'] == null && seen is Timestamp &&
                      DateTime.now().difference(seen.toDate()).inSeconds < 100;
                }).toList();
                if (snapshot.hasError) return const Center(child: Text('تعذّر تحميل الحاضرين.'));
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                return ListView(
                  children: [
                    ListTile(title: Text('دعوة إلى المقعد ${seat + 1}')),
                    if (members.isEmpty)
                      const ListTile(title: Text('لا يوجد أعضاء حاليًا بدون مقعد.')),
                    for (final member in members)
                      ListTile(
                        leading: RoomMemberAvatar(url: member.data()['photoUrl'] as String?),
                        title: Text(member.data()['displayName'] as String? ?? 'عضو'),
                        trailing: const Icon(Icons.send_outlined),
                        onTap: () => Navigator.pop(sheet, member.id),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    if (!mounted || uid == null || (_myRole != RoomRole.host && !_canModerateAction(uid, 'inviteMic'))) return;
    try {
      await _resolveSeatIndex(preferred: seat);
      if (!mounted) return;
      if(mask!=null) {
        await hiddenRequest('invite',_roomDocumentId,target:uid,seat:seat,effect:mask);
      } else {
      await _roomRef.collection('seatInvitations').doc(uid).set({
        'seatIndex': seat,
        'createdAt': FieldValue.serverTimestamp(),
      });
      }
      if (mounted) _notifyRoom('تم إرسال دعوة المقعد.');
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر إرسال الدعوة. تأكد أن المقعد والعضو ما زالا متاحين.');
    }
  }

  void _openSeatActions(int index, String? uid, String name, String photo, bool locked) {
    final mine = uid != null && uid == _currentUser?.uid;
    final host = _currentUser != null && _roomData?['hostId'] == _currentUser?.uid;
    final muted = _mutedSeats.contains(index);
    if (uid != null && !mine) {
      _openRoomMember(uid, name, photo);
      return;
    }

    final canSit = !locked && !_moderatorMuted && !_kicked &&
        (!_hasMicSeat || _allowSeatMoves);
    unawaited(showRoomSeatActions(
      context,
      title: mine ? 'مقعدي' : 'المقعد ${index + 1}${locked ? ' · مقفل' : ''}',
      actions: [
        if (uid case final String self when mine) ...[
          (icon: Icons.logout_rounded, label: 'مغادرة المقعد', run: () => unawaited(_leaveMySeat())),
          (icon: Icons.person_outline_rounded, label: 'فتح ملفي الشخصي',
              run: () => _openRoomMember(self, name, photo)),
          if (!_mySeatMuted && !_moderatorMuted)
            (icon: _publishingMic && !_micMuted ? Icons.mic_off_outlined : Icons.mic_none,
              label: _publishingMic && !_micMuted ? 'كتم المايك' : 'فتح المايك',
              run: () => unawaited(_toggleMicrophone())),
        ] else ...[
          if (canSit)
            (icon: Icons.event_seat_outlined,
              label: _hasMicSeat ? 'انتقل إلى المقعد'
                  : !host && _roomData?['micMode'] == 'approval' ? 'طلب الصعود' : 'اجلس',
              run: () => unawaited(_hasMicSeat ? _moveToSeat(index) : _takeMicSeat(index))),
          if ((host || _staffCan(StaffPermission.inviteMic)) && !locked)
            (icon: Icons.person_add_alt_outlined, label: 'دعوة إلى المقعد',
                run: () => unawaited(_inviteToSeat(index))),
          if(host && !locked && !muted && _roomData?['hiddenGameEnabled']==true)
            (icon:Icons.person_search_rounded,label:hiddenGameTitle,
              run:()=>unawaited(_inviteMystery(index))),
        ],
        if (!mine && _canLockSeat(!locked))
          (icon: locked ? Icons.lock_open_outlined : Icons.lock_outline,
            label: locked ? 'فتح المقعد' : 'قفل المقعد',
            run: () => unawaited(_changeSeatSetting('lockedSeats', index, !locked))),
        if (host)
          (icon: muted ? Icons.volume_up_outlined : Icons.volume_off_outlined,
            label: muted ? 'إلغاء كتم المقعد' : 'كتم المقعد',
            run: () => unawaited(_changeSeatSetting('mutedSeats', index, !muted))),
      ],
    ));
  }

  void _showLiveReactions(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted) return;
    const lifespan = Duration(milliseconds: 2600);
    final now = DateTime.now();
    var changed = false;
    for (final change in snapshot.docChanges) {
      if (change.type == DocumentChangeType.removed) continue;
      final data = change.doc.data();
      if (data == null) continue;
      final reaction = RoomReaction.fromMessage(data);
      final sender = data['senderId'];
      final stamp = data['createdAt'];
      if (reaction == null || sender is! String || stamp is! Timestamp) continue;
      final remaining = lifespan - now.difference(stamp.toDate());
      if (remaining <= Duration.zero || remaining > lifespan + const Duration(seconds: 3)) continue;
      final target = data['targetId'];
      final partner = reaction.isDoubleKiss && target is String ? target : null;
      final id = change.doc.id;
      for (final uid in [sender, if (partner != null) partner]) {
        final previous = _reactionsByMember[uid];
        if (previous != null && (previous.id == id || previous.stamp.compareTo(stamp) > 0)) {
          continue;
        }
        previous?.expiry.cancel();
        _reactionsByMember[uid] = (
          id: id,
          stamp: stamp,
          sticker: reaction,
          partner: uid == sender ? partner : sender,
          isTarget: uid != sender,
          expiry: Timer(remaining > lifespan ? lifespan : remaining, () {
            if (mounted && _reactionsByMember[uid]?.id == id) {
              setState(() => _reactionsByMember.remove(uid));
            }
          }),
        );
        changed = true;
      }
    }
    if (changed) setState(() {});
  }

  double _seatLabelSpace(BuildContext context, double gap) =>
      math.max(17.0, MediaQuery.textScalerOf(context).scale(12) + gap);

  Widget _seat(
    int index,
    Map<String, dynamic>? member, {
    required Map<String, double> seatColumns,
    required Map<int, Map<String, dynamic>> visuals,
    bool compact = false,
    bool sixteenGrid = false,
  }) {
    final uid = member?['uid'];
    if(uid is String && _isMystery(member)) {
      final mine=uid==_currentUser?.uid;
      final muted=_mutedSeats.contains(index) || (mine && _micMuted);
      return MysterySeat(
        speaking:!muted && _speaking.containsKey(AgoraVoiceService.rtcUidFor(uid)),
        muted:muted,
        onTap:mine?()=>_openSeatActions(index,uid,hiddenGuestName,'',false):null,
      );
    }
    if (uid is! String || Firebase.apps.isEmpty) {
      return _seatContents(index, member, seatColumns: seatColumns, compact: compact, sixteenGrid: sixteenGrid);
    }
    return StreamBuilder<Map<String, dynamic>?>(
      key: ValueKey(uid),
      // A seat can subscribe after the chat has received its first snapshot.
      stream: _seatProfiles.putIfAbsent(uid, () => _watchRoomProfile(uid)),
      builder: (context, snapshot) {
        final level = snapshot.connectionState == ConnectionState.waiting || snapshot.hasError
            ? (_lastSeatLevel[uid] ?? 0)
            : VipService.levelOf(snapshot.data);
        return _seatContents(
          index,
          member,
          seatColumns: seatColumns,
          vipLevel: level,
          vip: VipRoomVisuals.forLevel(level, visuals[level]),
          compact: compact,
          sixteenGrid: sixteenGrid,
        );
      },
    );
  }

  Widget _seatContents(
    int index,
    Map<String, dynamic>? member, {
    required Map<String, double> seatColumns,
    int vipLevel = 0,
    VipRoomVisuals? vip,
    required bool compact,
    required bool sixteenGrid,
  }) {
    final occupied = member != null;
    final primarySeat = compact && index < 2 &&
        (seatLayout == 0 || seatLayout == 1 || seatLayout == 3 ||
         seatLayout == 5 || seatLayout == 7);
    final name = member?['displayName'] as String? ?? '';
    final photoUrl = member?['photoUrl'] as String? ?? '';
    final memberUid = member?['uid'];
    final reaction = _reactionsByMember[memberUid];
    final myColumn = seatColumns[memberUid];
    final partnerColumn = seatColumns[reaction?.partner];
    final facesLeft = myColumn != null && partnerColumn != null && myColumn != partnerColumn
        ? myColumn > partnerColumn
        : reaction?.isTarget ?? false;
    final isMe = memberUid != null && memberUid == _currentUser?.uid;
    final muted = _mutedSeats.contains(index) || (isMe && _micMuted);
    final rtcUid = memberUid is String
        ? _rtcUids.putIfAbsent(memberUid, () => AgoraVoiceService.rtcUidFor(memberUid))
        : null;
    final speaking = !muted && _speaking.containsKey(rtcUid);
    final lockedSeats = ((_roomData?['lockedSeats'] as List?) ?? const []).whereType<int>().toSet();
    final seatLocked = lockedSeats.contains(index);
    return Tooltip(
      message: speaking ? '$name يتحدث' : seatLocked ? 'مقعد مقفل' : occupied ? name : 'مقعد فارغ',
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: () => _openSeatActions(
          index, memberUid is String && memberUid.isNotEmpty ? memberUid : null,
          name, photoUrl, seatLocked,
        ),
        child: LayoutBuilder(builder: (context, box) {
          final labelGap = math.min(sixteenGrid ? 2.0 : 3.0, box.maxHeight);
          final labelSpace = _seatLabelSpace(context, labelGap);
          final frame = math.min(box.maxWidth, box.maxHeight - labelSpace)
              .clamp(0.0, sixteenGrid ? 78.0 : micFrameDiameter).toDouble();
          final seatRank = occupied && vip?.allows(VipPerk.royalFrame) != false ? (vip?.style(VipPerk.royalFrame)??vipLevel) : 0;
          final d = math.min(56.0, frame);
          final reactionSize = d * (reaction?.sticker.isDoubleKiss == true ? 1.34 : 1.2);
          final hasPhoto = photoUrl.startsWith('https://') || photoUrl.startsWith('http://');
          return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: box.maxWidth,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  _styledMicSeat(
                    diameter: d,
                    uid: memberUid is String ? memberUid : null,
                    frame: frame,
                    speaking: speaking,
                    level: _speechLevels[rtcUid],
                    vip: vip,
                    rank: seatRank,
                    portrait: (waveActive) => compact && !occupied
                        ? SizedBox.square(
                            key: sixteenGrid ? ValueKey('room-grid-portrait-$index') : null,
                            dimension: d,
                            child: CustomPaint(
                              painter: _EmptyRoomSeatBorder(primary: primarySeat),
                              child: Icon(
                                seatLocked ? Icons.lock : Icons.add,
                                color: Colors.white70,
                                size: d * .43,
                              ),
                            ),
                          )
                        : Container(
                      width: d, height: d,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: seatLocked ? const Color(0x266996AA) : const Color(0x42938AA5),
                        border: Border.all(
                          color: waveActive ? Colors.transparent : speaking ? green : occupied ? aqua.withOpacity(.85) : Colors.white.withOpacity(.10),
                          width: speaking && !waveActive ? 3 : occupied ? 2 : 1,
                        ),
                        boxShadow: occupied && !waveActive
                            ? [BoxShadow(color: speaking ? green.withOpacity(.55) : aqua.withOpacity(.18),
                              blurRadius: speaking ? 16 : 12, spreadRadius: speaking ? 1 : 0)]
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
                  ),
                  if (reaction != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: OverflowBox(
                          minWidth: reactionSize,
                          maxWidth: reactionSize,
                          minHeight: reactionSize,
                          maxHeight: reactionSize,
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey(reaction.id),
                            tween: Tween(begin: .7, end: 1),
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            child: RoomReactionSticker(
                              reaction: reaction.sticker,
                              size: reactionSize,
                              kissFacesLeft: reaction.partner == null ? null : facesLeft,
                            ),
                            builder: (context, scale, child) =>
                                Transform.scale(scale: scale, child: child),
                          ),
                        ),
                      ),
                    ),
                  if(member!=null && d>0 && rtcUid!=null && _roomData?['truthActor']==memberUid &&
                      member['entryId']!=null && member['entryId']==_roomData?['truthEntry'])
                    Positioned(
                      left:(box.maxWidth-d)/2, bottom:(frame-d)/2,
                      width:d,height:d,
                      child:IgnorePointer(child:ValueListenableBuilder<String>(
                        valueListenable:_truthPermit,
                        builder:(_,permit,child)=>permit.isNotEmpty && permit==_roomData?['truthSession']
                          ? TruthPulse(key:ValueKey('$permit-$rtcUid'),uid:rtcUid,voice:_voiceService,
                              speaking:speaking,muted:muted || (isMe && (!_publishingMic || _moderatorMuted)),
                              until:_roomData?['truthUntil'] as int? ?? 0)
                          : const SizedBox.shrink(),
                      )),
                    ),
                  if (occupied && d > 0)
                    Positioned(
                      right: (box.maxWidth - d) / 2 - 2,
                      bottom: (frame - d) / 2 - 1,
                      child: Tooltip(
                        message: muted ? 'المايك مكتوم' : 'المايك',
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: muted ? const Color(0xFF982943) : const Color(0xFF173B49),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                              color: Colors.white,
                              size: math.min(18.0, d * .32),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: labelGap),
            Flexible(
              child: occupied
                  ? Row(
                    textDirection: TextDirection.rtl,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (vipLevel > 0 && vip?.allows(VipPerk.rankBadge) != false)
                        Padding(
                          padding: const EdgeInsets.only(left: 3),
                          child: SizedBox(
                            width: math.min(26.0, box.maxWidth * .32),
                            height: 14,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: VipColor(
                                level: vipLevel,
                                builder: (color) => VipRankBadge(
                                  level: vipLevel,
                                  color: vip?.badgeColor(vip.theme.first) ?? color,
                                  compact: true,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Flexible(child: _micSeatName(name, vipLevel: vipLevel, vip: vip)),
                      const SizedBox(width: 3),
                      Text('${index + 1}', style: const TextStyle(
                        color: Colors.white70, fontSize: 10, height: 1,
                        shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                      )),
                    ])
                  : _micSeatName(primarySeat ? 'S${index + 1}' : '${index + 1}'),
            ),
          ]);
        }),
      ),
    );
  }

  Widget _micSeatName(String name, {int vipLevel = 0, VipRoomVisuals? vip}) {
    Widget label(Color color) => Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color, fontSize: 12, height: 1, fontWeight: FontWeight.w800,
        shadows: const [Shadow(color: Colors.black, blurRadius: 6)],
      ),
    );
    if (vipLevel == 0) return label(Colors.white);
    return RankName(vipLevel, name, size: 11);
  }

  Widget _styledMicSeat({
    required String? uid,
    required double frame,
    required bool speaking,
    required ValueNotifier<double>? level,
    required VipRoomVisuals? vip,
    required int rank,
    required double diameter,
    required Widget Function(bool waveActive) portrait,
  }) {
    if (uid == null || uid.isEmpty || Firebase.apps.isEmpty || frame == 0) {
      return _buildMicSeat(
        uid: uid, frame: frame, speaking: speaking, level: level,
        vip: vip, rank: rank, diameter: diameter, portrait: portrait,
      );
    }
    return StreamBuilder<String?>(
      key: ValueKey(uid),
      stream: _giftedMicWaves.putIfAbsent(uid, () => const GiftedMicWaveService().watch(uid)),
      builder: (context, snapshot) => _buildMicSeat(
        uid: uid, frame: frame, speaking: speaking, level: level,
        vip: vip, rank: rank, diameter: diameter, portrait: portrait, giftedLabel: snapshot.data,
      ),
    );
  }

  Widget _buildMicSeat({
    required String? uid,
    required double frame,
    required bool speaking,
    required ValueNotifier<double>? level,
    required VipRoomVisuals? vip,
    required int rank,
    required double diameter,
    required Widget Function(bool waveActive) portrait,
    String? giftedLabel,
  }) {
    final waveActive = speaking && frame > 0;
    final giftedSize = frame * micWaveDiameter / micFrameDiameter * 1.12;
    final child = portrait(waveActive);
    final showGiftedWave = giftedLabel != null && waveActive;
    final styled = uid == null || Firebase.apps.isEmpty
        ? child
        : StreamBuilder<({int design, int? rgb})?>(
            key: ValueKey(uid),
            stream: _micStyles.putIfAbsent(uid, () => const MicStyleService().watch(uid)),
            builder: (context, snapshot) {
              final style = snapshot.data;
              if (showGiftedWave || frame == 0 || style == null || style.design == 0) {
                return child;
              }
              return MicSeatStyle(design: style.design, rgb: style.rgb, child: child);
            },
          );
    return SizedBox.square(
      dimension: frame,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (giftedLabel == null && frame > 0 && level != null && uid != null && Firebase.apps.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: MicSpeakingWave(
                  key: ValueKey(uid),
                  speaking: waveActive,
                  child: StreamBuilder<int?>(
                    key: ValueKey(uid),
                    stream: _equippedWaves.putIfAbsent(uid, () => const VoiceWaveCatalog().watchEquipped(uid)),
                    builder: (context, snapshot) {
                      final id = vip?.style(VipPerk.soundWave) ?? snapshot.data;
                      final waveSize = frame * micWaveDiameter / micFrameDiameter;
                      final reduceMotion = MediaQuery.disableAnimationsOf(context);
                      final animated = id != null && VoiceWaveCollection.isAnimated(id);
                      final legacy = id != null && id >= 1 && id < VoiceWaveCollection.firstAnimatedId;
                      return OverflowBox(
                        minWidth: waveSize,
                        maxWidth: waveSize,
                        minHeight: waveSize,
                        maxHeight: waveSize,
                        child: ValueListenableBuilder<double>(
                          valueListenable: level,
                          child: legacy
                              ? ClipRect(
                                  child: OverflowBox(
                                    minWidth: waveSize / .76,
                                    maxWidth: waveSize / .76,
                                    minHeight: waveSize / .76,
                                    maxHeight: waveSize / .76,
                                    child: VoiceWaveArt(id: id, size: waveSize / .76, boostGlow: true),
                                  ),
                                )
                              : null,
                          builder: (context, volume, child) => TweenAnimationBuilder<double>(
                            tween: Tween(end: volume),
                            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
                            child: child,
                            builder: (context, amplitude, art) {
                              final equipped = animated
                                  ? VoiceWaveArt(id: id, size: waveSize, animate: true, volume: amplitude)
                                  : art == null
                                  ? null
                                  : Transform.scale(scale: .94 + amplitude * .06, child: art);
                              if (equipped == null) {
                                return BalancedMicWave(
                                  volume: amplitude,
                                  color: vip?.plan == null
                                      ? vip?.colorFor(VipRoomEffect.wave) ?? aqua
                                      : aqua,
                                  rings: vip?.plan == null ? vip?.waveRings ?? 2 : 2,
                                );
                              }
                              final tint = vip?.equippedWaveTint;
                              return tint == null
                                  ? equipped
                                  : ColorFiltered(
                                      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
                                      child: equipped,
                                    );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          SizedBox.square(
            dimension: diameter,
            child: Stack(
              alignment: Alignment.center,
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                styled,
                if (frame > 0 && rank >= 1 && rank <= 19)
                  MicVipWings(level: rank, diameter: diameter, frameScale: 1.62),
              ],
            ),
          ),
          if (giftedLabel != null && frame > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: OverflowBox(
                  minWidth: giftedSize, maxWidth: giftedSize,
                  minHeight: giftedSize, maxHeight: giftedSize,
                  child: MicSpeakingWave(
                    speaking: waveActive,
                    child: GiftedFireMicWave(label: giftedLabel, size: giftedSize),
                  ),
                ),
              ),
            ),
        ],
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

  Widget _roomMessage(
    Map<String, dynamic> data,
    List<int> vipColors,
    VipChargingConfig? charging,
    Map<int, Map<String, dynamic>> visuals,
  ) {
    final uid = data['senderId'];
    final name = data['senderName'] as String?;
    if (data['kind'] == 'entry' && name != null) {
      final notice = Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.centerRight,
          child: Semantics(
            label: 'انضم $name',
            textDirection: TextDirection.rtl,
            excludeSemantics: true,
            child: Row(
              textDirection: TextDirection.rtl,
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 15,
                  backgroundColor: Color(0xB02C211B),
                  child: Icon(Icons.person_add_alt_1_rounded, size: 16, color: _cream),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xDE2C211B),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(
                        textDirection: TextDirection.rtl,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFF8BC7FF), fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Text('انضم', style: TextStyle(color: _cream, fontSize: 14, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (uid is! String) return notice;
      return StreamBuilder<Map<String, dynamic>?>(
        stream: _chatProfiles.putIfAbsent(uid, () => _watchRoomProfile(uid)),
        builder: (context, snapshot) {
          final vipLevel = VipService.levelOf(snapshot.data);
          final effect = VipRoomVisuals.forLevel(vipLevel, visuals[vipLevel])
              ?.style(VipPerk.entranceEffect);
          if (vipLevel == 0 || VipRoomVisuals.forLevel(vipLevel, visuals[vipLevel])
              ?.allows(VipPerk.entranceEffect) == false) return notice;
          final entry = RankEntry(vipLevel, name, snapshot.data?['photoUrl'] as String?);
          return effect == null ? entry : VipEntranceEffect(style: effect, child: entry);
        },
      );
    }
    final text = data['text'] as String? ?? '';
    if (uid is! String || name == null) {
      return Align(
        alignment: Alignment.centerRight,
        child: _messageBubble(text),
      );
    }

    return StreamBuilder<Map<String, dynamic>?>(
      stream: _chatProfiles.putIfAbsent(uid, () => _watchRoomProfile(uid)),
      builder: (context, profileSnapshot) => FutureBuilder<Tribe?>(
        future: _chatTribes.putIfAbsent(uid, () => const TribeService()
            .forMember(uid).catchError((Object _) => null)),
        builder: (context, tribeSnapshot) {
          final profile = profileSnapshot.data;
          final photo = profile?['photoUrl'] as String?;
          final vip = VipService.levelOf(profile);
          final perk = VipRoomVisuals.forLevel(vip, visuals[vip]);
          final bubbleLevel = vip > 0 && perk?.allows(VipPerk.chatBubble) != false ? (VipService.bubbleCatalogLevel(perk?.style(VipPerk.chatBubble))??vip) : null;
          final frameLevel = perk?.allows(VipPerk.royalFrame) == false
              ? null : (VipService.equippedFrameLevelOf(profile)==null ? null : perk?.style(VipPerk.royalFrame)??vip);
          final vipColor = vip > 0 ? Color(0xFF000000 | vipColors[vip - 1]) : null;
          final badgeColor = perk == null ? vipColor : perk.badgeColor(perk.theme.first);
          final nameColor = MemberName.assignedEffect(profile)
              ?? charging?.effectFor(vip)
              ?? MemberName.appearanceOf(profile);
          final tribe = tribeSnapshot.data;
          final avatar = RoomMemberAvatar(radius: 17, url: photo);
          return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                InkWell(
                  onTap: () => _openRoomMember(uid, name, photo),
                  customBorder: const CircleBorder(),
                  child: frameLevel != null
                      ? VipAvatarFrame(level: frameLevel, size: 42, portrait: avatar)
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: _copper, width: 1.5),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(1.5),
                            child: avatar,
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (vip > 0) RankName(vip, name) else MemberName(
                          name,
                          appearance: nameColor,
                          style: TextStyle(
                            color: VipKitCollection.forLevel(vip)?.metal.metal ?? _cream, fontWeight: FontWeight.w800, fontSize: 15,
                            shadows: [Shadow(blurRadius: 5, color: _darkCopper)],
                          ),
                        ),
                        if (badgeColor != null)
                          VipRankBadge(level: vip, color: badgeColor),
                        if (tribe != null)
                          TribeBadge(
                            tribe: tribe,
                            compact: true,
                            onTap: widget.onBrowse == null ? null :
                              () => unawaited(widget.onBrowse!('TribeScreen', TribeScreen(id: tribe.id))),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _memberChatFrame(
                      uid: uid, vip: vip, text: text,
                      fallback: bubbleLevel != null
                        ? VipChatBubble.catalog(
                            level: bubbleLevel, palette: vipColors, text: text,
                          )
                        : vipColor != null && perk?.allows(VipPerk.chatBubble) != false
                          ? VipChatBubble(
                              level: vip,
                              color: perk?.colorFor(VipRoomEffect.bubble) ?? vipColor,
                              backgroundColors: perk?.bubbleColors, text: text,
                            )
                          : _messageBubble(text),
                    ),
                  ],
                )),
              ],
            ),
          ),
          );
        },
      ),
    );
  }

  Widget _memberChatFrame({
    required String uid,
    required int vip,
    required String text,
    required Widget fallback,
  }) => StreamBuilder(
    stream: _chatFrameSelections.putIfAbsent(uid, () => _chatFrames.watchEquipped(uid)),
    builder: (context, snapshot) {
      final equipped = snapshot.data;
      if (equipped == null || snapshot.hasError) return fallback;
      if (equipped.source == 'gift' || equipped.source == 'purchase') return GoldChatFrame(id: equipped.id, text: text);
      return StreamBuilder(
        stream: _chatFrameListings,
        builder: (context, listings) {
          final listing = listings.data?[equipped.id];
          final available = listing != null && listing.visible
              && listing.placement.name == equipped.source
              && (listing.placement != ChatFramePlacement.vip || vip >= listing.level)
              && (listing.placement != ChatFramePlacement.store || listing.price == 0);
          return available ? GoldChatFrame(id: equipped.id, text: text) : fallback;
        },
      );
    },
  );

  Widget _messageBubble(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0x9930221E),
      border: Border.all(color: const Color(0x55FFF0E6)),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Text(text, textDirection: TextDirection.rtl,
      style: const TextStyle(color: Color(0xFFFFF6F0), fontSize: 16, height: 1.34, fontWeight: FontWeight.w600)),
  );

  Future<void> _deleteRoomChatMessage(
    DocumentReference<Map<String, dynamic>> message,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف الرسالة من الروم؟'),
        content: const Text('ستُحذف الرسالة من دردشة الروم لدى الجميع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('حذف')),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    try {
      await message.delete();
      if (mounted) _notifyRoom('تم حذف الرسالة.');
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر حذف الرسالة.');
    }
  }

  Widget _chatArea(Map<int, Map<String, dynamic>> visuals) => _hasSharedChat && _roomMessages == null
      ? Center(child: TextButton(onPressed: _joinRoomPresence, child: const Text('تحميل محادثة الروم')))
      : StreamBuilder(
    stream: _roomMessages,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Align(
          alignment: Alignment.topRight,
          child: Padding(padding: EdgeInsets.all(12), child: Text('تعذر تحميل دردشة الروم.')),
        );
      }
      final docs = snapshot.data?.docs
          .where((doc) => doc.data()['kind'] != 'reaction').toList() ?? const [];
      return StreamBuilder<List<int>>(
        stream: _chatVipColors,
        initialData: VipService.defaultColors,
        builder: (context, palette) => StreamBuilder<VipChargingConfig?>(
          stream: _vipChargingConfig,
          builder: (context, charging) => ListView.builder(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(14, 5, 14, 8),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: _roomMessages == null ? _localMessages.length : docs.length,
            itemBuilder: (context, index) {
              final doc = _roomMessages == null ? null : docs[index];
              final data = doc?.data() ?? {'text': _localMessages[_localMessages.length - 1 - index]};
              final message = _roomMessage(data, palette.data ?? VipService.defaultColors, charging.data, visuals);
              final sender = data['senderId'];
              final staff = _staffRole;
              final canDelete = _staffCan(StaffPermission.deleteChat) &&
                  sender is String && sender != staff?.uid && sender != staff?.ownerUid &&
                  _role(sender).index < RoomRole.moderator.index && data['kind'] == null;
              if (!canDelete || doc == null) return message;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: () => _deleteRoomChatMessage(doc.reference),
                child: message,
              );
            },
          ),
        ),
      );
    },
  );

  String get _voiceButtonLabel {
    if (_micRequestPending) return 'بانتظار الموافقة';
    if (_seatBusy || _micBusy) return 'جارٍ تجهيز المايك';
    if (!_hasMicSeat) return 'اختر مقعد مايك فارغاً';
    return _publishingMic && !_micMuted ? 'كتم المايك' : 'فتح المايك';
  }

  String get _speakerButtonLabel {
    if (_voiceReconnecting) return 'جارٍ استعادة الاتصال';
    if (_voiceConnecting) return 'جارٍ توصيل صوت الروم';
    if (!_voiceJoined) return 'إعادة توصيل صوت الروم';
    return speakerEnabled ? 'كتم صوت الروم' : 'تشغيل صوت الروم';
  }

  Future<void> _toggleRoomAudio() async {
    _voiceService.preparePlayback();
    try {
      if (!_voiceJoined) {
        setState(() => speakerEnabled = true);
        await _connectVoice(seated: _hasMicSeat && !_moderatorMuted);
        return;
      }
      final next = !speakerEnabled;
      await _voiceService.setRoomAudioMuted(!next);
      if (mounted) setState(() => speakerEnabled = next);
    } catch (error) {
      if (mounted) _notifyRoom('تعذر تشغيل صوت الروم: $error');
    }
  }

  Widget _chatBarButton(
    IconData icon,
    String label,
    VoidCallback? onPressed, {
    required double width,
    Color color = const Color(0xFFFFF1EB),
    bool highlighted = false,
  }) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon, size: width < 40 ? 18 : 21),
    style: IconButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: Size(width, 44),
      maximumSize: Size(width, 44),
      fixedSize: Size(width, 44),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: const CircleBorder(),
      foregroundColor: color,
      disabledForegroundColor: const Color(0x99FFF1EB),
      backgroundColor: highlighted
          ? const Color(0x44FFF0E4)
          : (width < 40 ? Colors.transparent : const Color(0x12FFFFFF)),
      disabledBackgroundColor: width < 40 ? Colors.transparent : const Color(0x0CFFFFFF),
      side: width < 40 ? BorderSide.none : const BorderSide(color: Color(0x26FFF0E4)),
    ),
  );

  Widget _chatGlass(Widget child) {
    const radius = BorderRadius.all(Radius.circular(24));
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x52473832), Color(0xA6291F1B)],
            ),
            border: Border.all(color: const Color(0x79FFF0E6)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _roomControls() => ListenableBuilder(
    listenable: messageController,
    builder: (context, _) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        key: const ValueKey('room-chat-bar'),
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 6),
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 350;
          final phone = constraints.maxWidth < 584;
          final buttonWidth = compact ? 32.0 : (phone ? 36.0 : 40.0);
          final gap = phone ? 4.0 : 6.0;
          Widget group(Widget child) => phone ? child : _chatGlass(child);
          return Row(
            textDirection: TextDirection.ltr,
            children: [
              group(Row(
                textDirection: TextDirection.ltr,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.onMessages != null) _messagesButton(buttonWidth),
                  _chatBarButton(Icons.card_giftcard_rounded, 'الهدايا', _giftSheet,
                      width: buttonWidth, color: const Color(0xFFFFB0AD)),
                  _chatBarButton(Icons.menu_rounded, 'خيارات المحادثة', _toolsSheet,
                      width: buttonWidth),
                ],
              )),
              SizedBox(width: gap),
              Expanded(child: _chatGlass(_roomChatField(compact: compact))),
              SizedBox(width: gap),
              group(Row(
                textDirection: TextDirection.ltr,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _chatBarButton(Icons.emoji_emotions_outlined, 'الرموز', _emojiSheet,
                      width: buttonWidth),
                  _chatBarButton(
                    _seatBusy || _micBusy ? Icons.hourglass_top_rounded :
                      (_publishingMic && !_micMuted ? Icons.mic_rounded : Icons.mic_off_rounded),
                    _voiceButtonLabel,
                    _hasMicSeat && !_micBusy && !_moderatorMuted && !_mySeatMuted ? _toggleMicrophone : null,
                    width: buttonWidth,
                    highlighted: _publishingMic && !_micMuted,
                  ),
                  _chatBarButton(
                    speakerEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                    _speakerButtonLabel,
                    _voiceConnecting || _voiceReconnecting ? null : _toggleRoomAudio,
                    width: buttonWidth,
                  ),
                ],
              )),
            ],
          );
        }),
      ),
    ),
  );

  Widget _roomChatField({required bool compact}) {
    final hasText = messageController.text.trim().isNotEmpty;
    return SizedBox(
      height: 44,
      child: TextField(
        controller: messageController,
        focusNode: _messageFocus,
        maxLength: 500,
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => sendMessage(),
        style: const TextStyle(color: Color(0xFFFFF1EB), fontSize: 15),
        decoration: InputDecoration(
          counterText: '',
          hintText: _hasSharedChat ? 'قل شيئًا…' : 'دردشة محلية…',
          hintStyle: TextStyle(color: const Color(0xDFFFF1EB), fontSize: compact ? 12 : 14),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
            borderSide: BorderSide.none,
          ),
          suffixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 38),
          suffixIcon: hasText ? IconButton(
            tooltip: 'إرسال إلى الروم',
            onPressed: _sendingRoomMessage || (_hasSharedChat && _roomMessages == null)
                ? null : sendMessage,
            icon: const Icon(Icons.send_rounded, size: 17),
            style: IconButton.styleFrom(
              foregroundColor: const Color(0xFFFFF7F2),
              backgroundColor: const Color(0x30FFF8EF),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ) : null,
        ),
      ),
    );
  }

  Widget _messagesButton(double width) => StreamBuilder(
    stream: _inbox,
    builder: (context, snapshot) {
      final uid = _inboxUid;
      final unread = uid == null ? 0 : (snapshot.data?.docs ?? []).fold<int>(
        0, (sum, chat) => sum + DirectChatService.unreadFor(chat.data(), uid),
      );
      return Badge(
        isLabelVisible: unread > 0,
        backgroundColor: const Color(0xFFE3224E),
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: _chatBarButton(Icons.chat_bubble_outline_rounded,
          unread == 0 ? 'الرسائل' : 'الرسائل، $unread غير مقروءة', widget.onMessages,
          width: width),
      );
    },
  );

  Future<void> _sendRoomGift(RoomGiftDesign gift, int price, List<String> recipients) async {
    if(_blockReveal()) return;
    final service = _roomGifts;
    if (_sendingGift || _currentUser == null || service == null) return;
    _sendingGift = true;
    try {
      await service.sendDesign(gift.id, price, recipients);
      if (mounted) {
        _notifyRoom(
          recipients.length == 1
              ? 'تم إرسال الهدية.'
              : 'تم إرسال الهدية إلى ${recipients.length} أعضاء.',
          floating: true,
        );
      }
    } catch (error) {
      if (mounted) _notifyRoom(error is StateError
          ? '${error.message}'
          : 'تعذر إرسال الهدية. تأكد أن العضو حاضر في الروم.');
    } finally {
      _sendingGift = false;
    }
  }

  Future<void> _sendSymbolicRoomGift(String symbol, String? recipient) async {
    if(_blockReveal()) return;
    final sender = _currentUser;
    final service = _roomGifts;
    final name = _presenceName;
    if (recipient == null) {
      await sendMessage(quickText: symbol);
      return;
    }
    if (_sendingGift || sender == null || service == null || name == null) return;
    _sendingGift = true;
    try {
      await service.send(senderUid: sender.uid, senderName: name,
        recipientUid: recipient, gift: symbol);
      if (mounted) _notifyRoom('تم إرسال الهدية.');
    } catch (_) {
      if (mounted) _notifyRoom('تعذر إرسال الهدية.');
    } finally {
      _sendingGift = false;
    }
  }

  List<RoomGiftRecipient> _currentGiftRecipients(
    Iterable<Map<String, dynamic>> members,
    DateTime now,
  ) {
    return [
      for (final member in members)
        if (member['uid'] case final String uid)
          if (isRoomGiftRecipient(
            uid: uid,
            senderUid: _currentUser?.uid,
            lastSeenAt: (member['lastSeenAt'] is Timestamp
                ? member['lastSeenAt'] as Timestamp
                : _seenParticipants[uid])?.toDate(),
            now: now,
            hasMicSeat: member['seatIndex'] is int,
            kicked: _roomControlsByUid[uid]?['kicked'] == true,
          ))
            (
              uid: uid,
              name: member['displayName'] as String? ?? 'عضو همس الخليج',
              photoUrl: member['photoUrl'] as String?,
            ),
    ];
  }

  Widget _floatingGiftMember(QuerySnapshot<Map<String, dynamic>>? snapshot) {
    final recipients = _currentGiftRecipients(
      _activeRoomMembers(snapshot),
      DateTime.now(),
    );
    if (recipients.isEmpty) return const SizedBox.shrink();
    final member = recipients.first;
    return StreamBuilder(
      stream: _chatProfiles.putIfAbsent(
        member.uid,
        () => _watchRoomProfile(member.uid),
      ),
      key: ValueKey(member.uid),
      builder: (context, profile) {
        final vip = VipService.levelOf(profile.data);
        return Tooltip(
          message: 'اختيار العضو ${member.name} · ${recipients.length} مستلم',
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Material(
                color: const Color(0xFF141820),
                elevation: 8,
                shape: const CircleBorder(
                  side: BorderSide(color: Color(0xBFF6D365), width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    final present = _currentGiftRecipients(
                      _seatAudioParticipants,
                      DateTime.now(),
                    );
                    if (_kicked || !present.any((target) => target.uid == member.uid)) {
                      _notifyRoom('العضو لم يعد متاحًا لاختيار الهدية.');
                      return;
                    }
                    _openRoomMember(member.uid, member.name, member.photoUrl);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: RoomMemberAvatar(url: member.photoUrl, radius: 27),
                  ),
                ),
              ),
              if (vip > 0)
                Positioned(
                  right: -6,
                  bottom: -2,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4B6CB7), Color(0xFF182848)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white54),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        child: Text('V$vip', style: const TextStyle(
                          color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700,
                        )),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: -10,
                top: -4,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 22),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xE6141820),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text('${recipients.length}', style: const TextStyle(
                      color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700,
                    )),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _giftSheet({BuildContext? contextOverride, String? recipient}) {
    if (_sendingGift || !mounted || _kicked) return;
    final hasCatalog = _roomGifts != null;
    final recipientClock = hasCatalog
        ? Stream<int>.periodic(const Duration(seconds: 5), (tick) => tick)
        : null;
    showModalBottomSheet<void>(
      context: contextOverride ?? context,
      backgroundColor: RoomGiftSheet.background,
      clipBehavior: Clip.antiAlias,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 600),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheet) => FractionallySizedBox(
        heightFactor: .65,
        child: StreamBuilder(
          stream: hasCatalog ? _participantsStream : null,
          builder: (context, snapshot) => StreamBuilder<int>(
            stream: recipientClock,
            builder: (context, _) => RoomGiftSheet(
              recipients: _currentGiftRecipients(
                _activeRoomMembers(snapshot.data),
                DateTime.now(),
              ),
              initialRecipient: recipient,
              senderUid: hasCatalog ? _currentUser?.uid : null,
              prices: hasCatalog ? _giftPrices : null,
              soundEnabled: _giftSound,
              onToggleSound: () {
                setState(() => _giftSound = !_giftSound);
                return _giftSound;
              },
              onSendSymbol: (symbol, uid) {
                Navigator.pop(sheet);
                unawaited(_sendSymbolicRoomGift(symbol, uid));
              },
              onSendGift: (gift, price, targets) async {
                final total = price * targets.length;
                final label = total == 0 ? 'مجانًا' : 'مقابل $total كونز';
                final recipientLabel = targets.length == 1
                    ? targets.single.name
                    : 'الجميع (${targets.length} أعضاء)';
                final accepted = await showDialog<bool>(
                  context: sheet,
                  builder: (dialog) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: AlertDialog(
                      title: Text('إرسال ${gift.name}؟'),
                      content: Text('إلى $recipientLabel $label'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialog),
                          child: const Text('إلغاء'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialog, true),
                          child: const Text('إرسال'),
                        ),
                      ],
                    ),
                  ),
                );
                if (accepted == true && mounted && sheet.mounted) {
                  final present = _currentGiftRecipients(
                    _seatAudioParticipants,
                    DateTime.now(),
                  ).map((member) => member.uid).toSet();
                  if (targets.any((target) => !present.contains(target.uid))) {
                    _notifyRoom('تغيّرت قائمة الحاضرين. اختر المستلمين مرة ثانية.');
                    return;
                  }
                  Navigator.pop(sheet);
                  await _sendRoomGift(gift, price, targets.map((target) => target.uid).toList());
                }
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showVoiceEffects() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: const Color(0xFF202236),
    builder: (context) => StatefulBuilder(
      builder: (context, updateSheet) {
        Future<void> apply(Future<void> Function() change, VoidCallback commit) async {
          if (_changingVoiceEffects || !_publishingMic) return;
          updateSheet(() => _changingVoiceEffects = true);
          try {
            await change();
            if (mounted) setState(commit);
          } catch (error) {
            debugPrint('Room voice effect failed: $error');
            if (mounted) {
              ScaffoldMessenger.of(this.context).showSnackBar(
                const SnackBar(content: Text('تعذر تطبيق المؤثر الصوتي في جلسة المايك الحالية.')),
              );
            }
          } finally {
            _changingVoiceEffects = false;
            if (context.mounted) updateSheet(() {});
          }
        }

        final enabled = _mask==null && _publishingMic && !_changingVoiceEffects;
        const labels = {
          RoomVoiceEcho.off: 'طبيعي',
          RoomVoiceEcho.artist: 'فنان',
          RoomVoiceEcho.poet: 'شاعر',
        };
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.graphic_eq_rounded, color: aqua),
                  title: Text('مؤثرات الصوت', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                if (!_publishingMic)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('شغّل المايك لتعديل الصوت الذي يسمعه أهل الروم.'),
                  ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('عزل الضوضاء'),
                  subtitle: const Text('يخفّف أصوات الخلفية من المايك'),
                  value: _noiseIsolation,
                  onChanged: enabled ? (value) => apply(
                    () => _voiceService.setNoiseIsolation(value),
                    () => _noiseIsolation = value,
                  ) : null,
                ),
                const SizedBox(height: 12),
                const Text('الصدى', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final echo in RoomVoiceEcho.values)
                      ChoiceChip(
                        label: Text(labels[echo]!),
                        selected: _voiceEcho == echo,
                        onSelected: enabled && _voiceEcho != echo ? (_) => apply(
                          () => _voiceService.setEcho(echo),
                          () => _voiceEcho = echo,
                        ) : null,
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  void _toolsSheet() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF202236),
    builder: (sheet) {
      void run(VoidCallback action) {
        Navigator.pop(sheet);
        action();
      }

      final actions = <({String name, IconData icon, Color color, VoidCallback action})>[
        (name: 'النرد', icon: Icons.casino_outlined, color: const Color(0xFF366D79),
          action: () => unawaited(sendMessage(quickText: '🎲 نتيجة النرد: ${1 + math.Random().nextInt(6)}'))),
        (name: 'رقم الحظ', icon: Icons.auto_awesome_outlined, color: const Color(0xFF685497),
          action: () => unawaited(sendMessage(quickText: '✨ رقم الحظ: ${1 + math.Random().nextInt(100)}'))),
        (name: 'الرموز', icon: Icons.emoji_emotions_outlined, color: const Color(0xFF8A5244), action: _emojiSheet),
        (name: 'خيارات الروم', icon: Icons.tune_rounded, color: const Color(0xFF3C617F), action: _roomMenu),
        (name: 'مؤثرات الصوت', icon: Icons.graphic_eq_rounded, color: const Color(0xFF426C77), action: _showVoiceEffects),
      ];
      const games = RoomGame.values;
      const icons = [Icons.album_outlined, Icons.casino, Icons.bolt, Icons.style, Icons.icecream_outlined, Icons.emoji_events_outlined, Icons.bubble_chart_outlined, Icons.adjust_rounded];
      return Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .72),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
            children: [
              const ListTile(title: Text('الأدوات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 10, children: [
                for (final item in actions) _toolTile(item.name, item.icon, item.color, () => run(item.action)),
                if(_hasSharedChat && _myRole==RoomRole.host)
                  FutureBuilder<bool>(future:truthAvailable(_roomDocumentId),
                    builder:(_,snapshot)=>snapshot.data==true
                      ? _toolTile(truthTitle,Icons.monitor_heart_outlined,
                          const Color(0xFF257967),()=>run(()=>unawaited(truthAction(context,_roomDocumentId,'start'))))
                      : const SizedBox.shrink()),
                if(_hasSharedChat && _myRole==RoomRole.host)
                  FutureBuilder<bool>(future:improvAvailable(_roomDocumentId),
                    builder:(_,snapshot)=>snapshot.data==true
                      ? _toolTile(improvTitle,Icons.theater_comedy_outlined,
                          const Color(0xFF795090),()=>run(()=>unawaited(chooseImprov(context,_roomDocumentId))))
                      : const SizedBox.shrink()),
                if (_currentUser case final user?)
                  StreamBuilder<bool>(
                    stream: _subscriptionVisible,
                    builder: (context, snapshot) => snapshot.data == true
                        ? _toolTile('الاشتراك', Icons.workspace_premium_outlined,
                            const Color(0xFF76542F), () => run(() {
                              final page = SubscriptionOptionsScreen(uid: user.uid);
                              final browse = widget.onBrowse;
                              if (browse != null) {
                                unawaited(browse('SubscriptionOptionsScreen', page));
                              } else {
                                unawaited(Navigator.of(this.context).push<void>(
                                  ThemedPageRoute(page: 'SubscriptionOptionsScreen', builder: (_) => page),
                                ));
                              }
                            }))
                        : const SizedBox.shrink(),
                  ),
              ]),
              const ListTile(title: Text('الألعاب', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 10, children: [
                if (_hasSharedChat)
                  LastChairAvailability(
                    service: _lastChair,
                    builder: (context, global, room) => room == null
                        ? const SizedBox.shrink()
                        : _toolTile('الكرسي الأخير', Icons.chair_alt_outlined,
                            const Color(0xFF6D2238), () => run(_openLastChair)),
                  ),
                _toolTile('بلوت', Icons.style_rounded, const Color(0xFF945A28), () => run(_openBaloot)),
                for (var i = 0; i < games.length; i++)
                  if (_hasSharedChat || (games[i] != RoomGame.bubbles && games[i] != RoomGame.eightBall))
                  _toolTile(_hasSharedChat && games[i] == RoomGame.jackaroo
                      ? 'جاكارو أونلاين' : games[i].title, icons[i], actions[i % actions.length].color, () {
                    if (games[i] == RoomGame.carrom) {
                      run(() => _openCarrom());
                      return;
                    }
                    if (_hasSharedChat) {
                      run(() => unawaited(_openRoomGame(games[i])));
                      return;
                    }
                    final page = GameScreen(gameName: games[i].title, gameIndex: i);
                    run(() {
                      final browse = widget.onBrowse;
                      if (browse != null) {
                        unawaited(browse('GameScreen', page));
                      } else {
                        unawaited(Navigator.of(context).push<void>(ThemedPageRoute(page: 'GameScreen', builder: (_) => page)));
                      }
                    });
                  }),
              ]),
            ],
          ),
        )),
      );
    },
  );

  void _openCarrom() {
    unawaited(Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'LocalCarromScreen',
        builder: (_) => LocalCarromScreen(
          openRoomMatch: _hasSharedChat
              ? () => unawaited(_openRoomGame(RoomGame.carrom))
              : null,
        ),
      ),
    ));
  }

  Future<void> _openRoomGame(RoomGame game, {bool watchOnly = false}) async {
    await _joinRoomPresence();
    if (!mounted || _kicked) return;
    await Navigator.of(context).push<void>(
      ThemedPageRoute(
        page: _jackarooTables.containsKey(game) ? 'JackarooOnlineScreen' : 'RoomGameScreen',
        builder: (_) => _jackarooTables.containsKey(game)
          ? JackarooOnlineScreen(roomId: _roomDocumentId, wild: game == RoomGame.jackarooWild)
          : RoomGameScreen(service: _roomGames[game]!, watchOnly: watchOnly)),
    );
  }

  void _openLastChair() {
    unawaited(Navigator.of(context).push<void>(ThemedPageRoute(page: 'LastChairScreen',
      builder: (_) => LastChairScreen(
        service: _lastChair,
        canHost: () => _currentUser != null && _roomData?['hostId'] == _currentUser?.uid,
        openMic: () async {
          if (_publishingMic && !_micMuted && _voiceService.isJoined) return;
          if (_hasMicSeat) {
            await _toggleMicrophone();
          } else {
            await _takeMicSeat(-1);
          }
        },
      ),
    )));
  }

  Widget _toolTile(String name, IconData icon, Color color, VoidCallback action) => SizedBox(
    width: 76,
    child: InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(13),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Column(children: [
          Ink(
            width: 44, height: 44,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: Colors.white, size: 23),
          ),
          const SizedBox(height: 6),
          Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      ),
    ),
  );

  Future<String?> _pickKissPartner(String sender) async {
    final seated = _seatAudioParticipants.where((member) {
      final seen = member['lastSeenAt'] ?? _seenParticipants[member['uid']];
      return member['uid'] != sender &&
          (member['displaySeatIndex'] ?? member['seatIndex']) is int &&
          seen is Timestamp &&
          DateTime.now().difference(seen.toDate()).inSeconds < 100;
    }).toList();
    if (seated.isEmpty) {
      _notifyRoom('تحتاج البوسة المزدوجة إلى عضو آخر على المايك.');
      return null;
    }
    if (seated.length == 1) return seated.single['uid'] as String;
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('اختر مايك البوسة المزدوجة')),
              for (final member in seated)
                ListTile(
                  leading: RoomMemberAvatar(url: member['photoUrl'] as String?),
                  title: Text(member['displayName'] as String? ?? 'عضو همس الخليج'),
                  onTap: () => Navigator.pop(sheet, member['uid'] as String),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _emojiSheet() async {
    if (_sendingReaction || _kicked) return;
    final reaction = await showModalBottomSheet<RoomReaction>(
      context: context,
      backgroundColor: const Color(0xFF101929),
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 420),
      builder: (_) => RoomReactionPicker(
        freePacks: _reactionFreePacks,
        subscription: _appearanceSubscription,
      ),
    );
    if (!mounted || reaction == null || _sendingReaction || _kicked) return;
    if(_blockReveal()) return;
    if (!_hasMicSeat) {
      _notifyRoom('اجلس على المايك أولاً لإظهار الفيس على مقعدك.');
      return;
    }
    final user = _currentUser;
    final name = _presenceName;
    if (user == null || name == null || _roomMessages == null) {
      _notifyRoom('تعذّر إرسال الفيس. انتظر اتصال الروم ثم حاول مرة أخرى.');
      return;
    }
    _sendingReaction = true;
    try {
      final target = reaction.isDoubleKiss ? await _pickKissPartner(user.uid) : null;
      if (!mounted || _kicked || !_hasMicSeat || (reaction.isDoubleKiss && target == null)) {
        return;
      }
      await _roomRef.collection('reactions').add({
        'kind': 'reaction',
        'senderId': user.uid,
        'senderName': name,
        'reactionPack': reaction.pack,
        'reactionSticker': reaction.sticker,
        if (target != null) 'targetId': target,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      if (mounted) _notifyRoom('تعذّر إرسال الفيس. تحقق من الباقة والاتصال.');
    } finally {
      _sendingReaction = false;
    }
  }

  Future<void> _showRoomSettings() async {
    final canEdit = _canEditRoom;
    if (!canEdit && !_canReviewMic) return;
    final titleController = TextEditingController(
      text: (_roomData?['title'] as String?) ?? widget.roomName,
    );
    final descriptionController = TextEditingController(
      text: (_roomData?['description'] as String?) ?? '',
    );
    final savedPhoto = _roomData?['photoBytes'];
    Uint8List? photo = savedPhoto is Blob ? savedPhoto.bytes : null;
    var photoUrl = _roomData?['photoUrl'] as String?;
    var photoChanged = false;
    var pickingPhoto = false;
    var category = (_roomData?['category'] as String?) ?? 'عام';
    var visibility = (_roomData?['visibility'] as String?) ?? 'public';
    var micMode = (_roomData?['micMode'] as String?) ?? 'approval';
    var allowSeatMoves = _allowSeatMoves;
    var seatCount = (_roomData?['seatCount'] as int?) ?? 12;
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 8,
            ),
            contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            titlePadding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
            title: Row(
              children: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: Text(canEdit ? 'إلغاء' : 'تم'),
                ),
                const Expanded(
                  child: Text(
                    'إعدادات الغرفة',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                if (canEdit)
                  FilledButton(
                    onPressed: saving || pickingPhoto
                        ? null
                        : () async {
                            final title = titleController.text.trim();
                            final description = descriptionController.text
                                .trim();
                            if (title.length < 3 || title.length > 40) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'اسم الغرفة يجب أن يكون بين 3 و40 حرفاً.',
                                  ),
                                ),
                              );
                              return;
                            }
                            if (description.length > 160) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('الوصف طويل جداً.'),
                                ),
                              );
                              return;
                            }
                            setDialogState(() => saving = true);
                            try {
                              if (seatCount <
                                  ((_roomData?['seatCount'] as int?) ?? 12)) {
                                final activeParticipants = await _roomRef
                                    .collection('participants')
                                    .get();
                                final now = DateTime.now();
                                final seatsBeyondNewCapacity =
                                    activeParticipants.docs.where((doc) {
                                      final data = doc.data();
                                      final lastSeen = data['lastSeenAt'];
                                      final claimedSeat = data['seatIndex'];
                                      final displaySeat =
                                          data['displaySeatIndex'];
                                      return lastSeen is Timestamp &&
                                          now
                                                  .difference(lastSeen.toDate())
                                                  .inSeconds <=
                                              100 &&
                                          ((claimedSeat is int &&
                                                  claimedSeat >= seatCount) ||
                                              (displaySeat is int &&
                                                  displaySeat >= seatCount));
                                    });
                                if (seatsBeyondNewCapacity.isNotEmpty) {
                                  throw StateError(
                                    'لا يمكن تقليل المقاعد قبل إخلاء المقاعد الأعلى.',
                                  );
                                }
                              }
                              await _roomRef.update({
                                'title': title,
                                'description': description,
                                'category': category,
                                'visibility': visibility,
                                'micMode': micMode,
                                'allowSeatMoves': allowSeatMoves,
                                'seatCount': seatCount,
                                if (photoChanged) ...{
                                  'photoBytes': photo == null
                                      ? FieldValue.delete()
                                      : Blob(photo!),
                                  'photoUrl': FieldValue.delete(),
                                },
                                'updatedAt': FieldValue.serverTimestamp(),
                              });
                              if (!dialogContext.mounted) return;
                              Navigator.pop(dialogContext);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم حفظ إعدادات الغرفة.'),
                                  ),
                                );
                              }
                            } catch (error) {
                              if (dialogContext.mounted)
                                setDialogState(() => saving = false);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('تعذر حفظ الإعدادات: $error'),
                                  ),
                                );
                              }
                            }
                          },
                    child: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('حفظ'),
                  )
                else
                  const SizedBox(width: 64),
              ],
            ),
            content: SizedBox(
              width: 600,
              height: math.min(
                600,
                MediaQuery.sizeOf(dialogContext).height * .72,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canEdit) ...[
                      TextField(
                        controller: titleController,
                        maxLength: 40,
                        decoration: const InputDecoration(
                          labelText: 'اسم الغرفة',
                        ),
                      ),
                      TextField(
                        controller: descriptionController,
                        maxLength: 160,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'وصف الغرفة',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          RoomThumbnail(
                            bytes: photo,
                            url: photoUrl,
                            size: 54,
                            color: const Color(0xFF315061),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                              ),
                              label: Text(
                                pickingPhoto
                                    ? 'جارٍ تجهيز الصورة…'
                                    : 'صورة الغرفة',
                              ),
                              onPressed: saving || pickingPhoto
                                  ? null
                                  : () async {
                                      setDialogState(() => pickingPhoto = true);
                                      try {
                                        final picked = await pickRoomPhoto(
                                          preserveAnimation: true,
                                        );
                                        if (picked == null ||
                                            !dialogContext.mounted)
                                          return;
                                        setDialogState(() {
                                          photo = picked;
                                          photoUrl = null;
                                          photoChanged = true;
                                        });
                                      } catch (error) {
                                        if (dialogContext.mounted && mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    error is FormatException
                                                        ? error.message
                                                        : 'تعذّر فتح هذه الصورة على جهازك. جرّب صورة أخرى.',
                                                  ),
                                                ),
                                              );
                                        }
                                      } finally {
                                        if (dialogContext.mounted)
                                          setDialogState(
                                            () => pickingPhoto = false,
                                          );
                                      }
                                    },
                            ),
                          ),
                          if (photo != null || photoUrl != null)
                            IconButton(
                              tooltip: 'إزالة صورة الروم',
                              onPressed: saving || pickingPhoto
                                  ? null
                                  : () => setDialogState(() {
                                      photo = null;
                                      photoUrl = null;
                                      photoChanged = true;
                                    }),
                              icon: const Icon(Icons.close),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: category,
                        decoration: const InputDecoration(labelText: 'التصنيف'),
                        items: const ['عام', 'تعـارف', 'مجالس', 'هدوء', 'ألعاب']
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value != null)
                                  setDialogState(() => category = value);
                              },
                      ),
                      DropdownButtonFormField<int>(
                        value: seatCount,
                        decoration: const InputDecoration(
                          labelText: 'عدد المقاعد',
                        ),
                        items: const [8, 10, 12, 14, 16, 20, 24]
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text('$value مقعد'),
                              ),
                            )
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value != null)
                                  setDialogState(() => seatCount = value);
                              },
                      ),
                      DropdownButtonFormField<String>(
                        value: micMode,
                        decoration: const InputDecoration(
                          labelText: 'من يمكنه الجلوس',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'approval',
                            child: Text('طلب مقعد — بموافقة المضيف'),
                          ),
                          DropdownMenuItem(
                            value: 'open',
                            child: Text('مفتوح للجميع'),
                          ),
                        ],
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value != null)
                                  setDialogState(() => micMode = value);
                              },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('السماح بالتنقّل بين مقاعد المايك'),
                        subtitle: const Text(
                          'من صعد للمايك يستطيع الضغط على أي مقعد فارغ للانتقال إليه.',
                        ),
                        value: allowSeatMoves,
                        onChanged: saving
                            ? null
                            : (value) =>
                                  setDialogState(() => allowSeatMoves = value),
                      ),
                      DropdownButtonFormField<String>(
                        value: visibility,
                        decoration: const InputDecoration(
                          labelText: 'قفل الغرفة',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'public',
                            child: Text('عامة'),
                          ),
                          DropdownMenuItem(
                            value: 'private',
                            child: Text('خاصة — للمالك حالياً'),
                          ),
                        ],
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value != null)
                                  setDialogState(() => visibility = value);
                              },
                      ),
                      if (_roomData?['visibility'] == 'private')
                        ListTile(
                          leading: const Icon(Icons.person_add_alt_outlined),
                          title: const Text('إدارة دعوات الغرفة الخاصة'),
                          onTap: saving ? null : _showInviteMemberDialog,
                        ),
                      ListTile(
                        leading: const Icon(Icons.lock_outline_rounded),
                        title: const Text('المقاعد والأقفال'),
                        onTap: saving ? null : _showSeatLocks,
                      ),
                      const Divider(),
                    ],
                    ListTile(
                      leading: const Icon(Icons.people_outline_rounded),
                      title: const Text('الأعضاء'),
                      onTap: saving
                          ? null
                          : () => _showRoomRoster(fromSettings: true),
                    ),
                    if (_hasSharedChat && _canReviewMic)
                      ListTile(
                        leading: const Icon(Icons.record_voice_over_outlined),
                        title: const Text('طلبات الصعود للمايك'),
                        onTap: saving ? null : _showMicRequests,
                      ),
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings_outlined),
                      title: const Text('المشرفون'),
                      onTap: saving
                          ? null
                          : () => _showRoomRoster(
                              filter: 'المشرفون',
                              fromSettings: true,
                            ),
                    ),
                    if (_myRole.index >= RoomRole.moderator.index ||
                        _staffCan(StaffPermission.unmute))
                      ListTile(
                        leading: const Icon(Icons.mic_off_outlined),
                        title: const Text('المكتومون'),
                        onTap: saving
                            ? null
                            : () => _showRoomRoster(
                                filter: 'المكتومون',
                                fromSettings: true,
                              ),
                      ),
                    if (_myRole.index >= RoomRole.moderator.index ||
                        _staffCan(StaffPermission.unkick))
                      ListTile(
                        leading: const Icon(Icons.block_outlined),
                        title: const Text('القائمة السوداء'),
                        onTap: saving
                            ? null
                            : () => _showRoomRoster(
                                filter: 'القائمة السوداء',
                                fromSettings: true,
                              ),
                      ),
                  ],
                ),
              ),
            ),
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
                  if (uid.isEmpty || uid.length > 128 || uid.contains('/') || uid == '.' || uid == '..' || ownerId == null) {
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
                    await RoomService().shareWithFriend(_roomDocumentId, uid);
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

  void _inviteToRoom() {
    if (!_canShareRoom) return;
    unawaited(_roomData?['visibility'] == 'private'
        ? _showInviteMemberDialog()
        : _shareRoom());
  }

  Future<void> _shareRoom() async {
    final friends = FriendsService();
    final profiles = <String, Future<Map<String, dynamic>?>>{};
    final stream = friends.watchFriends();
    final peer = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(child: Column(children: [
          const ListTile(title: Text('مشاركة الروم مع الأصدقاء')),
          Expanded(child: StreamBuilder(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الأصدقاء.'));
              final docs = snapshot.data?.docs;
              if (docs == null) return const Center(child: CircularProgressIndicator());
              if (docs.isEmpty) return const Center(child: Text('لا يوجد أصدقاء للمشاركة معهم.'));
              return ListView.builder(
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final uid = docs[index].id;
                  return FutureBuilder(
                    future: profiles.putIfAbsent(uid, () => friends.loadPublicProfile(uid)),
                    builder: (context, profile) {
                      final name = profile.data?['displayName'] as String? ?? 'صديق';
                      final photo = profile.data?['photoUrl'] as String?;
                      return ListTile(
                        leading: CircleAvatar(
                          foregroundImage: photo != null && photo.isNotEmpty ? NetworkImage(photo) : null,
                          child: const Icon(Icons.person_outline),
                        ),
                        title: Text(name),
                        trailing: const Icon(Icons.send_rounded),
                        onTap: () => Navigator.pop(sheet, uid),
                      );
                    },
                  );
                },
              );
            },
          )),
        ])),
      ),
    );
    if (!mounted || peer == null) return;
    try {
      await RoomService().shareWithFriend(_roomDocumentId, peer);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('وصلت مشاركة الروم إلى إشعارات الغرف عند صديقك.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال مشاركة الروم.')),
      );
    }
  }

  Future<void> _supportRoom(bool support) async {
    try {
      await RoomService().setSupport(_roomDocumentId, support);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(support ? 'تم دعم الروم' : 'تم إلغاء دعم الروم')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحديث دعم الروم.')),
      );
    }
  }

  void _roomMenu() => showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF073A48),
    builder: (ctx) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(
        leading: const Icon(Icons.apps_rounded, color: aqua),
        title: const Text('الأدوات والألعاب'),
        onTap: () { Navigator.pop(ctx); _toolsSheet(); },
      ),
      if (_hasSharedChat && _roomData?['active'] == true)
        FutureBuilder<IdTokenResult>(
          future: _lastChairOwner,
          builder: (context, snapshot) => snapshot.data?.claims?['roqksaOwner'] == true
              ? LastChairRoomSetting(service: _lastChair, name: widget.roomName)
              : const SizedBox.shrink(),
        ),
      if (_currentUser case final User user)
        StreamBuilder<bool>(
          stream: _appearanceVisible,
          builder: (context, snapshot) => snapshot.data == true && !snapshot.hasError
              ? ListTile(
                  leading: const Icon(Icons.palette_outlined, color: aqua),
                  title: const Text('تغيير الشكل'),
                  trailing: const Icon(Icons.workspace_premium_outlined),
                  onTap: () {
                    Navigator.pop(ctx);
                    final page = RoomAppearanceScreen(uid: user.uid);
                    final browse = widget.onBrowse;
                    if (browse != null) {
                      unawaited(browse('RoomAppearanceScreen', page));
                    } else {
                      unawaited(Navigator.of(this.context).push<void>(
                        ThemedPageRoute(page: 'RoomAppearanceScreen', builder: (_) => page),
                      ));
                    }
                  },
                )
              : const SizedBox.shrink(),
        ),
      if (_currentUser != null && _roomData?['active'] == true &&
          (_roomData?['visibility'] == 'public' || _roomData?['hostId'] == _currentUser?.uid))
        ListTile(
          leading: const Icon(Icons.ios_share_rounded, color: aqua),
          title: const Text('مشاركة الروم مع الأصدقاء'),
          onTap: () { Navigator.pop(ctx); _shareRoom(); },
        ),
      if (_currentUser != null && _roomData != null)
        ListTile(
          leading: const Icon(Icons.flag_outlined, color: aqua),
          title: const Text('الإبلاغ عن الروم'),
          onTap: () {
            Navigator.pop(ctx);
            unawaited(openSafetyReport(context, targetId: _roomDocumentId, targetKind: 'room',
              targetName: _roomData?['title'] as String? ?? widget.roomName));
          },
        ),
      if (_currentUser case final User user)
        if (_roomData?['visibility'] == 'public' && _roomData?['active'] == true)
          StreamBuilder<bool>(
            stream: RoomService().watchSupport(_roomDocumentId, user.uid),
            builder: (context, snapshot) {
              final supported = snapshot.data == true;
              return ListTile(
                leading: Icon(supported ? Icons.favorite : Icons.favorite_border, color: aqua),
                title: Text(supported ? 'إلغاء دعم الروم' : 'دعم الروم'),
                onTap: !snapshot.hasData || snapshot.hasError ? null : () {
                  Navigator.pop(ctx);
                  _supportRoom(!supported);
                },
              );
            },
          ),
      if (_staffCan(StaffPermission.closeRoom))
        ListTile(
          leading: const Icon(Icons.block, color: Colors.redAccent),
          title: const Text('إغلاق الروم'),
          onTap: () { Navigator.pop(ctx); unawaited(_closeRoomForModeration()); },
        ),
      if (_staffCan(StaffPermission.pinRoom) && _roomData?['visibility'] == 'public')
        ListTile(
          leading: const Icon(Icons.push_pin_outlined, color: aqua),
          title: Text(_roomData?['staffPinned'] == true ? 'إلغاء تثبيت الروم في الشائع' : 'تثبيت الروم في الشائع'),
          onTap: () {
            Navigator.pop(ctx);
            unawaited(_setRoomPin(_roomData?['staffPinned'] != true));
          },
        ),
      ListTile(
        leading: const Icon(Icons.info_outline, color: aqua),
        title: const Text('معلومات الغرفة'),
        onTap: () { Navigator.pop(ctx); _showRoomDetails(); },
      ),
    ]))));
}

class _EmptyRoomSeatBorder extends CustomPainter {
  const _EmptyRoomSeatBorder({required this.primary});

  final bool primary;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2 - 1;
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = primary ? const Color(0xFFD2A65D) : const Color(0x72E7DCE8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    if (primary) {
      canvas.drawCircle(center, radius, paint);
    } else {
      final rim = Rect.fromCircle(center: center, radius: radius);
      for (var segment = 0; segment < 16; segment++) {
        canvas.drawArc(rim, segment * math.pi / 8, math.pi / 14, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_EmptyRoomSeatBorder oldDelegate) =>
      oldDelegate.primary != primary;
}

class _RoomBackdrop extends StatelessWidget {
  const _RoomBackdrop({required this.design, required this.surface});

  final int design;
  final Color surface;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
    Image.asset(
      RoomAppearance.backdrop(design),
      fit: BoxFit.cover,
      alignment: Alignment.center,
      excludeFromSemantics: true,
    ),
    DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [surface.withValues(alpha: .14), Colors.transparent, surface.withValues(alpha: .92)],
          stops: const [0, .56, 1],
        ),
      ),
    ),
  ]);
}
