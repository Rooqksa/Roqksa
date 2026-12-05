import 'package:cloud_firestore/cloud_firestore.dart';

class VipService {
  const VipService();

  static const defaultColors = [
    0x9E9E9E, 0x8D9AA6, 0x6D9ED6, 0x528CE0, 0x5A79E0,
    0x7770DD, 0x9A6DE2, 0xBA64DC, 0xE565AC, 0xED6A93,
    0xEE7E79, 0xFF9A5C, 0xFFC66F, 0x7BC58F, 0x61D0B7,
    0x71DFF4, 0xFFE098,
  ];

  static int levelOf(Map<String, dynamic>? profile) {
    final level = profile?['vipLevel'];
    return level is int && level >= 1 && level <= defaultColors.length
        ? level
        : 0;
  }

  static bool wearsFrame(Map<String, dynamic>? profile) =>
      levelOf(profile) > 0 && profile?['vipFrameEquipped'] == true;

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      FirebaseFirestore.instance.collection('publicProfiles').doc(uid);

  DocumentReference<Map<String, dynamic>> _color(int level) =>
      FirebaseFirestore.instance.collection('vipColors').doc('$level');

  Stream<Map<String, dynamic>?> watchProfile(String uid) =>
      _profile(uid).snapshots().map((snapshot) => snapshot.data());

  Stream<int> watchColor(int level) => _color(level).snapshots().map((snapshot) {
    final rgb = snapshot.data()?['rgb'];
    return rgb is int && rgb >= 0 && rgb <= 0xFFFFFF
        ? rgb
        : defaultColors[level - 1];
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
