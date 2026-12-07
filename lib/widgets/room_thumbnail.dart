// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/room_photo.dart';

class RoomThumbnail extends StatelessWidget {
  const RoomThumbnail({
    super.key,
    this.bytes,
    this.url,
    this.radius,
    this.fit = BoxFit.cover,
    this.framing,
    required this.size,
    required this.color,
  });

  final Uint8List? bytes;
  final String? url;
  final double size;
  final double? radius;
  final Color color;
  final BoxFit fit;
  final RoomPhotoFraming? framing;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: color,
      child: Center(child: Icon(Icons.graphic_eq_rounded, color: Colors.white, size: size * .45)),
    );
    final image = bytes;
    final uri = Uri.tryParse(url ?? '');
    final frame = framing;
    final alignment = frame == null
        ? Alignment.center
        : Alignment(-frame.x / 100, -frame.y / 100);
    final photoFit = frame == null ? fit : frame.fill ? BoxFit.cover : BoxFit.contain;
    final Widget photo = image != null
        ? Image.memory(
            image,
            alignment: alignment,
            fit: photoFit,
            errorBuilder: (_, error, stack) => fallback,
          )
        : uri != null && uri.host.isNotEmpty && const ['https', 'http'].contains(uri.scheme)
            ? Image.network(
                uri.toString(),
                alignment: alignment,
                fit: photoFit,
                errorBuilder: (_, error, stack) => fallback,
              )
            : fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? size * .22),
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: color,
          child: switch (frame) {
            null => photo,
            RoomPhotoFraming(fill: true) => Transform.scale(
              scale: frame.zoom / 100,
              alignment: alignment,
              child: photo,
            ),
            RoomPhotoFraming() => Transform.translate(
              offset: Offset(frame.x * size / 200, frame.y * size / 200),
              child: Transform.scale(scale: frame.zoom / 100, child: photo),
            ),
          },
        ),
      ),
    );
  }
}
