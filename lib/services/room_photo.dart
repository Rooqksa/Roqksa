import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

Future<Uint8List?> pickRoomPhoto() async {
  final file = await openFile(acceptedTypeGroups: const [
    XTypeGroup(
      label: 'صور',
      extensions: ['jpg', 'jpeg', 'png', 'webp'],
      mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
      uniformTypeIdentifiers: ['public.jpeg', 'public.png', 'org.webmproject.webp'],
    ),
  ]);
  if (file == null) return null;
  if (await file.length() > 12 * 1024 * 1024) {
    throw StateError('اختر صورة حجمها أقل من 12 ميغابايت.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes());
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final scale = math.min(1.0, 112 / math.max(descriptor.width, descriptor.height));
      final codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (descriptor.width * scale).round()),
        targetHeight: math.max(1, (descriptor.height * scale).round()),
      );
      try {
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
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}
