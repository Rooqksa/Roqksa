import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_photo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final gif = base64Decode(
    'R0lGODlhAgACAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQACgAAACwA'
    'AAAAAgACAAAIBgABCAQQEAAh+QQBCgABACwAAAAAAgACAIEAgAAAAAAAAAAAAAAIBgABCAQQEAA7',
  );

  test('room photos keep the original animation', () async {
    final photo = await prepareRoomPhoto(gif, preserveAnimation: true);
    expect(photo, gif);

    final codec = await ui.instantiateImageCodec(photo);
    try {
      expect(codec.frameCount, 2);
    } finally {
      codec.dispose();
    }
  });

  test('the shared static photo flow keeps only one frame', () async {
    final photo = await prepareRoomPhoto(gif);
    final codec = await ui.instantiateImageCodec(photo);
    try {
      expect(codec.frameCount, 1);
    } finally {
      codec.dispose();
    }
  });

  test('an oversized animation is rejected without silently losing frames', () async {
    final oversized = Uint8List(maxAnimatedRoomPhotoBytes + 1)
      ..setAll(0, gif);
    await expectLater(
      prepareRoomPhoto(oversized, preserveAnimation: true),
      throwsFormatException,
    );
  });
}
