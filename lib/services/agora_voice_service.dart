import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';

/// Agora RTC session. The certificate stays on Cloudflare; only a short-lived
/// token is returned after the Worker verifies the signed-in Firebase user.
class AgoraVoiceService {
  static const String _tokenUrl = 'https://roqksa-agora.j222j2222.workers.dev/';
  RtcEngine? _engine;
  bool _joined = false;
  bool _renewingToken = false;
  bool get isJoined => _joined;

  static int rtcUidFor(String firebaseUid) {
    final digest = sha256.convert(utf8.encode(firebaseUid));
    final uid = ByteData.sublistView(Uint8List.fromList(digest.bytes)).getUint32(0) & 0x7fffffff;
    return uid == 0 ? 1 : uid;
  }

  Future<Map<String, dynamic>> _requestRtcToken(String channelName) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('يجب تسجيل الدخول إلى حسابك أولاً.');
    final idToken = await user.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw StateError('تعذر التحقق من تسجيل الدخول.');
    }
    final response = await http.post(
      Uri.parse(_tokenUrl),
      headers: {
        'Authorization': 'Bearer $idToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'channelName': channelName}),
    );
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw StateError('استجابة خادم الصوت غير مفهومة. رمز الخطأ: ${response.statusCode}');
    }
    if (response.statusCode != 200) {
      throw StateError(data['error']?.toString() ??
          'فشل إصدار رمز الصوت. رمز الخطأ: ${response.statusCode}');
    }
    if (data['channelName'] != channelName) {
      throw StateError('أعاد خادم الصوت قناة غير مطابقة للغرفة.');
    }
    return data;
  }

  Future<void> _renewRtcToken(RtcEngine engine, String channelName) async {
    if (_renewingToken || !identical(_engine, engine) || !_joined) return;
    _renewingToken = true;
    try {
      final data = await _requestRtcToken(channelName);
      if (!identical(_engine, engine) || !_joined) return;
      final token = data['token'];
      if (token is! String || token.isEmpty) {
        throw StateError('لم يصل رمز صوت جديد من الخادم.');
      }
      await engine.renewToken(token);
    } catch (error) {
      debugPrint('Agora token renewal failed: $error');
      rethrow;
    } finally {
      _renewingToken = false;
    }
  }

  Future<void> join({
    required String channelName,
    bool roomAudioMuted = false,
    required ValueChanged<int> onRemoteUserJoined,
    required ValueChanged<int> onRemoteUserLeft,
    required VoidCallback onLocalJoin,
    required ValueChanged<ConnectionStateType> onConnectionStateChanged,
    required ValueChanged<int> onSpeechDetected,
  }) async {
    if (_joined) return;
    if (_engine != null) await leave();
    if (channelName.isEmpty || channelName.length > 64) {
      throw ArgumentError.value(channelName, 'channelName', 'Invalid Agora channel name');
    }
    if (!kIsWeb) {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) throw StateError('لم يتم السماح باستخدام الميكروفون.');
    }
    final data = await _requestRtcToken(channelName);
    final appId = data['appId'] as String;
    final token = data['token'] as String;
    final uid = (data['uid'] as num).toInt();
    final engine = createAgoraRtcEngine();
    _engine = engine;
    try {
      await engine.initialize(RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));
      await engine.enableAudio();
      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) {
          _joined = true;
          onLocalJoin();
          onConnectionStateChanged(ConnectionStateType.connectionStateConnected);
        },
        onConnectionStateChanged: (connection, state, reason) {
          if (state == ConnectionStateType.connectionStateConnected) {
            _joined = true;
          } else if (state == ConnectionStateType.connectionStateFailed ||
              state == ConnectionStateType.connectionStateDisconnected) {
            _joined = false;
          }
          onConnectionStateChanged(state);
        },
        onRejoinChannelSuccess: (connection, elapsed) {
          _joined = true;
          onConnectionStateChanged(ConnectionStateType.connectionStateConnected);
        },
        onAudioVolumeIndication: (connection, speakers, speakerNumber, totalVolume) {
          if (!identical(_engine, engine) || !_joined) return;
          for (final speaker in speakers) {
            final speakerUid = speaker.uid;
            if (speakerUid == null || (speaker.volume ?? 0) < 10) continue;
            onSpeechDetected(speakerUid == 0 ? uid : speakerUid);
          }
        },
        onUserJoined: (connection, remoteUid, elapsed) => onRemoteUserJoined(remoteUid),
        onUserOffline: (connection, remoteUid, reason) => onRemoteUserLeft(remoteUid),
        onTokenPrivilegeWillExpire: (connection, token) async {
          try {
            await _renewRtcToken(engine, channelName);
          } catch (error) {
            debugPrint('Agora token is near expiry and renewal failed: $error');
          }
        },
        onRequestToken: (connection) async {
          try {
            await _renewRtcToken(engine, channelName);
          } catch (error) {
            debugPrint('Agora requested a new token but renewal failed: $error');
          }
        },
      ));
      await engine.joinChannel(
        token: token,
        channelId: channelName,
        uid: uid,
        options: const ChannelMediaOptions(
          autoSubscribeAudio: true,
          publishMicrophoneTrack: true,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );
      if (roomAudioMuted) await engine.muteAllRemoteAudioStreams(mute: true);
      try {
        await engine.enableAudioVolumeIndication(interval: 200, smooth: 3, reportVad: false);
      } catch (error) {
        debugPrint('Agora volume indication unavailable: $error');
      }
    } catch (_) {
      await engine.release();
      _engine = null;
      rethrow;
    }
  }

  Future<void> setMicrophoneMuted(bool muted) async {
    final engine = _engine;
    if (engine == null || !_joined) return;
    await engine.muteLocalAudioStream(muted);
  }
  Future<void> setRoomAudioMuted(bool muted) async {
    final engine = _engine;
    if (engine == null || !_joined) return;
    await engine.muteAllRemoteAudioStreams(mute: muted);
  }
  Future<void> leave() async {
    final engine = _engine;
    _engine = null;
    _joined = false;
    if (engine == null) return;
    try { await engine.leaveChannel(); } finally { await engine.release(); }
  }
}
