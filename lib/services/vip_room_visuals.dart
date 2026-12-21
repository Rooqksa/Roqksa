import 'package:cloud_firestore/cloud_firestore.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'vip_level_perks.dart';

enum VipRoomEffect {
  frame('لون إطار المايك'),
  wave('لون موجة الصوت'),
  bubble('لون فقاعة الدردشة');

  const VipRoomEffect(this.label);
  final String label;
}

class VipRoomVisuals {
  const VipRoomVisuals._(this.level, this.theme, this._overrides, this.plan);

  final int level;
  final List<Color> theme;
  final Map<String, dynamic>? _overrides;
  final VipPerkPlan? plan;

  bool allows(VipPerk perk) => plan?.enabled.contains(perk) ?? true;
  int? style(VipPerk perk) => plan?.style(perk);
  int? frameFor(int? legacy) =>
      plan == null ? legacy : style(VipPerk.royalFrame);
  Color? badgeColor(Color? fallback) {
    if (!allows(VipPerk.rankBadge)) return null;
    final rgb = style(VipPerk.rankBadge);
    return rgb == null ? fallback : Color(0xFF000000 | rgb);
  }

  static Map<int, Map<String, dynamic>> withPlans(
    Map<int, Map<String, dynamic>> legacy,
    Map<int, VipPerkPlan> plans,
  ) =>
      {
        ...legacy,
        for (final entry in plans.entries)
          if (entry.value.active)
            entry.key: {...?legacy[entry.key], 'plan': entry.value},
      };

  static const _themes = <int, List<Color>>{
    6: [Color(0xFF00E5FF), Color(0xFF0091EA)],
    7: [Color(0xFF2979FF), Color(0xFF3D5AFE)],
    8: [Color(0xFF00E676), Color(0xFF00BFA5)],
    9: [Color(0xFFD500F9), Color(0xFFAA00FF)],
    10: [Color(0xFFFFD700), Color(0xFFFFAB00)],
    11: [Color(0xFFFFEA00), Color(0xFFFF8F00)],
    12: [Color(0xFFFF6D00), Color(0xFFDD2C00)],
    13: [Color(0xFFFF1744), Color(0xFFD50000)],
    14: [Color(0xFFFF0055), Color(0xFFFF4081)],
    15: [Color(0xFFFFD700), Color(0xFFFF1744)],
    16: [Color(0xFF00E5FF), Color(0xFFD500F9)],
    17: [Color(0xFFFFD700), Color(0xFF00E5FF), Color(0xFFFF0055)],
    18: [Color(0xFFFFBE62), Color(0xFFFF5A21)],
    19: [Color(0xFF9CE8FF), Color(0xFF4A7DFF)],
  };

  static Iterable<int> get levels => _themes.keys;

  static VipRoomVisuals? forLevel(
    int level, [
    Map<String, dynamic>? overrides,
  ]) {
    final plan = overrides?['plan'] as VipPerkPlan?;
    final theme = _themes[level] ?? (plan != null ? _themes[10] : null);
    return theme == null
        ? null
        : VipRoomVisuals._(level, theme, overrides, plan);
  }

  Color? _custom(VipRoomEffect effect) {
    final legacy = _overrides?[effect.name];
    final rgb = plan == null
        ? legacy
        : effect == VipRoomEffect.bubble
            ? style(VipPerk.chatBubble)
            : null;
    return rgb is int && rgb >= 0 && rgb <= 0xFFFFFF
        ? Color(0xFF000000 | rgb)
        : null;
  }

  Color colorFor(VipRoomEffect effect) => _custom(effect) ?? theme.first;
  Color? get equippedWaveTint => _custom(VipRoomEffect.wave);
  List<Color> get frameColors {
    final color = _custom(VipRoomEffect.frame);
    return color == null
        ? theme
        : [color, Color.lerp(color, Colors.white, .45)!];
  }

  List<Color> get bubbleColors {
    final color = _custom(VipRoomEffect.bubble);
    return [
      (color ?? theme.first).withValues(alpha: .32),
      (color ?? theme.last).withValues(alpha: .14),
    ];
  }

  bool get animatedFrame => level >= 10;
  int get waveRings => level >= 12 ? 3 : 2;
}

class VipRoomVisualService {
  const VipRoomVisualService();

  CollectionReference<Map<String, dynamic>> get _settings =>
      FirebaseFirestore.instance.collection('vipRoomVisuals');

  Stream<Map<int, Map<String, dynamic>>> watch() => _settings.snapshots().map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            if (int.tryParse(doc.id) case final level?) level: doc.data(),
        },
      );

  Future<void> setColor(int level, VipRoomEffect effect, Color color) =>
      _settings.doc('$level').set({
        effect.name: color.toARGB32() & 0xFFFFFF,
      }, SetOptions(merge: true));
}
