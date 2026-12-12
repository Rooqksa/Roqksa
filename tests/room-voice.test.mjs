import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const script = readFileSync(new URL('../web/room-voice.js', import.meta.url), 'utf8');

test('listeners play existing and new speakers, then publish only after taking a seat', async () => {
  const callbacks = new Map();
  const played = [];
  const speech = [];
  let sampleSpeech;
  const publications = [];
  let captures = 0;
  let stopped = 0;
  const microphone = {readyState: 'live', muted: false, stop: () => stopped++};
  const local = {close() {}, setMuted: async () => {}, getVolumeLevel: () => .75};
  const existingSpeaker = {uid: 12, hasAudio: true};
  const client = {
    remoteUsers: [existingSpeaker],
    connectionState: 'DISCONNECTED',
    on: (name, callback) => callbacks.set(name, callback),
    removeAllListeners: () => callbacks.clear(),
    async join() { this.connectionState = 'CONNECTED'; },
    async leave() { this.connectionState = 'DISCONNECTED'; },
    async subscribe(user) {
      user.audioTrack = {
        isPlaying: false,
        getVolumeLevel: () => user.level ?? 0,
        play() { this.isPlaying = true; played.push(user.uid); },
        stop() { this.isPlaying = false; },
      };
      return user.audioTrack;
    },
    async publish(track) { publications.push(['published', track]); },
    async unpublish(track) { publications.push(['unpublished', track]); },
  };
  const window = {
    addEventListener() {},
    removeEventListener() {},
    AgoraRTC: {
      createClient: () => client,
      createCustomAudioTrack: () => local,
      on() {},
      off() {},
    },
  };
  runInNewContext(script, {
    window,
    navigator: {mediaDevices: {async getUserMedia() {
      captures++;
      microphone.readyState = 'live';
      return {getAudioTracks: () => [microphone], getTracks: () => [microphone]};
    }}},
    setInterval: (sample) => { sampleSpeech = sample; return 0; },
    clearInterval() {},
    console,
  });

  const voice = new window.RoqksaRoomVoice();
  const noop = () => {};
  await voice.connect(
    'app', 'room', 'audience-token', 1, false, noop, noop,
    (uid, level) => speech.push([uid, level]), noop, noop,
  );
  await new Promise(setImmediate);
  assert.deepEqual(played, [12]);
  assert.equal(captures, 0);
  assert.deepEqual(publications, []);

  const newSpeaker = {uid: 34, hasAudio: true};
  client.remoteUsers.push(newSpeaker);
  callbacks.get('user-published')(newSpeaker, 'audio');
  await new Promise(setImmediate);
  assert.deepEqual(played, [12, 34]);
  existingSpeaker.level = .2;
  newSpeaker.level = .05;
  sampleSpeech();
  assert.deepEqual(speech.splice(0), [[12, .2]]);

  await voice.startMicrophone();
  assert.equal(captures, 1);
  assert.deepEqual(publications, [['published', local]]);
  sampleSpeech();
  assert.deepEqual(speech.splice(0), [[1, .75], [12, .2]]);
  await voice.recoverMicrophone();
  assert.equal(captures, 1, 'a healthy input is preserved');
  await voice.setMicrophoneMuted(true);
  sampleSpeech();
  assert.deepEqual(speech.splice(0), [[12, .2]]);
  microphone.readyState = 'ended';
  await voice.recoverMicrophone();
  assert.equal(captures, 1, 'recovery must never reopen a user-muted microphone');
  await voice.setMicrophoneMuted(false);
  await voice.recoverMicrophone();
  assert.equal(captures, 2, 'an interrupted active input is opened again');
  await voice.stopMicrophone();
  assert.equal(stopped, 2);
  assert.deepEqual(publications, [
    ['published', local], ['unpublished', local],
    ['published', local], ['unpublished', local],
  ]);
  assert.equal(existingSpeaker.audioTrack.isPlaying, true);
  await voice.close();
});
