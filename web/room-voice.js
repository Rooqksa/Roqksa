(() => {
  // Voice stays dry on the default setting. Neither path is played on the local speakers.
  const echoes = {
    off: { delay: 0.09, feedback: 0, wet: 0 },
    artist: { delay: 0.095, feedback: 0.27, wet: 0.23 },
    poet: { delay: 0.23, feedback: 0.34, wet: 0.31 },
  };

  class RoomVoice {
    constructor() {
      this.moderatedUids = new Set();
      const AudioContext = window.AudioContext || window.webkitAudioContext;
      this.onAutoplayFailed = () => {
        window.addEventListener("pointerup", this.retryPlayback, { once: true });
        window.addEventListener("keyup", this.retryPlayback, { once: true });
      };
      this.retryPlayback = () => {
        this.clearPlaybackRetry();
        this.playRemoteAudio();
      };
      try {
        this.audio = AudioContext ? new AudioContext() : null;
        this.resume();
      } catch (_) {
        this.audio = null;
      }
    }

    resume() {
      if (this.audio?.state === "suspended" || this.audio?.state === "interrupted") {
        this.audio.resume().catch(() => {});
      }
    }

    async connect(appId, channel, token, uid, roomMuted,
      onRemoteJoined, onRemoteLeft, onSpeech, onState, onTokenNeeded) {
      this.rtc = window.AgoraRTC;
      if (!this.rtc) throw new Error("تعذر تحميل خدمة الصوت.");
      this.roomMuted = roomMuted;
      const client = this.client = this.rtc.createClient({ mode: "rtc", codec: "vp8" });
      this.rtc.on("autoplay-failed", this.onAutoplayFailed);
      client.on("user-joined", (user) => onRemoteJoined(Number(user.uid)));
      client.on("user-left", (user) => onRemoteLeft(Number(user.uid)));
      client.on("user-published", async (user, type) => {
        if (type !== "audio") return;
        try {
          const track = await client.subscribe(user, type);
          if (!this.closed && !this.roomMuted && !this.moderatedUids.has(Number(user.uid)) && user.hasAudio && user.audioTrack === track) {
            track.play();
          }
        } catch (error) {
          if (!this.closed) console.warn("Room audio subscription failed", error);
        }
      });
      client.on("connection-state-change", (state) => {
        if (this.published && !this.closed) onState(state);
      });
      client.on("token-privilege-will-expire", onTokenNeeded);
      client.on("token-privilege-did-expire", onTokenNeeded);

      this.capture = await navigator.mediaDevices.getUserMedia({
        audio: { echoCancellation: true, noiseSuppression: false, autoGainControl: true, channelCount: 1 },
      });
      this.microphone = this.capture.getAudioTracks()[0];
      if (!this.microphone) throw new Error("الميكروفون غير متاح.");
      const processedTrack = await this.buildAudioGraph();
      this.local = this.rtc.createCustomAudioTrack({
        mediaStreamTrack: processedTrack ?? this.microphone,
        encoderConfig: "music_standard",
      });
      await client.join(appId, channel, token, uid);
      await client.publish(this.local);
      this.published = true;
      this.speechTimer = setInterval(() => {
        if (client.connectionState !== "CONNECTED") return;
        if (!this.microphoneMuted && this.local.getVolumeLevel() >= 0.045) onSpeech(uid);
        if (!this.roomMuted) {
          for (const user of client.remoteUsers) {
            if ((user.audioTrack?.getVolumeLevel() ?? 0) >= 0.045) onSpeech(Number(user.uid));
          }
        }
      }, 200);
      onState("CONNECTED");
    }

    async buildAudioGraph() {
      const audio = this.audio;
      if (audio?.state !== "running") return null;
      try {
        const source = audio.createMediaStreamSource(this.capture);
        const destination = audio.createMediaStreamDestination();
        destination.channelCount = 1;
        const input = audio.createGain();
        const dry = audio.createGain();
        const wet = audio.createGain();
        const delay = audio.createDelay(0.35);
        const lowPass = audio.createBiquadFilter();
        const feedback = audio.createGain();
        lowPass.type = "lowpass";
        lowPass.frequency.value = 3200;
        input.connect(dry).connect(destination);
        input.connect(delay).connect(lowPass).connect(wet).connect(destination);
        lowPass.connect(feedback).connect(delay);
        wet.gain.value = 0;
        feedback.gain.value = 0;
        delay.delayTime.value = echoes.off.delay;
        source.connect(input);
        this.graph = { source, input, dry, wet, delay, feedback };
        return destination.stream.getAudioTracks()[0];
      } catch (error) {
        console.warn("Room audio effects are unavailable", error);
        return null;
      }
    }

    async setEcho(preset) {
      if (!Object.hasOwn(echoes, preset)) throw new Error("مؤثر غير معروف.");
      if (!this.graph) throw new Error("الصدى غير متاح في جلسة الصوت الحالية.");
      this.resume();
      const { dry, wet, delay, feedback } = this.graph;
      const config = echoes[preset];
      const now = this.audio.currentTime;
      dry.gain.setTargetAtTime(1 - config.wet * 0.45, now, 0.025);
      wet.gain.setTargetAtTime(config.wet, now, 0.025);
      feedback.gain.setTargetAtTime(config.feedback, now, 0.025);
      if (preset !== "off") delay.delayTime.setTargetAtTime(config.delay, now, 0.025);
    }

    async setNoiseIsolation(enabled) {
      if (!this.microphone) throw new Error("الميكروفون غير متاح.");
      if (!enabled && this.browserNoiseIsolation) {
        await this.microphone.applyConstraints({
          ...this.microphone.getConstraints(), noiseSuppression: { exact: false },
        });
        this.browserNoiseIsolation = false;
      }
      if (enabled && navigator.mediaDevices.getSupportedConstraints().noiseSuppression) {
        try {
          await this.microphone.applyConstraints({
            ...this.microphone.getConstraints(), noiseSuppression: { exact: true },
          });
          this.browserNoiseIsolation = true;
          if (this.noiseGate) this.noiseGate.parameters.get("enabled").value = 0;
          return;
        } catch (_) {
          // Some browsers expose the constraint but reject it for the active device.
        }
      }
      if (!enabled && !this.noiseGate) return;
      if (!this.noiseGate) {
        if (!this.audio?.audioWorklet || !this.graph) {
          throw new Error("عزل الضوضاء غير متاح في هذا المتصفح.");
        }
        await this.audio.audioWorklet.addModule(new URL("room-noise-gate.js", document.baseURI));
        if (this.closed) throw new Error("تم إغلاق الميكروفون.");
        const gate = new AudioWorkletNode(this.audio, "roqksa-room-noise-gate", { outputChannelCount: [1] });
        const { source, input } = this.graph;
        source.connect(gate).connect(input);
        source.disconnect(input);
        this.noiseGate = gate;
      }
      this.noiseGate.parameters.get("enabled").value = enabled ? 1 : 0;
    }

    async renewToken(token) {
      await this.client.renewToken(token);
    }

    async setMicrophoneMuted(muted) {
      await this.local.setMuted(muted);
      this.microphoneMuted = muted;
    }

    setModeratedSpeakers(uids) {
      this.moderatedUids = new Set(uids);
      this.playRemoteAudio();
    }

    async setRoomAudioMuted(muted) {
      this.roomMuted = muted;
      this.playRemoteAudio();
    }

    playRemoteAudio() {
      for (const user of this.client?.remoteUsers ?? []) {
        if (this.roomMuted || this.moderatedUids.has(Number(user.uid))) user.audioTrack?.stop();
        else if (user.audioTrack && !user.audioTrack.isPlaying) user.audioTrack.play();
      }
    }

    clearPlaybackRetry() {
      window.removeEventListener("pointerup", this.retryPlayback);
      window.removeEventListener("keyup", this.retryPlayback);
    }

    async close() {
      this.closed = true;
      clearInterval(this.speechTimer);
      this.clearPlaybackRetry();
      this.rtc?.off("autoplay-failed", this.onAutoplayFailed);
      this.client?.removeAllListeners();
      for (const user of this.client?.remoteUsers ?? []) user.audioTrack?.stop();
      this.capture?.getTracks().forEach((track) => track.stop());
      try {
        if (this.client && this.client.connectionState !== "DISCONNECTED") await this.client.leave();
      } finally {
        this.local?.close();
        if (this.audio && this.audio.state !== "closed") await this.audio.close();
      }
    }
  }

  window.RoqksaRoomVoice = RoomVoice;
})();
