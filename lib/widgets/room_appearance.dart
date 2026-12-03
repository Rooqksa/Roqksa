// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class RoomAppearance {
  const RoomAppearance(this.name, this.accent, this.surface);

  final String name;
  final Color accent;
  final Color surface;

  static const designs = [
    RoomAppearance('الوادي المقمِر', Color(0xFF53E3ED), Color(0xFF111E38)),
    RoomAppearance('ليالي الرياض', Color(0xFFC583F4), Color(0xFF2E173B)),
    RoomAppearance('مجلس نجد', Color(0xFFF4BA6E), Color(0xFF362116)),
    RoomAppearance('المجلس النحاسي', Color(0xFFE39A62), Color(0xFF39160E)),
    RoomAppearance('المجلس الذهبي', Color(0xFFECC989), Color(0xFF211B16)),
    RoomAppearance('الواحة الخضراء', Color(0xFF70EDB1), Color(0xFF102D25)),
    RoomAppearance('غروب الصحراء', Color(0xFFF3A0BC), Color(0xFF391D34)),
  ];

  static String backdrop(int design) => 'assets/rooms/appearances/$design.webp';
}
