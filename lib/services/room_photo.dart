import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

const maxAnimatedRoomPhotoBytes = 256 * 1024;

Future<Uint8List?> pickRoomPhoto({bool preserveAnimation = false}) async {
  final file = await openFile(acceptedTypeGroups: const [
    XTypeGroup(
      label: 'الصور',
      mimeTypes: ['image/*'],
      uniformTypeIdentifiers: ['public.image'],
    ),
  ]);
  if (file == null) return null;
  return prepareRoomPhoto(
    await file.readAsBytes(),
    preserveAnimation: preserveAnimation,
  );
}

Future<Uint8List> prepareRoomPhoto(
  Uint8List bytes, {
  bool preserveAnimation = false,
}) async {
  var originalSide = 0;
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      originalSide = math.max(width, height);
      final scale = math.min(1.0, 112 / originalSide);
      return ui.TargetImageSize(
        width: math.max(1, (width * scale).round()),
        height: math.max(1, (height * scale).round()),
      );
    },
  );
  try {
    if (preserveAnimation && codec.frameCount > 1) {
      if (bytes.lengthInBytes > maxAnimatedRoomPhotoBytes) {
        throw const FormatException('حجم الصورة المتحركة أكبر من ٢٥٦ كيلوبايت.');
      }
      if (originalSide > 1024) {
        throw const FormatException('أبعاد الصورة المتحركة تتجاوز ١٠٢٤ بكسل.');
      }
      return bytes;
    }
    final frame = await codec.getNextFrame();
    try {
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null || data.lengthInBytes > 64 * 1024) {
        throw StateError('تعذّر تجهيز الصورة.');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
