import 'package:cloud_firestore/cloud_firestore.dart';

import 'vip_charging_service.dart';

enum VipPerk {
  soundWave('موجة الصوت'),
  royalFrame('إطار ملكي'),
  rankBadge('شعار VIP'),
  specialId('معرّف خاص'),
  entranceEffect('تأثير دخول'),
  chatBubble('فقاعة الدردشة'),
  vipSupport('خدمة VIP'),
  roomImmunity('حصانة الغرف'),
  giftBox('صندوق هدايا');

  const VipPerk(this.label);
  final String label;
}

class VipLevelPerks {
  const VipLevelPerks();

  DocumentReference<Map<String, dynamic>> _document(int level) {
    RangeError.checkValueInInterval(level, 1, VipChargingConfig.levelCount);
    return FirebaseFirestore.instance.collection('vipLevelPerks').doc('$level');
  }

  Stream<Set<VipPerk>> watch(int level) =>
      _document(level).snapshots().map((snapshot) {
        final ids = snapshot.data()?['enabled'] as List? ?? [];
        return {
          for (final perk in VipPerk.values)
            if (ids.contains(perk.name)) perk,
        };
      });

  Future<void> save(int level, Set<VipPerk> selected) => _document(level).set({
    'enabled': [
      for (final perk in VipPerk.values)
        if (selected.contains(perk)) perk.name,
    ],
  });
}
