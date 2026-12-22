import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_gift_audio.dart';
import 'package:roqksa/services/room_gift_catalog.dart';

void main() {
  test('room gifts have individual sounds and feature gifts keep the 20-second display', () {
    final designs = RoomGiftDesign.gifts;
    expect(designs, hasLength(52));
    expect(designs.map((gift) => gift.name).toSet(), hasLength(52));
    final video = RoomGiftDesign.find(43)!;
    expect(video.videoAsset, endsWith('.mp4'));
    expect(video.posterAsset, endsWith('.webp'));
    expect(video.duration, const Duration(seconds: 22));
    final tribal = designs.where((gift) => gift.tribal).toList();
    expect(tribal.map((gift) => gift.id), [43, 44, 45, 46, 47]);
    for (final gift in tribal) {
      expect(gift.videoAsset, endsWith('.mp4'));
      expect(gift.posterAsset, endsWith('.webp'));
    }
    final dragon = RoomGiftDesign.find(48)!;
    final lips = RoomGiftDesign.find(49)!;
    expect(dragon.videoAsset, endsWith('fiery-red-dragon.mp4'));
    expect(dragon.duration, const Duration(milliseconds: 6467));
    expect(dragon.hasVideoAudio, isTrue);
    expect(lips.videoAsset, endsWith('glossy-pink-lips.mp4'));
    expect(lips.duration, const Duration(milliseconds: 3300));
    expect(lips.hasVideoAudio, isFalse);
    expect([dragon, lips].map((gift) => gift.videoAspectRatio), [9 / 16, 9 / 16]);
    expect(designs.take(2).map((gift) => gift.duration.inSeconds), [20, 20]);
    final sounds = {
      for (final design in designs.where((gift) => gift.videoAsset == null && gift.svgaSlot == null))
        roomGiftSound(design)
            .sublist(44)
            .fold<int>(0, (value, byte) => (value * 31 + byte) & 0x3fffffff),
    };
    expect(sounds, hasLength(42));
    expect(designs.skip(49).map((gift) => gift.svgaSlot), ['gift50', 'gift51', 'gift52']);
  });
}
