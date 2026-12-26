import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';

import 'web_room_voice_stub.dart'
    if (dart.library.js_interop) 'web_room_voice.dart';

enum RoomVoiceEcho { off, artist, poet }

/// Agora RTC session. The certificate stays on Cloudflare; only a short-lived
/// token is returned after the Worker verifies the signed-in Firebase user.
class AgoraVoiceService {
  AgoraVoiceService({this.allianceChallengeId, this.royalConvoyId});

  final String? allianceChallengeId;
  final String? royalConvoyId;
  static const String _tokenUrl = 'https://roqksa-agora.j222j2222.workers.dev/';
  RtcEngine? _engine;
  WebRoomVoice? _webVoice;
  WebRoomVoice? _preparedWebVoice;
  bool _joined = false;
  bool _roomAudioMuted = false;
  Set<int> _moderatedUids = {};
  bool _renewingToken = false;
  bool _publishing = false;
  String _tokenRole = 'listener';
  bool get isJoined => _joined;
  VoidCallback? onAudioInterrupted;

  static int rtcUidFor(String firebaseUid) {
    final digest = sha256.convert(utf8.encode(firebaseUid));
    final uid =
        ByteData.sublistView(Uint8List.fromList(digest.bytes)).getUint32(0) &
        0x7fffffff;
    return uid == 0 ? 1 : uid;
  }

