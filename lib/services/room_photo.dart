import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

const maxAnimatedRoomPhotoBytes = 256 * 1024;

Future<Uint8List?> pickRoomPhoto({
  bool preserveAnimation = false,
  bool requireAnimation = false,
  int targetSide = 112,
  int maxOutputBytes = 64 * 1024,
  int? maxInputBytes,
}) async {
  final file = await openFile(acceptedTypeGroups: const [
    XTypeGroup(
      label: 'الصور',
      mimeTypes: ['image/*'],
      uniformTypeIdentifiers: ['public.image'],
    ),
  ]);
  if (file == null) return null;
  if (maxInputBytes != null && await file.length() > maxInputBytes) {
    throw const FormatException('حجم الصورة أكبر من الحد المسموح.');
  }
  return prepareRoomPhoto(
    await file.readAsBytes(),
    preserveAnimation: preserveAnimation,
    requireAnimation: requireAnimation,
    targetSide: targetSide,
    maxOutputBytes: maxOutputBytes,
  );
}

Future<Uint8List> prepareRoomPhoto(
  Uint8List bytes, {
  bool preserveAnimation = false,
  bool requireAnimation = false,
  int targetSide = 112,
  int maxOutputBytes = 64 * 1024,
}) async {
  var originalSide = 0;
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      originalSide = math.max(width, height);
      final scale = math.min(1.0, targetSide / originalSide);
      return ui.TargetImageSize(
        width: math.max(1, (width * scale).round()),
        height: math.max(1, (height * scale).round()),
      );
    },
  );
  try {
    if (requireAnimation && codec.frameCount < 2) {
      throw const FormatException('اختر ملف GIF أو صورة متحركة.');
    }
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
      if (data == null || data.lengthInBytes > maxOutputBytes) {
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

class RoomPhotoFraming {
  const RoomPhotoFraming({
    this.zoom = minZoom,
    this.x = 0,
    this.y = 0,
    this.fill = true,
  });

  static const featured = RoomPhotoFraming(y: 55);

  static const minZoom = 100;
  static const maxZoom = 260;
  static const maxOffset = 100;

  final int zoom;
  final int x;
  final int y;
  final bool fill;

  factory RoomPhotoFraming.fromRoom(
    Map<String, dynamic> room, {
    RoomPhotoFraming fallback = const RoomPhotoFraming(),
  }) {
    final value = room['photoFraming'];
    if (value is! Map) return fallback;
    final zoom = value['zoom'];
    final x = value['x'];
    final y = value['y'];
    final fill = value['fill'];
    if (zoom is! int || zoom < minZoom || zoom > maxZoom ||
        x is! int || x.abs() > maxOffset || y is! int || y.abs() > maxOffset) {
      return fallback;
    }
    if (fill is! bool) {
      // The old zoom was relative to a contained image. Start the new fill
      // mode at its own baseline while keeping manually adjusted positions.
      return fallback.copyWith(x: x, y: y == 0 ? fallback.y : y);
    }
    return RoomPhotoFraming(zoom: zoom, x: x, y: y, fill: fill);
  }

  RoomPhotoFraming copyWith({int? zoom, int? x, int? y}) =>
      RoomPhotoFraming(
        zoom: zoom ?? this.zoom,
        x: x ?? this.x,
        y: y ?? this.y,
        fill: fill,
      );

  Map<String, Object> toMap() => {'zoom': zoom, 'x': x, 'y': y, 'fill': fill};
}
