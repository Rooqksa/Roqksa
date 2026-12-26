import 'dart:js_interop';

@JS('RoqksaRoomVoice')
extension type _BrowserRoomVoice._(JSObject _) implements JSObject {
  external _BrowserRoomVoice();
  external void resume();
  external JSNumber truthPitch(JSNumber uid);
  external void truthChime();
  external void clearTruth();
  external void startImprov(JSFunction report, JSNumber milliseconds);
  external void stopImprov();
  external JSPromise<JSAny?> connect(
    JSString appId,
    JSString channel,
    JSString token,
    JSNumber uid,
    JSBoolean roomAudioMuted,
    JSFunction onRemoteJoined,
    JSFunction onRemoteLeft,
    JSFunction onSpeech,
    JSFunction onState,
    JSFunction onTokenNeeded,
  );
  external JSPromise<JSAny?> renewToken(JSString token);
  external JSPromise<JSAny?> startMicrophone();
  external JSPromise<JSAny?> startHiddenMicrophone(JSString effect);
  external JSPromise<JSAny?> recoverMicrophone();
  external JSPromise<JSAny?> stopMicrophone();
  external JSPromise<JSAny?> setMicrophoneMuted(JSBoolean muted);
  external void setModeratedSpeakers(JSArray<JSNumber> uids);
  external JSPromise<JSAny?> setRoomAudioMuted(JSBoolean muted);
  external JSPromise<JSAny?> setNoiseIsolation(JSBoolean enabled);
  external JSPromise<JSAny?> setEcho(JSString preset);
  external JSPromise<JSAny?> close();
}

class WebRoomVoice {
  final _BrowserRoomVoice _voice = _BrowserRoomVoice();

  void resume() => _voice.resume();
  double truthPitch(int uid)=>_voice.truthPitch(uid.toJS).toDartDouble;
  void truthChime()=>_voice.truthChime();
  void clearTruth()=>_voice.clearTruth();
  void startImprov(void Function(String) report,int milliseconds) =>
      _voice.startImprov(((JSString s)=>report(s.toDart)).toJS,milliseconds.toJS);
  void stopImprov()=>_voice.stopImprov();

  Future<void> connect({
    required String appId,
    required String channel,
    required String token,
    required int uid,
    required bool roomAudioMuted,
    required void Function(int) onRemoteJoined,
    required void Function(int) onRemoteLeft,
    required void Function(int uid, double level) onSpeech,
    required void Function(String) onState,
    required void Function() onTokenNeeded,
  }) async {
    await _voice
        .connect(
          appId.toJS,
          channel.toJS,
          token.toJS,
          uid.toJS,
          roomAudioMuted.toJS,
          ((JSNumber n) => onRemoteJoined(n.toDartInt)).toJS,
          ((JSNumber n) => onRemoteLeft(n.toDartInt)).toJS,
          ((JSNumber n, [JSNumber? level]) => onSpeech(
            n.toDartInt,
            level?.toDartDouble ?? .5,
          )).toJS,
          ((JSString s) => onState(s.toDart)).toJS,
          onTokenNeeded.toJS,
        )
        .toDart;
  }

  Future<void> renewToken(String token) async {
    await _voice.renewToken(token.toJS).toDart;
  }

  Future<void> startHiddenMicrophone(String effect) async {
    await _voice.startHiddenMicrophone(effect.toJS).toDart;
  }

  Future<void> startMicrophone() async {
    await _voice.startMicrophone().toDart;
  }

  Future<void> recoverMicrophone() async {
    await _voice.recoverMicrophone().toDart;
  }

  Future<void> stopMicrophone() async {
    await _voice.stopMicrophone().toDart;
  }

  Future<void> setMicrophoneMuted(bool muted) async {
    await _voice.setMicrophoneMuted(muted.toJS).toDart;
  }

  Future<void> setModeratedSpeakers(Set<int> uids) async {
    _voice.setModeratedSpeakers(uids.map((uid) => uid.toJS).toList().toJS);
  }

  Future<void> setRoomAudioMuted(bool muted) async {
    await _voice.setRoomAudioMuted(muted.toJS).toDart;
  }

  Future<void> setNoiseIsolation(bool enabled) async {
    await _voice.setNoiseIsolation(enabled.toJS).toDart;
  }

  Future<void> setEcho(String preset) async {
    await _voice.setEcho(preset.toJS).toDart;
  }

  Future<void> close() async {
    await _voice.close().toDart;
  }
}
