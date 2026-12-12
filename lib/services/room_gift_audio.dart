import 'dart:math' as math;
import 'dart:typed_data';

import 'room_gift_catalog.dart';

/// A short, quiet procedural sound, with a repeatable timbre for each gift.
Uint8List roomGiftSound(RoomGiftDesign gift) {
  const rate = 16000;
  const count = rate * 2;
  final bytes = Uint8List(44 + count * 2);
  final writer = ByteData.sublistView(bytes);
  void ascii(int offset, String value) =>
      bytes.setRange(offset, offset + value.length, value.codeUnits);
  void u32(int offset, int value) =>
      writer.setUint32(offset, value, Endian.little);
  void u16(int offset, int value) =>
      writer.setUint16(offset, value, Endian.little);
  ascii(0, 'RIFF');
  u32(4, bytes.length - 8);
  ascii(8, 'WAVEfmt ');
  u32(16, 16);
  u16(20, 1);
  u16(22, 1);
  u32(24, rate);
  u32(28, rate * 2);
  u16(32, 2);
  u16(34, 16);
  ascii(36, 'data');
  u32(40, count * 2);

  final random = math.Random(gift.id * 463);
  final kind = gift.effect;
  final base = 230 + (gift.id * 43 % 265);
  var filtered = 0.0;
  for (var i = 0; i < count; i++) {
    final t = i / rate;
    final noise = random.nextDouble() * 2 - 1;
    filtered += .09 * (noise - filtered);
    double tone(double turns) => math.sin(math.pi * 2 * turns);
    double pulse(double at, double decay, double attack) =>
        at < 0 ? 0 : (1 - math.exp(-attack * at)) * math.exp(-decay * at);
    final sample = switch (kind) {
      GiftEffect.kiss =>
        pulse(t - .1, 12, 340) *
                (.47 * noise + .53 * tone(385 * t - 170 * t * t)) -
            .37 * pulse(t - .18, 20, 380) * tone(208 * t),
      GiftEffect.drive =>
        pulse(t, 2.8, 16) *
            (tone(40 * t + 96 * t * t - 20 * t * t * t) +
                .42 * tone(81 * t + 170 * t * t) +
                .35 * filtered) /
            1.7,
      GiftEffect.launch =>
        pulse(t - .02, 2.1, 8) *
                (.78 * filtered + .31 * tone(68 * t + 105 * t * t)) +
            .22 * pulse(t - .71, 11, 40) * noise,
      GiftEffect.drum || GiftEffect.hoof || GiftEffect.gate =>
        (pulse(t, 13, 280) +
                .6 * pulse(t - .17 - (gift.id % 7) * .018, 15, 200)) *
            (.8 * tone((base / 4) * t - 35 * t * t) + .21 * noise),
      GiftEffect.water ||
      GiftEffect.pour ||
      GiftEffect.mist ||
      GiftEffect.wind =>
        .67 * filtered * pulse(t, 2.7, 24) +
            .25 * pulse(t - .16, 5, 46) * tone(base * t + 25 * t * t),
      GiftEffect.dragon || GiftEffect.wings =>
        .65 * filtered * (pulse(t, 4, 23) + .8 * pulse(t - .28, 5, 28)) +
            .28 * tone((base / 2) * t + 70 * t * t) * pulse(t, 4, 25),
      _ =>
        .75 * pulse(t, 4.1 + gift.id % 6 * .52, 100) * tone(base * t) +
            .4 *
                pulse(t - (.10 + gift.id % 8 * .035), 4, 86) *
                tone(base * (1.19 + kind.index % 7 * .06) * t),
    };
    writer.setInt16(
      44 + i * 2,
      (sample.clamp(-1.0, 1.0) * 7600).round(),
      Endian.little,
    );
  }
  return bytes;
}
