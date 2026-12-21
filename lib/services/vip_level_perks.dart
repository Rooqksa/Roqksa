import 'package:cloud_firestore/cloud_firestore.dart';

import 'vip_service.dart';
import 'voice_wave_catalog.dart';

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

class VipPerkPlan {
  const VipPerkPlan({
    this.enabled = const {},
    this.active = false,
    this.styles = const {},
  });

  factory VipPerkPlan.fromData(Map<String, dynamic>? data) {
    final enabled = data?['enabled'];
    final styles = data?['styles'];
    return VipPerkPlan(
      enabled: {
        for (final perk in VipPerk.values)
          if (enabled is List && enabled.contains(perk.name)) perk,
      },
      active: data?['active'] == true,
      styles: {
        for (final perk in VipPerk.values)
          if (styles is Map)
            if (styles[perk.name] case final int value) perk: value,
      },
    );
  }

  static VipPerkPlan defaultsFor(int level) {
    if (level != 18 && level != 19) return const VipPerkPlan();
    return VipPerkPlan(
      active: true,
      enabled: const {
        VipPerk.royalFrame,
        VipPerk.rankBadge,
        VipPerk.entranceEffect,
        VipPerk.chatBubble,
      },
      styles: {
        VipPerk.royalFrame: level,
        VipPerk.rankBadge: VipService.defaultColors[level - 1],
        VipPerk.entranceEffect: level,
        VipPerk.chatBubble: VipService.bubbleCatalogStyle(level),
      },
    );
  }

  final Set<VipPerk> enabled;
  final bool active;
  final Map<VipPerk, int> styles;

  int? style(VipPerk perk) => enabled.contains(perk) ? styles[perk] : null;

  List<int> get giftWaves {
    final pack = style(VipPerk.giftBox);
    if (pack == null) return const [];
    final first = pack ~/ 1000;
    final second = pack % 1000;
    return first != second &&
            VoiceWaveCollection.isAnimated(first) &&
            VoiceWaveCollection.isAnimated(second)
        ? [first, second]
        : const [];
  }

  Map<String, dynamic> toData() => {
        'active': active,
        'enabled': enabled.map((perk) => perk.name).toList(),
        'styles': {
          for (final entry in styles.entries)
            if (enabled.contains(entry.key)) entry.key.name: entry.value,
        },
      };

  static int? automaticStyle(
    Map<int, VipPerkPlan> plans,
    Map<String, dynamic>? profile,
    VipPerk perk,
  ) {
    final plan = plans[VipService.levelOf(profile)];
    return plan?.active == true ? plan!.style(perk) : null;
  }
}

class VipLevelPerks {
  const VipLevelPerks();

  CollectionReference<Map<String, dynamic>> get _levels =>
      FirebaseFirestore.instance.collection('vipLevelPerks');

  DocumentReference<Map<String, dynamic>> _document(int level) {
    RangeError.checkValueInInterval(level, 1, VipService.officialLevelCount);
    return _levels.doc('$level');
  }

  Stream<VipPerkPlan> watch(int level) =>
      _document(level).snapshots().map((doc) => doc.exists
          ? VipPerkPlan.fromData(doc.data())
          : VipPerkPlan.defaultsFor(level));

  Stream<Map<int, VipPerkPlan>> watchAll() => _levels.snapshots().map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            if (int.tryParse(doc.id) case final level?)
              level: VipPerkPlan.fromData(doc.data()),
        },
      );

  Future<void> claimGift(String uid, int level, VipPerkPlan plan) async {
    final waves = plan.giftWaves;
    if (!plan.active || waves.length != 2) return;
    final db = FirebaseFirestore.instance;
    final claim = db.doc('vipGiftBoxes/$uid/levels/$level');
    await db.runTransaction((transaction) async {
      if ((await transaction.get(claim)).exists) return;
      transaction.set(claim, {
        'pack': waves.first * 1000 + waves.last,
        'createdAt': FieldValue.serverTimestamp(),
      });
      for (final wave in waves) {
        transaction.set(db.doc('voiceWavePurchases/$uid/waves/$wave'), {
          'giftLevel': '$level',
          'expiresAt': null,
          'purchasedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> save(int level, VipPerkPlan plan) =>
      _document(level).set(plan.toData());
}
