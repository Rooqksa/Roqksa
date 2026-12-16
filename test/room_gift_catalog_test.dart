import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_gift_audio.dart';
import 'package:roqksa/services/room_gift_catalog.dart';

void main() {
  test('room gifts have individual sounds and feature gifts keep the 20-second display', () {
    final designs = RoomGiftDesign.gifts;
    expect(designs, hasLength(47));
    expect(designs.map((gift) => gift.name).toSet(), hasLength(47));
    final video = RoomGiftDesign.find(43)!;
    expect(video.videoAsset, endsWith('.mp4'));
    expect(video.posterAsset, endsWith('.webp'));
    expect(video.duration, const Duration(seconds: 22));
    final tribal = designs.where((gift) => gift.tribal).toList();
    expect(tribal.map((gift) => gift.id), [43, 44, 45, 46, 47]);
    for (final gift in tribal) {
      expect(gift.transparentVideoAsset, endsWith('-alpha.mp4'));
      expect(gift.posterAsset, endsWith('.webp'));
    }
    expect(designs.take(2).map((gift) => gift.duration.inSeconds), [20, 20]);
    final sounds = {
      for (final design in designs.where((gift) => gift.videoAsset == null))
        roomGiftSound(design)
            .sublist(44)
            .fold<int>(0, (value, byte) => (value * 31 + byte) & 0x3fffffff),
    };
    expect(sounds, hasLength(42));
  });
}
