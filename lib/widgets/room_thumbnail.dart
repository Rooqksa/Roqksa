// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

class RoomThumbnail extends StatelessWidget {
  const RoomThumbnail({
    super.key,
    this.bytes,
    this.url,
    this.radius,
    required this.size,
    required this.color,
  });

  final Uint8List? bytes;
  final String? url;
  final double size;
  final double? radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: color,
      child: Center(child: Icon(Icons.graphic_eq_rounded, color: Colors.white, size: size * .45)),
    );
    final image = bytes;
    final uri = Uri.tryParse(url ?? '');
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? size * .22),
      child: SizedBox.square(
        dimension: size,
        child: image != null
            ? Image.memory(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback)
            : uri != null && uri.host.isNotEmpty && const ['https', 'http'].contains(uri.scheme)
                ? Image.network(uri.toString(), fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback)
                : fallback,
      ),
    );
  }
}
