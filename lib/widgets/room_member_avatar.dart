// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class RoomMemberAvatar extends StatelessWidget {
  const RoomMemberAvatar({super.key, this.url, this.radius = 19});

  final String? url;
  final double radius;

  static bool hasPhoto(String? url) => url?.startsWith('https://') == true ||
      url?.startsWith('http://') == true;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: const Color(0xFF175360),
    foregroundImage: hasPhoto(url) ? NetworkImage(url!) : null,
    child: Icon(Icons.person_rounded, color: const Color(0xFFD7F9F6), size: radius),
  );
}
