import 'package:cloud_firestore/cloud_firestore.dart';

class VipService {
  const VipService();

  static const officialLevelCount = 19;
  static const earnedLevelCount = 17;

  static const defaultColors = [
    0xCED8E3,
    0x59DCA9,
    0xFFAF42,
    0x68DAF2,
    0x318CFF,
    0xAF6CF6,
    0xFF69AA,
    0xFF942F,
    0x38D890,
    0x417DF5,
    0xE7EFFF,
    0xFFD379,
    0xFF5768,
    0xA34DF2,
    0x3FD6FF,
    0xC789EB,
    0x408DFF,
    0xFFB84C,
    0x87DFFF,
  ];

  static const _lastRgbColor = 0xFFFFFF;

  // Catalog styles store the design level after the existing RGB color range.
  static int bubbleCatalogStyle(int level) => _lastRgbColor + level;

  static int? bubbleCatalogLevel(int? style) {
    if (style == null) return null;
    final level = style - _lastRgbColor;
    return level >= 1 && level <= defaultColors.length ? level : null;
  }

  static int _validLevel(Object? level) =>
      level is int && level >= 1 && level <= earnedLevelCount ? level : 0;

  static int manualLevelOf(Map<String, dynamic>? profile) =>
      _validLevel(profile?['vipLevel']);

  static int chargedLevelOf(Map<String, dynamic>? profile) =>
      _validLevel(profile?['chargeVipLevel']);

  static int? officialLevelOf(Map<String, dynamic>? profile) {
    final level = profile?['officialVipLevel'];
    return level is int && level >= 0 && level <= defaultColors.length
        ? level
        : null;
  }

  static int levelOf(Map<String, dynamic>? profile) {
    final official = officialLevelOf(profile);
    if (official != null) return official;
    final manual = manualLevelOf(profile);
    final charged = chargedLevelOf(profile);
    return manual > charged ? manual : charged;
  }

  static int frameLevelOf(Map<String, dynamic>? profile) =>
      officialLevelOf(profile) ?? chargedLevelOf(profile);

  static int? equippedFrameLevelOf(Map<String, dynamic>? profile) {
    final level = frameLevelOf(profile);
    return level > 0 && profile?['vipFrameEquipped'] != false ? level : null;
  }

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      FirebaseFirestore.instance.collection('publicProfiles').doc(uid);

  DocumentReference<Map<String, dynamic>> _color(int level) =>
      FirebaseFirestore.instance.collection('vipColors').doc('$level');

  Stream<Map<String, dynamic>?> watchProfile(String uid) =>
      _profile(uid).snapshots().map((snapshot) => snapshot.data());

  static bool _validRgb(Object? value) =>
      value is int && value >= 0 && value <= 0xFFFFFF;

  Stream<int> watchColor(int level) =>
      _color(level).snapshots().map((snapshot) {
        final rgb = snapshot.data()?['rgb'];
        return _validRgb(rgb) ? rgb as int : defaultColors[level - 1];
      });

  Stream<List<int>> watchColors() => FirebaseFirestore.instance
          .collection('vipColors')
          .snapshots()
          .map((snapshot) {
        final palette = [...defaultColors];
        for (final doc in snapshot.docs) {
          final level = int.tryParse(doc.id);
          final rgb = doc.data()['rgb'];
          if (level != null &&
              level >= 1 &&
              level <= palette.length &&
              doc.id == '$level' &&
              _validRgb(rgb)) {
            palette[level - 1] = rgb as int;
          }
        }
        return palette;
      });

  Future<void> setColor(int level, int rgb) => _color(level).set({'rgb': rgb});

  Future<void> setLevel(String uid, int level) =>
      _profile(uid).update({'vipLevel': level});

  Future<void> setOfficialLevel(String uid, int? level) {
    if (level != null && (level < 0 || level > defaultColors.length)) {
      throw ArgumentError.value(level, 'level');
    }
    return _profile(uid).update({
      'officialVipLevel': level ?? FieldValue.delete(),
    });
  }

  Future<void> setNameEffect(String uid, String effect) =>
      _profile(uid).update({'ownerNameEffect': effect});

  Future<void> setFrame(String uid, bool equipped) =>
      _profile(uid).update({'vipFrameEquipped': equipped});
}
