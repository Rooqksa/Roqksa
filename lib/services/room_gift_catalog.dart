// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

enum GiftEffect {
  bloom,
  float,
  kiss,
  drive,
  launch,
  crown,
  castle,
  pour,
  wings,
  light,
  mist,
  water,
  open,
  hoof,
  spark,
  chime,
  throne,
  cheer,
  silk,
  wind,
  drum,
  coin,
  tick,
  gate,
  dragon,
}

class RoomGiftDesign {
  const RoomGiftDesign(
    this.id,
    this.name,
    this.symbol,
    this.effect, {
    this.illustrated = true,
    this.videoAsset,
    this.posterAsset,
    this.tribal = false,
    this.videoDuration = const Duration(seconds: 22),
    this.videoAspectRatio = 480 / 316,
    this.hasVideoAudio = true,
  });
  String? get svgaSlot => id >= 50 && id <= 52 ? 'gift$id' : null;
  final int id;
  final String name;
  final String symbol;
  final GiftEffect effect;
  final bool illustrated;
  final String? videoAsset;
  final String? posterAsset;
  final bool tribal;
  final Duration videoDuration;
  final double videoAspectRatio;
  final bool hasVideoAudio;

  Duration get duration =>
      videoAsset != null ? videoDuration : Duration(seconds: svgaSlot != null ? 15 : id <= 2 ? 20 : 5);
  Color get accent => Colors.primaries[(id * 7 + 1) % Colors.primaries.length];

  static RoomGiftDesign? find(int? id) =>
      id == null || id < 1 || id > gifts.length ? null : gifts[id - 1];

