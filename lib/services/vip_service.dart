import 'package:cloud_firestore/cloud_firestore.dart';

class VipService {
  const VipService();

  static const defaultColors = [
    0x9E9E9E, 0x8D9AA6, 0x6D9ED6, 0x528CE0, 0x5A79E0,
    0x7770DD, 0x9A6DE2, 0xBA64DC, 0xE565AC, 0xED6A93,
    0xEE7E79, 0xFF9A5C, 0xFFC66F, 0x7BC58F, 0x61D0B7,
    0x71DFF4, 0xFFE098,
  ];

  static int _validLevel(Object? level) =>
      level is int && level >= 1 && level <= defaultColors.length ? level : 0;

  static int manualLevelOf(Map<String, dynamic>? profile) =>
      _validLevel(profile?['vipLevel']);

  static int chargedLevelOf(Map<String, dynamic>? profile) =>
      _validLevel(profile?['chargeVipLevel']);

  static int levelOf(Map<String, dynamic>? profile) {
    final manual = manualLevelOf(profile);
    final charged = chargedLevelOf(profile);
    return manual > charged ? manual : charged;
  }

  static bool wearsFrame(Map<String, dynamic>? profile) =>
      levelOf(profile) > 0 && profile?['vipFrameEquipped'] == true;

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      FirebaseFirestore.instance.collection('publicProfiles').doc(uid);

  DocumentReference<Map<String, dynamic>> _color(int level) =>
      FirebaseFirestore.instance.collection('vipColors').doc('$level');

  Stream<Map<String, dynamic>?> watchProfile(String uid) =>
      _profile(uid).snapshots().map((snapshot) => snapshot.data());

  static bool _validRgb(Object? value) =>
      value is int && value >= 0 && value <= 0xFFFFFF;

  Stream<int> watchColor(int level) => _color(level).snapshots().map((snapshot) {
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
          if (level != null && level >= 1 && level <= palette.length &&
              doc.id == '$level' && _validRgb(rgb)) {
            palette[level - 1] = rgb as int;
          }
        }
        return palette;
      });

  Future<void> setColor(int level, int rgb) => _color(level).set({'rgb': rgb});

  Future<void> setLevel(String uid, int level) => _profile(uid).update({
    'vipLevel': level,
    if (level == 0) 'vipFrameEquipped': false,
  });

  Future<void> setNameEffect(String uid, String effect) =>
      _profile(uid).update({'ownerNameEffect': effect});

  Future<void> setFrame(String uid, bool equipped) =>
      _profile(uid).update({'vipFrameEquipped': equipped});
}
