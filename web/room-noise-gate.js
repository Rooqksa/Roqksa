// Downward expander for browsers that cannot suppress microphone noise themselves.
class RoomNoiseGate extends AudioWorkletProcessor {
  static get parameterDescriptors() {
    return [{ name: "enabled", defaultValue: 0, minValue: 0, maxValue: 1, automationRate: "k-rate" }];
  }

  level = 0;
  gain = 1;
  attack = 1 - Math.exp(-1 / (0.004 * sampleRate));
  release = 1 - Math.exp(-1 / (0.13 * sampleRate));

  process(inputs, outputs, parameters) {
    const input = inputs[0][0];
    const output = outputs[0][0];
    if (!input || !output) return true;

    const enabled = parameters.enabled[0] === 1;
    for (let i = 0; i < input.length; i++) {
      const amplitude = Math.abs(input[i]);
      this.level += (amplitude - this.level) *
        (amplitude > this.level ? this.attack : this.release);
      const openness = Math.max(0, Math.min(1, (this.level - 0.008) / 0.018));
      const target = enabled ? 0.2 + 0.8 * openness : 1;
      this.gain += (target - this.gain) * (target > this.gain ? this.attack : this.release);
      output[i] = input[i] * this.gain;
    }
    return true;
  }
}

registerProcessor("roqksa-room-noise-gate", RoomNoiseGate);