  Future<Map<String, dynamic>> _requestRtcToken(
    String channelName,
    String role,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('يجب تسجيل الدخول إلى حسابك أولاً.');
    final idToken = await user.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw StateError('تعذر التحقق من تسجيل الدخول.');
    }
    final challengeId = allianceChallengeId;
    final response = await http.post(
      Uri.parse(
        royalConvoyId != null ? '${_tokenUrl}royal-convoy/voice' :
        challengeId == null ? _tokenUrl : '${_tokenUrl}alliances/voice',
      ),
      headers: {
        'Authorization': 'Bearer $idToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'channelName': channelName,
        'role': role,
        if (challengeId != null) 'id': challengeId,
        if (royalConvoyId != null) 'raidId': royalConvoyId,
      }),
    );
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw StateError(
        'استجابة خادم الصوت غير مفهومة. رمز الخطأ: ${response.statusCode}',
      );
    }
    if (response.statusCode != 200) {
      throw StateError(
        data['error']?.toString() ??
            'فشل إصدار رمز الصوت. رمز الخطأ: ${response.statusCode}',
      );
    }
    if (data['channelName'] != channelName) {
      throw StateError('أعاد خادم الصوت قناة غير مطابقة للغرفة.');
    }
    if (role == 'listener' && data['role'] != role) {
      throw StateError('خدمة الصوت لا تدعم وضع الاستماع حالياً.');
    }
    return data;
  }

  Future<void> _renewRtcToken(
    Object session,
    String channelName,
    Future<void> Function(String) renew,
  ) async {
    bool isCurrent() =>
        identical(_engine, session) || identical(_webVoice, session);
    if (_renewingToken || !isCurrent() || !_joined) return;
    _renewingToken = true;
    try {
      final role = _tokenRole;
      final data = await _requestRtcToken(channelName, role);
      if (!isCurrent() || !_joined || role != _tokenRole) return;
      final token = data['token'];
      if (token is! String || token.isEmpty) {
        throw StateError('لم يصل رمز صوت جديد من الخادم.');
      }
      await renew(token);
    } catch (error) {
      debugPrint('Agora token renewal failed: $error');
      rethrow;
    } finally {
      _renewingToken = false;
    }
  }

  void preparePlayback() {
    if (!kIsWeb) return;
    if (_webVoice case final WebRoomVoice voice) {
      voice.resume();
      return;
    }
    try {
      final prepared = _preparedWebVoice;
      if (prepared == null) {
        _preparedWebVoice = WebRoomVoice();
      } else {
        prepared.resume();
      }
    } catch (error) {
      debugPrint('Agora web audio preparation failed: $error');
    }
  }

  Future<void> join({
    required String channelName,
    bool roomAudioMuted = false,
    bool seated = false,
    required ValueChanged<int> onRemoteUserJoined,
    required ValueChanged<int> onRemoteUserLeft,
    required VoidCallback onLocalJoin,
    required ValueChanged<ConnectionStateType> onConnectionStateChanged,
    required void Function(int uid, double level) onSpeechDetected,
  }) async {
    if (_joined) return;
    final role = seated ? 'speaker' : 'listener';
    if (channelName.isEmpty || channelName.length > 64) {
      throw ArgumentError.value(
        channelName,
        'channelName',
        'Invalid Agora channel name',
      );
    }
    if (kIsWeb) {
      final session = _preparedWebVoice ?? WebRoomVoice();
      _preparedWebVoice = null;
      if (_webVoice != null) {
        try {
          await leave();
        } catch (error) {
          debugPrint('Agora previous web session cleanup failed: $error');
        }
      }
      _roomAudioMuted = roomAudioMuted;
      _tokenRole = role;
      await _joinWeb(
        session: session,
        channelName: channelName,
        roomAudioMuted: roomAudioMuted,
        onRemoteUserJoined: onRemoteUserJoined,
        onRemoteUserLeft: onRemoteUserLeft,
        onLocalJoin: onLocalJoin,
        onConnectionStateChanged: onConnectionStateChanged,
        onSpeechDetected: onSpeechDetected,
      );
      return;
    }
    if (_engine != null) await leave();
    _roomAudioMuted = roomAudioMuted;
    _tokenRole = role;
    final data = await _requestRtcToken(channelName, role);
    final appId = data['appId'] as String;
    final token = data['token'] as String;
    final uid = (data['uid'] as num).toInt();
    final engine = createAgoraRtcEngine();
    _engine = engine;
    final connected = Completer<void>();
    try {
      await engine.initialize(
        RtcEngineContext(
          appId: appId,
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ),
      );
      await engine.enableAudio();
      await engine.enableLocalAudio(false);
      try {
        await engine.setAudioProfile(
          profile: AudioProfileType.audioProfileMusicHighQuality,
        );
      } catch (error) {
        debugPrint('Agora music audio profile unavailable: $error');
      }
      engine.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (connection, elapsed) {
            if (!identical(_engine, engine)) return;
            if (!connected.isCompleted) connected.complete();
            _joined = true;
            onLocalJoin();
            onConnectionStateChanged(
              ConnectionStateType.connectionStateConnected,
            );
          },
          onConnectionStateChanged: (connection, state, reason) {
            if (!identical(_engine, engine)) return;
            if (state == ConnectionStateType.connectionStateConnected) {
              _joined = true;
            } else if (state == ConnectionStateType.connectionStateFailed ||
                state == ConnectionStateType.connectionStateDisconnected) {
              _joined = false;
            }
            onConnectionStateChanged(state);
          },
          onRejoinChannelSuccess: (connection, elapsed) {
            if (!identical(_engine, engine)) return;
            _joined = true;
            onConnectionStateChanged(
              ConnectionStateType.connectionStateConnected,
            );
          },
          onAudioVolumeIndication:
              (connection, speakers, speakerNumber, totalVolume) {
                if (!identical(_engine, engine) || !_joined) return;
                for (final speaker in speakers) {
                  final speakerUid = speaker.uid;
                  final volume = speaker.volume ?? 0;
                  if (speakerUid == null || volume <= 15) continue;
                  final reportingUid = speakerUid == 0 ? uid : speakerUid;
                  if (!_moderatedUids.contains(reportingUid))
                    onSpeechDetected(
                      reportingUid,
                      (volume / 255).clamp(0.0, 1.0).toDouble(),
                    );
                }
              },
          onUserJoined: (connection, remoteUid, elapsed) async {
            onRemoteUserJoined(remoteUid);
            if (_moderatedUids.contains(remoteUid)) {
              try {
                await engine.muteRemoteAudioStream(uid: remoteUid, mute: true);
              } catch (error) {
                debugPrint('Agora could not mute a moderated speaker: $error');
              }
            }
          },
          onUserOffline: (connection, remoteUid, reason) =>
              onRemoteUserLeft(remoteUid),
          onTokenPrivilegeWillExpire: (connection, token) async {
            try {
              await _renewRtcToken(engine, channelName, engine.renewToken);
            } catch (error) {
              debugPrint(
                'Agora token is near expiry and renewal failed: $error',
              );
            }
          },
          onRequestToken: (connection) async {
            try {
              await _renewRtcToken(engine, channelName, engine.renewToken);
            } catch (error) {
              debugPrint(
                'Agora requested a new token but renewal failed: $error',
              );
            }
          },
        ),
      );
      await engine.joinChannel(
        token: token,
        channelId: channelName,
        uid: uid,
        options: const ChannelMediaOptions(
          autoSubscribeAudio: true,
          publishMicrophoneTrack: false,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );
      await connected.future.timeout(const Duration(seconds: 15));
      if (_roomAudioMuted) await engine.muteAllRemoteAudioStreams(true);
      try {
        await engine.enableAudioVolumeIndication(
          interval: 200,
          smooth: 3,
          reportVad: false,
        );
      } catch (error) {
        debugPrint('Agora volume indication unavailable: $error');
      }
    } catch (_) {
      _engine = null;
      _joined = false;
      await engine.release();
      rethrow;
    }
  }

  Future<void> _joinWeb({
    required WebRoomVoice session,
    required String channelName,
    required bool roomAudioMuted,
    required ValueChanged<int> onRemoteUserJoined,
    required ValueChanged<int> onRemoteUserLeft,
    required VoidCallback onLocalJoin,
    required ValueChanged<ConnectionStateType> onConnectionStateChanged,
    required void Function(int uid, double level) onSpeechDetected,
  }) async {
    _webVoice = session;
    var firstConnection = true;
    try {
      final data = await _requestRtcToken(channelName, _tokenRole);
      await session.setModeratedSpeakers(_moderatedUids);
      await session.connect(
        appId: data['appId'] as String,
        channel: channelName,
        token: data['token'] as String,
        uid: (data['uid'] as num).toInt(),
        roomAudioMuted: roomAudioMuted,
        onRemoteJoined: onRemoteUserJoined,
        onRemoteLeft: onRemoteUserLeft,
        onSpeech: (uid, level) {
          if (!_moderatedUids.contains(uid)) onSpeechDetected(uid, level);
        },
        onState: (state) {
          if (!identical(_webVoice, session)) return;
          switch (state) {
            case 'AUDIO_INTERRUPTED':
              onAudioInterrupted?.call();
            case 'CONNECTED':
              _joined = true;
              if (firstConnection) {
                firstConnection = false;
                onLocalJoin();
              }
              onConnectionStateChanged(
                ConnectionStateType.connectionStateConnected,
              );
            case 'RECONNECTING':
              onConnectionStateChanged(
                ConnectionStateType.connectionStateReconnecting,
              );
            case 'DISCONNECTED':
              _joined = false;
              onConnectionStateChanged(
                ConnectionStateType.connectionStateFailed,
              );
          }
        },
        onTokenNeeded: () async {
          try {
            await _renewRtcToken(session, channelName, session.renewToken);
          } catch (error) {
            debugPrint('Agora web token renewal failed: $error');
          }
        },
      );
      await session.setModeratedSpeakers(_moderatedUids);
    } catch (_) {
      _webVoice = null;
      _joined = false;
      try {
        await session.close();
      } catch (error) {
        debugPrint('Agora web audio cleanup failed: $error');
      }
      rethrow;
    }
  }

  void startImprov(void Function(String) report,int milliseconds) {
    final web=_webVoice;
    if(web==null || !_publishing || hiddenEffect!=null) { report('unavailable'); return; }
    try { web.startImprov(report,milliseconds); } catch (_) { report('unavailable'); }
  }

  void stopImprov() {
    try { _webVoice?.stopImprov(); } catch (_) {}
  }

  double truthPitch(int uid){
    if(!_joined || _moderatedUids.contains(uid))return -1;
    try{return _webVoice?.truthPitch(uid) ?? -1;}catch(_){return -1;}
  }
  void truthChime(){
    try{_webVoice?.truthChime();}catch(_){}
  }
  void clearTruth(){
    try{_webVoice?.clearTruth();}catch(_){}
  }

  String? hiddenEffect;
  bool _hadHiddenEffect = false;

  Future<void> startMicrophone(String channelName) async {
    if (!_joined) throw StateError('الصوت غير متصل.');
    if (_publishing) return;
    final web = _webVoice;
    final engine = _engine;
    if (engine != null && !(await Permission.microphone.request()).isGranted) {
      throw StateError('لم يتم السماح باستخدام الميكروفون.');
    }
    if (!_joined || !identical(_webVoice, web) || !identical(_engine, engine)) {
      throw StateError('تم إغلاق الصوت.');
    }
    if (_tokenRole != 'speaker') {
      final data = await _requestRtcToken(channelName, 'speaker');
      final token = data['token'] as String;
      if (!_joined ||
          !identical(_webVoice, web) ||
          !identical(_engine, engine)) {
        throw StateError('تم إغلاق الصوت.');
      }
      _tokenRole = 'speaker';
      try {
        if (web != null) {
          await web.renewToken(token);
        } else {
          await engine!.renewToken(token);
        }
      } catch (_) {
        _tokenRole = 'listener';
        rethrow;
      }
    }
    if (!_joined || !identical(_webVoice, web) || !identical(_engine, engine)) {
      throw StateError('تم إغلاق الصوت.');
    }
    if (web != null) {
      final effect = hiddenEffect;
      if (effect == null) {
        await web.startMicrophone();
      } else {
        await web.startHiddenMicrophone(effect);
      }
    } else {
      await engine!.enableLocalAudio(true);
      try {
        if (hiddenEffect != null || _hadHiddenEffect) {
          await engine.setAudioEffectPreset(switch (hiddenEffect) {
            'deep' => AudioEffectPreset.voiceChangerEffectUncle,
            'robot' => AudioEffectPreset.pitchCorrection,
            'echo' => AudioEffectPreset.roomAcousticsVocalConcert,
            null => AudioEffectPreset.audioEffectOff,
            _ => throw StateError('مؤثر غير صالح'),
          });
          _hadHiddenEffect = hiddenEffect != null;
        }
        await engine.updateChannelMediaOptions(
          const ChannelMediaOptions(publishMicrophoneTrack: true),
        );
        await engine.muteLocalAudioStream(false);
      } catch (_) {
        await engine.enableLocalAudio(false);
        rethrow;
      }
    }
    _publishing = true;
  }

  Future<void> recoverMicrophone() async {
    final web = _webVoice;
    if (web == null || !_joined || !_publishing) return;
    try {
      await web.recoverMicrophone();
    } catch (_) {
      if (identical(_webVoice, web)) _publishing = false;
      rethrow;
    }
  }

  Future<void> stopMicrophone() async {
    if (!_publishing) return;
    _publishing = false;
    _tokenRole = 'listener';
    final web = _webVoice;
    if (web != null) {
      await web.stopMicrophone();
      return;
    }
    final engine = _engine;
    if (engine == null) return;
    try {
      await engine.muteLocalAudioStream(true);
      await engine.updateChannelMediaOptions(
        const ChannelMediaOptions(publishMicrophoneTrack: false),
      );
    } finally {
      await engine.enableLocalAudio(false);
    }
  }

  Future<void> setNoiseIsolation(bool enabled) async {
    if (!_publishing) throw StateError('الميكروفون غير متصل.');
    final web = _webVoice;
    if (web != null) {
      await web.setNoiseIsolation(enabled);
      return;
    }
    await _engine!.setAINSMode(
      enabled: enabled,
      mode: AudioAinsMode.ainsModeBalanced,
    );
  }

  Future<void> setEcho(RoomVoiceEcho echo) async {
    if (hiddenEffect != null) throw StateError('المؤثر ثابت أثناء اللعبة');
    if (!_publishing) throw StateError('الميكروفون غير متصل.');
    final web = _webVoice;
    if (web != null) {
      await web.setEcho(echo.name);
      return;
    }
    await _engine!.setAudioEffectPreset(switch (echo) {
      RoomVoiceEcho.off => AudioEffectPreset.audioEffectOff,
      RoomVoiceEcho.artist => AudioEffectPreset.roomAcousticsStudio,
      RoomVoiceEcho.poet => AudioEffectPreset.roomAcousticsVocalConcert,
    });
  }

  Future<void> setMicrophoneMuted(bool muted) async {
    final web = _webVoice;
    if (web != null && _joined) {
      await web.setMicrophoneMuted(muted);
      return;
    }
    final engine = _engine;
    if (engine == null || !_joined) return;
    await engine.muteLocalAudioStream(muted);
  }

  Future<void> setModeratedSpeakers(Set<int> uids) async {
    final previous = _moderatedUids;
    _moderatedUids = uids;
    if (!_joined) return;
    final web = _webVoice;
    if (web != null) {
      await web.setModeratedSpeakers(uids);
      return;
    }
    final engine = _engine;
    if (engine == null || _roomAudioMuted) return;
    for (final uid in {...uids, ...previous}) {
      await engine.muteRemoteAudioStream(uid: uid, mute: uids.contains(uid));
    }
  }

  Future<void> setRoomAudioMuted(bool muted) async {
    _roomAudioMuted = muted;
    final web = _webVoice;
    if (web != null && _joined) {
      await web.setRoomAudioMuted(muted);
      return;
    }
    final engine = _engine;
    if (engine == null || !_joined) return;
    await engine.muteAllRemoteAudioStreams(muted);
    if (!muted) await setModeratedSpeakers(_moderatedUids);
  }

  Future<void> leave() async {
    final engine = _engine;
    final web = _webVoice;
    final preparedWeb = _preparedWebVoice;
    _engine = null;
    _webVoice = null;
    _preparedWebVoice = null;
    _joined = false;
    _publishing = false;
    if (preparedWeb != null) await preparedWeb.close();
    if (web != null) await web.close();
    if (engine == null) return;
    try {
      await engine.leaveChannel();
    } finally {
      await engine.release();
    }
  }
}
