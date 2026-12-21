import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

enum VipCreature {
  eastern('تنين ملكي شرقي', 'eastern'),
  western('تنين مجنّح غربي', 'western'),
  phoenix('طائر الفينيق', 'phoenix'),
  lion('أسد متوّج', 'lion'),
  wolf('ذئب أسطوري', 'wolf'),
  falcon('صقر ذهبي', 'falcon');

  const VipCreature(this.label, this.asset);
  final String label;
  final String asset;
}

enum VipMetal {
  fire('ذهب ونار', Color(0xFFFFD984), Color(0xFFFF713B), Color(0xFF38160D)),
  royal(
    'بلاتين وأزرق ملكي',
    Color(0xFFDBEBFF),
    Color(0xFF608DFF),
    Color(0xFF101A49),
  ),
  emerald('زمرد وذهب', Color(0xFFF8D881), Color(0xFF3AD9A1), Color(0xFF0B352D)),
  ruby('ياقوت وأسود', Color(0xFFFFAB9B), Color(0xFFFF3E65), Color(0xFF450C20)),
  cosmic(
    'بنفسجي كوني',
    Color(0xFFF1C8FF),
    Color(0xFFA56CFF),
    Color(0xFF29164C),
  );

  const VipMetal(this.label, this.metal, this.glow, this.shade);

  final String label;
  final Color metal;
  final Color glow;
  final Color shade;

  List<Color> get reflection => [
        shade,
        glow,
        metal,
        const Color(0xFFFFF6DE),
        metal,
        shade,
      ];
}

class VipKitDesign {
  const VipKitDesign({
    required this.level,
    required this.creature,
    required this.metal,
    this.size = 1,
    this.sparks = .55,
    this.speed = 1,
    this.image,
  });

  static const names = [
    'تاج الفجر',
    'بلاتين الليل',
    'جناح الزمرد',
    'عرش الياقوت',
    'حارس السديم',
    'صقر الذهب',
    'تنين الأطلس',
    'فينيق القمر',
    'أسد الزمرد',
    'ذئب الجمر',
    'مخلب المجرة',
    'تنين الشفق',
    'عرش الجليد',
    'جوهرة العنقاء',
    'سلطان الياقوت',
    'ذئب الكسوف',
    'التاج الإمبراطوري',
    'الذهبي الناري',
    'الثلجي',
  ];
  static const _presets = [
    (VipCreature.eastern, VipMetal.fire),
    (VipCreature.western, VipMetal.royal),
    (VipCreature.phoenix, VipMetal.emerald),
    (VipCreature.lion, VipMetal.ruby),
    (VipCreature.wolf, VipMetal.cosmic),
    (VipCreature.falcon, VipMetal.fire),
    (VipCreature.western, VipMetal.emerald),
    (VipCreature.phoenix, VipMetal.royal),
    (VipCreature.lion, VipMetal.emerald),
    (VipCreature.wolf, VipMetal.fire),
    (VipCreature.falcon, VipMetal.cosmic),
    (VipCreature.eastern, VipMetal.cosmic),
    (VipCreature.western, VipMetal.ruby),
    (VipCreature.phoenix, VipMetal.fire),
    (VipCreature.lion, VipMetal.royal),
    (VipCreature.wolf, VipMetal.emerald),
    (VipCreature.eastern, VipMetal.ruby),
    (VipCreature.eastern, VipMetal.fire),
    (VipCreature.western, VipMetal.royal),
  ];

  factory VipKitDesign.preset(int level) {
    final (creature, metal) = _presets[level - 1];
    return VipKitDesign(
      level: level,
      creature: creature,
      metal: metal,
      size: .90 + level * .012,
      sparks: (.38 + level * .025).clamp(0.0, .90),
      speed: .76 + level * .038,
    );
  }

  final int level;
  final VipCreature creature;
  final VipMetal metal;
  final double size;
  final double sparks;
  final double speed;
  final Uint8List? image;

  String get name => names[level - 1];

  VipKitDesign copyWith({
    VipCreature? creature,
    VipMetal? metal,
    double? size,
    double? sparks,
    double? speed,
    Uint8List? image,
    bool clearImage = false,
  }) =>
      VipKitDesign(
        level: level,
        creature: creature ?? this.creature,
        metal: metal ?? this.metal,
        size: size ?? this.size,
        sparks: sparks ?? this.sparks,
        speed: speed ?? this.speed,
        image: clearImage ? null : image ?? this.image,
      );

  String encode() => jsonEncode({
        'creature': creature.name,
        'metal': metal.name,
        'size': size,
        'sparks': sparks,
        'speed': speed,
        if (image != null) 'image': base64Encode(image!),
      });

  factory VipKitDesign.restore(int level, String value) {
    final data = jsonDecode(value) as Map<String, dynamic>;
    return VipKitDesign(
      level: level,
      creature: VipCreature.values.byName(data['creature'] as String),
      metal: VipMetal.values.byName(data['metal'] as String),
      size: (data['size'] as num).toDouble().clamp(.65, 1.4),
      sparks: (data['sparks'] as num).toDouble().clamp(0, 1),
      speed: (data['speed'] as num).toDouble().clamp(.35, 2.5),
      image: data['image'] is String
          ? base64Decode(data['image'] as String)
          : null,
    );
  }
}
