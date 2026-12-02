// ignore_for_file: deprecated_member_use
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'room_thumbnail.dart';

class RoomCard extends StatelessWidget {
  const RoomCard({super.key, required this.title, required this.subtitle,
    required this.listeners, required this.color, required this.onTap,
    this.imageUrl, this.imageBytes, this.level});
  final String title, subtitle;
  final int listeners;
  final Color color;
  final VoidCallback onTap;
  final String? imageUrl;
  final Uint8List? imageBytes;
  final int? level;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFF1B202C),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            RoomThumbnail(bytes: imageBytes, url: imageUrl, size: 72, color: color),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 13)),
              if (level != null) ...[
                const SizedBox(height: 6),
                Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(colors: [Color(0xFFFF4A42), Color(0xFFFF9452)])),
                  child: Text('مستوى '+level.toString(), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))),
              ],
            ])),
            const SizedBox(width: 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.bar_chart_rounded, color: Color(0xFF2ACCC2), size: 20),
              Text(listeners < 0 ? '—' : listeners.toString(), style: const TextStyle(color: Color(0xFF2ACCC2), fontWeight: FontWeight.w800)),
            ]),
          ]),
        )),
      ),
    );
  }
}
