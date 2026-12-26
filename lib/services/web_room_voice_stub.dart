class WebRoomVoice {
  WebRoomVoice() {
    throw UnsupportedError('Web voice requires a browser.');
  }

  void resume() {}
  double truthPitch(int uid)=>-1;
  void truthChime(){}
  void clearTruth(){}
  void startImprov(void Function(String) report,int milliseconds)=>report('unavailable');
  void stopImprov(){}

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
  }) async {}

  Future<void> renewToken(String token) async {}
  Future<void> startHiddenMicrophone(String effect) async => throw UnsupportedError('hidden microphone');
  Future<void> startMicrophone() async {}
  Future<void> recoverMicrophone() async {}
  Future<void> stopMicrophone() async {}
  Future<void> setMicrophoneMuted(bool muted) async {}
  Future<void> setModeratedSpeakers(Set<int> uids) async {}
  Future<void> setRoomAudioMuted(bool muted) async {}
  Future<void> setNoiseIsolation(bool enabled) async {}
  Future<void> setEcho(String preset) async {}
  Future<void> close() async {}
}