  static const gifts = [
    RoomGiftDesign(1, 'باقة الورد', '💐', GiftEffect.bloom),
    RoomGiftDesign(2, 'منطاد الأحلام', '🎈', GiftEffect.float),
    RoomGiftDesign(3, 'بوسة', '💋', GiftEffect.kiss, illustrated: false),
    RoomGiftDesign(4, 'سيارة الياقوت', '🚗', GiftEffect.drive),
    RoomGiftDesign(
      5,
      'صاروخ النجوم',
      '🚀',
      GiftEffect.launch,
      illustrated: false,
    ),
    RoomGiftDesign(6, 'وردة مخملية', '🌹', GiftEffect.bloom),
    RoomGiftDesign(7, 'تاج الياقوت', '👑', GiftEffect.crown),
    RoomGiftDesign(8, 'قصر الياقوت', '🏰', GiftEffect.castle),
    RoomGiftDesign(9, 'الدلّة الذهبية', '☕', GiftEffect.pour),
    RoomGiftDesign(10, 'صقر الصحراء', '🦅', GiftEffect.wings),
    RoomGiftDesign(11, 'فانوس الفيروز', '🏮', GiftEffect.light),
    RoomGiftDesign(12, 'عطر العنبر', '🫧', GiftEffect.mist),
    RoomGiftDesign(13, 'لؤلؤة الخليج', '🦪', GiftEffect.water),
    RoomGiftDesign(14, 'صندوق الهدية', '🎁', GiftEffect.open),
    RoomGiftDesign(15, 'خيل عربية', '🐎', GiftEffect.hoof),
    RoomGiftDesign(16, 'زخرفة بنفسجية', '💠', GiftEffect.spark),
    RoomGiftDesign(17, 'خاتم الياقوت', '💍', GiftEffect.chime),
    RoomGiftDesign(18, 'العرش المخملي', '👑', GiftEffect.throne),
    RoomGiftDesign(19, 'كأس الياقوت', '🏆', GiftEffect.cheer),
    RoomGiftDesign(20, 'صندوق الفيروز', '🎁', GiftEffect.open),
    RoomGiftDesign(21, 'الجناح الذهبي', '⛺', GiftEffect.silk),
    RoomGiftDesign(22, 'النخلة الذهبية', '🌴', GiftEffect.wind),
    RoomGiftDesign(23, 'طبل الاحتفال', '🥁', GiftEffect.drum),
    RoomGiftDesign(24, 'هجان أبيض', '🐪', GiftEffect.hoof),
    RoomGiftDesign(25, 'راية المجلس', '🎏', GiftEffect.silk),
    RoomGiftDesign(26, 'المبخرة الفضية', '🫧', GiftEffect.mist),
    RoomGiftDesign(27, 'الهلال البلوري', '🌙', GiftEffect.chime),
    RoomGiftDesign(28, 'الوشاح القرمزي', '🧣', GiftEffect.silk),
    RoomGiftDesign(29, 'صندوق الذهب', '💰', GiftEffect.coin),
    RoomGiftDesign(30, 'فناجين القهوة', '☕', GiftEffect.pour),
    RoomGiftDesign(31, 'بوصلة المجلس', '🧭', GiftEffect.tick),
    RoomGiftDesign(32, 'البوابة النجدية', '🏰', GiftEffect.gate),
    RoomGiftDesign(33, 'الأسطرلاب', '✨', GiftEffect.tick),
    RoomGiftDesign(34, 'باقة الياسمين', '💐', GiftEffect.bloom),
    RoomGiftDesign(35, 'النجمة البلورية', '🌟', GiftEffect.spark),
    RoomGiftDesign(36, 'اليخت الذهبي', '🛥️', GiftEffect.water),
    RoomGiftDesign(37, 'التنين البنفسجي', '🐉', GiftEffect.dragon),
    RoomGiftDesign(38, 'العربة الملكية', '🎠', GiftEffect.hoof),
    RoomGiftDesign(39, 'برج الفانوس', '🏮', GiftEffect.light),
    RoomGiftDesign(40, 'الشلال البلوري', '💧', GiftEffect.water),
    RoomGiftDesign(41, 'عنقاء الذهب', '🔥', GiftEffect.wings),
    RoomGiftDesign(42, 'شجرة الزمرد', '🌳', GiftEffect.wind),
    RoomGiftDesign(
      43,
      'رقصة الفرح',
      '🥁',
      GiftEffect.cheer,
      illustrated: false,
      videoAsset: 'assets/room-gifts/celebration-dance.mp4',
      posterAsset: 'assets/room-gifts/celebration-dance.webp',
      tribal: true,
    ),
    RoomGiftDesign(
      44,
      'رقصة العصي',
      '🎶',
      GiftEffect.cheer,
      illustrated: false,
      videoAsset: 'assets/room-gifts/cane-dance.mp4',
      posterAsset: 'assets/room-gifts/cane-dance.webp',
      tribal: true,
      videoDuration: Duration(seconds: 10),
    ),
    RoomGiftDesign(
      45,
      'رقصة المجلس',
      '🥁',
      GiftEffect.cheer,
      illustrated: false,
      videoAsset: 'assets/room-gifts/majlis-dance.mp4',
      posterAsset: 'assets/room-gifts/majlis-dance.webp',
      tribal: true,
      videoDuration: Duration(seconds: 10),
    ),
    RoomGiftDesign(
      46,
      'رقصة الساحة',
      '🎵',
      GiftEffect.cheer,
      illustrated: false,
      videoAsset: 'assets/room-gifts/courtyard-dance.mp4',
      posterAsset: 'assets/room-gifts/courtyard-dance.webp',
      tribal: true,
      videoDuration: Duration(seconds: 12),
    ),
    RoomGiftDesign(
      47,
      'صف الفرح',
      '🎊',
      GiftEffect.cheer,
      illustrated: false,
      videoAsset: 'assets/room-gifts/heritage-line.mp4',
      posterAsset: 'assets/room-gifts/heritage-line.webp',
      tribal: true,
      videoDuration: Duration(milliseconds: 4500),
    ),
    RoomGiftDesign(
      48,
      'التنين الأحمر الناري',
      '🐉',
      GiftEffect.dragon,
      illustrated: false,
      videoAsset: 'assets/room-gifts/fiery-red-dragon.mp4',
      posterAsset: 'assets/room-gifts/fiery-red-dragon.webp',
      videoDuration: Duration(milliseconds: 6467),
      videoAspectRatio: 9 / 16,
    ),
    RoomGiftDesign(
      49,
      'الشفاه الوردية',
      '💋',
      GiftEffect.kiss,
      illustrated: false,
      videoAsset: 'assets/room-gifts/glossy-pink-lips.mp4',
      posterAsset: 'assets/room-gifts/glossy-pink-lips.webp',
      videoDuration: Duration(milliseconds: 3300),
      videoAspectRatio: 9 / 16,
      hasVideoAudio: false,
    ),
    RoomGiftDesign(50, 'بالونات القلب', '🎈', GiftEffect.float, illustrated: false),
    RoomGiftDesign(51, 'الوردة البلورية الزرقاء', '🌹', GiftEffect.bloom, illustrated: false),
    RoomGiftDesign(52, 'راية الهدية الفضية', '🎁', GiftEffect.cheer, illustrated: false),
  ];
}
