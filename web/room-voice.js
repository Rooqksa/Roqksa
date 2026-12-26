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
      this.subscribing = new Set();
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
      this.truthUid=Number(uid);
      this.rtc = window.AgoraRTC;
      if (!this.rtc) throw new Error("تعذر تحميل خدمة الصوت.");
      this.roomMuted = roomMuted;
      this.onAudioInterrupted = () => {
        if (this.connected && !this.closed) onState("AUDIO_INTERRUPTED");
      };
      window.addEventListener("pageshow", this.onAudioInterrupted);
      window.addEventListener("focus", this.onAudioInterrupted);
      const client = this.client = this.rtc.createClient({ mode: "rtc", codec: "vp8" });
      this.rtc.on("autoplay-failed", this.onAutoplayFailed);
      client.on("user-joined", (user) => onRemoteJoined(Number(user.uid)));
      client.on("user-left", (user) => onRemoteLeft(Number(user.uid)));
      client.on("user-published", (user, type) => {
        if (type === "audio") this.subscribeAudio(user);
      });
      client.on("connection-state-change", (state) => {
        if (this.connected && !this.closed) {
          onState(state);
          if (state === "CONNECTED") this.subscribeExistingAudio();
        }
      });
      client.on("token-privilege-will-expire", onTokenNeeded);
      client.on("token-privilege-did-expire", onTokenNeeded);

      await client.join(appId, channel, token, uid);
      this.connected = true;
      this.subscribeExistingAudio();
      this.speechTimer = setInterval(() => {
        if (client.connectionState !== "CONNECTED") return;
        if (!this.microphoneMuted) {
          const localLevel = this.local?.getVolumeLevel() ?? 0;
          if (localLevel > 0.05) onSpeech(uid, localLevel);
        }
        if (!this.roomMuted) {
          for (const user of client.remoteUsers) {
            const remoteLevel = user.audioTrack?.getVolumeLevel() ?? 0;
            if (remoteLevel > 0.05) onSpeech(Number(user.uid), remoteLevel);
          }
        }
      }, 200);
      onState("CONNECTED");
    }

    subscribeExistingAudio() {
      for (const user of this.client.remoteUsers) {
        if (user.hasAudio) this.subscribeAudio(user);
      }
    }

    async subscribeAudio(user) {
      if (this.closed || this.subscribing.has(user.uid)) return;
      if (user.audioTrack) {
        this.playRemoteAudio();
        return;
      }
      this.subscribing.add(user.uid);
      try {
        const track = await this.client.subscribe(user, "audio");
        if (!this.closed && !this.roomMuted && !this.moderatedUids.has(Number(user.uid)) && user.hasAudio && user.audioTrack === track) {
          track.play();
        }
      } catch (error) {
        if (!this.closed) console.warn("Room audio subscription failed", error);
      } finally {
        this.subscribing.delete(user.uid);
      }
    }

    async startHiddenMicrophone(effect) {
      if (!["deep","robot","echo"].includes(effect) || this.local) throw new Error("المايك غير متاح");
      await this.startMicrophone(effect);
    }

    async startMicrophone(effect = "") {
      this.hiddenEffect = effect;
      if (this.local) return;
      this.resume();
      try {
        this.capture = await navigator.mediaDevices.getUserMedia({
          audio: { echoCancellation: true, noiseSuppression: false, autoGainControl: true, channelCount: 1 },
        });
        if (this.closed) throw new Error("تم إغلاق الغرفة.");
        this.microphone = this.capture.getAudioTracks()[0];
        if (!this.microphone) throw new Error("الميكروفون غير متاح.");
        this.microphone.addEventListener?.("ended", this.onAudioInterrupted);
        this.microphone.addEventListener?.("mute", this.onAudioInterrupted);
        const processedTrack = await this.buildAudioGraph();
        if (effect && !processedTrack) throw new Error("تعذر تمويه الصوت، لم يتم البث");
        if (this.closed) {
          processedTrack?.stop();
          throw new Error("تم إغلاق الغرفة.");
        }
        this.local = this.rtc.createCustomAudioTrack({
          mediaStreamTrack: processedTrack ?? this.microphone,
          encoderConfig: "music_standard",
        });
        await this.client.publish(this.local);
        this.microphoneMuted = false;
      } catch (error) {
        this.releaseMicrophone();
        throw error;
      }
    }

    async recoverMicrophone() {
      this.resume();
      this.playRemoteAudio();
      if (this.closed || this.microphoneMuted) return;
      const rawTrack = this.microphone;
      const publishedTrack = this.local?.getMediaStreamTrack?.();
      if (this.local && rawTrack?.readyState === "live" && !rawTrack.muted &&
          (!publishedTrack || publishedTrack.readyState === "live") &&
          (!this.graph || this.audio?.state === "running")) {
        return;
      }
      const local = this.local;
      if (local) {
        try {
          if (this.client.connectionState === "CONNECTED") await this.client.unpublish(local);
        } catch (error) {
          console.warn("Interrupted microphone could not be unpublished", error);
        } finally {
          this.releaseMicrophone();
        }
      }
      if (this.closed) return;
      await this.startMicrophone(this.hiddenEffect);
    }

    async stopMicrophone() {
      this.stopImprov();
      const local = this.local;
      if (!local) return;
      try {
        await local.setMuted(true);
        if (this.client.connectionState === "CONNECTED") await this.client.unpublish(local);
      } finally {
        this.releaseMicrophone();
      }
    }

    releaseMicrophone() {
      this.clearTruth();
      this.stopImprov();
      this.microphone?.removeEventListener?.("ended", this.onAudioInterrupted);
      this.microphone?.removeEventListener?.("mute", this.onAudioInterrupted);
      this.local?.close();
      this.local = null;
      this.capture?.getTracks().forEach((track) => track.stop());
      this.capture = null;
      this.microphone = null;
      for(const node of this.maskNodes || []) {
        try { node.stop?.(); node.disconnect(); } catch (_) {}
      }
      this.maskNodes = [];
      this.graph?.source.disconnect();
      this.noiseGate?.disconnect();
      this.graph = null;
      this.noiseGate = null;
      this.browserNoiseIsolation = false;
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
        if (!this.hiddenEffect) source.connect(input);
        else {
          this.maskNodes = [];
          if (this.hiddenEffect === "robot") {
            const ring = audio.createGain();
            ring.gain.value = 0;
            const carrier = audio.createOscillator();
            carrier.frequency.value = 76;
            carrier.connect(ring.gain);
            source.connect(ring).connect(input);
            carrier.start();
            this.maskNodes.push(carrier, ring);
          } else {
            // Crossfade two offset delay ramps. Delay slope lowers pitch without slowing speech.
            const duration = 0.12, frames = Math.round(audio.sampleRate * duration);
            const start = audio.currentTime + 0.015;
            for (const shift of [0, 0.5]) {
              const d = audio.createDelay(0.1), level = audio.createGain();
              d.delayTime.value = 0;
              level.gain.value = 0;
              source.connect(d).connect(level).connect(input);
              this.maskNodes.push(d,level);
              for(const ramp of [true,false]){
                const buf = audio.createBuffer(1,frames,audio.sampleRate);
                const samples = buf.getChannelData(0);
                for(let i=0;i<frames;i++){
                  const phase = (i/frames+shift)%1;
                  samples[i] = ramp ? .004 + phase*duration*(this.hiddenEffect==="deep" ? .32 : .21) :
                    Math.sin(Math.PI*phase)**2;
                }
                const ctl = audio.createBufferSource();
                ctl.buffer = buf;
                ctl.loop = true;
                ctl.connect(ramp?d.delayTime:level.gain);
                ctl.start(start);
                this.maskNodes.push(ctl);
              }
            }
            if(this.hiddenEffect==="echo"){
              wet.gain.value=.55;
              dry.gain.value=.72;
              feedback.gain.value=.32;
              delay.delayTime.value=.19;
            }
          }
        }
        this.graph = { source, input, dry, wet, delay, feedback, destination };
        return destination.stream.getAudioTracks()[0];
      } catch (error) {
        console.warn("Room audio effects are unavailable", error);
        return null;
      }
    }

    async setEcho(preset) {
      if (this.hiddenEffect) throw new Error("المؤثر ثابت أثناء اللعبة");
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
      if (this.hiddenEffect) throw new Error("المؤثر ثابت أثناء اللعبة");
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

    clearTruth() {
      const meter=this.truthMeter;
      this.truthMeter=null;
      if(meter){meter.source.disconnect();meter.analyser.disconnect();}
    }

    truthPitch(uid) {
      const ctx=this.audio, own=Number(uid)===this.truthUid;
      const track=own ? this.local : this.client?.remoteUsers.find(u=>Number(u.uid)===uid)?.audioTrack;
      const input=track?.getMediaStreamTrack?.();
      if(this.closed || !input || input.readyState!=="live" || input.muted ||
          ctx?.state!=="running" || (own ? this.microphoneMuted : this.roomMuted || this.moderatedUids.has(uid))){
        this.clearTruth();
        return -1;
      }
      if(this.truthMeter?.input!==input){
        this.clearTruth();
        const source=ctx.createMediaStreamSource(new MediaStream([input]));
        const analyser=ctx.createAnalyser();
        analyser.fftSize=4096;
        source.connect(analyser);
        this.truthMeter={input,source,analyser,raw:new Float32Array(4096),samples:new Float32Array(560)};
      }
      const {analyser,raw,samples}=this.truthMeter;
      analyser.getFloatTimeDomainData(raw);
      const step=Math.max(1,Math.floor(ctx.sampleRate/11025));
      const rate=ctx.sampleRate/step;
      const n=Math.min(samples.length,Math.floor(raw.length/step));
      let sum=0,energy=0;
      for(let i=0;i<n;i++){
        let v=0;
        for(let j=0;j<step;j++)v+=raw[raw.length-(i+1)*step+j];
        samples[i]=v/step;
        sum+=samples[i];
      }
      for(let i=0;i<n;i++){samples[i]-=sum/n;energy+=samples[i]*samples[i];}
      if(energy/n<0.00006)return 0;
      let best=0,period=0,previous=0,rising=false;
      for(let lag=Math.floor(rate/480);lag<=Math.min(n/2,rate/65);lag++){
        let xy=0,xx=0,yy=0;
        for(let j=lag;j<n;j++){
          const a=samples[j], b=samples[j-lag];
          xy+=a*b;xx+=a*a;yy+=b*b;
        }
        const corr=xy/Math.sqrt(xx*yy+1e-14);
        if(rising && corr<previous && previous>0.64 && previous>best+0.055){
          best=previous;period=lag-1;
        }
        rising=corr>previous;
        previous=corr;
      }
      return period?rate/period:0;
    }

    truthChime() {
      const ctx=this.audio;
      if(this.closed || this.roomMuted || ctx?.state!=="running")return;
      const osc=ctx.createOscillator(),gain=ctx.createGain(),t=ctx.currentTime;
      osc.frequency.setValueAtTime(590,t);
      osc.frequency.linearRampToValueAtTime(430,t+.16);
      gain.gain.setValueAtTime(0,t);
      gain.gain.linearRampToValueAtTime(.034,t+.022);
      gain.gain.linearRampToValueAtTime(0,t+.20);
      osc.connect(gain).connect(ctx.destination);
      osc.onended=()=>{osc.disconnect();gain.disconnect();};
      osc.start(t);osc.stop(t+.21);
    }

    stopImprov() {
      const state=this.improv;
      this.improv=null;
      if(!state) return;
      clearTimeout(state.retry);
      clearTimeout(state.end);
      for(const clip of state.clips) { try { clip.stop(); } catch (_) {} }
      try { state.rec.abort(); } catch (_) {}
      state.report("off");
    }

    startImprov(report, remaining) {
      this.stopImprov();
      const Recognizer=window.SpeechRecognition || window.webkitSpeechRecognition;
      if(!Recognizer || !this.graph?.destination || !this.local || this.microphoneMuted ||
         this.hiddenEffect || this.closed || !(remaining>0)) {report("unavailable");return;}
      this.resume();
      const rec=new Recognizer();
      const state={rec,report,clips:new Set(),last:new Map(),failures:0};
      this.improv=state;
      const live=()=>this.improv===state && !this.closed && this.local && !this.microphoneMuted;
      const fail=()=>{ if(this.improv===state){this.stopImprov();report("unavailable");} };
      rec.lang="ar-SA";rec.continuous=true;rec.interimResults=true;
      rec.onstart=()=>{ if(live()) report("on"); };
      rec.onerror=e=>{if(e.error!=="no-speech")fail();};
      rec.onend=()=>{
        if(!live())return;
        for(const k of state.last.keys()) if(k.includes(":")) state.last.delete(k);
        if(++state.failures>4){fail();return;}
        state.retry=setTimeout(()=>{if(live())try{rec.start();}catch(_){fail();}},450);
      };
      rec.onresult=e=>{
        if(!live())return;
        state.failures=0;
        for(let i=e.resultIndex;i<e.results.length;i++){
          const phrase=e.results[i][0].transcript.normalize("NFKC")
            .replace(/[\u064B-\u065F\u0670ـ]/g,"").replace(/[أإآٱ]/g,"ا").replace(/ة/g,"ه")
            .replace(/[^ء-ي ]/g," ").replace(/\s+/g," ").trim();
          for(const [kind,pattern] of [
            ["shot",/(?:^| )(?:و|ف)?(?:اطلقت|اطلق|اطلقوا) النار(?: |$)/],
            ["wind",/(?:^| )(?:و|ف)?هبت (?:ال)?عاصفه(?: |$)/],
            ["knock",/(?:^| )(?:و|ف)?(?:طرق|طرقت|يطرق|دق) (?:على )?الباب(?: |$)/]
          ]){
            const key=kind+":"+i;
            if(!pattern.test(phrase)||state.last.has(key))continue;
            const now=Date.now();
            state.last.set(key,now);
            if(now-(state.last.get(kind)||0)<2200)continue;
            state.last.set(kind,now);
            this.improvCue(kind,state);
          }
        }
      };
      state.end=setTimeout(()=>{if(live())this.stopImprov();},Math.min(300000,remaining));
      try{rec.start();}catch(_){fail();}
    }

    improvCue(kind,state) {
      const ctx=this.audio, out=this.graph?.destination;
      if(!out || this.improv!==state || this.microphoneMuted || ctx.state!=="running")return;
      const rate=ctx.sampleRate, duration=kind==="wind"?3.6:1.05;
      const buffer=ctx.createBuffer(1,Math.ceil(rate*duration),rate);
      const x=buffer.getChannelData(0);
      let low=0,high=0;
      for(let i=0;i<x.length;i++){
        const t=i/rate,n=Math.random()*2-1;
        low+=.045*(n-low); high+=.21*(n-high);
        let sample=0;
        if(kind==="knock"){
          for(const at of [0,.18,.44]){
            const u=t-at;
            if(u>=0) sample+=.21*Math.exp(-31*u)*(Math.sin(1160*u)+.4*Math.sin(2460*u)+n*Math.exp(-145*u));
          }
        } else if(kind==="wind"){
          sample=(1.6*low+.24*(high-low))*(.65+.18*Math.sin(t*7)+.16*Math.sin(t*3))*Math.sin(Math.PI*t/duration)**2;
        } else {
          for(const at of [0,.085,.24,.42]){
            const u=t-at;
            if(u>=0)sample+=Math.exp(-7*at)*(.29*n*Math.exp(-65*u)+.38*high*Math.exp(-9*u)+.13*Math.sin(450*u)*Math.exp(-23*u));
          }
        }
        x[i]=Math.max(-.35,Math.min(.35,sample));
      }
      const clip=ctx.createBufferSource();
      clip.buffer=buffer;
      clip.connect(out);
      clip.connect(ctx.destination);
      state.clips.add(clip);
      clip.onended=()=>{state.clips.delete(clip);clip.disconnect();};
      clip.start();
    }

    async setMicrophoneMuted(muted) {
      if(muted) this.stopImprov();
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
      this.clearTruth();
      this.stopImprov();
      this.closed = true;
      if (this.onAudioInterrupted) {
        window.removeEventListener("pageshow", this.onAudioInterrupted);
        window.removeEventListener("focus", this.onAudioInterrupted);
      }
      clearInterval(this.speechTimer);
      this.clearPlaybackRetry();
      this.rtc?.off("autoplay-failed", this.onAutoplayFailed);
      this.client?.removeAllListeners();
      for (const user of this.client?.remoteUsers ?? []) user.audioTrack?.stop();
      this.releaseMicrophone();
      try {
        if (this.client && this.client.connectionState !== "DISCONNECTED") await this.client.leave();
      } finally {
        if (this.audio && this.audio.state !== "closed") await this.audio.close();
      }
    }
  }

  window.RoqksaRoomVoice = RoomVoice;
})();
