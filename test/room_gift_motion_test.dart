import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_gift_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every tribal gift has a full-size, single-play web animation',
    () async {
      final tribal = RoomGiftDesign.gifts.where((gift) => gift.tribal);
      for (final gift in tribal) {
        final video = gift.videoAsset!;
        final motion = await rootBundle.load(
          video.replaceFirst('.mp4', '-motion.webp'),
        );
        final audio = await rootBundle.load(video.replaceFirst('.mp4', '.m4a'));
        final codec = await ui.instantiateImageCodec(
          motion.buffer.asUint8List(motion.offsetInBytes, motion.lengthInBytes),
        );
        try {
          expect(codec.repetitionCount, 0, reason: gift.name);
          expect(codec.frameCount, greaterThan(45), reason: gift.name);
          expect(audio.lengthInBytes, greaterThan(1000), reason: gift.name);
          final frame = await codec.getNextFrame();
          try {
            expect(
              frame.image.width / frame.image.height,
              closeTo(480 / 316, .01),
              reason: gift.name,
            );
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    },
  );
}
